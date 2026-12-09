'use client';

import {useEffect,useRef,useState,type FormEvent} from 'react';
import Link from 'next/link';
import {agreementDate,agreementError,agreementFields,agreementParties,emptyAgreementTerms,
  type AgreementTerms,type CampaignAgreement as Agreement} from '../lib/campaign-agreements';
import {campaignKinds} from '../lib/live-campaigns';
import {verifiedAccountClient} from '../lib/supabase-browser';
import {useAccountProfile} from './useAccountProfile';

export default function CampaignAgreement({applicationId,admin=false}:{applicationId:string;admin?:boolean}){
  const account=useAccountProfile();
  if(account.loading)return <p role="status">Verificando sua conta…</p>;
  if(account.error)return <><p role="alert">{account.error}</p><button onClick={account.reload}>Verificar acesso novamente</button></>;
  if(!account.userId)return <Link className="dark-button" href={admin?'/conta':'/conta?contratacoes=1'}>Entrar para ver a contratação</Link>;
  return <AgreementWorkspace key={account.userId+':'+applicationId} userId={account.userId}
    applicationId={applicationId} admin={admin}/>;
}

function AgreementWorkspace({applicationId,userId,admin}:{applicationId:string;userId:string;admin:boolean}){
  const [view,setView]=useState<Agreement|null>(null),[version,setVersion]=useState<number|null>(null);
  const [loading,setLoading]=useState(true),[reload,setReload]=useState(0);
  const [readError,setReadError]=useState(''),[actionError,setActionError]=useState(''),[notice,setNotice]=useState('');
  const [busy,setBusy]=useState(false);
  const mounted=useRef(false),writing=useRef(false);
  useEffect(()=>{mounted.current=true;return()=>{mounted.current=false;};},[]);
  useEffect(()=>{
    let active=true;
    setLoading(true);setReadError('');
    async function load(){
      try{
        const db=await verifiedAccountClient(userId);
        const response=await db.rpc('read_campaign_agreement',{p_id:applicationId,p_version:version});
        if(response.error)throw response.error;
        if(active)setView(response.data as Agreement|null);
      }catch(failure){if(active){setView(null);setReadError(agreementError(failure));}}
      finally{if(active)setLoading(false);}
    }
    void load();
    return()=>{active=false;};
  },[applicationId,version,reload,userId]);

  async function save(terms:AgreementTerms|null){
    if(writing.current||!view)return;
    writing.current=true;setBusy(true);setActionError('');setNotice('');
    try{
      const db=await verifiedAccountClient(userId);
      if(terms){
        const response=await db.rpc('issue_campaign_agreement',{
          p_id:applicationId,p_expected_version:view.latest_version??0,p_conditions:terms.conditions,
          p_deliverables:terms.deliverables,p_schedule:terms.schedule,p_license:terms.license,
        });
        if(response.error||typeof response.data!=='number')throw response.error??Error();
        if(mounted.current)setNotice(response.data===view.latest_version
          ?'Os dados correspondem à versão disponível.':'Nova versão disponibilizada.');
      }else{
        const response=await db.rpc('accept_campaign_agreement',{p_id:applicationId,p_version:view.version});
        if(response.error||response.data!==true)throw response.error??Error();
        if(mounted.current)setNotice('Seu aceite foi registrado.');
      }
      if(mounted.current){setVersion(null);setReload(value=>value+1);}
    }catch(failure){if(mounted.current)setActionError(agreementError(failure));}
    finally{writing.current=false;if(mounted.current)setBusy(false);}
  }

  if(!view&&loading)return <p role="status">Carregando contratação…</p>;
  if(readError)return <><p role="alert">{readError}</p><button onClick={()=>setReload(value=>value+1)}>Tentar novamente</button></>;
  if(!view||(admin&&!view.can_issue))return <p>A contratação está indisponível para esta conta.</p>;
  const latest=view.version===view.latest_version;
  const acceptedByParty=view.acceptances.some(item=>item.party===view.party);
  const currentStatus=view.history.find(item=>item.version===view.version);
  const previousAccepted=view.history.find(item=>item.fully_accepted&&item.version!==view.latest_version);
  return <section className="brand-catalog">
    <h2>{view.title} · {campaignKinds[view.modality]}</h2>
    {(admin||view.party)&&view.history.some(item=>item.fully_accepted)&&<div className="campaign-actions">
      <Link className="dark-button" href={'/conta/contratacoes/'+applicationId+'/entregas'}>Abrir entrega e revisão</Link>
    </div>}
    <dl>
      <dt>Creator</dt><dd>{view.creator_name}</dd>
      <dt>Marca</dt><dd>{view.brand_name}</dd>
      <dt>Responsável pela versão</dt><dd>{view.brand_signer_name??'Cadastro incompleto'}</dd>
    </dl>
    {view.history.length>1&&<label>Versão a consultar <select disabled={loading||busy} value={version??''} onChange={event=>{
      setVersion(event.target.value?Number(event.target.value):null);setActionError('');setNotice('');
    }}>
      <option value="">Mais recente · {view.latest_version}</option>
      {view.history.filter(item=>item.version!==view.latest_version).map(item=><option key={item.version} value={item.version}>
        Versão {item.version} · {agreementDate(item.issued_at)}{item.fully_accepted?' · Aceita pelas duas partes':''}
      </option>)}
    </select></label>}
    {loading&&<p role="status">Atualizando contratação…</p>}
    {notice&&<p role="status">{notice}</p>}
    {actionError&&<><p role="alert">{actionError}</p><button disabled={busy} onClick={()=>{
      setActionError('');setVersion(null);setReload(value=>value+1);
    }}>Atualizar contratação</button></>}
    {view.version!==null&&view.terms&&<>
      <h3>Versão {view.version}</h3>
      <p><strong>{currentStatus?.fully_accepted?'Aceita pelas duas partes':latest?'Aguardando aceite':'Versão anterior'}</strong>
        {view.issued_at&&<> · Disponibilizada em <time dateTime={view.issued_at}>{agreementDate(view.issued_at)}</time></>}
      </p>
      {latest&&!currentStatus?.fully_accepted&&previousAccepted&&<p>Última versão aceita pelas duas partes: {previousAccepted.version}.</p>}
      {latest&&view.brand_representative_changed&&<p>A marca mudou de responsável. Uma nova versão deve identificar o responsável atual.</p>}
      {agreementFields.map(field=><div key={field.key}>
        <h4>{field.label}</h4><p style={{whiteSpace:'pre-wrap',overflowWrap:'anywhere'}}>{view.terms?.[field.key]}</p>
      </div>)}
      <h4>Aceites</h4>
      <ul>{(Object.keys(agreementParties) as (keyof typeof agreementParties)[]).map(party=>{
        const acceptance=view.acceptances.find(item=>item.party===party);
        return <li key={party}>{agreementParties[party]} · {acceptance
          ?<>{acceptance.actor_name} em <time dateTime={acceptance.accepted_at}>{agreementDate(acceptance.accepted_at)}</time></>
          :'Aceite pendente'}</li>;
      })}</ul>
      {!admin&&latest&&view.party&&!acceptedByParty&&<AcceptanceForm key={view.version}
        version={view.version} disabled={busy||loading} submit={()=>void save(null)}/>}
    </>}
    {admin&&latest&&<IssueForm key={view.version??0} disabled={busy||loading} current={view}
      submit={terms=>void save(terms)}/>}
  </section>;
}

