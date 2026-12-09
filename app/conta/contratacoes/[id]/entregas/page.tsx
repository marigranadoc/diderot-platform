import {notFound} from 'next/navigation';
import CampaignDelivery from '../../../../../components/CampaignDelivery';
import {campaignIdPattern} from '../../../../../lib/live-campaigns';

export default async function DeliveryPage({params}:{params:Promise<{id:string}>}){
  const {id}=await params;
  if(!campaignIdPattern.test(id))notFound();
  return <main id="conteudo" className="section">
    <h1>Entrega e revisão</h1>
    <CampaignDelivery applicationId={id}/>
  </main>;
}
