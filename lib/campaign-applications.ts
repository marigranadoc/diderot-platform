import type {CampaignKind} from './campaign-briefing';
import {getBrowserClient} from './supabase-browser';

export type ApplicationState='pending'|'accepted'|'rejected';
export type ApplicationDecision=Exclude<ApplicationState,'pending'>;
export const applicationLabels:Record<ApplicationState,string>={
  pending:'Em análise',accepted:'Selecionada',rejected:'Não selecionada',
};
export type ApplicationStatus={
  id:string; modality:CampaignKind; state:ApplicationState;
  created_at:string; decided_at:string|null; decision_reason:string|null;
};
export type MyApplication=ApplicationStatus & {campaign_id:string; title:string; brand:string};
export type SelectionApplication=ApplicationStatus & {creator_name:string; introduction:string; portfolio_url:string};
export type CampaignSelection={
  title:string;brand:string;slots:{modality:CampaignKind;quantity:number;accepted:number}[];
  applications:SelectionApplication[];
};

export async function verifiedApplicationClient(userId:string){
  const db=getBrowserClient();
  if(!db)throw Error();
  const identity=await db.auth.getUser();
  if(identity.error||identity.data.user?.id!==userId)throw {code:'42501'};
  return db;
}

export function applicationError(error:unknown){
  const code=(error as {code?:string}|null)?.code;
  if(code==='42501')return 'Sua conta não tem permissão para esta ação. Confira seu acesso.';
  if(code==='23505')return 'Você já enviou uma candidatura para esta modalidade.';
  if(code==='40001')return 'Esta candidatura já recebeu uma decisão. Atualize a lista para conferi-la.';
  if(code==='P0002')return 'Esta campanha ou candidatura não está disponível para a ação.';
  if(code==='P0003')return 'Todas as vagas desta modalidade foram preenchidas.';
  if(code==='22023')return 'Confira os campos obrigatórios antes de continuar.';
  return 'Não foi possível confirmar a operação. Atualize para conferir e tente novamente.';
}