function AcceptanceForm({version,disabled,submit}:{version:number;disabled:boolean;submit:()=>void}){
  const [checked,setChecked]=useState(false);
  function accept(event:FormEvent<HTMLFormElement>){
    event.preventDefault();
    if(checked&&!disabled)submit();
  }
  return <form onSubmit={accept}>
    <label><input type="checkbox" required checked={checked} disabled={disabled}
      onChange={event=>setChecked(event.target.checked)}/> Li e aceito as condições, entregáveis e direitos de uso da versão {version}.</label>
    <div className="campaign-actions"><button className="dark-button" type="submit" disabled={disabled||!checked}>Registrar meu aceite</button></div>
  </form>;
}

function IssueForm({current,disabled,submit}:{current:Agreement;disabled:boolean;submit:(terms:AgreementTerms)=>void}){
  const [fields,setFields]=useState(current.terms??emptyAgreementTerms),[error,setError]=useState('');
  function issue(event:FormEvent<HTMLFormElement>){
    event.preventDefault();
    const terms={
      conditions:fields.conditions.trim(),deliverables:fields.deliverables.trim(),
      schedule:fields.schedule.trim(),license:fields.license.trim(),
    };
    if(Object.values(terms).some(value=>value.length<3)){setError('Preencha todas as seções com pelo menos 3 caracteres.');return;}
    setError('');submit(terms);
  }
  return <form className="brand-product-form" onSubmit={issue}>
    <h3>{current.version===null?'Preparar contratação':'Preparar nova versão'}</h3>
    {current.current_brand_signer_name&&<p>Responsável da marca para a nova versão · {current.current_brand_signer_name}</p>}
    {current.version!==null&&<p>As duas partes devem aceitar a nova versão. Os aceites anteriores ficam no histórico.</p>}
    {agreementFields.map(field=><label key={field.key}>{field.label}<textarea
      required rows={4} minLength={3} maxLength={4000} disabled={disabled} value={fields[field.key]}
      onChange={event=>setFields(previous=>({...previous,[field.key]:event.target.value}))}/></label>)}
    {error&&<p role="alert">{error}</p>}
    <button type="submit" className="dark-button" disabled={disabled}>Disponibilizar versão</button>
  </form>;
}
