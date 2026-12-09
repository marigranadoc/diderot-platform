import Link from 'next/link';
import {notFound} from 'next/navigation';
import CampaignPublicationDetails from '../../../components/CampaignPublicationDetails';
import {getLiveCampaign} from '../../../lib/live-campaign-store';
import {campaignIdPattern,campaignStateLabels} from '../../../lib/live-campaigns';

export const dynamic='force-dynamic';

export default async function CampaignPage({params}:{params:Promise<{id:string}>}){
  const {id}=await params;
  if(!campaignIdPattern.test(id))notFound();
  const campaign=await getLiveCampaign(id);
  if(!campaign)notFound();

  return <main id="conteudo" className="section">
    <Link className="text-link" href="/explorar/campanhas">← Voltar às campanhas</Link>
    <section className="demo-campaigns">
      <span className="eyebrow">{campaignStateLabels[campaign.state]}</span>
      <h1>{campaign.title}</h1>
      <p>{campaign.state==='paused'?'Campanha pausada. O recebimento de candidaturas está suspenso.'
        :campaign.state==='closed'?'Campanha encerrada. A oportunidade está fechada para candidaturas.'
        :'Candidaturas pela Diderot estarão disponíveis em uma próxima etapa.'}</p>
      <CampaignPublicationDetails campaign={campaign}/>
    </section>
  </main>;
}
