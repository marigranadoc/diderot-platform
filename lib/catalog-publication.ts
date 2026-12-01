import type {CatalogReview} from './catalog-reviews';

/** UI preflight only. The publication transaction must enforce the same rules in Postgres. */
export function catalogPublicationIssue(review:CatalogReview,productRevision:number,productStatus:string):string|null{
 if(review.status!=='approved')return 'A revisão precisa estar aprovada.';
 if(review.product_revision!==productRevision||productStatus!=='draft')return 'O produto mudou. Envie a versão atual para revisão.';
 if(!review.snapshot.image_path)return 'Adicione uma foto antes de publicar.';
 const destination=review.snapshot.destination_url;
 if(!/^https:\/\/([a-zA-Z0-9]([a-zA-Z0-9-]*[a-zA-Z0-9])?\.)+[a-zA-Z]{2,}(:443)?([/?#][^\s]*)?$/.test(destination))return 'Use um endereço comercial HTTPS válido antes de publicar.';
 try{
  const url=new URL(review.snapshot.destination_url),host=url.hostname.toLowerCase().replace(/\.$/,'');
  if(/(^|\.)(localhost|invalid|test|example|example\.com|example\.org|example\.net)$/.test(host))return 'Use um endereço comercial HTTPS válido antes de publicar.';
 }catch{return 'Use um endereço comercial HTTPS válido antes de publicar.';}
 return null;
}
