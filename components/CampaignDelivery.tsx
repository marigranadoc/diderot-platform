'use client';

import {useEffect,useRef,useState,type FormEvent} from 'react';
import Link from 'next/link';
import {agreementDate} from '../lib/campaign-agreements';
import {deliveryBucket,deliveryError,deliveryFormats,deliveryPageSize,deliverySize,deliveryStates,reviewEvents,reviewLabels,
  validatedDeliveryMime,type DeliveryReservation,type DeliveryVersion,type DeliveryWorkspaceView,type ReviewAction} from '../lib/campaign-deliveries';
import {verifiedAccountClient} from '../lib/supabase-browser';
import {useAccountProfile} from './useAccountProfile';

type Client=Awaited<ReturnType<typeof verifiedAccountClient>>;

export default function CampaignDelivery({applicationId}:{applicationId:string}){
  const account=useAccountProfile();
  if(account.loading)return <p role="status">Verificando sua conta…</p>;
  if(account.error)return <><p role="alert">{account.error}</p><button onClick={account.reload}>Verificar acesso novamente</button></>;
  if(!account.userId)return <Link className="dark-button" href="/conta?contratacoes=1">Entrar para ver a entrega</Link>;
  return <DeliveryWorkspace key={account.userId+':'+applicationId} userId={account.userId} applicationId={applicationId}/>;
}

