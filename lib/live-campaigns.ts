import type {CampaignKind, SlotBriefing} from './campaign-briefing';

export const campaignKinds: Record<CampaignKind,string> = {ugc:'UGC', influencer:'Influencer', hybrid:'Híbrida'};
export type CampaignState = 'published' | 'paused' | 'closed';
export type AdminCampaignState = CampaignState | 'draft';
export const campaignStateLabels: Record<AdminCampaignState,string> = {
  draft:'Rascunho', published:'Publicada', paused:'Pausada', closed:'Encerrada',
};
export const campaignPageSize = 20;
export const campaignIdPattern = /^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/;

type CampaignSummary = {
  id:string; title:string; brand:string; category:string; campaign_type:CampaignKind; application_deadline:string;
};
export type CampaignCard = CampaignSummary & {quantity:number};
export type CampaignSlot = SlotBriefing & {modality:CampaignKind; quantity:number};
export type CampaignSnapshot = Omit<CampaignSummary,'application_deadline'> & {
  description:string; objective:string; starts_on:string|null; ends_on:string|null;
  application_deadline:string|null; slots:CampaignSlot[];
};
export type LiveCampaign = CampaignSnapshot & {state:CampaignState; accepting_applications:boolean};
export type AdminCampaign = {
  snapshot:CampaignSnapshot; state:AdminCampaignState; version:number;
  draft_revision:number; published_revision:number|null; errors:string[];
};
export type AdminCampaignRow = {id:string; title:string; brand:string; state:AdminCampaignState};
export type CampaignAction = 'publish'|'pause'|'resume'|'close';
export const campaignActionLabels: Record<CampaignAction,string> = {
  publish:'Publicar campanha', pause:'Pausar campanha', resume:'Retomar campanha', close:'Encerrar campanha',
};

export function campaignDate(value:string|null){
  return value ? value.split('-').reverse().join('/') : 'A definir';
}
