import Link from 'next/link';
import SupportCenter from '../../../components/SupportCenter';

export default function SupportAdminPage(){
  return <main id="conteudo" className="section">
    <section className="account-setup">
      <Link className="text-link" href="/admin">← Administração</Link>
      <h1>Atendimento e moderação</h1>
      <p>Analise chamados e denúncias. Registre a decisão e responda à conta que abriu o chamado.</p>
      <SupportCenter operator/>
    </section>
  </main>;
}
