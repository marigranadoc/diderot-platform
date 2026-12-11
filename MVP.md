# Diderot MVP 0.1 — contrato de execução

19/11/2026 · Ship Mode aprovado pela usuária. Visão completa: [PRD](docs/PRD-DIDEROT.md). Estado atual e próxima ação: [PROGRESS](PROGRESS.md). Plano: [lançamento](docs/PLANO-LANCAMENTO-MVP.md). Este contrato restringe a execução, sem substituir a visão do PRD.

## Promessa fechada

UGC + lojas desde a primeira versão. Creator configura/publica loja com produtos e coleções; visitante salva escolhas e acessa a loja de destino; cliques são registrados sem alegar vendas/comissões. Administrador pode operar inicialmente as marcas e publicar campanhas reais; creator se candidata; operador avalia/seleciona; participantes registram condições/direitos e aceites; creator envia entrega privada e recebe análise/revisão/aprovação.

Contratação e entrega continuam dentro do MVP. Pagamentos podem ser operados manualmente, com responsável, estado e comprovante privado registrados, sem simular liquidação nem habilitar produção financeira. Meio de pagamento, condições comerciais e responsáveis precisam ser definidos antes da abertura. Manter cadastro/perfil de marca existente sem criar dashboards sofisticados como requisito inicial.

Sem compromisso de data antes da homologação. Não reduzir a primeira versão a lojas sem UGC. Não anunciar equivalência integral à ShopMy.

## Backlog fechado e critérios de aceite

Uma linha é uma entrega de negócio, não uma estimativa ou contagem de todas as funções. Abrir subtarefas pequenas apenas dentro da linha ativa; uma por vez.

| ID | Entrega | Critério mínimo de aceite |
|---|---|---|
| MVP-001 | Base de contas | Cadastro, confirmação por e-mail, login/logout, sessão, recuperação, onboarding e perfil persistem; tipo de conta não concede privilégios; retorno funciona no domínio oficial |
| MVP-002 | Loja e coleções | Creator salva foto/perfil/produto/coleção/post, publica e vê como visitante; alterações privadas não vazam; outro creator não edita; erro não perde formulário |
| MVP-003 | Administração e catálogo mínimo | Administrador autorizado no servidor revisa produtos enviados, registra motivo/histórico e suspende; marca opera produtos sem acesso cruzado; somente versão aprovada pode chegar ao catálogo público e ser usada na loja |
| MVP-004 | Lista de desejos | Visitante salva item próprio de creator, cria/entra na conta e reencontra escolhas sem duplicação; persistência e isolamento por usuário; item retirado tem estado definido |
| MVP-005 | Clique de afiliado | Link válido encaminha ao destino e registra clique associado ao item/creator; falha não vira venda/comissão; não aceitar redirecionamento arbitrário fornecido no clique |
| MVP-006 | Campanha real | Administrador publica campanha com marca, condições, vaga, prazos e direitos; creator descobre detalhes; pausa/encerramento impedem nova candidatura; dados fictícios não substituem essa operação |
| MVP-007 | Candidatura e seleção | Creator envia apresentação/referência de portfólio e acompanha status; operador aceita/rejeita sem duplicação ou exceder vagas; partes reencontram a decisão |
| MVP-008 | Contratação mínima | Partes identificadas aceitam condições, entregáveis e licença versionados; mudança relevante exige novo aceite; histórico não pode ser reescrito por outro participante |
| MVP-009 | Entrega e revisão | Participante envia arquivo privado com versão; operador/marca comenta, solicita ajuste ou aprova; outra conta não abre o arquivo; erro permite retomar sem falsa conclusão |
| MVP-010 | Operação manual de pagamento | Responsável registra valor/moeda, estado, motivo e referência/comprovante privado; histórico e permissões; marcar pagamento exige evidência, não realiza transferência automática |
| MVP-011 | Atendimento e moderação | Canal funcional, termos/privacidade aprovados pelos responsáveis, denúncia/retirada e suspensão de conteúdo; trilha de decisão; uso comercial/links identificados |
| MVP-012 | Homologação e publicação | Jornadas incluídas passam com persistência real, erros, isolamento, computador/celulares; conteúdo inicial autorizado, monitoramento e rollback; versão identificada publicada e conferida no domínio oficial |

## Estado vigente em 11/12/2026

MVP-001 e MVP-002 concluídos, conforme [aceite de contas e lojas](docs/ACEITE-CONTAS-LOJAS.md). MVP-003 concluído após homologação de publicação, vínculo e retirada no domínio oficial. [Registro da homologação](docs/REVISAO-CATALOGO.md#08122026--aceite-publicado-de-mvp-003b).

MVP-004 concluído. A lista de desejos foi homologada no preview, publicada e conferida no domínio oficial. [Registro de favoritos](docs/FAVORITOS.md).

MVP-005 concluído. O registro e o redirecionamento foram validados no preview e a rota foi publicada e conferida no domínio oficial. [Registro da loja afiliada](docs/LOJA-AFILIADA.md).

MVP-006 concluído. Publicação, descoberta, pausa, retomada e encerramento foram homologados no preview. A descoberta e a rota administrativa foram conferidas em produção. [Registro de campanhas](docs/CAMPANHAS-RASCUNHOS.md).

MVP-007 a MVP-010 concluídos e publicados. Os resultados de candidatura, contratação, entrega e pagamento manual estão no [registro de campanhas](docs/CAMPANHAS-RASCUNHOS.md).

MVP-011 publicado. A abertura do chamado, a triagem, a resolução e a privacidade foram homologadas. [Atendimento e moderação](docs/ATENDIMENTO-MODERACAO.md).

## Próxima tarefa

MVP-012, Homologação e publicação. Validar as jornadas de ponta a ponta e confirmar as condições para abrir o piloto. [Registro da homologação](docs/HOMOLOGACAO-MVP-0.1.md).

## Fora da 0.1

Dashboards avançados de marcas, pagamento automático/escrow, comissão sofisticada, rastreamento de vendas sem fonte de pedidos, analytics avançado, dezenas de integrações, importações em massa, ranking/tier/círculos avançados, aplicativo nativo e mais refinamentos visuais. Uma ideia nova vai para o PRD futuro, não para a tarefa ativa.

## Regra de conclusão

Não marcar DONE por código escrito. Exigir fluxo UI → banco → UI, persistência após recarregar/nova sessão, permissões negativas, tratamento de erro, testes e build pertinentes, ambiente identificado e evidências registradas. Teste Chrome móvel não prova Safari físico; mock não prova banco; SQL revertido não prova publicação. Bloqueio tem causa e próxima ação concretas. Lançamento só recebe OK com as doze entregas aceitas, sem bloqueador crítico.
