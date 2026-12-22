import Link from 'next/link';
import CatalogAdministration from '../../components/CatalogReview';

export default function AdministrationPage(){
  return <main id="conteudo" className="page-shell">
    <header className="dd-ops"><span className="eyebrow">Operação Diderot</span><h2>Central administrativa</h2><p>Revise o catálogo, acompanhe as campanhas e responda aos chamados.</p></header><nav className="dd-work" aria-label="Administração">
      <Link href="#catalogo">Revisar catálogo</Link><Link href="/admin/campanhas">Administrar campanhas</Link>
      <Link href="/admin/atendimento">Atendimento e moderação</Link>
    </nav>
    <div id="catalogo"><CatalogAdministration/></div>
  </main>;
}
