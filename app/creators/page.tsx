'use client';
import { useEffect, useState } from 'react';
import Link from 'next/link';
import { getBrowserClient } from '../../lib/supabase-browser';
import { SignedShopImage } from '../../components/ShopImageUpload';
import { Skeleton } from '../../components/ExperienceUI';
import ProfileWorkspace from '../../components/ProfileWorkspace';

type Card = {
  name: string;
  slug: string;
  bio: string;
  categories: string[];
  products: number;
  avatar: string | null;
};
export default function Directory() {
  const [term, search] = useState(''),
    [offset, page] = useState(0),
    [cards, set] = useState<Card[] | null>(null);
  const [error, fail] = useState(false),
    [retry, refresh] = useState(0);
  useEffect(() => {
    let live = true;
    set(null);
    fail(false);
    const timer = setTimeout(async () => {
      const db = getBrowserClient();
      if (!db) {
        fail(true);
        return;
      }
      const result = await db.rpc('discover_shops', { p_search: term.trim(), p_offset: offset });
      if (live) {
        if (result.error || !Array.isArray(result.data)) fail(true);
        else set(result.data);
      }
    }, 240);
    return () => {
      live = false;
      clearTimeout(timer);
    };
  }, [term, offset, retry]);
  return (
    <ProfileWorkspace>
      <main id="conteudo" className="section creator-dashboard">
        <span className="eyebrow">Vitrines publicadas</span>
        <h1>Descubra creators</h1>
        <label className="dd-field">
          Buscar por nome, bio ou categoria
          <input
            type="search"
            placeholder="Ex. moda ou beleza"
            maxLength={100}
            value={term}
            onChange={(e) => {
              search(e.target.value);
              page(0);
            }}
          />
        </label>
        {error ? (
          <p role="alert">
            Não foi possível consultar as vitrines.{' '}
            <button onClick={() => refresh(retry + 1)}>Tentar novamente</button>
          </p>
        ) : !cards ? (
          <Skeleton />
        ) : (
          <>
            <div className="dd-directory">
              {cards.slice(0, 24).map((c) => (
                <Link key={c.slug} href={'/loja/' + c.slug} className="service-card">
                  {c.avatar ? (
                    <SignedShopImage avatar path={c.avatar} alt={c.name} />
                  ) : (
                    <span className="dd-monogram">{c.name.slice(0, 1)}</span>
                  )}
                  <h2>{c.name} ↗</h2>
                  <p>{c.bio}</p>
                  <small>
                    {c.categories.join(' · ')} · {c.products} {c.products === 1 ? 'produto' : 'produtos'}
                  </small>
                </Link>
              ))}
            </div>
            {!cards.length && <p role="status">Nenhuma loja encontrada. Tente outro nome ou categoria.</p>}
            <div className="campaign-actions">
              {offset > 0 && <button onClick={() => page(offset - 24)}>Anterior</button>}
              {cards.length > 24 && <button onClick={() => page(offset + 24)}>Próxima página</button>}
            </div>
          </>
        )}
        <Link href="/criador#catalogo">Explorar curadoria editorial ↗</Link>
      </main>
    </ProfileWorkspace>
  );
}
