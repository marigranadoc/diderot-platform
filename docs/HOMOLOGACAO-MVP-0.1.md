# MVP-012 — Homologação integrada

Rodada de 11/12/2026. A versão `a374acb` está no [domínio oficial](https://www.shopdiderot.com). O [deploy na Vercel](https://vercel.com/mari-granado/diderot-platform/5vHruTMjgceYLPK4y86Et5nPVVVD) inclui o MVP-011, Atendimento e moderação.

## Verificações da rodada

| Verificação | Resultado | Alcance |
| --- | --- | --- |
| Produção | 7 rotas retornaram HTTP 200 e o texto esperado | Início, loja de demonstração, conta, oportunidades, minhas contratações, atendimento e fila administrativa. Teste HTTP sem sessão. |
| Banco | 12 suítes SQL passaram com rollback | Contas, loja, catálogo, favoritos, cliques, campanhas, candidatura, contratação, entrega, pagamento manual e atendimento. |
| Fluxo UGC no banco | Jornada integrada passou com rollback | Uma campanha atravessou publicação, candidatura, seleção, aceites, entrega, aprovação, pagamento manual e atendimento. O teste também verificou a privacidade para outra conta. [Suíte SQL](../supabase/tests/mvp-012-campaign-lifecycle.sql). |
| Navegador local | 28 cenários passaram em computador e celular | Conta e favoritos com respostas simuladas, início, vitrine, imagens, layout responsivo e guardas de clique afiliado. |
| Compilação | Build local Next.js e TypeScript aprovados | Cópia do commit publicado com catálogo de demonstração e sem credenciais de produção. |
| Documentação | Referências a dois arquivos ausentes redirecionadas | O histórico do Git não contém os arquivos. Os links agora apontam para o contrato do MVP, o plano de lançamento e as instruções de execução existentes. |

A primeira execução de interface passou em 26 de 28 cenários. O teste da página inicial tentou carregar arquivos de avaliação Reckless ausentes do deploy. O CSS foi corrigido para manter a fonte de reserva já usada, Georgia, e evitar a requisição aos arquivos de avaliação. A segunda execução passou nos 28 cenários.

A jornada SQL integrada simulou somente os metadados do arquivo no Storage. A conferência de produção foi HTTP sem sessão. O fluxo completo no navegador, com upload real fictício e reentrada por perfil, segue no aceite do piloto.

O banco confirmou a inexistência do chamado descartável do MVP-011 e de seus eventos. O registro da jornada anterior está em [Atendimento e moderação](ATENDIMENTO-MODERACAO.md).

## Aceite para o piloto

- Executar no mesmo ambiente as jornadas de visitante, creator, marca e administração com dados descartáveis e persistência após reentrada. Incluir o fluxo UGC da publicação da campanha até a entrega e o registro manual, casos de erro e acesso entre contas.
- Revalidar loja, coleção, favoritos, catálogo moderado, links afiliados e atendimento no computador e no celular.
- Confirmar conteúdo inicial autorizado, aprovação dos termos e da política de privacidade pelos responsáveis, identificação comercial dos links e procedimento de moderação e retirada.
- Registrar os responsáveis por suporte, monitoramento e recuperação. Confirmar a versão de rollback e obter o aceite da usuária antes de abrir o piloto.

O [contrato do MVP](../MVP.md) e o [plano de lançamento](PLANO-LANCAMENTO-MVP.md#11-executar-homologação-completa-e-piloto-controlado) definem os critérios. O estado do MVP-012 é Em homologação.
