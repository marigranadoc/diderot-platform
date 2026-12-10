'use client';

import {useEffect,useRef,useState,type FormEvent} from 'react';
import Link from 'next/link';
import {agreementDate} from '../lib/campaign-agreements';
import {paymentAmount,paymentCurrencies,paymentDate,paymentError,paymentMinor,paymentOrder,paymentPageSize,paymentStates,
  type PaymentCurrency,type PaymentDraft,type PaymentState,type PaymentView} from '../lib/manual-campaign-payments';
import {verifiedAccountClient} from '../lib/supabase-browser';
import {useAccountProfile} from './useAccountProfile';

const calendar=new Intl.DateTimeFormat('sv-SE',{timeZone:'America/Sao_Paulo',dateStyle:'short'});

export default function ManualCampaignPayment({applicationId}:{applicationId:string}){
  const account=useAccountProfile();
  if(account.loading)return <p role="status">Verificando sua conta…</p>;
  if(account.error)return <><p role="alert">{account.error}</p><button onClick={account.reload}>Verificar acesso novamente</button></>;
  if(!account.userId)return <Link className="dark-button" href="/conta?contratacoes=1">Entrar para acompanhar o pagamento</Link>;
  return <PaymentWorkspace key={account.userId+':'+applicationId} userId={account.userId} applicationId={applicationId}/>;
}

function PaymentWorkspace({applicationId,userId}:{applicationId:string;userId:string}){
  const [view,setView]=useState<PaymentView|null>(null),[page,setPage]=useState(0),[reload,setReload]=useState(0);
  const [loading,setLoading]=useState(true),[busy,setBusy]=useState(false);
  const [error,setError]=useState(''),[writeError,setWriteError]=useState(''),[notice,setNotice]=useState('');
  const mounted=useRef(false),writing=useRef(false);
  useEffect(()=>{mounted.current=true;return()=>{mounted.current=false;};},[]);
  useEffect(()=>{
    let active=true;
    setLoading(true);setError('');
    async function load(){
      try{
        const db=await verifiedAccountClient(userId);
        const r=await db.rpc('read_manual_campaign_payment',{p_id:applicationId,p_offset:page*paymentPageSize});
        if(r.error)throw r.error;
        if(active)setView(r.data as PaymentView|null);
      }catch(failure){if(active){setView(null);setError(paymentError(failure));}}
      finally{if(active)setLoading(false);}
    }
    void load();
    return()=>{active=false;};
  },[applicationId,userId,page,reload]);

  async function save(draft:PaymentDraft,requestId:string){
    if(writing.current||!view)return false;
    writing.current=true;setBusy(true);setWriteError('');setNotice('');
    try{
      const db=await verifiedAccountClient(userId);
      const r=await db.rpc('record_manual_campaign_payment',{
        p_id:applicationId,p_expected_version:view.version,p_request_id:requestId,p_amount_minor:draft.amount_minor,
        p_currency:draft.currency,p_state:draft.state,p_reason:draft.reason,p_evidence_source:draft.evidence_source,
        p_evidence_reference:draft.evidence_reference,p_confirmed_on:draft.confirmed_on,
      });
      if(r.error||typeof r.data!=='number')throw r.error??Error();
      if(mounted.current){setNotice('Registro atualizado.');setPage(0);setReload(value=>value+1);}
      return true;
    }catch(failure){if(mounted.current)setWriteError(paymentError(failure));return false;}
    finally{writing.current=false;if(mounted.current)setBusy(false);}
  }

  if(!view&&loading)return <p role="status">Carregando pagamento…</p>;
  if(error)return <><p role="alert">{error}</p><button onClick={()=>setReload(value=>value+1)}>Tentar novamente</button></>;
  if(!view)return <><p>Pagamento indisponível para esta conta ou entrega ainda sem aprovação.</p><Link href="/conta/contratacoes">Minhas contratações</Link></>;
  const operator=view.role==='operator';
  const closed=view.state==='paid'||view.state==='cancelled';
  const disabled=busy||loading;
  return <section className="grid min-w-0 gap-6">
    <Link className="text-link" href={'/conta/contratacoes/'+applicationId+'/entregas'}>← Voltar à entrega</Link>
    <h2>{view.title}</h2>
    <p>{view.brand} · Entrega {view.delivery_version} · Contratação {view.agreement_version}</p>
    {loading&&<p role="status">Atualizando pagamento…</p>}
    {notice&&<p role="status">{notice}</p>}
    {writeError&&<p role="alert">{writeError}</p>}
    {view.state&&view.amount_minor!==null&&view.currency?<article className="service-card">
      <h3>{paymentStates[view.state]}</h3><p>{paymentAmount(view.amount_minor,view.currency)}</p>
      {view.confirmed_on&&<p>Confirmação externa em <time dateTime={view.confirmed_on}>{paymentDate(view.confirmed_on)}</time></p>}
    </article>:<p>Pagamento ainda sem registro.</p>}

    {operator&&!closed&&<PaymentForm key={view.version} view={view} disabled={disabled} submit={save}/>}
    {view.history.length>0&&<section aria-labelledby="payment-history">
      <h3 id="payment-history">Histórico do pagamento</h3>
      <ol className="campaign-list">{view.history.slice(0,paymentPageSize).map(entry=><li key={entry.version} className="service-card">
        <strong>{paymentStates[entry.state]}</strong> · {paymentAmount(entry.amount_minor,entry.currency)}
        <p><time dateTime={entry.created_at}>{agreementDate(entry.created_at)}</time>{entry.actor_name&&<> · {entry.actor_name}</>}</p>
        {entry.reason&&<p style={{whiteSpace:'pre-wrap',overflowWrap:'anywhere'}}>{entry.reason}</p>}
        {entry.evidence_source&&entry.evidence_reference&&<p style={{overflowWrap:'anywhere'}}>
          Comprovante privado · {entry.evidence_source} · {entry.evidence_reference}
        </p>}
        {entry.confirmed_on&&<p>Confirmação externa em <time dateTime={entry.confirmed_on}>{paymentDate(entry.confirmed_on)}</time></p>}
      </li>)}</ol>
    </section>}
    {(page>0||view.history.length>paymentPageSize)&&<nav className="campaign-actions" aria-label="Páginas do histórico">
      <button disabled={page===0||disabled} onClick={()=>setPage(value=>value-1)}>Página anterior</button>
      <button disabled={view.history.length<=paymentPageSize||disabled} onClick={()=>setPage(value=>value+1)}>Próxima página</button>
    </nav>}
    <button disabled={disabled} onClick={()=>{setWriteError('');setReload(value=>value+1);}}>Atualizar pagamento</button>
  </section>;
}

