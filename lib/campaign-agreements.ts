import type {CampaignKind} from './campaign-briefing';

export const agreementFields=[
  {key:'conditions',label:'Condições e remuneração'},
  {key:'deliverables',label:'Entregáveis'},
  {key:'schedule',label:'Cronograma e revisões'},
  {key:'license',label:'Licença e direitos de uso'},
] as const;
export type AgreementTerms=Record<(typeof agreementFields)[number]['key'],string>;
export const emptyAgreementTerms:AgreementTerms={conditions:'',deliverables:'',schedule:'',license:''};
export const agreementParties={creator:'Creator',brand:'Responsável da marca'} as const;
export type AgreementParty=keyof typeof agreementParties;
type AgreementAcceptance={party:AgreementParty;actor_name:string;accepted_at:string};
export type AgreementListItem={
  application_id:string;title:string;brand_name:string;modality:CampaignKind;
  version:number;issued_at:string;fully_accepted:boolean;
};
export type CampaignAgreement={
  title:string;brand_name:string;creator_name:string;modality:CampaignKind;brand_signer_name:string|null;
  brand_representative_changed:boolean;current_brand_signer_name:string|null;
  can_issue:boolean;party:AgreementParty|null;latest_version:number|null;version:number|null;issued_at:string|null;
  history:{version:number;issued_at:string;fully_accepted:boolean}[];
  terms:AgreementTerms|null;acceptances:AgreementAcceptance[];
};

const date=new Intl.DateTimeFormat('pt-BR',{dateStyle:'short',timeStyle:'short',timeZone:'America/Sao_Paulo'});
export function agreementDate(value:string){return date.format(new Date(value));}

export function agreementError(error:unknown){
  const code=(error as {code?:string}|null)?.code;
  if(code==='42501')return 'Sua conta não tem permissão para esta ação.';
  if(code==='40001')return 'A contratação mudou. Atualize para conferir a versão disponível.';
  if(code==='P0002')return 'A contratação está indisponível. Confira se a candidatura foi selecionada e se as duas partes estão identificadas.';
  if(code==='22023')return 'Preencha todas as seções com 3 a 4.000 caracteres.';
  return 'Não foi possível confirmar a operação. Atualize e tente novamente.';
}
