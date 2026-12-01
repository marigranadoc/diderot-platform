import {httpsUrl,priceCents} from './creator-shop';
export type BrandProduct={id:string;organization_id:string;name:string;description:string;category:'Moda'|'Beleza'|'Casa';sku:string;price_cents:number|null;currency:'BRL';destination_url:string;image_path:string|null;variants:string[];availability:'available'|'unavailable'|'on_request';status:'draft'|'archived';revision:number;created_by:string|null;updated_by:string|null;created_at:string;updated_at:string};
export type BrandProductForm={name:string;description:string;category:BrandProduct['category'];sku:string;price:string;destination_url:string;image_path:string|null;variants:string;availability:BrandProduct['availability']};
export type BrandProductEvent={revision:number;action:'created'|'updated'|'archived'|'restored';actor_id:string|null;created_at:string};
export const brandProductColumns='id,organization_id,name,description,category,sku,price_cents,currency,destination_url,image_path,variants,availability,status,revision,created_by,updated_by,created_at,updated_at';
export const blankBrandProduct=():BrandProductForm=>({name:'',description:'',category:'Moda',sku:'',price:'',destination_url:'',image_path:null,variants:'',availability:'on_request'});
export function brandProductForm(row:BrandProduct):BrandProductForm{return {name:row.name,description:row.description,category:row.category,sku:row.sku,price:row.price_cents===null?'':(row.price_cents/100).toFixed(2).replace('.',','),destination_url:row.destination_url,image_path:row.image_path,variants:row.variants.join('\n'),availability:row.availability};}
export function brandProductDocument(form:BrandProductForm){
 const variants=form.variants.split('\n').map(x=>x.trim()).filter(Boolean),destination_url=form.destination_url.trim();
 if(form.name.trim().length<2)throw Error('Informe um nome com pelo menos 2 caracteres.');
 if(destination_url&&!httpsUrl(destination_url))throw Error('Use um link HTTPS válido, sem usuário ou senha no endereço.');
 if(variants.length>30||variants.some(x=>x.length>80)||new Set(variants.map(x=>x.toLocaleLowerCase('pt-BR'))).size!==variants.length)throw Error('Use até 30 variações diferentes, com até 80 caracteres cada.');
 return {name:form.name.trim(),description:form.description.trim(),category:form.category,sku:form.sku.trim(),price_cents:priceCents(form.price),destination_url,image_path:form.image_path,variants,availability:form.availability};
}
export const availabilityLabels={available:'Disponível',unavailable:'Indisponível',on_request:'Sob consulta'};
export const productEventLabels={created:'Produto cadastrado',updated:'Dados atualizados',archived:'Produto arquivado',restored:'Produto restaurado'};
