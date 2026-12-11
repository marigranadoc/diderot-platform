import Link from 'next/link';
import CatalogAdministration from '../../components/CatalogReview';

export default function AdministrationPage(){
  return <main id="conteudo" className="page-shell">
    <nav className="campaign-actions" aria-label="Administração">
      <Link href="/admin/campanhas">Administrar campanhas</Link>
      <Link href="/admin/atendimento">Atendimento e moderação</Link>
    </nav>
    <CatalogAdministration/>
  </main>;
}
