import Link from 'next/link';
import CampaignAdministration from '../../../components/CampaignAdministration';

export default function CampaignAdminPage(){
  return <main id="conteudo" className="page-shell">
    <Link className="text-link" href="/admin">← Administração</Link>
    <CampaignAdministration/>
  </main>;
}
