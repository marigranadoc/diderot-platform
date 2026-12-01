export type ReviewStatus='pending'|'approved'|'rejected'|'suspended'|'invalidated';
export type ReviewSnapshot={name:string;description:string;category:string;price_cents:number|null;currency:string;destination_url:string;image_path:string|null;variants:string[];availability:string};
export type CatalogReview={product_id:string;organization_id:string;organization_name:string;product_revision:number;revision:number;status:ReviewStatus;reason:string;snapshot:ReviewSnapshot;submitted_at:string;updated_at:string};
export type CatalogReviewEvent={id:string;product_id:string;action:string;reason:string;revision:number;created_at:string};
export const reviewColumns='product_id,organization_id,organization_name,product_revision,revision,status,reason,snapshot,submitted_at,updated_at';
export const reviewStatusLabels:Record<ReviewStatus,string>={pending:'Em análise',approved:'Aprovado na revisão',rejected:'Ajustes solicitados',suspended:'Suspenso',invalidated:'Versão alterada — envie novamente'};
export const reviewActionLabels:Record<string,string>={submitted:'Enviado para revisão',approved:'Aprovado na revisão',rejected:'Ajustes solicitados',suspended:'Revisão suspensa',invalidated:'Revisão invalidada por alteração do produto'};
