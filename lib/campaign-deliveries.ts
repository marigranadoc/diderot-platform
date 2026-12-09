export const deliveryBucket='campaign-deliveries';
export const deliveryLimit=50*1024*1024;
export const deliveryPageSize=10;
export const deliveryFormats={
  mp4:'video/mp4',mov:'video/quicktime',jpg:'image/jpeg',jpeg:'image/jpeg',
  png:'image/png',webp:'image/webp',pdf:'application/pdf',zip:'application/zip',
} as const;

export const deliveryStates={submitted:'Em análise',revision_requested:'Ajuste solicitado',approved:'Aprovada'} as const;
export const reviewLabels={comment:'Comentar',request_revision:'Solicitar ajuste',approve:'Aprovar'} as const;
export const reviewEvents={comment:'Comentário',request_revision:'Ajuste solicitado',approve:'Aprovação'} as const;
export type ReviewAction=keyof typeof reviewLabels;
export type DeliveryState=keyof typeof deliveryStates;
type Feedback={id:string;action:ReviewAction;message:string;actor_name:string;actor_role:'brand'|'operator';created_at:string};
export type DeliveryFile={id:string;agreement_version:number;file_path:string;file_name:string;mime_type:string;byte_size:number;note:string};
export type DeliveryVersion=DeliveryFile&{version:number;state:DeliveryState;submitted_at:string;feedback:Feedback[]};
export type PendingDelivery=DeliveryFile&{uploaded:boolean;stored:boolean};
export type DeliveryWorkspaceView={
  title:string;brand:string;role:'creator'|'brand'|'operator';agreement_version:number|null;
  latest_version:number;latest_state:DeliveryState|null;pending:PendingDelivery|null;versions:DeliveryVersion[];
};
export type DeliveryReservation={id:string;path:string;uploaded:boolean};

const sizeFormat=new Intl.NumberFormat('pt-BR',{maximumFractionDigits:1});
export function deliverySize(bytes:number){
  if(bytes>=1024*1024)return sizeFormat.format(bytes/(1024*1024))+' MB';
  if(bytes>=1024)return sizeFormat.format(bytes/1024)+' KB';
  return bytes+' B';
}

export function validatedDeliveryMime(file:File){
  const extension=file.name.split('.').at(-1)?.toLowerCase();
  const mime=extension&&Object.hasOwn(deliveryFormats,extension)?deliveryFormats[extension as keyof typeof deliveryFormats]:null;
  const reported=file.type==='application/x-zip-compressed'?'application/zip':file.type;
  if(!mime||reported&&reported!=='application/octet-stream'&&reported!==mime||file.size<1||file.size>deliveryLimit||file.name.length>180
    ||/[\\/]/.test(file.name)||[...file.name].some(character=>character.charCodeAt(0)<32||character.charCodeAt(0)===127))return null;
  return mime;
}

export function deliveryError(error:unknown){
  const code=(error as {code?:string}|null)?.code;
  if(code==='42501')return 'Sua conta não tem permissão para esta ação.';
  if(code==='40001')return 'O estado da entrega mudou. Atualize e confira a versão atual.';
  if(code==='23505')return 'Há um arquivo reservado. Confira o envio pendente antes de tentar outro.';
  if(code==='P0002')return 'O envio depende dos aceites das duas partes na contratação.';
  if(code==='P0003')return 'O arquivo ainda não foi confirmado. Selecione o mesmo arquivo para tentar novamente.';
  if(code==='22023')return 'Confira o formato, o tamanho do arquivo e os campos preenchidos.';
  return 'Não foi possível confirmar a operação. Confira o estado do envio e tente novamente.';
}
