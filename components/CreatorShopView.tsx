'use client';
import {useEffect,useState} from 'react';
import Link from 'next/link';
import {getBrowserClient} from '../lib/supabase-browser';
import {useAccountProfile} from './useAccountProfile';
import {publicShop,shopMoney,httpsUrl,type PublicShopDocument,type ShopItem} from '../lib/creator-shop';
import {SignedShopImage} from './ShopImageUpload';
import ProfileAvatarPlaceholder from './ProfileAvatarPlaceholder';
import ShareShop from './ShareShop';
import SocialIcon from './SocialIcon';
import {useFavorites} from './useFavorites';
import {shopFavoriteKey} from '../lib/guest-favorites';
import {displayShop} from '../lib/presentation';

export default function CreatorShopView({document:source,media={},privatePreview=false,slug}:{slug?:string;document:PublicShopDocument;media?:Record<string,string>;privatePreview?:boolean}){
 const doc=publicShop({...displayShop(source),avatar_path:source.avatar_path});
 const [section,setSection]=useState(doc.sections[0]?.id??'all'),[openedCollection,setOpenedCollection]=useState<string|null>(null),[query,setQuery]=useState(''),[category,setCategory]=useState('Todos'),[sort,setSort]=useState('recentes');
 const favorites=useFavorites();
 const account=useAccountProfile(),[ownerId,setOwnerId]=useState<string|null>(null);
 useEffect(()=>{let active=true;setOwnerId(null);if(!slug||privatePreview||!account.userId)return;const userId=account.userId;const db=getBrowserClient();if(!db)return;void(async()=>{const result=await db.from('creator_shops').select('id').eq('owner_user_id',userId).eq('slug',slug).maybeSingle();const identity=await db.auth.getUser();if(active&&!result.error&&!identity.error&&identity.data.user?.id===userId&&result.data)setOwnerId(userId);})();return()=>{active=false;};},[slug,privatePreview,account.userId]);
 const isOwner=!!account.userId&&ownerId===account.userId;
 const normalize=(value:string)=>value.normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLocaleLowerCase('pt-BR').trim();
 const collections=doc.collections,current=collections.find(x=>x.id===openedCollection),activeSection=doc.sections.find(x=>x.id===section);
 const sectionCollections=collections.filter(x=>x.section_id===section);
 const inSection=(id:string,kind:'item_ids'|'post_ids')=>section==='all'||section==='posts'||sectionCollections.some(x=>x[kind].includes(id))||section===doc.sections[0]?.id&&!collections.some(x=>x[kind].includes(id));
 const orderedItems=current?current.item_ids.map(id=>doc.items.find(x=>x.id===id)).filter((x):x is ShopItem=>!!x):doc.items.filter(x=>inSection(x.id,'item_ids'));
 const orderedPosts=current?current.post_ids.map(id=>doc.posts.find(x=>x.id===id)).filter((x):x is typeof doc.posts[number]=>!!x):doc.posts.filter(x=>inSection(x.id,'post_ids'));
 const categories=['Todos',...new Set(orderedItems.filter(x=>x.visible!==false&&x.category).map(x=>x.category))];
 const items=orderedItems.filter(x=>x.visible!==false&&(category==='Todos'||x.category===category)&&normalize(`${x.name} ${x.brand}`).includes(normalize(query))).sort((a,b)=>sort==='recentes'?0:a.price_cents===null&&b.price_cents===null?0:a.price_cents===null?1:b.price_cents===null?-1:sort==='menor'?a.price_cents-b.price_cents:b.price_cents-a.price_cents);
 const posts=orderedPosts.filter(x=>x.visible!==false&&normalize(`${x.title} ${x.caption}`).includes(normalize(query)));
 function image(path:string|null,alt:string,avatar=false){return privatePreview?<SignedShopImage path={path} alt={alt} avatar={avatar}/>:<div className={avatar?'shop-avatar':'shop-image'} aria-label={avatar&&!path?'Foto de perfil não adicionada':undefined} role={avatar&&!path?'img':undefined}>{path&&media[path]?<img src={media[path]} alt={alt}/>:avatar?<ProfileAvatarPlaceholder/>:<span>Imagem indisponível</span>}</div>;}
 function itemHref(item:ShopItem){
  if(item.source_slug)return `/produto/${item.source_slug}`;
  if(!httpsUrl(item.url))return undefined;
  if(slug&&!privatePreview&&item.is_affiliate)return `/ir/${encodeURIComponent(slug)}/${encodeURIComponent(item.id)}`;
  return item.url;
 }
 function itemRel(item:ShopItem){
  return item.is_affiliate?'noopener noreferrer nofollow ugc sponsored':'noopener noreferrer nofollow ugc';
 }
 function product(item:ShopItem){
  const href=itemHref(item);
  const key=privatePreview?null:item.source_slug??(slug?shopFavoriteKey(slug,item.id):null);
  const saved=key!==null&&favorites.saved.includes(key);
  return <article className="product-card" key={item.id}>
   <div className="product-image">
    <a href={href} aria-label={`Ver ${item.name}`} target={item.source_slug?undefined:'_blank'} rel={itemRel(item)}>
     {item.image_path?image(item.image_path,item.name):item.source_slug?<div className="product-photo"><img src={`/products/${item.source_slug}.webp`} alt={item.name}/></div>:image(item.image_path,item.name)}
    </a>
    {key&&<button className="favorite" aria-pressed={saved} aria-label={`${saved?'Remover':'Salvar'} ${item.name}`} disabled={favorites.busy} onClick={()=>void favorites.toggle(key)}>{saved?'♥':'♡'}</button>}
   </div>
   <div className="product-meta">
    <span>{item.brand}{item.category?` · ${item.category}`:''}</span>
    <a href={href} target={item.source_slug?undefined:'_blank'} rel={itemRel(item)}><h3>{item.name}</h3></a>
    <p>{shopMoney(item.price_cents)}</p>{item.is_affiliate&&<small>Link de afiliado</small>}
   </div>
  </article>;
 }
 return <div className="own-shop">
  <header className="own-shop-profile">{image(doc.avatar_path??null,`Foto de ${doc.name}`,true)}<p className="serif">Curadoria de</p><h1>{doc.name||'Sua loja'}</h1>{doc.bio&&<p className="own-shop-bio">{doc.bio}</p>}{isOwner&&slug?<ShareShop slug={slug} copyOnly/>:<a className="dark-button" href="#escolhas">Explore minhas escolhas ↓</a>}
   <nav className="shop-socials" aria-label="Redes sociais da creator">{doc.social_links.filter(link=>httpsUrl(link.url)).map((link,index)=><a key={index} href={link.url} target="_blank" rel="noopener noreferrer nofollow ugc" title={link.label} aria-label={`${link.label} de ${doc.name} (abre em nova aba)`}><SocialIcon label={link.label} url={link.url}/></a>)}</nav>
  </header>
  <div id="escolhas" className="own-shop-content"><nav className="shop-sections-nav" aria-label="Seções da loja">{doc.sections.map(value=><button key={value.id} aria-pressed={section===value.id} onClick={()=>{setSection(value.id);setOpenedCollection(null);setCategory('Todos');}}>{value.title}</button>)}<button aria-pressed={section==='all'} onClick={()=>{setSection('all');setOpenedCollection(null);setCategory('Todos');}}>Todas as escolhas</button><button aria-pressed={section==='posts'} onClick={()=>{setSection('posts');setOpenedCollection(null);setCategory('Todos');}}>Posts</button></nav>
   {current?<button className="text-link" onClick={()=>{setOpenedCollection(null);setCategory('Todos');}}>← Voltar para {activeSection?.title??'coleções'}</button>:section!=='posts'&&<div className="shop-collection-cards" aria-label="Coleções desta seção">{(section==='all'?collections:sectionCollections).map(value=><button key={value.id} onClick={()=>{setOpenedCollection(value.id);setCategory('Todos');}}><strong>{value.title}</strong><span>{value.item_ids.length} {value.item_ids.length===1?'produto':'produtos'}</span>{value.description&&<small>{value.description}</small>}</button>)}</div>}
   {current?.description&&<p>{current.description}</p>}<div className="catalog-top"><h2>{section==='posts'?'Posts':current?.title??activeSection?.title??`Escolhas de ${doc.name}`}</h2>{section!=='posts'&&!privatePreview&&!favorites.busy&&<span>{favorites.saved.length} {favorites.saved.length===1?'favorito':'favoritos'} {favorites.signedIn?'na sua conta':'neste navegador'}</span>}</div>
   <div className="catalog-controls"><label className="search"><span aria-hidden="true">⌕</span><input aria-label="Buscar nesta loja" type="search" value={query} onChange={event=>setQuery(event.target.value)} placeholder="Buscar na loja"/></label>{section!=='posts'&&<><div className="tabs" aria-label="Filtrar por categoria">{categories.map(value=><button key={value} aria-pressed={category===value} onClick={()=>setCategory(value)}>{value}</button>)}</div><label className="sort">Ordenar<select value={sort} onChange={event=>setSort(event.target.value)}><option value="recentes">Seleção da criadora</option><option value="menor">Menor preço</option><option value="maior">Maior preço</option></select></label></>}</div>
   {!privatePreview&&favorites.error&&<p role="alert">{favorites.error}</p>}
   {!privatePreview&&section!=='posts'&&(favorites.signedIn
    ? <Link href="/conta/favoritos">Ver meus favoritos</Link>
    : favorites.guestCount>0&&<Link href="/conta">Entre para importar estes favoritos para sua conta</Link>)}
   {section!=='posts'&&<><p className="result-count" aria-live="polite">{items.length} {items.length===1?'produto':'produtos'}</p><div className={'product-grid shop-products-layout layout-'+(current?.layout??'shelves')}>{items.map(product)}</div></>}
   {posts.length>0&&<section className="shop-posts-section"><h2>Posts</h2><div className={`own-shop-grid layout-${current?.layout??'shelves'}`}>{posts.map(post=><article className="own-shop-post" key={post.id}>{image(post.image_path,post.title)}<h3>{post.title}</h3><p>{post.caption}</p>{post.item_ids.length>0&&<div className="shop-post-products"><strong>Produtos deste post</strong>{doc.items.filter(item=>item.visible&&post.item_ids.includes(item.id)).map(item=><a key={item.id} href={itemHref(item)} target={item.source_slug?undefined:'_blank'} rel={itemRel(item)}>{item.name} ↗</a>)}</div>}</article>)}</div></section>}
   {(section==='posts'?posts.length===0:items.length+posts.length===0)&&<p>Nenhuma escolha encontrada nesta seção.</p>}
  </div>
 </div>;
}

