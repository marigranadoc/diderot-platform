import {notFound} from 'next/navigation';
import ManualCampaignPayment from '../../../../../components/ManualCampaignPayment';
import {campaignIdPattern} from '../../../../../lib/live-campaigns';

export default async function PaymentPage({params}:{params:Promise<{id:string}>}){
  const {id}=await params;
  if(!campaignIdPattern.test(id))notFound();
  return <main className="section" id="conteudo">
    <h1>Pagamento da campanha</h1>
    <ManualCampaignPayment applicationId={id}/>
  </main>;
}
