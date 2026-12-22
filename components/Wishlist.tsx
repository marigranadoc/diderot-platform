'use client';
import {useState} from 'react';
import Link from 'next/link';
import {money,type Product} from '../lib/catalog';
import {shopMoney} from '../lib/creator-shop';
import {shopFavoriteKey} from '../lib/guest-favorites';
import {EmptyState} from './ExperienceUI';
import ProductPhoto from './ProductPhoto';
import {useFavorites} from './useFavorites';

export default function Wishlist({products,standalone=false}:{products:Product[];standalone?:boolean}){
 const favorites=useFavorites();
 const [removed,record]=useState<{owner:string;key:string;name:string}|null>(null);
 function remove(key:string,name:string){
  if(favorites.userId)record({owner:favorites.userId,key,name});
  void favorites.toggle(key)
 }
 const selected=products.filter(product=>favorites.saved.includes(product.slug));
 return <section aria-labelledby="favoritos">
 {standalone?<h1 id="favoritos">Meus favoritos</h1>:<h2 id="favoritos">Meus favoritos</h2>}
 {favorites.signedIn&&favorites.guestCount>0&&<div className="campaign-actions">
  <button className="dark-button" disabled={favorites.busy} onClick={()=>void favorites.importGuestFavorites()}>Importar favoritos deste navegador</button>
 </div>}
 {favorites.notice&&<p role="status">{favorites.notice}</p>}
 {favorites.error&&<p role="alert">{favorites.error}</p>}
 {removed&&removed.owner===favorites.userId&&!favorites.busy&&!favorites.error&&!favorites.saved.includes(removed.key)&&<div className="dd-note campaign-actions" role="status">{removed.name} removido. <button onClick={()=>{void favorites.toggle(removed.key);record(null)}}>Desfazer</button></div>}
 {favorites.busy?<p role="status">Carregando favoritos…</p>:!favorites.signedIn?<><p>Entre para consultar e importar seus favoritos.</p><Link className="dark-button" href="/conta">Entrar na minha conta</Link></>:selected.length===0&&favorites.shopSaved.length===0?<EmptyState title="Guarde o que faz sentido para você" description="Explore as escolhas e toque no coração para montar seus favoritos." icon="heart"><Link className="dark-button" href="/criador#catalogo">Descobrir produtos</Link></EmptyState>:<div className="product-grid">{selected.map(product=><article className="product-card" key={product.slug}><Link href={`/produto/${product.slug}`} aria-label={`Ver ${product.name}`}><ProductPhoto product={product}/><span>{product.brand}</span><h3>{product.name}</h3><p>{money(product.price)}</p></Link><button disabled={favorites.busy} onClick={()=>remove(product.slug,product.name)}>Remover {product.name} dos favoritos</button></article>)}
 {favorites.shopSaved.map(item=>{
  const key=shopFavoriteKey(item.shop_slug,item.item_id);
  return <article className="product-card" key={key}>
   <div className="product-meta">
    <h3>{item.name??'Produto indisponível'}</h3>
    {item.name?<><span>{item.brand}</span><p>{shopMoney(item.price_cents)}</p><Link href={`/loja/${item.shop_slug}#escolhas`}>Ver na loja</Link></>:<p>Este produto saiu da vitrine.</p>}
    <button disabled={favorites.busy} onClick={()=>item.name?remove(key,item.name):void favorites.toggle(key)}>{item.name?`Remover ${item.name} dos favoritos`:'Remover item indisponível dos favoritos'}</button>
   </div>
  </article>;
 })}</div>}
 </section>;
}
