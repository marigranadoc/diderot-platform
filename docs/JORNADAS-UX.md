# Jornadas da Diderot · 22/12/2026

Esta entrega de interface parte da homologação integrada de 11 de dezembro. O piloto continua em homologação. A publicação da interface segue separada da migração aditiva do banco.

## Como verificar cada perfil

| Entrada | Resultado esperado |
| --- | --- |
| /demo | Uma pessoa autenticada pode escolher outra demonstração. A troca encerra a sessão local. |
| /painel/shopper | Produtos relacionados aos interesses, favoritos da conta e coleções pessoais. As coleções usam armazenamento local separado pelo usuário e cobrem os itens editoriais. |
| /criador e /produto/bolsa-oliva | Curadoria identificada como demonstrativa, busca, marca, preço máximo, favoritos e compartilhamento. A indisponibilidade aparece antes de uma tentativa de compra. |
| /creators | Busca por nome, apresentação ou categoria nas vitrines publicadas, com paginação para /loja/[slug]. Perfis profissionais privados continuam fora da busca. |
| /painel/criador | Oportunidades, candidaturas, contratos, configuração recolhível, resumo de cliques em 30 dias e cinco produtos com mais cliques. Nenhum cálculo de vendas ou comissões. |
| /painel/criador/loja | Prévia do perfil a partir de 1360 px, prévia completa pelo botão, redes identificadas por ícones e aviso de link duplicado. O salvamento continua explícito. |
| /conta/criador/portfolio | Reprodução mediante ação da pessoa para links HTTPS diretos de mídia compatível. Links de plataformas continuam abrindo na origem. |
| /painel/marca/campanhas/nova | A marca proprietária abre o editor em cinco etapas. Cada grupo mantém os campos de requisitos, entregáveis, licença e remuneração do contrato anterior. |
| /painel/marca/campanhas | Consultar, editar, duplicar e encaminhar versões salvas. A cópia recebe outro identificador e datas vazias. A versão publicada permanece separada dos novos rascunhos e acordos. |
| /admin/campanhas | O filtro dos envios se aplica à página atual da fila. O envio identifica a revisão solicitada. A operação mantém o direito de operar os rascunhos pelo fluxo existente. |
| /admin e /admin/atendimento | Navegação para revisão, campanhas e moderação. As permissões permanecem sob controle do servidor. |

## Banco e operação

A migração 20261222194024 adicionou uma tabela privada com RLS e quatro funções públicas de chamada. A listagem de lojas usa apenas o documento publicado filtrado. A leitura dos cliques considera o titular autenticado. O pedido de análise exige proprietário e revisão atual, verifica pendências com o validador de publicação e recusa nova submissão de uma campanha publicada. A publicação e as regras de acesso aos acordos permanecem nas rotinas anteriores.

Para reverter a interface, mantenha o deployment anterior em produção. As estruturas novas são independentes do cliente antigo. Antes de remover dados de análise, preserve os pedidos enviados e defina a migração de retorno.

## Validação e limites

O teste SQL workspace-review.sql usa dados descartáveis e rollback. Cobre descoberta pública, autorização, encaminhamento, isolamento e leitura da publicação. A execução local usa PostgreSQL embarcado com representações mínimas de Auth e Storage. A suíte mvp-012-campaign-lifecycle.sql simula metadados de arquivo. A validação remota ficou em consultas de leitura.

A matriz de testes responsivos usa Chromium em 320, 360, 390, 430, 768, 1024 e 1440 px. O teste dos painéis mede largura e navegação móvel com respostas simuladas. A verificação da jornada comercial completa permanece pendente em ambiente isolado com contas e upload reais.

## Trabalho restante

- Validar o piloto em dispositivos físicos e concluir as etapas de aceite de conteúdo e operação.
- Evoluir as vitrines para mídia kit público opcional, convite direto a creators, indicadores com origem verificada e filtros avançados.
- Sincronizar coleções pessoais entre dispositivos e ampliar a personalização além da categoria.
- Completar o editor com importação de metadados, salvamento automático e controles adicionais de mídia.
- Evoluir a gestão da equipe, envio de e-mails, alertas e histórico unificado de pagamentos, trabalhos e decisões. O link de equipe atual abre o painel e exige o e-mail convidado.

## Evidências de 22/12

- Build de produção local e TypeScript concluídos. A checagem da documentação validou 347 links e dois testes do verificador.
- No commit abbb193, a rodada final passou em 62 cenários selecionados de Chromium. Inclui vitrine, favoritos, edição de loja, cadastro de campanha, publicação administrativa, catálogo e larguras. Dados de contas e ações administrativas foram simulados.
- Preview da aplicação no commit abbb193 com cinco respostas HTTP 200 em /demo, /creators, /admin, /produto/bolsa-oliva e /painel/marca/campanhas/nova. Essas consultas não autenticaram os perfis.
- A consulta de leitura ao banco ativo retornou duas lojas publicadas e confirmou que o papel anônimo não possui permissão para solicitar análise.
