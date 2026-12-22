'use client';

import {useEffect,useRef,useState,type FormEvent} from 'react';
import Link from 'next/link';
import CampaignPublicationDetails from './CampaignPublicationDetails';
import {getBrowserClient} from '../lib/supabase-browser';
import {useAccountProfile} from './useAccountProfile';
import {
  campaignActionLabels,campaignPageSize,campaignStateLabels,
  type AdminCampaign,type AdminCampaignRow,type AdminCampaignState,type CampaignAction,
} from '../lib/live-campaigns';

const actionsByState:Record<AdminCampaignState,CampaignAction[]> = {
  draft:['publish'],published:['pause','close'],paused:['resume','close'],closed:[],
};

async function verifiedClient(userId:string){
  const db=getBrowserClient();
  if(!db)throw Error();
  const identity=await db.auth.getUser();
  if(identity.error||identity.data.user?.id!==userId)throw Error('A sessão mudou.');
  return db;
}

function readable(error:unknown){
  const code=(error as {code?:string}|null)?.code;
  if(code==='42501')return 'Sua conta não tem autorização para administrar campanhas.';
  if(code==='40001')return 'A campanha mudou. Atualize antes de confirmar a ação.';
  if(code==='22023')return 'Confira o estado, o prazo e os campos obrigatórios da campanha.';
  return 'Não foi possível concluir a operação. Atualize para conferir o estado atual.';
}

export default function CampaignAdministration(){
  const account=useAccountProfile();
  return <section className="brand-catalog">
    <span className="eyebrow">ADMINISTRAÇÃO</span>
    <h1>Publicação de campanhas</h1>
    <p>Revise os dados que ficarão visíveis e controle a disponibilidade das oportunidades.</p>
    {account.loading?<p role="status">Verificando seu acesso…</p>
      :account.error?<><p role="alert">{account.error}</p><button onClick={account.reload}>Verificar acesso novamente</button></>
      :account.userId?<CampaignQueue userId={account.userId} key={account.userId}/>
      :<Link className="dark-button" href="/conta">Entrar para administrar</Link>}
  </section>;
}

