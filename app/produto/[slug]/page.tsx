import {notFound} from 'next/navigation';
import Link from 'next/link';
import {ProductActions,Shelf} from '../../../components/Discovery';
import ProductPhoto from '../../../components/ProductPhoto';
import {money} from '../../../lib/catalog';
import {getCatalog} from '../../../lib/catalog-store';
export const dynamic = 'force-dynamic';
export default async function ProductPage({params}:{params:Promise<{slug:string}>}){const {slug}=await params;const {collections,products}=await getCatalog();const p=products.find(p=>p.slug===slug);if(!p)notFound();const c=collections.find(c=>c.slug===p.collection)!;return <main id="conteudo" className="product-detail"><nav aria-label="Caminho de navegação"><Link href="/criador">Curadoria editorial</Link><span>/</span><Link href={`/colecoes/${c.slug}`}>{c.name}</Link></nav><div className="detail-grid"><ProductPhoto product={p} sizes="(max-width: 768px) calc(100vw - 48px), 50vw"/><section><span className="eyebrow">{p.brand} · {p.category}</span><h1>{p.name}</h1><p className="price">{money(p.price)}</p><div className="quote"><span className="eyebrow">POR QUE ESTÁ NA MINHA SELEÇÃO</span><blockquote>“{p.note}”</blockquote><Link href="/criador">Clara Martins ↗</Link></div><ProductActions product={p}/><Link className="text-link" href={`/colecoes/${c.slug}`}>Explore a coleção {c.name} ↗</Link></section></div><Shelf title="Mais escolhas para você" items={products.filter(x=>x.slug!==slug).sort((a,b)=>Number(b.category===p.category)-Number(a.category===p.category)).slice(0,4)}/></main>}