function DeliveryWorkspace({userId,applicationId}:{userId:string;applicationId:string}){
  const [data,setData]=useState<DeliveryWorkspaceView|null>(null),[page,setPage]=useState(0),[refresh,setRefresh]=useState(0);
  const [loading,setLoading]=useState(true),[readError,setReadError]=useState(''),[feedbackError,setFeedbackError]=useState('');
  const [notice,setNotice]=useState(''),[busy,setBusy]=useState(false);
  const [file,setFile]=useState<File|null>(null),[note,setNote]=useState(''),[fileInput,setFileInput]=useState(0);
  const writing=useRef(false),mounted=useRef(false);
  useEffect(()=>{mounted.current=true;return()=>{mounted.current=false;};},[]);
  useEffect(()=>{
    let active=true;
    setLoading(true);setReadError('');
    async function load(){
      try{
        const db=await verifiedAccountClient(userId);
        const response=await db.rpc('read_campaign_deliveries',{p_id:applicationId,p_offset:page*deliveryPageSize});
        if(response.error)throw response.error;
        if(active)setData(response.data as DeliveryWorkspaceView|null);
      }catch(failure){if(active){setData(null);setReadError(deliveryError(failure));}}
      finally{if(active)setLoading(false);}
    }
    void load();
    return()=>{active=false;};
  },[applicationId,page,refresh,userId]);

  async function run(action:(db:Client)=>Promise<string>,reload=true){
    if(writing.current)return false;
    writing.current=true;setBusy(true);setFeedbackError('');setNotice('');
    try{
      const db=await verifiedAccountClient(userId);
      const result=await action(db);
      if(mounted.current)setNotice(result);
      return true;
    }catch(failure){
      if(mounted.current)setFeedbackError(deliveryError(failure));
      return false;
    }finally{
      writing.current=false;
      if(mounted.current){setBusy(false);if(reload)setRefresh(value=>value+1);}
    }
  }

  function resetUpload(){
    if(!mounted.current)return;
    setFile(null);setNote('');setFileInput(value=>value+1);
  }

  async function finish(db:Client,id:string){
    const sent=await db.rpc('finish_campaign_delivery',{p_delivery_id:id});
    if(sent.error||typeof sent.data!=='number')throw sent.error??Error();
    resetUpload();
    if(mounted.current)setPage(0);
    return 'Versão '+sent.data+' enviada para revisão.';
  }

  function upload(event:FormEvent<HTMLFormElement>){
    event.preventDefault();
    if(!data||!file)return;
    const mime=validatedDeliveryMime(file);
    if(!mime){setFeedbackError('Selecione um arquivo permitido de até 50 MB com nome de até 180 caracteres.');return;}
    const pending=data.pending;
    if(pending&&(pending.file_name!==file.name||pending.byte_size!==file.size||pending.mime_type!==mime)){
      setFeedbackError('Selecione o mesmo arquivo reservado ou cancele o envio pendente.');return;
    }
    const original=file;
    void run(async db=>{
      const result=await db.rpc('reserve_campaign_delivery',{
        p_id:applicationId,p_expected_latest:data.latest_version,p_name:original.name,
        p_mime:mime,p_size:original.size,p_note:pending?.note??note,
      });
      if(result.error||!result.data)throw result.error??Error();
      const reserved=result.data as DeliveryReservation;
      if(!reserved.uploaded){
        const content=original.type===mime?original:new File([original],original.name,{type:mime,lastModified:original.lastModified});
        const stored=await db.storage.from(deliveryBucket).upload(reserved.path,content,{contentType:mime,upsert:false});
        if(stored.error){
          // A lost response can leave a complete object. The database checks it before issuing a version.
          return finish(db,reserved.id);
        }
      }
      return finish(db,reserved.id);
    });
  }

  function cancel(){
    const pending=data?.pending;
    if(!pending||pending.uploaded)return;
    void run(async db=>{
      if(pending.stored){
        const removed=await db.storage.from(deliveryBucket).remove([pending.file_path]);
        if(removed.error)throw removed.error;
      }
      const response=await db.rpc('cancel_campaign_delivery',{p_delivery_id:pending.id});
      if(response.error||response.data!==true)throw response.error??Error();
      resetUpload();
      return 'Envio pendente cancelado.';
    });
  }

  function download(version:DeliveryVersion){
    void run(async db=>{
      const result=await db.storage.from(deliveryBucket).download(version.file_path);
      if(result.error||!result.data)throw result.error??Error();
      if(!mounted.current)return '';
      const url=URL.createObjectURL(result.data);
      const link=document.createElement('a');
      link.href=url;link.download=version.file_name;
      link.click();
      setTimeout(()=>URL.revokeObjectURL(url),1000);
      return 'Download iniciado.';
    },false);
  }

  function review(version:DeliveryVersion,action:ReviewAction,message:string,requestId:string){
    return run(async db=>{
      const result=await db.rpc('review_campaign_delivery',{
        p_delivery_id:version.id,p_request_id:requestId,p_action:action,p_message:message,
      });
      if(result.error||typeof result.data!=='string')throw result.error??Error();
      return action==='approve'?'Versão aprovada.':action==='request_revision'?'Ajuste solicitado.':'Comentário registrado.';
    });
  }

  if(loading&&!data)return <p role="status">Carregando entrega…</p>;
  if(readError)return <><p role="alert">{readError}</p><button onClick={()=>setRefresh(value=>value+1)}>Tentar novamente</button></>;
  if(!data)return <><p>Entrega indisponível para esta conta ou contratação sem os dois aceites.</p><Link href="/conta/contratacoes">Minhas contratações</Link></>;
  const pending=data.pending;
  const disabled=busy||loading;
  const mayUpload=data.role==='creator'&&data.agreement_version!==null
    &&(data.latest_state===null||data.latest_state==='revision_requested');
  return <section className="brand-catalog" aria-label="Projeto de entrega">
    <Link className="text-link" href={(data.role==='operator'?'/admin':'/conta')+'/contratacoes/'+applicationId}>← Voltar à contratação</Link>
    <h2>{data.title}</h2><p>{data.brand}</p>
    {data.latest_state==='approved'&&<div className="campaign-actions">
      <Link className="dark-button" href={'/conta/contratacoes/'+applicationId+'/pagamento'}>
        {data.role==='operator'?'Operar pagamento':'Acompanhar pagamento'}
      </Link>
    </div>}
    {loading&&<p role="status">Atualizando entrega…</p>}
    {notice&&<p role="status">{notice}</p>}
    {feedbackError&&<p role="alert">{feedbackError}</p>}
    {data.role==='creator'&&data.agreement_version===null&&<p>Os dois aceites da contratação atual são necessários para enviar arquivos.</p>}
    {pending&&<div className="service-card">
      <h3>Envio pendente</h3>
      <p>{pending.file_name} · {deliverySize(pending.byte_size)} · Contratação versão {pending.agreement_version}</p>
      {pending.uploaded?<><p>O arquivo chegou. Confirme para enviá-lo à revisão.</p>
        <button className="dark-button" disabled={disabled||!mayUpload} onClick={()=>void run(db=>finish(db,pending.id))}>Confirmar envio</button></>
        :<><p>{pending.stored?'O arquivo recebido está incompleto. Cancele o envio para tentar novamente.':'Selecione o mesmo arquivo para continuar o envio.'}</p>
          <button disabled={disabled} onClick={cancel}>Cancelar envio pendente</button></>}
    </div>}
    {mayUpload&&!pending?.stored&&<form className="brand-product-form" onSubmit={upload}>
      <h3>{data.latest_version?'Enviar versão revisada':'Enviar arquivo para revisão'}</h3>
      <p>MP4, MOV, JPG, PNG, WebP, PDF ou ZIP de até 50 MB.</p>
      <label>Arquivo da entrega<input key={fileInput} type="file" required
        accept={Object.keys(deliveryFormats).map(extension=>'.'+extension).join(',')} disabled={disabled}
        onChange={event=>setFile(event.target.files?.[0]??null)}/></label>
      {pending?<p>{pending.note}</p>:<label>Observações sobre a entrega<textarea rows={3} maxLength={2000} disabled={disabled}
        value={note} onChange={event=>setNote(event.target.value)}/></label>}
      <button className="dark-button" type="submit" disabled={disabled||!file}>{busy?'Processando…':'Enviar para revisão'}</button>
    </form>}
    {data.versions.length===0&&<p>Nenhuma versão entregue nesta página.</p>}
    <div className="campaign-list">{data.versions.slice(0,deliveryPageSize).map(version=><article className="service-card" key={version.id}>
      <h3>Versão {version.version} · {deliveryStates[version.state]}</h3>
      <p>Contratação versão {version.agreement_version} · <time dateTime={version.submitted_at}>{agreementDate(version.submitted_at)}</time></p>
      <p style={{overflowWrap:'anywhere'}}>{version.file_name} · {deliverySize(version.byte_size)}</p>
      {version.note&&<p style={{whiteSpace:'pre-wrap',overflowWrap:'anywhere'}}>{version.note}</p>}
      <button disabled={disabled} onClick={()=>download(version)}>Baixar arquivo da versão {version.version}</button>
      {version.feedback.length>0&&<ul aria-label={'Histórico da versão '+version.version}>{version.feedback.map(item=><li key={item.id}>
        <p><strong>{reviewEvents[item.action]}</strong> · {item.actor_name} · <time dateTime={item.created_at}>{agreementDate(item.created_at)}</time></p>
        <p style={{whiteSpace:'pre-wrap',overflowWrap:'anywhere'}}>{item.message}</p>
      </li>)}</ul>}
      {data.role!=='creator'&&<ReviewForm version={version} canDecide={version.version===data.latest_version&&version.state==='submitted'}
        disabled={disabled} submit={review}/>}
    </article>)}</div>
    {(page>0||data.versions.length>deliveryPageSize)&&<nav className="campaign-actions" aria-label="Páginas de entregas">
      <button disabled={page===0||disabled} onClick={()=>setPage(value=>value-1)}>Página anterior</button>
      <button disabled={data.versions.length<=deliveryPageSize||disabled} onClick={()=>setPage(value=>value+1)}>Próxima página</button>
    </nav>}
    <button disabled={disabled} onClick={()=>setRefresh(value=>value+1)}>Atualizar entrega</button>
  </section>;
}