function PaymentForm({view,disabled,submit}:{
  view:PaymentView;disabled:boolean;submit:(draft:PaymentDraft,requestId:string)=>Promise<boolean>;
}){
  const [state,setState]=useState<PaymentState>(view.state??'pending');
  const [amount,setAmount]=useState(view.amount_minor===null?'':(view.amount_minor/100).toFixed(2).replace('.',','));
  const [currency,setCurrency]=useState<PaymentCurrency>(view.currency??'BRL'),[reason,setReason]=useState('');
  const [source,setSource]=useState(''),[reference,setReference]=useState(''),[confirmed,setConfirmed]=useState('');
  const [invalid,setInvalid]=useState('');
  const retry=useRef<{key:string;id:string}|null>(null);
  const paid=state==='paid';
  const available=view.version===0?(['pending','paid'] as const):paymentOrder;

  function save(event:FormEvent<HTMLFormElement>){
    event.preventDefault();
    if(disabled)return;
    const minor=paymentMinor(amount);
    if(minor===null){setInvalid('Informe um valor positivo com até duas casas decimais.');return;}
    const note=reason.trim(),origin=source.trim(),identifier=reference.trim();
    if(note.length<3){setInvalid('Informe o motivo do registro.');return;}
    if(paid&&(origin.length<3||identifier.length<4||!confirmed||confirmed>calendar.format(new Date()))){
      setInvalid('Confirme a origem, a referência e a data do comprovante externo.');return;
    }
    setInvalid('');
    const draft:PaymentDraft={amount_minor:minor,currency,state,reason:note,
      evidence_source:paid?origin:null,evidence_reference:paid?identifier:null,confirmed_on:paid?confirmed:null};
    const key=JSON.stringify(draft);
    if(retry.current?.key!==key)retry.current={key,id:crypto.randomUUID()};
    void submit(draft,retry.current.id);
  }

  return <form className="setup-form service-card" onSubmit={save} aria-label="Registrar pagamento externo">
    <h3>{view.version?'Atualizar registro manual':'Registrar pagamento externo'}</h3>
    <label>Estado<select className="w-full min-w-0" value={state} onChange={event=>setState(event.target.value as PaymentState)} disabled={disabled}>
      {available.map(option=><option key={option} value={option}>{paymentStates[option]}</option>)}
    </select></label>
    <label>Moeda<select className="w-full min-w-0" value={currency} onChange={event=>setCurrency(event.target.value as PaymentCurrency)} disabled={disabled}>
      {paymentCurrencies.map(option=><option key={option} value={option}>{option}</option>)}
    </select></label>
    <label>Valor<input required value={amount} inputMode="decimal" maxLength={11} placeholder="0,00"
      onChange={event=>setAmount(event.target.value)} disabled={disabled}/></label>
    <label>Motivo interno<textarea required minLength={3} maxLength={1000} rows={3}
      value={reason} onChange={event=>setReason(event.target.value)} disabled={disabled}/></label>
    {paid&&<>
      <label>Origem do comprovante<input required minLength={3} maxLength={120}
        value={source} onChange={event=>setSource(event.target.value)} disabled={disabled}/></label>
      <label>Referência privada do comprovante<input required minLength={4} maxLength={200}
        value={reference} onChange={event=>setReference(event.target.value)} disabled={disabled}/></label>
      <label>Data da confirmação externa<input required type="date" max={calendar.format(new Date())}
        value={confirmed} onChange={event=>setConfirmed(event.target.value)} disabled={disabled}/></label>
    </>}
    {invalid&&<p role="alert">{invalid}</p>}
    <button className="dark-button justify-self-start" type="submit" disabled={disabled}>{disabled?'Processando…':'Salvar registro manual'}</button>
  </form>;
}
