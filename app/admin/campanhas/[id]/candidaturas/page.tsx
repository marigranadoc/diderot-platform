import Link from 'next/link';
import {notFound} from 'next/navigation';
import CampaignSelection from '../../../../../components/CampaignSelection';
import {campaignIdPattern} from '../../../../../lib/live-campaigns';

export default async function CampaignSelectionPage({params}:{params:Promise<{id:string}>}){
  const {id}=await params;
  if(!campaignIdPattern.test(id))notFound();
  return <main id="conteudo" className="section">
    <Link className="text-link" href="/admin/campanhas">← Voltar à administração de campanhas</Link>
    <CampaignSelection campaignId={id}/>
  </main>;
}
