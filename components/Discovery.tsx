'use client';
import Link from 'next/link';
import { useEffect, useState } from 'react';
import { money, type Product } from '../lib/catalog';
import ProductPhoto from './ProductPhoto';
import { useFavorites } from './useFavorites';
import { useAccountProfile } from './useAccountProfile';
import AppIcon from './AppIcon';

type Lists = Record<string, string[]>;
function read(key: string): Lists {
  try {
    const data = JSON.parse(localStorage.getItem(key) || '{}');
    return Object.fromEntries(
      Object.entries(data).filter(
        ([k, v]) => k.startsWith('list:') && Array.isArray(v) && v.every((x) => typeof x === 'string'),
      ),
    ) as Lists;
  } catch {
    return {};
  }
}
export function ProductActions({ product }: { product: Product }) {
  const { saved, toggle, busy, error } = useFavorites(),
    selected = saved.includes(product.slug);
  const [message, set] = useState('');
  async function share() {
    try {
      if (navigator.share) await navigator.share({ title: product.name, url: location.href });
      else {
        await navigator.clipboard.writeText(location.href);
        set('Link copiado.');
      }
    } catch (e) {
      if ((e as Error).name !== 'AbortError') set('Copie o endereço desta página para compartilhar.');
    }
  }
  return (
    <>
      <p className="dd-note">Compra indisponível · Este produto ainda não tem link de compra.</p>
      <div className="campaign-actions">
        <button
          className="dark-button"
          disabled={busy}
          aria-pressed={selected}
          onClick={() => toggle(product.slug)}
        >
          <AppIcon name="heart" />
          {busy ? 'Aguarde…' : selected ? 'Remover dos favoritos' : 'Salvar nos favoritos'}
        </button>
        <button onClick={share}>Compartilhar ↗</button>
      </div>
      <p role="status">{error || message}</p>
    </>
  );
}
export function Shelf({ title, items }: { title: string; items: Product[] }) {
  if (!items.length) return null;
  return (
    <section className="dd-shelf">
      <h2>{title}</h2>
      <div className="dd-products">
        {items.map((p) => (
          <Link key={p.slug} href={'/produto/' + p.slug}>
            <ProductPhoto product={p} />
            <small>{p.brand}</small>
            <strong>{p.name}</strong>
            <span>{money(p.price)}</span>
          </Link>
        ))}
      </div>
    </section>
  );
}
export function ListsPanel({ items }: { items: Product[] }) {
  const { userId } = useAccountProfile();
  const key = 'diderot:lists:' + userId;
  const [lists, update] = useState<Lists>({}),
    [name, rename] = useState(''),
    [active, choose] = useState(''),
    [error, setError] = useState('');
  const [owner, bind] = useState('');
  useEffect(() => {
    bind(key);
    update(read(key));
    rename('');
    choose('');
  }, [key]);
  if (!userId || key !== owner) return null;
  function save(id: string, values: string[]) {
    try {
      const data = { ...read(key), [id]: values };
      localStorage.setItem(key, JSON.stringify(data));
      update(data);
      choose(id);
      rename('');
      setError('');
    } catch {
      setError('Este navegador não permitiu salvar a lista.');
    }
  }
  const selected = lists[active] || [];
  return (
    <details className="dd-lists">
      <summary>Minhas coleções · {Object.keys(lists).length}</summary>
      <p>Listas pessoais da curadoria editorial, salvas somente neste navegador.</p>
      <form
        className="campaign-actions"
        onSubmit={(e) => {
          e.preventDefault();
          const id = 'list:' + name.trim();
          if (name.trim()) save(id, lists[id] || []);
        }}
      >
        <input
          aria-label="Nome da coleção"
          placeholder="Ex. Casa nova"
          maxLength={45}
          value={name}
          onChange={(e) => rename(e.target.value)}
        />
        <button disabled={!name.trim()}>Criar coleção</button>
      </form>
      <div className="campaign-actions">
        {Object.keys(lists).map((id) => (
          <button key={id} aria-pressed={active === id} onClick={() => choose(id)}>
            {id.slice(5)} ({lists[id].length})
          </button>
        ))}
      </div>
      {active && (
        <>
          <details>
            <summary>Escolher produtos</summary>
            {items.map((p) => (
              <label key={p.slug}>
                <input
                  type="checkbox"
                  checked={selected.includes(p.slug)}
                  onChange={(e) =>
                    save(active, e.target.checked ? [...selected, p.slug] : selected.filter((s) => s !== p.slug))
                  }
                />
                {p.name}
              </label>
            ))}
          </details>
          <Shelf title={active.slice(5)} items={items.filter((p) => selected.includes(p.slug))} />
        </>
      )}
      {error && <p role="alert">{error}</p>}
    </details>
  );
}
