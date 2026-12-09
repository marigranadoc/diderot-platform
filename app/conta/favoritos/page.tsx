import Wishlist from '../../../components/Wishlist';
import {getCatalog} from '../../../lib/catalog-store';

export const dynamic='force-dynamic';

export default async function WishlistPage(){
 const {products}=await getCatalog();
 return <main id="conteudo" className="section"><Wishlist products={products} standalone/></main>;
}
