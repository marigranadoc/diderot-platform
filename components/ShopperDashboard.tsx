'use client';
import Link from 'next/link';
import type {Product} from '../lib/catalog';
import Wishlist from './Wishlist';
import {useAccountProfile} from './useAccountProfile';
export default function ShopperDashboard({products}:{products:Product[]}){
 const account=useAccountProfile();
 return <section className="creator-dashboard shopper-dashboard"><span className="eyebrow">DESCOBERTAS QUE TÊM A SUA CARA</span><h1>Minhas descobertas</h1>
 {account.loading?<p role="status">Carregando seu espaço…</p>:account.error?<><p role="alert">{account.error}</p><button onClick={account.reload}>Tentar novamente</button></>:!account.userId?<><p>Entre para ver seu perfil e seus favoritos de conta.</p><Link className="dark-button" href="/conta">Entrar na minha conta</Link></>:<>
 <div className="service-card"><h2>{account.profile?`Olá, ${account.profile.display_name}.`:'Deixe seu espaço do seu jeito.'}</h2><p>{account.profile?.interests.length?`Seus interesses: ${account.profile.interests.join(', ')}.`:'Explore moda, beleza e casa pelas escolhas de quem inspira você.'}</p><Link href={account.profile?'/conta/perfil':'/onboarding'}>{account.profile?'Editar meu perfil':'Completar meu cadastro'}</Link></div>
 <div className="campaign-actions"><Link className="dark-button" href="/criador#catalogo">Explorar produtos</Link><Link href="/#curadoria">Descobrir curadorias</Link><Link href="/demo">Acessar outra conta</Link></div><Wishlist products={products}/>
 
 </>}<Link href="/conta">Minha conta e saída</Link></section>;
}
