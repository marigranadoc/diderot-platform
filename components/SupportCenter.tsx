'use client';

import {useEffect,useRef,useState,type FormEvent} from 'react';
import Link from 'next/link';
import {agreementDate} from '../lib/campaign-agreements';
import {
  supportError,supportKinds,supportPageSize,supportStates,type SupportCase,type SupportKind,type SupportState,type SupportSummary,
} from '../lib/support-cases';
import {verifiedAccountClient} from '../lib/supabase-browser';
import {useAccountProfile} from './useAccountProfile';

export default function SupportCenter({operator=false}:{operator?:boolean}){
  const account=useAccountProfile();
  if(account.loading)return <p role="status">Verificando sua conta…</p>;
  if(account.error)return <><p role="alert">{account.error}</p><button onClick={account.reload}>Verificar acesso novamente</button></>;
  if(!account.userId)return <Link className="dark-button justify-self-start" href="/conta">
    {operator?'Entrar para administrar':'Entrar para abrir ou acompanhar um chamado'}
  </Link>;
  return <SupportWorkspace key={account.userId} userId={account.userId} operator={operator}/>;
}

function SupportWorkspace({userId,operator}:{userId:string;operator:boolean}){
  const [items,setItems]=useState<SupportSummary[]>([]);
  const [selected,setSelected]=useState<string|null>(null);
  const [ticket,setTicket]=useState<SupportCase|null>(null);
  const [filter,setFilter]=useState<SupportState|''>(operator?'open':'');
  const [page,setPage]=useState(0),[version,setVersion]=useState(0);
  const [loading,setLoading]=useState(true),[saving,setSaving]=useState(false);
  const [loadError,setLoadError]=useState(''),[saveError,setSaveError]=useState(''),[status,setStatus]=useState('');
  const [newCase,setNewCase]=useState(false);
  const pending=useRef<{payload:string;id:string}|null>(null);
  const writing=useRef(false);

  useEffect(()=>{
    let active=true;
    setLoading(true);setLoadError('');
    async function read(){
      try{
        const db=await verifiedAccountClient(userId);
        const [list,detail]=await Promise.all([
          db.rpc('read_support_cases',{p_operator:operator,p_offset:page*supportPageSize,p_state:filter||null}),
          selected?db.rpc('read_support_cases',{p_operator:operator,p_id:selected}):null,
        ]);
        if(list.error||detail?.error)throw list.error||detail?.error;
        if(active){setItems((list.data??[]) as SupportSummary[]);setTicket((detail?.data??null) as SupportCase|null);}
      }catch(error){
        if(active){setItems([]);setTicket(null);setLoadError(supportError(error,operator));}
      }finally{if(active)setLoading(false);}
    }
    void read();
    return ()=>{active=false;};
  },[filter,operator,page,selected,userId,version]);

  function choose(id:string|null){
    setTicket(null);setNewCase(false);setSaveError('');setStatus('');setSelected(id);
  }

  async function submit(event:FormEvent<HTMLFormElement>,decision?:SupportCase){
    event.preventDefault();
    if(writing.current)return;
    const fields=new FormData(event.currentTarget);
    const value=(key:string)=>String(fields.get(key)??'').trim();
    const args=decision
      ? {p_id:decision.id,p_expected_revision:decision.revision,p_state:value('state'),p_note:value('note'),p_reply:value('reply')||null}
      : {p_kind:value('kind'),p_subject:value('subject'),p_message:value('message'),p_context:value('context')||null};
    const payload=JSON.stringify(args);
    if(pending.current?.payload!==payload)pending.current={payload,id:crypto.randomUUID()};
    writing.current=true;setSaving(true);setSaveError('');setStatus('');
    try{
      const db=await verifiedAccountClient(userId);
      const result=await db.rpc(decision?'decide_support_case':'open_support_case',{
        ...args,p_request_id:pending.current.id,
      });
      if(result.error)throw result.error;
      if(decision){
        if(typeof result.data!=='number')throw Error();
        setStatus('Decisão registrada.');
      }else{
        if(typeof result.data!=='string')throw Error();
        setNewCase(false);setSelected(result.data);setPage(0);setStatus('Chamado recebido.');
      }
      pending.current=null;setVersion(current=>current+1);
    }catch(error){setSaveError(supportError(error,operator));}
    finally{writing.current=false;setSaving(false);}
  }

  const busy=loading||saving;
  if(loadError)return <div className="service-card">
    <p role="alert">{loadError}</p>
    {/permissão|autoriza/i.test(loadError)?<Link href="/conta">Voltar à minha conta</Link>:<button onClick={()=>setVersion(current=>current+1)}>Tentar novamente</button>}
  </div>;
  return <div className="grid min-w-0 gap-6">
    {status&&<p role="status">{status}</p>}
    {saveError&&<p role="alert">{saveError}</p>}
    {loading&&<p role="status">Carregando chamados…</p>}
    {operator?<label className="grid max-w-xs gap-2">Filtrar por estado
      <select className="w-full" value={filter} disabled={busy} onChange={event=>{
        setFilter(event.target.value as SupportState|'');setPage(0);choose(null);
      }}>
        <option value="">Todos</option>
        {Object.entries(supportStates).map(([key,label])=><option key={key} value={key}>{label}</option>)}
      </select>
    </label>:<button className="dark-button justify-self-start" disabled={busy} onClick={()=>{
      choose(null);setNewCase(true);
    }}>Abrir chamado</button>}
    {newCase&&<NewSupportCase busy={busy} onSubmit={submit}/>}
    {ticket&&<section className="service-card" aria-label="Detalhes do chamado">
      <h2>{ticket.subject}</h2>
      <p>{supportKinds[ticket.kind]} · {supportStates[ticket.state]}</p>
      <p>Protocolo {ticket.id.slice(0,8).toUpperCase()} · {agreementDate(ticket.created_at)}</p>
      <p className="whitespace-pre-wrap">{ticket.message}</p>
      {ticket.context&&<p className="whitespace-pre-wrap">Referência informada · {ticket.context}</p>}
      {ticket.history.length>0&&<section className="grid gap-3" aria-label="Histórico do chamado">
        <h3>Histórico</h3>
        <ol className="grid gap-3">
          {ticket.history.map(entry=><li key={entry.revision} className="grid gap-2 border-t border-neutral-200 pt-3">
            <p><strong>{supportStates[entry.state]}</strong> · {agreementDate(entry.created_at)}</p>
            {entry.reply&&<p className="whitespace-pre-wrap">{entry.reply}</p>}
            {operator&&entry.note&&<p className="whitespace-pre-wrap">Motivo interno · {entry.note}</p>}
          </li>)}
        </ol>
      </section>}
      {operator&&(ticket.state==='open'||ticket.state==='review')&&
        <SupportDecision key={ticket.id+':'+ticket.revision} ticket={ticket} busy={busy} onSubmit={submit}/>}
      <button className="justify-self-start" disabled={busy} onClick={()=>choose(null)}>Voltar aos chamados</button>
    </section>}
    {selected&&!ticket&&!busy&&<p>Chamado indisponível para esta conta.</p>}
    {!ticket&&!newCase&&<section className="grid gap-4" aria-label={operator?'Fila de chamados':'Meus chamados'}>
      <h2>{operator?'Fila de chamados':'Meus chamados'}</h2>
      {!loading&&!items.length&&<p>Nenhum chamado encontrado.</p>}
      <ul className="campaign-list">
        {items.slice(0,supportPageSize).map(item=><li className="service-card" key={item.id}>
          <h3>{item.subject}</h3>
          <p>{supportKinds[item.kind]} · {supportStates[item.state]}</p>
          <p>Atualizado em {agreementDate(item.updated_at)}</p>
          <button className="justify-self-start" disabled={busy} onClick={()=>choose(item.id)}
            aria-label={'Abrir chamado '+item.subject}>Ver chamado</button>
        </li>)}
      </ul>
      {(page>0||items.length>supportPageSize)&&<nav className="campaign-actions" aria-label="Páginas dos chamados">
        <button disabled={busy||page===0} onClick={()=>setPage(prev=>prev-1)}>Página anterior</button>
        <button disabled={busy||items.length<=supportPageSize} onClick={()=>setPage(prev=>prev+1)}>Próxima página</button>
      </nav>}
    </section>}
    <button className="text-link justify-self-start" disabled={busy} onClick={()=>{
      setSaveError('');setVersion(current=>current+1);
    }}>Atualizar chamados</button>
  </div>;
}