function ReviewForm({version,canDecide,disabled,submit}:{
  version:DeliveryVersion;canDecide:boolean;disabled:boolean;
  submit:(version:DeliveryVersion,action:ReviewAction,message:string,requestId:string)=>Promise<boolean>;
}){
  const [action,setAction]=useState<ReviewAction>('comment'),[message,setMessage]=useState('');
  const retry=useRef<{action:ReviewAction;message:string;id:string}|null>(null);
  const decision=canDecide?action:'comment';
  async function send(event:FormEvent<HTMLFormElement>){
    event.preventDefault();
    const text=message.trim();
    if(text.length<3||disabled)return;
    if(!retry.current||retry.current.action!==decision||retry.current.message!==text){
      retry.current={action:decision,message:text,id:crypto.randomUUID()};
    }
    if(await submit(version,decision,text,retry.current.id)){retry.current=null;setMessage('');setAction('comment');}
  }
  return <form className="brand-product-form" onSubmit={send} aria-label={'Revisar versão '+version.version}>
    {canDecide&&<label>Ação<select value={decision} onChange={event=>setAction(event.target.value as ReviewAction)} disabled={disabled}>
      {(Object.keys(reviewLabels) as ReviewAction[]).map(option=><option key={option} value={option}>{reviewLabels[option]}</option>)}
    </select></label>}
    <label>Comentário para a creator<textarea value={message} onChange={event=>setMessage(event.target.value)}
      required minLength={3} maxLength={2000} rows={3} disabled={disabled}/></label>
    <button type="submit" className="dark-button" disabled={disabled||message.trim().length<3}>{reviewLabels[decision]}</button>
  </form>;
}
