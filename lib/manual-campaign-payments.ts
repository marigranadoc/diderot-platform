export const paymentPageSize=10;
export const paymentCurrencies=['BRL','USD'] as const;
export type PaymentCurrency=(typeof paymentCurrencies)[number];

export const paymentStates={
  pending:'Pendente',processing:'Em processamento externo',failed:'Falha no pagamento externo',
  paid:'Pago · registro manual',cancelled:'Cancelado',
} as const;
export type PaymentState=keyof typeof paymentStates;
export const paymentOrder:PaymentState[]=['pending','processing','failed','paid','cancelled'];
export type PaymentEntry={
  version:number;amount_minor:number;currency:PaymentCurrency;state:PaymentState;created_at:string;confirmed_on:string|null;
  reason?:string;evidence_source?:string|null;evidence_reference?:string|null;actor_name?:string;
};
export type PaymentView={
  title:string;brand:string;delivery_version:number;agreement_version:number;role:'creator'|'brand'|'operator';
  version:number;amount_minor:number|null;currency:PaymentCurrency|null;state:PaymentState|null;
  confirmed_on:string|null;history:PaymentEntry[];
};
export type PaymentDraft={
  amount_minor:number;currency:PaymentCurrency;state:PaymentState;reason:string;
  evidence_source:string|null;evidence_reference:string|null;confirmed_on:string|null;
};

export function paymentMinor(value:string){
  const match=value.trim().match(/^([0-9]{1,8})(?:[,.]([0-9]{1,2}))?$/);
  if(!match)return null;
  const minor=Number(match[1])*100+Number((match[2]??'').padEnd(2,'0'));
  return minor>0&&minor<=2147483647?minor:null;
}

export function paymentAmount(minor:number,currency:PaymentCurrency){
  return Intl.NumberFormat('pt-BR',{style:'currency',currency}).format(minor/100);
}

export function paymentDate(date:string){
  return date.split('-').reverse().join('/');
}

export function paymentError(error:unknown){
  const code=(error as {code?:string}|null)?.code;
  if(code==='42501')return 'Sua conta não tem permissão para esta operação.';
  if(code==='40001')return 'O registro mudou. Atualize a página de pagamento e confira o histórico.';
  if(code==='P0002')return 'Esta alteração não está disponível no estado atual do pagamento.';
  if(code==='P0003')return 'Para registrar o pagamento, informe a origem e a referência do comprovante e a data da confirmação externa.';
  if(code==='22023')return 'Confira valor, moeda e motivo. Para salvar, altere o estado, o valor ou a moeda.';
  return 'Não foi possível confirmar a operação. Atualize o registro ou tente novamente.';
}
