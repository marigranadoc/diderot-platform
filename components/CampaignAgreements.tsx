'use client';

import {useEffect,useState} from 'react';
import Link from 'next/link';
import {agreementDate,agreementError,type AgreementListItem} from '../lib/campaign-agreements';
import {campaignKinds,campaignPageSize} from '../lib/live-campaigns';
import {verifiedAccountClient} from '../lib/supabase-browser';
import {useAccountProfile} from './useAccountProfile';

export default function CampaignAgreements(){
  const account=useAccountProfile();
  if(account.loading)return <p role="status">Verificando sua conta…</p>;
  if(account.error)return <><p role="alert">{account.error}</p><button onClick={account.reload}>Verificar acesso novamente</button></>;
  if(!account.userId)return <Link className="dark-button" href="/conta?contratacoes=1">Entrar para ver contratações</Link>;
  return <AgreementList key={account.userId} userId={account.userId}/>;
}

function AgreementList({userId}:{userId:string}){
  const [rows,setRows]=useState<AgreementListItem[]>([]),[page,setPage]=useState(0);
  const [loading,setLoading]=useState(true),[error,setError]=useState(''),[reload,setReload]=useState(0);
  useEffect(()=>{
    let active=true;
    setLoading(true);setError('');
    async function load(){
      try{
        const db=await verifiedAccountClient(userId);
        const response=await db.rpc('list_my_campaign_agreements',{p_offset:page*campaignPageSize});
        if(response.error||!Array.isArray(response.data))throw response.error??Error();
        if(active)setRows(response.data as AgreementListItem[]);
      }catch(failure){if(active){setRows([]);setError(agreementError(failure));}}
      finally{if(active)setLoading(false);}
    }
    void load();
    return()=>{active=false;};
  },[userId,page,reload]);

  return <>
    <ol className="dd-timeline" aria-label="Etapas dos trabalhos"><li>Aceite</li><li>Produção</li><li>Revisão</li><li>Pagamento externo</li></ol>
    {loading&&<p role="status">Carregando contratações…</p>}
    {error&&<><p role="alert">{error}</p><button onClick={()=>setReload(value=>value+1)}>Tentar novamente</button></>}
    {!loading&&!error&&rows.length===0&&<p>{page===0?'Seus contratos, prazos, entregas e pagamentos aparecerão aqui após a seleção.':'Nenhuma contratação nesta página.'}</p>}
    {!loading&&rows.length>0&&<div className="campaign-list">{rows.slice(0,campaignPageSize).map(row=>
      <article key={row.application_id} className="service-card">
        <h2><Link href={'/conta/contratacoes/'+row.application_id}>{row.title}</Link></h2>
        <p>{row.brand_name} · {campaignKinds[row.modality]}</p>
        <p>Versão {row.version} · <strong>{row.fully_accepted?'Aceita pelas duas partes':'Aguardando aceite'}</strong></p>
        <p>Disponibilizada em <time dateTime={row.issued_at}>{agreementDate(row.issued_at)}</time></p>
      </article>)}</div>}
    {(page>0||rows.length>campaignPageSize)&&<nav className="campaign-actions" aria-label="Páginas de contratações">
      <button disabled={page===0||loading} onClick={()=>setPage(value=>value-1)}>Página anterior</button>
      <button disabled={rows.length<=campaignPageSize||loading} onClick={()=>setPage(value=>value+1)}>Próxima página</button>
    </nav>}
  </>;
}
