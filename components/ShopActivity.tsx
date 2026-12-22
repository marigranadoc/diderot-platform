'use client';
import { useEffect, useState } from 'react';
import { getBrowserClient } from '../lib/supabase-browser';
export default function ShopActivity({ items }: { items: { id: string; name: string }[] }) {
  const [data, set] = useState<{ item_id: string; clicks: number }[] | null>(null);
  useEffect(() => {
    let live = true;
    getBrowserClient()
      ?.rpc('my_shop_activity')
      .then((r) => {
        if (live && !r.error && Array.isArray(r.data)) set(r.data);
      });
    return () => {
      live = false;
    };
  }, []);
  if (!data) return null;
  return (
    <details className="dd-lists">
      <summary>{data.reduce((n, x) => n + Number(x.clicks), 0)} cliques de afiliados nos últimos 30 dias</summary>
      <p>Cliques nos links da sua loja. Vendas e comissões não são medidas.</p>
      {data.slice(0, 5).map((x) => (
        <p key={x.item_id}>
          {items.find((i) => i.id === x.item_id)?.name || 'Produto fora da edição atual'} · {x.clicks}
        </p>
      ))}
    </details>
  );
}
