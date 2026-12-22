'use client';
import {useEffect, useRef, useState} from 'react';
import {getBrowserClient} from '../lib/supabase-browser';
import {
  GUEST_FAVORITES_KEY, GUEST_FAVORITES_CHANGED, isFavoriteKey, parseShopFavoriteKey,
  readGuestFavorites, removeImportedGuestFavorites, shopFavoriteKey, toggleGuestFavorite,
} from '../lib/guest-favorites';

type ShopFavorite = {
  shop_slug: string;
  item_id: string;
  name: string | null;
  brand: string | null;
  price_cents: number | null;
};

async function loadAccountFavorites(client: NonNullable<ReturnType<typeof getBrowserClient>>, userId: string) {
  const [catalog, shop] = await Promise.all([
    client.from('favorites').select('product_slug').eq('user_id', userId),
    client.rpc('get_creator_shop_favorites'),
  ]);
  if (catalog.error || shop.error || !Array.isArray(shop.data)) throw new Error('Favorites could not be loaded');
  return {catalog: catalog.data.map(row => row.product_slug as string), shop: shop.data as ShopFavorite[]};
}

export function useFavorites() {
  const [catalogSaved, setCatalogSaved] = useState<string[]>([]);
  const [shopSaved, setShopSaved] = useState<ShopFavorite[]>([]);
  const [userId, setUserId] = useState<string | null>(null);
  const [busy, setBusy] = useState(true);
  const [error, setError] = useState('');
  const [notice, setNotice] = useState('');
  const [guestCount, setGuestCount] = useState(0);
  const [ready, setReady] = useState(false);
  const generation = useRef(0);
  const writing = useRef(false);
  const owner = useRef<string | null | undefined>(undefined);

  useEffect(() => {
    const client = getBrowserClient();
    if (!client) {
      setReady(true);
      return;
    }
    const {data} = client.auth.onAuthStateChange((_event, session) => {
      const nextOwner = session?.user.id ?? null;
      if (owner.current !== nextOwner) {
        owner.current = nextOwner;
        generation.current++;
        setCatalogSaved([]);
        setShopSaved([]);
        setError('');
        setNotice('');
        setBusy(true);
      }
      setUserId(nextOwner);
      setReady(true);
    });
    return () => {data.subscription.unsubscribe(); generation.current++;};
  }, []);

  useEffect(() => {
    if (!ready) return;
    const token = ++generation.current;
    const client = getBrowserClient();
    const syncGuest = () => {
      try {
        const {slugs, damaged} = readGuestFavorites();
        setGuestCount(slugs.length);
        if (!userId) {
          setCatalogSaved(slugs);
          setError(damaged ? 'Não foi possível recuperar os favoritos deste navegador. Salve suas escolhas novamente.' : '');
        }
      } catch {
        setGuestCount(0);
        if (!userId) {
          setCatalogSaved([]);
          setError('O navegador não permite acessar seus favoritos salvos. Verifique as configurações de armazenamento.');
        }
      }
    };
    const onStorage = (event: StorageEvent) => {
      if (event.key === GUEST_FAVORITES_KEY || event.key === null) syncGuest();
    };

    syncGuest();
    window.addEventListener('storage', onStorage);
    window.addEventListener(GUEST_FAVORITES_CHANGED, syncGuest);
    window.addEventListener('pageshow', syncGuest);

    if (!userId || !client) setBusy(false);
    else {
      setBusy(true);
      void loadAccountFavorites(client, userId).then(result => {
        if (generation.current !== token) return;
        setCatalogSaved(result.catalog);
        setShopSaved(result.shop);
      }).catch(() => {
        if (generation.current === token) setError('Não foi possível carregar seus favoritos. Recarregue a página para tentar novamente.');
      }).finally(() => {
        if (generation.current === token) setBusy(false);
      });
    }
    return () => {
      generation.current++;
      window.removeEventListener('storage', onStorage);
      window.removeEventListener(GUEST_FAVORITES_CHANGED, syncGuest);
      window.removeEventListener('pageshow', syncGuest);
    };
  }, [ready, userId]);

  const saved = [...catalogSaved, ...shopSaved.map(item => shopFavoriteKey(item.shop_slug, item.item_id))];

  async function writeAccountFavorite(
    operation: (client: NonNullable<ReturnType<typeof getBrowserClient>>, id: string, isCurrent: () => boolean) => Promise<void>,
    failure: string,
  ) {
    if (busy || writing.current || !userId) return;
    const client = getBrowserClient();
    if (!client) return;
    const token = generation.current;
    const isCurrent = () => generation.current === token;
    writing.current = true;
    setBusy(true);
    setError('');
    setNotice('');
    try {
      await operation(client, userId, isCurrent);
    } catch {
      if (isCurrent()) setError(failure);
    } finally {
      writing.current = false;
      if (isCurrent()) setBusy(false);
    }
  }

  async function toggle(key: string) {
    if (busy || writing.current || !isFavoriteKey(key)) return;
    if (!userId) {
      try {
        setCatalogSaved(toggleGuestFavorite(key));
        setError('');
      } catch {
        setError('Não foi possível salvar a alteração neste navegador. Verifique o armazenamento e tente novamente.');
      }
      return;
    }
    const remove = saved.includes(key);
    await writeAccountFavorite(async (client, id, isCurrent) => {
      const shop = parseShopFavoriteKey(key);
      if (shop) {
        const table = client.from('creator_shop_favorites');
        const result = remove
          ? await table.delete().eq('user_id', id).eq('shop_slug', shop.shop_slug).eq('item_id', shop.item_id)
          : await table.upsert({user_id: id, ...shop}, {ignoreDuplicates: true});
        if (result.error) throw result.error;
        if (!isCurrent()) return;
        const {data, error} = await client.rpc('get_creator_shop_favorites');
        if (error || !Array.isArray(data)) throw error ?? new Error('Favorites could not be reloaded');
        if (isCurrent()) setShopSaved(data as ShopFavorite[]);
        return;
      }
      const table = client.from('favorites');
      const result = remove
        ? await table.delete().eq('user_id', id).eq('product_slug', key)
        : await table.upsert({user_id: id, product_slug: key}, {ignoreDuplicates: true});
      if (result.error) throw result.error;
      if (isCurrent()) setCatalogSaved(previous => remove ? previous.filter(item => item !== key) : [...new Set([...previous, key])]);
    }, 'Não foi possível atualizar o favorito. Recarregue a página para conferir e tente novamente.');
  }

  async function importGuestFavorites() {
    await writeAccountFavorite(async (client, id, isCurrent) => {
      const {slugs, damaged} = readGuestFavorites();
      if (damaged) throw new Error('Guest selection could not be read');
      if (!slugs.length) return;
      const result = await client.rpc('import_guest_favorites', {p_user_id: id, p_keys: slugs});
      if (result.error || typeof result.data !== 'number') throw result.error ?? new Error('Import not confirmed');
      if (!isCurrent()) return;
      const updated = await loadAccountFavorites(client, id);
      if (!isCurrent()) return;
      setCatalogSaved(updated.catalog);
      setShopSaved(updated.shop);
      removeImportedGuestFavorites(slugs);
      setNotice(result.data < slugs.length
        ? 'Lista atualizada. As escolhas que já não estavam disponíveis ficaram fora da importação.'
        : 'As escolhas deste navegador estão nos favoritos da sua conta.');
    }, 'Não foi possível concluir a importação. Recarregue a página para conferir e tente novamente.');
  }

  return {userId, saved, shopSaved, busy, error, notice, guestCount, signedIn: !!userId, toggle, importGuestFavorites};
}
