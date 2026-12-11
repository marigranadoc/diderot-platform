import SupportCenter from '../../components/SupportCenter';

export default function HelpPage(){
  return <main id="conteudo" className="section">
    <section className="account-setup">
      <h1>Atendimento</h1>
      <p>Abra um chamado para tirar dúvidas ou denunciar conteúdo. Acompanhe a resposta neste painel.</p>
      <SupportCenter/>
    </section>
  </main>;
}
