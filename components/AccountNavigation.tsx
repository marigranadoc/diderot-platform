'use client';
import {useEffect,useState} from 'react';
import {getBrowserClient} from '../lib/supabase-browser';
import Link from 'next/link';
import {useAccountProfile} from './useAccountProfile';
import {accountDestinations,accountLabels} from '../lib/account-types';
export default function AccountNavigation(){
 const {profile,userId,loading,error,reload}=useAccountProfile();
 const [allowed,grant]=useState('');
 useEffect(()=>{let live=true;grant('');if(userId)getBrowserClient()?.rpc('can_review_catalog').then(r=>{if(live&&r.data===true&&!r.error)grant(userId)});return()=>{live=false}},[userId]);
 return <div className="account-navigation">{loading?<p role="status">Preparando seu espaço…</p>:error?<><p>Não conseguimos consultar seu perfil agora.</p><button onClick={reload}>Atualizar meu perfil</button></>:profile?.onboarding_completed?<><span className="eyebrow">{accountLabels[profile.account_type]}</span><h2>Olá, {profile.display_name}.</h2><Link className="dark-button" href={accountDestinations[profile.account_type]}>Ir para meu painel</Link><Link href="/conta/perfil">Meu perfil e tipo de conta</Link>{allowed&&allowed===userId&&<Link href="/admin">Administração</Link>}</>:<><p>Escolha como quer usar a Diderot e configure seu perfil.</p><Link className="dark-button" href="/onboarding">Continuar meu cadastro</Link></>}</div>;
}
