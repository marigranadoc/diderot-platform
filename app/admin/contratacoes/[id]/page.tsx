import Link from 'next/link';
import {notFound} from 'next/navigation';
import CampaignAgreement from '../../../../components/CampaignAgreement';
import {campaignIdPattern} from '../../../../lib/live-campaigns';

export default async function AgreementPage({params}:{params:Promise<{id:string}>}){
  const {id}=await params;
  if(!campaignIdPattern.test(id))notFound();
  return <main id="conteudo" className="section">
    <Link className="text-link" href="/admin/campanhas">← Voltar à administração de campanhas</Link>
    <h1>Contratação da campanha</h1>
    <CampaignAgreement applicationId={id} admin/>
  </main>;
}
