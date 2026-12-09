'use client';

import {useEffect,useRef,useState,type FormEvent} from 'react';
import Link from 'next/link';
import {applicationError,applicationLabels,
  type ApplicationDecision,type ApplicationState,type CampaignSelection as Selection,
  type SelectionApplication} from '../lib/campaign-applications';
import {httpsUrl} from '../lib/creator-shop';
import {campaignKinds,campaignPageSize} from '../lib/live-campaigns';
import {verifiedAccountClient} from '../lib/supabase-browser';
import {useAccountProfile} from './useAccountProfile';
import CampaignApplicationStatus from './CampaignApplicationStatus';

type Filter='all'|ApplicationState;
const filters:Filter[]=['pending','accepted','rejected','all'];

export default function CampaignSelection({campaignId}:{campaignId:string}){
  const account=useAccountProfile();
  return <section className="brand-catalog">
    <h1>Analisar candidaturas</h1>
    {account.loading?<p role="status">Verificando seu acesso…</p>
      :account.error?<><p role="alert">{account.error}</p><button onClick={account.reload}>Verificar acesso novamente</button></>
      :account.userId?<SelectionWorkspace key={account.userId+':'+campaignId} userId={account.userId} campaignId={campaignId}/>
      :<Link className="dark-button" href="/conta">Entrar para administrar</Link>}
  </section>;
}

function SelectionWorkspace({userId,campaignId}:{userId:string;campaignId:string}){
  const [view,setView]=useState<Selection|null>(null),[loading,setLoading]=useState(true);
  const [error,setError]=useState(''),[notice,setNotice]=useState('');
  const [filter,setFilter]=useState<Filter>('pending'),[page,setPage]=useState(0),[reload,setReload]=useState(0);
  const [busy,setBusy]=useState<string|null>(null);
  const writing=useRef(false),mounted=useRef(false);
  useEffect(()=>{mounted.current=true;return()=>{mounted.current=false;};},[]);
  useEffect(()=>{
    let active=true;
    setLoading(true);setError('');
    async function load(){
      try{
        const db=await verifiedAccountClient(userId);
        const response=await db.rpc('read_campaign_selection',{p_id:campaignId,p_state:filter,p_offset:page*campaignPageSize});
        if(response.error)throw response.error;
        if(active)setView(response.data as Selection|null);
      }catch(failure){if(active){setView(null);setError(applicationError(failure));}}
      finally{if(active)setLoading(false);}
    }
    void load();
    return()=>{active=false;};
  },[campaignId,filter,page,reload,userId]);

  async function decide(row:SelectionApplication,state:ApplicationDecision,reason:string){
    if(writing.current)return;
    writing.current=true;setBusy(row.id);setError('');setNotice('');
    try{
      const db=await verifiedAccountClient(userId);
      const response=await db.rpc('decide_campaign_application',{p_application_id:row.id,p_state:state,p_reason:reason});
      if(response.error||response.data!==state)throw response.error??Error();
      if(mounted.current){
        setNotice(state==='accepted'?'Seleção registrada.':'Decisão de não selecionar registrada.');
        setReload(value=>value+1);
      }
    }catch(failure){if(mounted.current)setError(applicationError(failure));}
    finally{writing.current=false;if(mounted.current)setBusy(null);}
  }

  const rows=view?.applications??[];
  return <>
    {loading&&<p role="status">Carregando candidaturas…</p>}
    {error&&<><p role="alert">{error}</p><button disabled={busy!==null} onClick={()=>setReload(value=>value+1)}>Atualizar candidaturas</button></>}
    {notice&&<p role="status">{notice}</p>}
    {!loading&&!error&&!view&&<p>Esta campanha ainda não recebeu publicação ou está indisponível.</p>}
    {view&&<>
      <h2>{view.title}</h2><p>{view.brand}</p>
      <ul>{view.slots.map(slot=><li key={slot.modality}>{campaignKinds[slot.modality]} · {slot.accepted} de {slot.quantity} vagas preenchidas</li>)}</ul>
      <label>Filtrar por status <select value={filter} disabled={loading||!!busy} onChange={event=>{
        setFilter(event.target.value as Filter);setPage(0);setNotice('');
      }}>{filters.map(value=><option value={value} key={value}>{value==='all'?'Todos os status':applicationLabels[value]}</option>)}</select></label>
      {!loading&&rows.length===0&&<p>Nenhuma candidatura nesta página.</p>}
      {!loading&&<div className="campaign-list">{rows.slice(0,campaignPageSize).map(row=>{
        const slot=view.slots.find(item=>item.modality===row.modality);
        const portfolio=httpsUrl(row.portfolio_url)?row.portfolio_url:null;
        return <article key={row.id} className="service-card">
          <h3>{row.creator_name}</h3>
          <CampaignApplicationStatus application={row}/>
          <p style={{whiteSpace:'pre-wrap'}}>{row.introduction}</p>
          {portfolio&&<a href={portfolio} target="_blank" rel="noopener noreferrer">Abrir portfólio em nova aba</a>}
          {row.state==='accepted'&&<p><Link href={'/admin/contratacoes/'+row.id}>Gerenciar contratação</Link></p>}
          {row.state==='pending'&&<DecisionForm row={row} canSelect={!!slot&&slot.accepted<slot.quantity}
            active={busy===row.id} disabled={busy!==null} decide={decide}/>}
        </article>;
      })}</div>}
      {(page>0||rows.length>campaignPageSize)&&<nav className="campaign-actions" aria-label="Páginas de candidaturas">
        <button disabled={page===0||loading||!!busy} onClick={()=>setPage(value=>value-1)}>Página anterior</button>
        <button disabled={rows.length<=campaignPageSize||loading||!!busy} onClick={()=>setPage(value=>value+1)}>Próxima página</button>
      </nav>}
    </>}
  </>;
}

function DecisionForm({row,canSelect,active,disabled,decide}:{
  row:SelectionApplication;canSelect:boolean;active:boolean;disabled:boolean;
  decide:(row:SelectionApplication,state:ApplicationDecision,reason:string)=>void;
}){
  const [decision,setDecision]=useState<ApplicationDecision|''>(''),[reason,setReason]=useState('');
  const [invalid,setInvalid]=useState('');
  function submit(event:FormEvent<HTMLFormElement>){
    event.preventDefault();
    const explanation=reason.trim();
    if(!decision||explanation.length<3||(decision==='accepted'&&!canSelect)){
      setInvalid('Escolha uma decisão disponível e informe o motivo com pelo menos 3 caracteres.');return;
    }
    setInvalid('');decide(row,decision,explanation);
  }
  return <form className="brand-product-form" onSubmit={submit} aria-label={'Decisão para '+row.creator_name}>
    <label>Decisão<select required value={decision} disabled={disabled} onChange={event=>setDecision(event.target.value as ApplicationDecision|'')}>
      <option value="">Escolher decisão</option>
      <option disabled={!canSelect} value="accepted">Selecionar</option>
      <option value="rejected">Não selecionar</option>
    </select></label>
    <label>Motivo visível para a creator<textarea required minLength={3} maxLength={500} disabled={disabled}
      value={reason} onChange={event=>setReason(event.target.value)}/></label>
    {invalid&&<p role="alert">{invalid}</p>}
    <button className="dark-button" type="submit" disabled={disabled}>{active?'Registrando decisão…':'Registrar decisão'}</button>
  </form>;
}
