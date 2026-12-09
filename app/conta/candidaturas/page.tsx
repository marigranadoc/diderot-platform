import Link from 'next/link';
import CreatorApplications from '../../../components/CreatorApplications';

export default function MyApplicationsPage(){
  return <main id="conteudo" className="section">
    <h1>Minhas candidaturas</h1>
    <CreatorApplications/>
    <Link href="/explorar/campanhas">Explorar campanhas</Link>
  </main>;
}
