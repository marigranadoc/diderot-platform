import BrandProductCatalog from '../../../../components/BrandProductCatalog';
export default async function BrandProductsPage({searchParams}:{searchParams:Promise<{marca?:string|string[]}>}){
 const {marca}=await searchParams;
 return <main id="conteudo"><BrandProductCatalog initialOrganization={typeof marca==='string'?marca:undefined}/></main>;
}
