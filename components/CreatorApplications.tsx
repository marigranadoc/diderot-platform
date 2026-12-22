'use client';

import {useEffect,useRef,useState,type FormEvent} from 'react';
import Link from 'next/link';
import type {CampaignKind} from '../lib/campaign-briefing';
import {applicationError,type MyApplication} from '../lib/campaign-applications';
import {httpsUrl} from '../lib/creator-shop';
import {campaignKinds,campaignPageSize} from '../lib/live-campaigns';
import {verifiedAccountClient} from '../lib/supabase-browser';
import {useAccountProfile} from './useAccountProfile';
import CampaignApplicationStatus from './CampaignApplicationStatus';

type Opportunity={id:string;open:boolean;modalities:CampaignKind[]};

export default function CreatorApplications({opportunity}:{opportunity?:Opportunity}){
  const account=useAccountProfile();
  const returnTo=opportunity?'?campanha='+encodeURIComponent(opportunity.id):'?candidaturas=1';
  return <section id={opportunity?'candidaturas':undefined} aria-label={opportunity?'Candidaturas a esta campanha':'Acompanhamento de candidaturas'}>
    {opportunity&&<h2>Candidaturas</h2>}
    {account.loading?<p role="status">Verificando sua conta…</p>
      :account.error?<><p role="alert">{account.error}</p><button onClick={account.reload}>Tentar novamente</button></>
      :!account.userId?(!opportunity||opportunity.open)&&<Link className="dark-button" href={'/conta'+returnTo}>{opportunity?'Entrar para se candidatar':'Entrar para acompanhar candidaturas'}</Link>
      :<ApplicationsWorkspace key={account.userId+':'+(opportunity?.id??'all')} userId={account.userId}
         canApply={account.profile?.account_type==='creator'&&account.profile.onboarding_completed}
         opportunity={opportunity}/>}
  </section>;
}

function ApplicationsWorkspace({opportunity,userId,canApply}:{opportunity?:Opportunity;userId:string;canApply:boolean}){
  const [rows,setRows]=useState<MyApplication[]>([]),[loading,setLoading]=useState(true),[error,setError]=useState('');
  const [page,setPage]=useState(0),[reload,setReload]=useState(0),[notice,setNotice]=useState('');
  const [busy,setBusy]=useState(false);
  const writing=useRef(false),mounted=useRef(false);
  const campaignId=opportunity?.id??null;
  useEffect(()=>{mounted.current=true;return()=>{mounted.current=false;};},[]);
  useEffect(()=>{
    let active=true;
    setLoading(true);setError('');
    async function load(){
      try{
        const db=await verifiedAccountClient(userId);
        const response=await db.rpc('read_my_campaign_applications',{p_id:campaignId,p_offset:page*campaignPageSize});
        if(response.error||!Array.isArray(response.data))throw response.error??Error();
        if(active)setRows(response.data as MyApplication[]);
      }catch(failure){if(active){setError(applicationError(failure));setRows([]);}}
      finally{if(active)setLoading(false);}
    }
    void load();
    return()=>{active=false;};
  },[userId,campaignId,page,reload]);

  async function submit(modality:CampaignKind,introduction:string,portfolio:string){
    if(!opportunity||writing.current)return;
    writing.current=true;setBusy(true);setError('');setNotice('');
    try{
      const db=await verifiedAccountClient(userId);
      const sent=await db.rpc('submit_campaign_application',{
        p_id:opportunity.id,p_modality:modality,p_intro:introduction,p_portfolio:portfolio,
      });
      if(sent.error||typeof sent.data!=='string')throw sent.error??Error();
      const confirm=await db.rpc('read_my_campaign_applications',{p_id:opportunity.id,p_offset:0});
      if(confirm.error||!Array.isArray(confirm.data)||!confirm.data.some(row=>row.id===sent.data))throw confirm.error??Error();
      if(mounted.current){setRows(confirm.data as MyApplication[]);setNotice('Candidatura enviada e confirmada.');}
    }catch(failure){if(mounted.current)setError(applicationError(failure));}
    finally{writing.current=false;if(mounted.current)setBusy(false);}
  }

  const available=opportunity?.modalities.filter(kind=>!rows.some(row=>row.modality===kind))??[];
  return <>
    {loading&&<p role="status">Carregando candidaturas…</p>}
    {error&&<><p role="alert">{error}</p><button disabled={busy} onClick={()=>setReload(value=>value+1)}>Atualizar candidaturas</button></>}
    {notice&&<p role="status">{notice}</p>}
    {!loading&&rows.length>0&&<div className="campaign-list">{rows.slice(0,campaignPageSize).map(row=><article key={row.id} className="service-card">
      {!opportunity&&<><h2><Link href={'/campanhas/'+row.campaign_id}>{row.title}</Link></h2><p>{row.brand}</p></>}
      <CampaignApplicationStatus application={row}/>
    </article>)}</div>}
    {!opportunity&&!loading&&!error&&rows.length===0&&<p>Nenhuma candidatura para mostrar. Explore as campanhas e escolha seu próximo trabalho.</p>}
    {!opportunity&&(page>0||rows.length>campaignPageSize)&&<nav className="campaign-actions" aria-label="Páginas de candidaturas">
      <button disabled={page===0||loading} onClick={()=>setPage(value=>value-1)}>Página anterior</button>
      <button disabled={rows.length<=campaignPageSize||loading} onClick={()=>setPage(value=>value+1)}>Próxima página</button>
    </nav>}
    {opportunity?.open&&!loading&&!canApply&&<p>Conclua seu perfil de creator para se candidatar. <Link href="/conta/perfil">Meu perfil</Link></p>}
    {opportunity?.open&&!loading&&canApply&&available.length>0&&<ApplicationForm
      key={available.join(':')} modalities={available} busy={busy} submit={submit}/>}
    {opportunity&&rows.length>0&&<Link href="/conta/candidaturas">Ver todas as minhas candidaturas</Link>}
  </>;
}

function ApplicationForm({modalities,busy,submit}:{modalities:CampaignKind[];busy:boolean;submit:(modality:CampaignKind,introduction:string,portfolio:string)=>void}){
  const [modality,setModality]=useState(modalities[0]),[introduction,setIntroduction]=useState(''),[portfolio,setPortfolio]=useState('');
  const [invalid,setInvalid]=useState('');
  function send(event:FormEvent<HTMLFormElement>){
    event.preventDefault();
    const intro=introduction.trim(),url=portfolio.trim();
    if(intro.length<20||!httpsUrl(url)){setInvalid('Escreva ao menos 20 caracteres e informe um link HTTPS de portfólio.');return;}
    setInvalid('');submit(modality,intro,url);
  }
  return <form className="brand-product-form" onSubmit={send}>
    <label>Modalidade<select value={modality} onChange={event=>setModality(event.target.value as CampaignKind)} disabled={busy}>
      {modalities.map(kind=><option value={kind} key={kind}>{campaignKinds[kind]}</option>)}
    </select></label>
    <label>Apresentação<textarea aria-label="Apresentação" required minLength={20} maxLength={2000} value={introduction}
      onChange={event=>setIntroduction(event.target.value)} disabled={busy}/></label>
    <label>Link do portfólio<input aria-label="Link do portfólio" type="url" required maxLength={2000} value={portfolio}
      onChange={event=>setPortfolio(event.target.value)} disabled={busy}/></label>
    {invalid&&<p role="alert">{invalid}</p>}
    <button className="dark-button" type="submit" disabled={busy}>{busy?'Enviando candidatura…':'Enviar candidatura'}</button>
  </form>;
}