function CampaignQueue({userId}:{userId:string}){
  const [states,setStates]=useState<Record<string,string>>({});
  const [pendingOnly,filter]=useState(false);
  const [page,setPage]=useState(0),[selected,setSelected]=useState<string|null>(null),[revision,setRevision]=useState(0);
  const [rows,setRows]=useState<AdminCampaignRow[]>([]),[detail,setDetail]=useState<AdminCampaign|null>(null);
  const [loading,setLoading]=useState(true),[busy,setBusy]=useState(false),[error,setError]=useState(''),[notice,setNotice]=useState('');
  const writing=useRef(false);
  const mounted=useRef(false);
  useEffect(()=>{mounted.current=true;return()=>{mounted.current=false;};},[]);

  useEffect(()=>{
    let active=true;
    setLoading(true);setError('');setDetail(null);setRows([]);
    async function load(){
      try{
        const db=await verifiedClient(userId);
        const result=await db.rpc('read_campaign_admin',{p_id:selected,p_offset:page*campaignPageSize});
        if(result.error)throw result.error;
        if(!active)return;
        if(selected){
          if(!result.data?.snapshot||result.data.snapshot.id!==selected)throw Error();
          setDetail(result.data as AdminCampaign);
        }else{
          if(!Array.isArray(result.data))throw Error();
          setRows(result.data as AdminCampaignRow[]);
          const status=await db.rpc('campaign_review_states',{p_ids:result.data.map((r:AdminCampaignRow)=>r.id)});
          if(active)setStates(status.data??{});
        }
      }catch(failure){if(active)setError(readable(failure));}
      finally{if(active)setLoading(false);}
    }
    void load();
    return()=>{active=false;};
  },[userId,selected,page,revision]);

  async function changeState(action:CampaignAction,reason:string){
    if(!detail||writing.current)return;
    const id=detail.snapshot.id;
    writing.current=true;setBusy(true);setError('');setNotice('');
    try{
      const db=await verifiedClient(userId);
      const result=await db.rpc('set_campaign_publication',{
        p_id:id,p_version:detail.version,p_draft_revision:detail.draft_revision,p_action:action,p_reason:reason,
      });
      if(result.error)throw result.error;
      const confirmed=await db.rpc('read_campaign_admin',{p_id:id,p_offset:0});
      if(confirmed.error)throw confirmed.error;
      if(!mounted.current)return;
      if(confirmed.data?.snapshot?.id!==id||confirmed.data?.version!==result.data?.version||confirmed.data?.state!==result.data?.state)throw Error();
      setDetail(confirmed.data as AdminCampaign);
      setNotice('Estado confirmado: '+campaignStateLabels[confirmed.data.state as AdminCampaignState]+'.');
    }catch(failure){if(mounted.current)setError(readable(failure));}
    finally{writing.current=false;if(mounted.current)setBusy(false);}
  }

  function select(id:string|null){setNotice('');setSelected(id);}

  return <>
    <div className="campaign-actions">
      {selected&&<button type="button" disabled={busy} onClick={()=>select(null)}>Voltar à lista de campanhas</button>}
      <button type="button" disabled={loading||busy} onClick={()=>{setNotice('');setRevision(value=>value+1);}}>Atualizar campanhas</button>
    </div>
    {loading&&<p role="status">Carregando campanhas…</p>}
    {error&&<p role="alert">{error} <Link href="/conta">Voltar à minha conta</Link></p>}
    {notice&&<p role="status">{notice}</p>}
    {!loading&&detail&&<article className="campaign-list">
      <header>
        <span className="eyebrow">{campaignStateLabels[detail.state]}</span>
        <h2>{detail.snapshot.title}</h2>
        <p>{detail.published_revision===null?'Prévia da versão que ficará pública.':'Versão publicada do rascunho: '+detail.published_revision+'.'}</p>
        {detail.published_revision!==null&&detail.published_revision!==detail.draft_revision&&
          <p>Há alterações mais recentes no rascunho da marca. Esta campanha exibe a versão publicada.</p>}
      </header>
      <CampaignPublicationDetails campaign={detail.snapshot}/>
      {detail.errors.length>0&&<section aria-label="Pendências de publicação">
        <h3>Complete o rascunho para publicar</h3>
        <ul>{detail.errors.map(message=><li key={message}>{message}</li>)}</ul>
      </section>}
      {detail.state!=='draft'&&<div className="campaign-actions">
        <Link href={'/campanhas/'+detail.snapshot.id}>Ver página da campanha</Link>
        <Link href={'/admin/campanhas/'+detail.snapshot.id+'/candidaturas'}>Analisar candidaturas</Link>
      </div>}
      {actionsByState[detail.state].length>0&&<PublicationActions
        key={detail.snapshot.id+':'+detail.version} actions={actionsByState[detail.state]}
        blocked={busy||detail.errors.length>0} onAction={changeState}/>}
    </article>}
    {!loading&&!selected&&!error&&<>
      <label><input type="checkbox" checked={pendingOnly} onChange={e=>filter(e.target.checked)}/> Somente envios para análise nesta página</label>
      {pendingOnly&&!rows.some(r=>states[r.id]==='Em análise')&&<p>Nenhum envio nesta página.</p>}
      {rows.length===0?<p>Nenhum rascunho encontrado nesta página.</p>:<div className="campaign-list">
        {rows.slice(0,campaignPageSize).filter(row=>!pendingOnly||states[row.id]==='Em análise').map(row=><article className="service-card" key={row.id}>
          <span className="eyebrow">{states[row.id]||campaignStateLabels[row.state]}</span>
          <h2>{row.title}</h2><p>{row.brand}</p>
          <button onClick={()=>select(row.id)} aria-label={'Revisar '+row.title}>Revisar campanha</button>
        </article>)}
      </div>}
      {(page>0||rows.length>campaignPageSize)&&<nav className="campaign-actions" aria-label="Páginas da fila de campanhas">
        <button disabled={page===0} onClick={()=>setPage(value=>value-1)}>Página anterior</button>
        <button disabled={rows.length<=campaignPageSize} onClick={()=>setPage(value=>value+1)}>Próxima página</button>
      </nav>}
    </>}
  </>;
}

function PublicationActions({actions,blocked,onAction}:{actions:CampaignAction[];blocked:boolean;onAction:(action:CampaignAction,reason:string)=>void}){
  const [action,setAction]=useState(actions[0]),[reason,setReason]=useState('');
  function submit(event:FormEvent<HTMLFormElement>){
    event.preventDefault();
    if(!blocked&&reason.trim().length>=3)onAction(action,reason.trim());
  }
  return <form className="brand-product-form" onSubmit={submit}>
    {actions.length>1&&<label>Ação<select value={action} disabled={blocked} onChange={event=>setAction(event.target.value as CampaignAction)}>
      {actions.map(value=><option key={value} value={value}>{campaignActionLabels[value]}</option>)}
    </select></label>}
    <label>Motivo da ação<textarea aria-label="Motivo da ação" required minLength={3} maxLength={500}
      value={reason} onChange={event=>setReason(event.target.value)} disabled={blocked}/></label>
    <button className="dark-button" type="submit" disabled={blocked||reason.trim().length<3}>{campaignActionLabels[action]}</button>
  </form>;
}
