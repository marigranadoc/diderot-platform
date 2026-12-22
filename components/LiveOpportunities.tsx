'use client';
import { useState } from 'react';
import Link from 'next/link';
import { campaignDate, campaignKinds, type CampaignCard } from '../lib/live-campaigns';
export default function LiveOpportunities({ cards }: { cards: CampaignCard[] }) {
  const [term, search] = useState(''),
    [kind, filter] = useState(''),
    [soon, sort] = useState(false);
  const clean = (s: string) =>
    s
      .toLocaleLowerCase('pt-BR')
      .normalize('NFD')
      .replace(/[\u0300-\u036f]/g, '')
      .trim();
  const list = cards.filter(
    (c) =>
      (!kind || c.campaign_type === kind) && clean([c.title, c.brand, c.category].join(' ')).includes(clean(term)),
  );
  if (soon) list.sort((a, b) => a.application_deadline.localeCompare(b.application_deadline));
  return (
    <>
      <div className="ux-records-toolbar">
        <label>
          Buscar nesta página
          <input
            type="search"
            value={term}
            placeholder="Marca, título ou categoria"
            onChange={(e) => search(e.target.value)}
          />
        </label>
        <label>
          Modalidade
          <select value={kind} onChange={(e) => filter(e.target.value)}>
            <option value="">Todas</option>
            {Object.entries(campaignKinds).map(([k, v]) => (
              <option key={k} value={k}>
                {v}
              </option>
            ))}
          </select>
        </label>
        <label>
          Ordenar
          <select value={Number(soon)} onChange={(e) => sort(e.target.value === '1')}>
            <option value="0">Recentes</option>
            <option value="1">Prazo mais próximo</option>
          </select>
        </label>
      </div>
      <div className="demo-account-grid">
        {list.map((c) => (
          <article className="service-card" key={c.id}>
            <span className="eyebrow">
              {campaignKinds[c.campaign_type]} · {c.category}
            </span>
            <h3>
              <Link href={'/campanhas/' + c.id}>{c.title}</Link>
            </h3>
            <p>{c.brand}</p>
            <p>
              {c.quantity} {c.quantity === 1 ? 'vaga' : 'vagas'} · Prazo {campaignDate(c.application_deadline)}
            </p>
            <Link className="text-link" href={'/campanhas/' + c.id}>
              Ver briefing ↗
            </Link>
          </article>
        ))}
      </div>
      {!list.length && (
        <button
          onClick={() => {
            search('');
            filter('');
          }}
        >
          Nenhum resultado. Limpar filtros
        </button>
      )}
    </>
  );
}
