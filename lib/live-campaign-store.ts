import {createClient} from '@supabase/supabase-js';
import {campaignPageSize, type CampaignCard, type LiveCampaign} from './live-campaigns';

async function readLiveCampaigns(id:string|null, offset:number){
  const url=process.env.NEXT_PUBLIC_SUPABASE_URL;
  const key=process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY;
  if(!url||!key)throw Error('A consulta de campanhas não está configurada.');
  const db=createClient(url,key,{
    auth:{persistSession:false,autoRefreshToken:false},
    global:{fetch:(input,init)=>fetch(input,{...init,cache:'no-store',signal:AbortSignal.timeout(10000)})},
  });
  const result=await db.rpc('read_live_campaigns',{p_id:id,p_offset:offset});
  if(result.error)throw Error('Não foi possível consultar as campanhas.');
  return result.data;
}

export async function listLiveCampaigns(page:number){
  const data=await readLiveCampaigns(null,(page-1)*campaignPageSize);
  if(!Array.isArray(data))throw Error('Lista de campanhas inválida.');
  return {cards:data.slice(0,campaignPageSize) as CampaignCard[],hasNext:data.length>campaignPageSize};
}

export async function getLiveCampaign(id:string){
  return await readLiveCampaigns(id,0) as LiveCampaign|null;
}
