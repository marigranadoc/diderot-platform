import CampaignExplorer from '../../../components/CampaignExplorer';
import Link from 'next/link';
import {listLiveCampaigns} from '../../../lib/live-campaign-store';
import LiveOpportunities from '../../../components/LiveOpportunities';

export const dynamic='force-dynamic';

export default async function Page({searchParams}:{searchParams:Promise<{pagina?:string|string[]}>}){
  const {pagina}=await searchParams;
  const page=typeof pagina==='string'&&/^[1-9][0-9]{0,3}$/.test(pagina)?Number(pagina):1;
  const feed=await listLiveCampaigns(page).catch(()=>null);
  return <main id="conteudo" className="section">
    <section className="demo-campaigns">
      <span className="eyebrow">CAMPANHAS</span>
      <h1>Explore campanhas</h1>
      <section aria-labelledby="campanhas-publicadas">
        <h2 id="campanhas-publicadas">Campanhas publicadas</h2>
        {!feed?<p role="alert">As campanhas estão temporariamente indisponíveis. Recarregue a página para tentar novamente.</p>
          :feed.cards.length===0?<p>{page===1?'Nenhuma campanha publicada com prazo vigente.':'Nenhuma campanha nesta página.'}</p>
          :<LiveOpportunities cards={feed.cards}/> }
        {(page>1||feed?.hasNext)&&<nav className="campaign-actions" aria-label="Páginas de campanhas publicadas">
          {page>1&&<Link href={'?pagina='+(page-1)+'#campanhas-publicadas'}>Página anterior</Link>}
          {feed?.hasNext&&<Link href={'?pagina='+(page+1)+'#campanhas-publicadas'}>Próxima página</Link>}
        </nav>}
      </section>
      <section aria-labelledby="campanhas-demonstrativas">
        <h2 id="campanhas-demonstrativas">Campanhas demonstrativas</h2>
        <p>Explore briefings UGC, influencer e híbridos. Inscrições ainda não estão disponíveis.</p>
        <CampaignExplorer/>
      </section>
      <nav className="campaign-actions" aria-label="Navegação das campanhas">
        <Link href="/painel/criador">Meu painel de creator</Link>
        <Link href="/painel/marca">Meu painel da marca</Link>
        <Link href="/demo">Acessar outra conta</Link>
      </nav>
    </section>
  </main>;
}
