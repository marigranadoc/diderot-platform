# Diderot MVP 0.1 — contrato de execução

19/11/2026 · Ship Mode aprovado pela usuária. Visão completa: [PRD](docs/PRD-DIDEROT.md). Estado atual e próxima ação: [PROGRESS](PROGRESS.md). Diagnóstico: [fechamento](docs/FECHAMENTO-MVP-0.1.md). Este contrato restringe a execução, sem substituir a visão do PRD.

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

## Estado vigente em 30/11/2026

MVP-001 e MVP-002: **DONE**, conforme [aceite consolidado](docs/ACEITE-CONTAS-LOJAS.md). MVP-003A concluído; MVP-003B em verificação, com publicação/retirada e vínculo canônico implementados, SQL integrado aprovado com rollback e 40/40 contratos de interface aprovados. A homologação administrativa no domínio permanece necessária. O fechamento dos dois primeiros módulos não encerra os demais nem autoriza considerar o produto inteiro pronto para lançamento.

## Sequência histórica e tarefa atual

Aproveitar o existente. Encerrar a fatia já aberta de MVP-003 antes de abrir outro desenvolvimento: catálogo privado → envio para revisão → decisão administrativa → releitura/histórico. Publicação/projeção e uso na loja são a fatia seguinte do mesmo módulo, não conclusão implícita. [Plano curto da fatia](docs/SHIP-MODE.md).

Depois, fechar bloqueadores de contas/lojas/favoritos/cliques e seguir campanha → candidatura → contratação → entrega → operação/homologação. Reordenar apenas por bloqueador demonstrado e registrar o motivo, sem adicionar escopo.

## Fora da 0.1

Dashboards avançados de marcas, pagamento automático/escrow, comissão sofisticada, rastreamento de vendas sem fonte de pedidos, analytics avançado, dezenas de integrações, importações em massa, ranking/tier/círculos avançados, aplicativo nativo e mais refinamentos visuais. Uma ideia nova vai para o PRD futuro, não para a tarefa ativa.

## Regra de conclusão

Não marcar DONE por código escrito. Exigir fluxo UI → banco → UI, persistência após recarregar/nova sessão, permissões negativas, tratamento de erro, testes e build pertinentes, ambiente identificado e evidências registradas. Teste Chrome móvel não prova Safari físico; mock não prova banco; SQL revertido não prova publicação. Bloqueio tem causa e próxima ação concretas. Lançamento só recebe OK com as doze entregas aceitas, sem bloqueador crítico.
