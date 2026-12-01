'use client';
import {useEffect,useRef,useState} from 'react';
import type {CatalogReview} from '../lib/catalog-reviews';
import {catalogPublicationIssue} from '../lib/catalog-publication';
import {getBrowserClient} from '../lib/supabase-browser';
type State={product_id:string;revision:number;status:'published'|'withdrawn';reason:string};
export default function CatalogPublication({review,userId}:{review:CatalogReview;userId:string}){
 const [state,setState]=useState<State|null>(null),[ready,setReady]=useState(false),[busy,setBusy]=useState(false),[reason,setReason]=useState(''),[error,setError]=useState(''),[version,setVersion]=useState(0);
 const request=useRef<{body:string;id:string}|null>(null),writing=useRef(false),epoch=useRef(0);
 useEffect(()=>()=>{epoch.current++;},[]);
 async function client(){const db=getBrowserClient();if(!db)throw Error();const auth=await db.auth.getUser();if(auth.error||auth.data.user?.id!==userId)throw Error();return db;}
 useEffect(()=>{let active=true;setReady(false);setError('');void(async()=>{try{const db=await client();const result=await db.from('catalog_publications').select('product_id,revision,status,reason').eq('product_id',review.product_id).maybeSingle();await client();if(result.error)throw result.error;if(active){setState(result.data);setReady(true);}}catch{if(active)setError('Não foi possível consultar a publicação.');}})();return()=>{active=false;};},[review.product_id,review.revision,userId,version]); // eslint-disable-line react-hooks/exhaustive-deps
 const issue=catalogPublicationIssue(review,review.product_revision,'draft');
 async function submit(){if(writing.current||!ready)return;const action=state?.status==='published'?'withdrawn':'published';if(action==='published'&&issue)return;if(reason.trim().length<10)return;
 if(!window.confirm(action==='published'?'Publicar este produto no catálogo público?':'Retirar este produto do catálogo público?'))return;
 const payload={p_product:review.product_id,p_review_revision:review.revision,p_revision:state?.revision??0,p_action:action,p_reason:reason.trim()},body=JSON.stringify(payload);
 if(request.current?.body!==body)request.current={body,id:crypto.randomUUID()};const token=epoch.current;writing.current=true;setBusy(true);setError('');
 try{const db=await client();const result=await db.rpc('set_catalog_publication',{...payload,p_request:request.current.id});if(result.error)throw result.error;await client();const read=await db.from('catalog_publications').select('product_id,revision,status,reason').eq('product_id',review.product_id).single();await client();if(read.error||result.data?.product_id!==review.product_id||read.data.revision!==result.data.revision||read.data.status!==action)throw Error();if(epoch.current!==token)return;setState(read.data);setReason('');request.current=null;}catch{if(epoch.current===token)setError('Não foi possível confirmar a publicação. Tente novamente ou atualize o estado; o motivo foi preservado.');}finally{writing.current=false;if(epoch.current===token)setBusy(false);}}
 return <section aria-label="Publicação no catálogo"><h3>Publicação no catálogo</h3>{ready?<><p role="status">{state?.status==='published'?'Publicado no catálogo':'Fora do catálogo público'}</p>{state?.reason&&<p>{state.reason}</p>}{state?.status!=='published'&&issue?<p>{issue}</p>:<form className="shop-edit-form" onSubmit={e=>{e.preventDefault();void submit();}}><fieldset disabled={busy}><label>Motivo da publicação ou retirada<textarea aria-label="Motivo da publicação ou retirada" required minLength={10} maxLength={2000} value={reason} onChange={e=>setReason(e.target.value)}/></label><button type="submit">{busy?'Confirmando…':state?.status==='published'?'Retirar do catálogo':'Publicar no catálogo'}</button></fieldset></form>}</>:!error&&<p role="status">Consultando publicação…</p>}{error&&<p role="alert">{error}</p>}<button disabled={busy} onClick={()=>{request.current=null;setVersion(x=>x+1);}}>Atualizar publicação</button></section>;
}