function NewSupportCase({busy,onSubmit}:{busy:boolean;onSubmit:(event:FormEvent<HTMLFormElement>)=>Promise<void>}){
  const [kind,setKind]=useState<SupportKind>('support');
  return <form className="setup-form service-card" aria-label="Novo chamado" onSubmit={onSubmit}>
    <h2>Novo chamado</h2>
    <label>Tipo<select name="kind" value={kind} disabled={busy} onChange={event=>setKind(event.target.value as SupportKind)}>
      {Object.entries(supportKinds).map(([key,label])=><option key={key} value={key}>{label}</option>)}
    </select></label>
    <label>Assunto<input name="subject" required minLength={5} maxLength={120} disabled={busy}/></label>
    <label>{kind==='report'?'Link ou referência do conteúdo':'Página ou referência (opcional)'}
      <input name="context" required={kind==='report'} maxLength={300} disabled={busy}/>
    </label>
    <label>{kind==='report'?'Explique o que precisa ser revisado':'Como podemos ajudar?'}
      <textarea name="message" required minLength={10} maxLength={4000} rows={5} disabled={busy}/>
    </label>
    <p>Evite enviar senhas, dados bancários ou documentos pessoais no chamado.</p>
    <button className="dark-button justify-self-start" type="submit" disabled={busy}>Enviar chamado</button>
  </form>;
}

function SupportDecision({ticket,busy,onSubmit}:{
  ticket:SupportCase;busy:boolean;onSubmit:(event:FormEvent<HTMLFormElement>,ticket:SupportCase)=>Promise<void>;
}){
  const states=ticket.state==='open'?['review'] as const:['resolved','dismissed'] as const;
  return <form className="setup-form" aria-label="Decisão do chamado" onSubmit={event=>onSubmit(event,ticket)}>
    <h3>Registrar decisão</h3>
    <label>Próximo estado<select name="state" disabled={busy}>
      {states.map(state=><option key={state} value={state}>{supportStates[state]}</option>)}
    </select></label>
    <label>Motivo interno<textarea name="note" rows={3} required minLength={3} maxLength={2000} disabled={busy}/></label>
    <label>Resposta para quem abriu o chamado{ticket.state==='open'?' (opcional)':''}
      <textarea name="reply" rows={3} required={ticket.state!=='open'} minLength={3} maxLength={2000} disabled={busy}/>
    </label>
    <button className="dark-button justify-self-start" type="submit" disabled={busy}>Salvar decisão</button>
  </form>;
}
