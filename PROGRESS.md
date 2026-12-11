Estado vigente em 11/12/2026: MVP-001 a MVP-009 concluídos. O MVP-010, Operação manual de pagamento, está publicado. O MVP-011, Atendimento e moderação, está publicado. O MVP-012 está em homologação. As auditorias anteriores são históricas.

# Diderot — estado de execução

19/11/2026 · Contrato: [MVP](MVP.md). Histórico preservado: [docs/PROGRESSO-DIDEROT.md](docs/PROGRESSO-DIDEROT.md). Não usar percentuais estimados nem somar rodadas de testes diferentes.

## Auditoria de retomada

Inventário fechado de **12 entregas críticas**: **5 parcialmente implementadas**, **7 pendentes para o contrato mínimo**, **0 homologadas integralmente como prontas para o lançamento 0.1**. Isso não significa ausência de funções utilizáveis: perfis, lojas, uploads e outros módulos têm verificações próprias; falta cumprir o aceite integral das entregas abaixo. Não foi executada nova auditoria integral de todas as jornadas nesta configuração.

| Entregas | Estado no contrato 0.1 | Evidência/limite |
|---|---|---|
| MVP-001, MVP-002 | Parciais | Auth, perfis, loja, mídia e publicação existem; confirmação/recuperação real e homologação móvel integral ainda pendentes |
| MVP-003 | Concluído | Revisão e publicação administrativas, seleção pelo creator e retirada refletida na vitrine sem sessão, homologadas no domínio oficial em 08/12. |
| MVP-004 | Concluído | Importação, isolamento e retirada homologados no preview; deploy aprovado e rota conferida no domínio oficial. |
| MVP-006 | Concluído | Publicação, descoberta e transições homologadas no preview. Deploy aprovado e rotas conferidas no domínio oficial. |
| MVP-005 | Concluído | Redirecionamento e evento com atribuição confirmados no preview. Deploy aprovado e rota conferida no domínio oficial. |
| MVP-007 | Concluído | Envio e isolamento validados no banco. Decisões e acompanhamento homologados no preview. Deploy conferido no domínio oficial. |
| MVP-008 | Concluído | Emissão, aceites e histórico homologados no preview. Deploy conferido no domínio oficial. |
| MVP-009 | Concluído | Envio, download, comentário e aprovação homologados na prévia. Dados fictícios removidos e deploy conferido no domínio oficial. |
| MVP-010 | Concluído | Pagamento manual publicado. Registro, histórico e privacidade verificados. |
| MVP-011 | Publicado | Abertura, triagem, resolução e privacidade homologadas. Atendimento e fila conferidos no domínio oficial. |
| MVP-012 | Em homologação | Verificações de produção, banco e interface em andamento. |

## Tarefa de configuração encerrada

Tarefa: SHIP-SETUP — incorporar o método solicitado sem reiniciar o projeto.

Status: DONE. Três skills instaladas e validadas pelo verificador oficial; docs:check (42 arquivos/327 links), 2/2 testes do verificador e TypeScript aprovados. O verificador precisou de PyYAML isolado na pasta de trabalho e execução UTF-8 no Windows; nada foi adicionado às dependências do app. O verificador de links agora inclui MVP.md e PROGRESS.md quando presentes. Não foi feito deploy como efeito da configuração.

Arquivos: AGENTS.md, MVP.md, PROGRESS.md, docs/SHIP-MODE.md e atualizações do PRD/progresso/plano. Regras personalizadas e rotinas selecionadas instaladas fora do código de aplicação; sem nova dependência do app.

O que mudou: escopo mínimo UGC + lojas, operação inicial de marca pelo administrador, pagamento manual registrado, uma tarefa por vez e conclusão por evidência. Preservados PRD, histórico, design system, stack e código existente. Sem framework completo, hooks globais ou novas automações.

## Tarefa funcional encerrada — MVP-003A (histórico anterior à homologação abaixo)

Objetivo: marca salva produto privado → envia versão para revisão → administrador autorizado decide com motivo → marca relê estado/histórico. A aprovação nesta fatia é privada; catálogo público e uso na loja pertencem a MVP-003B.

Status: EM VERIFICAÇÃO. Não DONE e não publicado.

Arquivos: components/BrandProductCatalog.tsx, components/CatalogReview.tsx, lib/brand-products.ts, lib/catalog-reviews.ts, app/painel/marca/produtos/page.tsx, app/admin/page.tsx, CSS do catálogo, migrações e fixtures em supabase, testes do catálogo.

Evidência já obtida na sessão: build do catálogo privado aprovado; rodada anterior 16/18 com falha no teste que reinseria a sessão ao recarregar; preparação corrigida; rodada final 18/18, sem skips, 93,3 s. SQL do catálogo privado passou com rollback em etapa anterior. Esse resultado não cobre a nova revisão administrativa, adicionada depois do build.

Migrações aplicadas: 20261119212425_catalog_product_reviews e 20261119212513_catalog_review_decision_reason. Fixture SQL falhou antes da migração e depois reproduziu ambiguidade reason; causa corrigida em migração separada. Fixture passou com rollback, incluindo acesso cruzado, motivo, recibo, versão antiga, revogação, foto não enviada e impedimento de autorrevisão. Build novo com /admin aprovado. Rodada final de navegador aprovada: 32/32, 121,1 s, sem skips/flaky. Pendente: homologar escrita/releitura da história com sessão autenticada administrativa; nenhum mock equivale a essa prova.

Administrador geral: conta indicada pela usuária confirmada no Auth; concessão general habilitada executada separadamente, autorizada e verificada no banco. Registro em trilha privada; não publicar e-mail/ID e não usar conta fictícia como administrador de produção. Permissão atual é de revisão; módulos administrativos futuros dependem de implementação própria.

Próxima ação única: homologar a história administrativa autenticada com escrita/releitura real no ambiente apropriado, sem obter senha pessoal. Código e verificações automatizadas da fatia prontos; não marcar DONE antes dessa evidência. Não começar campanhas enquanto MVP-003A não estiver concluída ou houver bloqueio concreto registrado.

## Ambientes

Produção verificada: incremento 46, main 230919ad3668f21bc129962b6b939dbd2d82e31d. Catálogo 47 e revisão atual não publicados. Build local anterior à revisão não comprova versão atual. Servidor local restaurado em 127.0.0.1:3002, PID 1624, versão compilada com /admin. Conferência HTTP real somente de leitura da marca fictícia passou em 390/1440 px: três etapas/cancelamento, acesso administrativo negado, zero gravações de negócio e zero erros de página. Nenhum produto real nem financeiro alterado; somente a concessão administrativa real explicitamente solicitada foi persistida.


Homologação visual autenticada em 19/11/2026: janela externa do Chrome em http://127.0.0.1:3002/admin confirmou acesso à Revisão do catálogo, filtro Em análise, botão Atualizar fila e 0 revisões encontradas, sem alerta de acesso negado. Confirma acesso/leitura da sessão administrativa real; fila vazia ainda não comprova decisão com gravação/releitura. Nenhum produto ou decisão foi alterado nesta observação.


## MVP-003A — homologação real concluída em 19/11/2026

Status: DONE para a fatia privada local, sem deploy. Produto fictício criado pela interface da marca, foto enviada, salvo e enviado para revisão; estado Em análise confirmado após reload. Administrador real acessou a fila e confirmou aprovação (confirmação final feita pela usuária após encerramento do controle do navegador). Consulta no banco comprovou approved, revisão 2, produto draft e histórico submitted → approved com motivo. Script verify-review-readback.mjs confirmou na sessão real da marca a aprovação, histórico e persistência após reload, saída REAL_BRAND_DECISION_HISTORY_RELOAD_OK. Nenhuma oferta pública, produto real ou financeiro alterado. Registro fictício privado mantido para evidência; não publicar no catálogo comercial.

Evidências complementares preservadas: build aprovado, 32/32 testes dirigidos de interface e fixture SQL com rollback. Esses resultados são distintos da jornada real agora comprovada. Próxima tarefa: MVP-003B — publicação segura da versão aprovada e uso na loja do creator.


## MVP-003B — publicação e vínculo à loja, em implementação

Tarefa ativa: publicar versão aprovada e incluir produto canônico na loja. Inspeção confirmou que source_slug hoje referencia public.products legado, sem vínculo ao brand_products. Não copiar produto da marca para item manual: isso perderia identidade e controle de retirada. A implementação precisa de projeção pública própria, validação transacional da revisão atual, referência canônica no documento da loja e filtro de retirada na leitura pública.

Iniciado lib/catalog-publication.ts como pré-validação de interface; não concede autorização nem substitui regra SQL. Bloqueia revisão desatualizada, ausência de foto e destinos reservados de teste. O produto de homologação com example.invalid deve permanecer privado. Ainda não há botão de publicação ou catálogo público desta fatia. Próxima ação: implementar transação SQL de publicação/retirada e provar isolamento antes de conectar a UI. Status EM VERIFICAÇÃO; sem novo deploy.

## 20/11/2026 — MVP-003B em implementação

Migração 20261119220941_catalog_publication aplicada: projeção pública separada dos documentos privados, publicação/retirada administrativa com versão, motivo e recibo idempotente; alteração da revisão retira a projeção automaticamente. Fixture supabase/tests/catalog-publication.sql aprovada com rollback (catalog_publication_passed): publicação pendente e destino reservado negados, autorização, versão antiga, retry, acesso público, isolamento do histórico, retirada manual, suspensão e arquivamento. Nenhum produto de teste permaneceu público.

Componente components/CatalogPublication.tsx preparado com confirmação, motivo, tratamento de erro e releitura após escrita; ainda não conectado à tela administrativa. TypeScript aprovado. Não houve build, homologação de navegador ou deploy desta etapa. Pendentes: conectar e testar a interface, vínculo canônico na loja e retirada na leitura pública da loja. Não considerar MVP-003B concluído nem avançar para campanhas.

20/11 — Continuação: componente de publicação conectado aos cartões administrativos; texto distingue aprovação de publicação. Pré-validação de destino alinhada à regra SQL (incluindo subdomínios reservados e portas). Typecheck da integração aprovado antes do ajuste de expressão. Ainda pendentes build/testes de navegador, vínculo canônico e homologação completa; sem deploy.

20/11 — Vínculo canônico em preparação: migração 20261120194642_shop_brand_catalog escrita, ainda NÃO aplicada nem validada. Normaliza campos de marca no servidor, recusa referência retirada e filtra produtos/referências na leitura pública; restringe mídia de marca após retirada. Pendentes integração do seletor, testes SQL/UI, build e homologação. MVP-003B permanece incompleto; não publicar esta migração sem validação.

20/11 — Prioridade alterada explicitamente pela usuária: concluir MVP-001 e MVP-002 antes de retomar MVP-003B. Publicação/vínculo preservados como trabalho incompleto. Iniciada rodada conjunta account/onboarding/creator-shop em computador e celular, servidor isolado 3101; resultado pendente. Confirmação e recuperação reais exigem caixa de e-mail de teste controlada pela usuária; solicitado endereço sem senha. Não declarar conclusão por mocks.

20/11 — GSD Core 1.22.0 instalado para Codex no projeto, perfil core (8 skills), sem limpeza de instalações anteriores. Instalador gerou agentes/configuração/hooks e ajustou defaults globais ~/.gsd; não alterou dependências do app. Estado e fases registrados em .planning sem substituir o PRD. Rodada conjunta account/onboarding/creator-shop: 62/62 aprovados, 7,3 minutos. Fixtures SQL account-profiles e creator-shops passaram com rollback. Confirmação/recuperação por e-mail e escrita real integral ainda pendentes; usuário disponibilizou caixa de teste. Não marcar MVP-001/002 DONE.

20/11 — Homologação real de e-mail: Gmail autorizado acessível. Solicitação de recuperação no domínio oficial retornou confirmação de recebimento; consulta somente leitura identificou que o endereço de teste ainda não possui conta. Isso não comprova entrega de recuperação. Cadastro Creator aberto na etapa de credenciais e entregue à usuária para definir senha. Nenhuma senha lida/criada/registrada. Aguardar cadastro para validar confirmação e depois recuperação; continuar sem afirmar DONE.

22/11/2026 — MVP-001: entrega do e-mail de cadastro comprovada no Gmail autorizado em 20/11. Mensagem padrão Supabase Auth em inglês; link de confirmação observado retorna ao Site URL antigo da Vercel, não ao domínio oficial. Código solicita window.location.origin/auth/retorno (cadastro/reenvio) e /recuperar-acesso (recuperação); é necessário conferir a allowlist remota antes de alterar código. Não registrar tokens de e-mail.

Correção a conferir no painel: Site URL https://www.shopdiderot.com; permitir os retornos exatos https://www.shopdiderot.com/auth/retorno e https://www.shopdiderot.com/recuperar-acesso. Preservar URLs existentes necessárias ao desenvolvimento até avaliação. Após salvar, solicitar novo e-mail; link antigo não prova correção.

Nova tentativa autorizada pela usuária após bloqueio da revisão automática. Painel agora acessível, mas exige login; aba entregue para autenticação. Nenhuma configuração alterada. MVP-001 aguarda sessão administrativa para corrigir configuração e homologar confirmação/recuperação. MVP-002 ainda requer jornada real completa; 62/62 testes anteriores não substituem essa prova.

22/11 — Correção remota de autenticação aplicada e relida após recarregar o painel: Site URL https://www.shopdiderot.com; adicionados retornos exatos /auth/retorno e /recuperar-acesso nesse domínio. Lista passou de 4 para 6 URLs; entradas anteriores preservadas. Essa prova confirma persistência da configuração, não conclusão do fluxo de e-mail. Próximo: reenviar confirmação para conta de teste e verificar novo link/retorno; depois recuperação e jornada real de loja. MVP-001/002 continuam em verificação.

22/11 — Economia de contexto/modelos solicitada: GSD existente mantido no perfil mínimo; .planning/config.json define budget com overrides explícitos (Sol para execução/revisão, Luna para inventário/pesquisa), sem paralelismo por padrão. Resolver do executor confirmou gpt-6.2-sol. AGENTS registra escalonamento do Astra e contexto mínimo. Isso não muda o modelo principal do chat nem comprova economia de cobrança. RTK pesquisado como opção para reduzir saída de terminal, ainda não instalado/medido. MVP-001/002 seguem ativos; recuperação recebida no Gmail ainda precisa de verificação do link e handoff da senha.

22/11 — Retomada MVP-001/002: conta autorizada confirmada no banco e com login histórico, mas credencial informada recusada pela UI oficial. Nova solicitação de recuperação recebida pelo serviço; entrega/link ainda não homologados. Gmail não disponível no inventário atual, solicitado abrir a mensagem mais recente. Não registrar senha nem token. Configuração de URLs corrigida permanece evidência anterior; não confundir resposta de solicitação com e-mail entregue. MVP-001 e MVP-002 continuam em verificação.

22/11 — Recuperação real: mensagem mais recente recebida na caixa autorizada, assunto Reset your password; destino do link conferido como https://www.shopdiderot.com/recuperar-acesso. Token não registrado. Confirma entrega e destino corrigido; ainda não prova troca de senha. Usuária deve abrir o botão e definir nova senha (handoff obrigatório para credenciais). Captura do Gmail recusada pela revisão automática por risco de expor outras mensagens; não contornar. Próximo: observar resultado na Diderot, persistência de sessão/perfil e jornada de loja. MVP-001/002 permanecem em verificação.

22/11 — Usuária confirmou troca real de senha: UI apresentou Senha alterada. Falha de UX reproduzida por inspeção: AccessForm apenas exibia mensagem e não navegava. Correção: após updateUser bem-sucedido, limpar campos e substituir localização por /conta; erros preservam o formulário. Build aprovado; rodada dirigida ONB-03/04: 4/4, 11,7s, computador/celular. Teste ONB-03 exige navegação após escrita; ONB-04 mantém link expirado bloqueado. Correção local, ainda não publicada. Pendentes fechamento da sessão/perfil e jornada real de loja; não declarar MVP-001/002 DONE.

22/11 — Homologação real: após recuperação, /conta abriu autenticada como a usuária autorizada; navegação à loja funcionou, loja vazia. Nenhuma alteração de conteúdo pessoal. Correção isolada AccessForm enviada ao main pelo conector GitHub, commit 0e943b707f94b281e0f2760c77cb828766768375; apenas retorno após senha, sem catálogo inacabado. Build e 4/4 testes dirigidos aprovados anteriormente. Deploy ainda a conferir. Pendentes: confirmação de cadastro com novo retorno, login/logout com nova senha sem a revelar, persistência real de onboarding/perfil e jornada integral de loja em conta fictícia. MVP-001/002 não DONE.

22/11 — Jornada real publicada, conta fictícia creator: login pelo acesso compartilhado; alteração privada de bio salva e relida após reload, ausente da vitrine, depois restaurada; produto manual criado com foto WebP enviada de fato, salvo e relido; coleção criada em três etapas com associação ao produto e relida; post com foto e associação salvo e relido. Registro de produto não foi publicado como oferta: produto, coleção e post de homologação ocultados antes da publicação. Publicação explícita confirmada pela UI; vitrine relida preserva conteúdo anterior e oculta testes. Logout confirmado; visitante sem sessão abre vitrine, não vê testes e não pode abrir editor. Viewport Chrome 390px sem overflow horizontal; não equivale a Safari físico. Permissão de arquivos da extensão inicialmente bloqueou upload; usuária habilitou, envio real passou. Itens privados da conta fictícia mantidos como evidência, nenhuma loja pessoal alterada.

GitHub status Vercel success para correção de recuperação 0e943b707f94b281e0f2760c77cb828766768375. Favicon próprio app/icon.svg criado; build com /icon.svg aprovado e commit remoto c4d02f6e6559938495379c116735107140e7529d enviado. Busca em app/components/lib/public/package.json/package-lock.json/next.config.ts/README sem referências Lovable. Deploy do favicon ainda a conferir. Pendentes MVP-001: novo login com senha redefinida, confirmação de cadastro com retorno corrigido, homologação dos perfis/onboarding. Pendentes MVP-002: foto de perfil com recorte persistida no topo, confirmação móvel da edição real. Não declarar ambos DONE por cenários parciais; evidências históricas SQL e 62/62 permanecem complementares.

30/11 — Retomada após limite de uso: rodada SHOP-07/18 aprovada, 4/4 em 21,8s, computador/celular. Dono identificado por consulta autenticada da própria creator_shops, slug e identidade atual; CTA copia link com ícone, sem acionar share sheet. Conta sem vínculo mantém explorar. Mobile da loja recebeu perfil centralizado, navegação horizontal e grade de duas colunas, inspirado nas imagens enviadas. Cabeçalho da rota /loja usa controles funcionais de busca/menu existentes. Novo build/teste visual após ajuste de cabeçalho pendentes. Sem novo deploy dessas alterações.

Evidência real anterior consolidada: novo login pessoal com senha redefinida abriu painel e persistiu após reload; logout pessoal confirmado. Foto recortada em conta fictícia salva/relida/publicada no topo, depois removida e republicada para restaurar apresentação anterior. Não concluir edição móvel pelo teste de viewport que retornou 1043px (override não aplicado àquela aba); a vitrine 390px anterior é evidência separada. Favicon c4d02f6 publicado, status success e HTTP 200 image/svg+xml confirmado. Atualizações não encerram automaticamente MVP-001/002.

30/11 — Ajuste solicitado da loja: build final aprovado e rodada SHOP-07/18 aprovada 4/4 em 20,0s, incluindo duas colunas mobile, menu visível, ausência de overflow, cópia do endereço para dono e CTA de visitante. Captura work/storefront-mobile-30-11.png inspecionada: perfil centralizado, cabeçalho escuro, abas horizontais e grade compacta. Testes de ownership com contrato simulado, não nova prova de Auth real. Arquivos publicados isoladamente: ShareShop, CreatorShopView, SiteHeader e estilos mobile acrescentados ao CSS remoto; commit final 1522db8ae9c140858a87e6bbfdfa075c91ed4c71. Migração incompleta do catálogo não enviada. Status de deploy pendente de conferência. Nenhuma contagem fictícia de seguidores ou favoritos inserida no layout.

30/11 — Deploy 1522db8ae9c140858a87e6bbfdfa075c91ed4c71 confirmado success pela Vercel no GitHub. HTTP público /loja/clara-demonstracao retornou 200, cabeçalho novo presente e CSS mobile novo presente. Rodada final de interface local 4/4 passou, build e check aprovados. Botão do proprietário validado em contrato simulado; ainda conferir clipboard/autorização em sessão real no domínio. Não declarar identidade pixel a pixel nem MVP-001/002 integralmente concluídos. PRD seção 51 registra comportamento solicitado.

## 30/11/2026 — Fechamento MVP-001 e MVP-002

Status: **DONE para ambos**, conforme docs/ACEITE-CONTAS-LOJAS.md, que substitui as pendências históricas desses dois módulos. Cadastro real confirmado pela usuária abriu onboarding; agente concluiu etapas na categoria previamente escolhida e observou painel/perfil persistidos após reload. Novos login/logout pessoal e recuperação real comprovados. Perfis fictícios de descobertas e marca salvos e relidos, nomes originais restaurados e organização preservada. Sessão de marca encerrada.

MVP-002: edição real a 390px gravou/releu alteração privada, depois restaurada. Recorte móvel abriu, zoom e cancelamento funcionaram sem overflow; recorte salvo/publicado já comprovado no desktop. Clique real de Compartilhar loja pela dona seguido de colagem confirmou URL canônica; API de clipboard da extensão retornava vazio, por isso confirmação feita por colagem no campo de busca da própria loja e campo limpo após teste. Não é falha de cópia da Diderot.

Verificações complementares preservadas: 62/62 contratos de contas/lojas, fixtures SQL revertidas, builds aprovados, última rodada SHOP-07/18 4/4 e check. Deploy 1522db8 success, HTTP público 200 e CSS mobile conferido. Nenhuma alegação de Safari físico ou pagamentos/vendas. Favicon e ausência de Lovable verificados. Não há aceite pendente dentro de MVP-001/002; MVP inteiro ainda depende de MVP-003 a MVP-012.

Próxima tarefa do contrato: retomar MVP-003B (publicação segura de catálogo e vínculo canônico à loja), que permanece incompleto. Não executar migração inacabada sem validar e não iniciar refinamentos visuais novos por conta própria.

30/11 — MVP-003B retomado integralmente. Referência canônica de produto/versão adicionada ao item da loja; seletor paginado publicado; campos da marca bloqueados no formulário e normalizados no servidor. Migração shop_brand_catalog aplicada, versão de ledger 20261201011323 (UTC), sem reescrever lojas. Fixture integrada shop-brand-catalog.sql passou com rollback: publicação, isolamento, retry, versão, canonicalização de campos forjados, loja pública, retirada e mídia. Build aprovado. Primeira rodada integrada 40 testes em andamento; CP-02 reproduziu instabilidade de nome acessível do textarea após mensagem de erro, conteúdo preservado visível no snapshot. Aria-label explícito aplicado; recompilar e repetir rodada antes de publicar. Não DONE. Sessão administrativa disponibilizada pela usuária; homologação real de publicação/retirada e inclusão ainda pendente.

## 30/11/2026 — MVP-003B: publicação e vínculo canônico

Implementados publicação/retirada administrativa separada da aprovação, motivo obrigatório, recibo idempotente e releitura de confirmação. A projeção pública contém somente a versão aprovada e não expõe documentos/históricos privados. Edição, suspensão ou arquivamento retiram a oferta transacionalmente.

O creator encontra o seletor Produtos aprovados das marcas em Minha loja → Produtos. Busca e paginação consultam a projeção pública. A escolha mantém identidade e versão do produto; nome, marca, preço, destino e imagem são normalizados no servidor e não podem ser alterados pelo creator. Descrição autoral, visibilidade e associação a coleções continuam editáveis. Referência retirada impede salvar até remover ou atualizar o item; a vitrine pública já o omite sem exigir uma nova publicação da loja.

Migração canônica aplicada: 20261201011323_shop_brand_catalog, data do ledger em UTC. Não reescreveu lojas existentes. A leitura pública filtra itens e referências de coleções/posts após retirada ou mudança de versão. Uma versão nova aprovada não ressuscita automaticamente um snapshot antigo. URLs de mídia assinadas já emitidas podem continuar válidas por até 15 minutos; a retirada impede novas autorizações e novas leituras da oferta, sem prometer apagar caches existentes.

Verificação atual: build aprovado após correção do rótulo acessível do motivo. Rodada única brand-products/catalog-reviews/creator-shop, seleção BP-|CR-|CP-|SHOP-03|SHOP-19: 40/40 aprovados, 2,5 minutos, sem skips, em Chrome 1440/390 px. Fixture shop-brand-catalog.sql: shop_brand_catalog_passed, rollback, incluindo autorização, concorrência, recibos, canonicalização de payload forjado, loja pública, retirada, mídia e não reaparecimento de versão antiga. Mocks de interface e transação SQL isolada são provas distintas.

Homologação administrativa de publicação → seleção pelo creator → leitura anônima → retirada ainda pendente. Usuária disponibilizou a sessão; o controle do Chrome foi interrompido ao não conseguir identificar com segurança o endereço da janela. Não solicitar senha nem tratar essa falha de controle como falha funcional da aplicação. Não marcar MVP-003 DONE nem avançar para campanhas sem fechar a prova restante. Nenhum produto real ou financeiro alterado.

30/11 — Publicado no GitHub/Vercel: commit de código 027f37afe2ca9daad3f6d9c43466c3de7c08d942; status Vercel success. Conferência HTTP no domínio oficial: /admin, /painel/marca/produtos, /painel/criador/loja e /loja/clara-demonstracao retornaram 200. O main de /admin contém Revisão do catálogo e a loja pública mantém seu conteúdo. Os templates de not-found incluídos no payload Next não são evidência de erro da rota; conferência feita no main, não por busca global de texto. Projeção pública contém zero produtos, confirmando que a fixture revertida não deixou oferta publicada. Check completo aprovado (documentação, dois testes do verificador e TypeScript). Resta somente a homologação real de MVP-003B com administrador, creator e visitante; o controle do Chrome foi encerrado nesta rodada por não identificar com segurança a URL da janela. MVP-003 permanece EM VERIFICAÇÃO, sem alegação de DONE.

## 08/12/2026 — Aceite publicado de MVP-003B

**MVP-003 concluído.** No domínio oficial, a marca de demonstração cadastrou um produto fictício com imagem, enviou o item e conferiu seu retorno na fila. O administrador aprovou a versão e verificou o bloqueio de um destino reservado. A marca mudou o destino para uma página demonstrativa da Diderot, reenviou a versão e o administrador confirmou aprovação e publicação.

Na conta demonstrativa da creator, o item apareceu em Produtos aprovados das marcas. O formulário manteve os campos canônicos. A creator salvou o item e publicou a loja. Após sair da conta, a vitrine exibiu o item em Todas as escolhas. O administrador retirou a oferta com motivo registrado. A mesma vitrine, recarregada sem sessão, deixou de exibir o item fictício e continuou a mostrar Bolsa Oliva, sem republicação intermediária.

A referência fictícia foi removida do rascunho da creator, a loja foi republicada sem o item e o produto de teste foi arquivado na marca com histórico preservado. O teste usou a interface publicada em navegadores no desktop, sessão administrativa autorizada e as contas demonstrativas de marca e creator. A cobertura automatizada e SQL é a da rodada anterior. Nenhuma venda ou pagamento foi realizado.

Próxima tarefa do contrato: **MVP-004 — Lista de desejos**, com favoritos de itens próprios de creator, continuidade entre visitante e conta sem duplicação, persistência e tratamento de itens retirados.

## 08/12/2026 — MVP-004 em verificação

Lista de desejos implementada para itens próprios de creators e catálogo legado. A pessoa transfere suas escolhas locais para a conta em Meus favoritos, com confirmação de gravação e sem duplicatas. Ofertas retiradas ficam indisponíveis e podem ser removidas. Migração `20261208235533_creator_shop_wishlist` aplicada. SQL de isolamento, importação e retirada aprovado com rollback antes e depois da aplicação. O preview validou persistência, importação, isolamento entre sessões, retirada e remoção. A lista ficou acessível em uma rota comum para todos os perfis. Publicação e conferência no domínio oficial registradas no aceite abaixo.

## 08/12/2026 — MVP-004 publicado e conferido

O [PR #3](https://github.com/marigranadoc/diderot-platform/pull/3) foi incorporado à main no commit `f73d862`. A Vercel aprovou o deploy. No domínio oficial, a rota [Meus favoritos](https://www.shopdiderot.com/conta/favoritos) abriu em sessão de creator, carregou a lista sem erro e foi acessada pelo atalho da vitrine. A vitrine exibiu seu catálogo normal e o produto fictício permaneceu fora do ar. A jornada de importação, isolamento, retirada e remoção foi homologada no preview. O MVP-005, clique de afiliado, é a próxima etapa do contrato.

## 08/12/2026 — MVP-005 em verificação

A vitrine publicada encaminha recomendações marcadas como afiliadas pela rota `/ir/[loja]/[item]`, nos cartões e nos produtos vinculados a posts. O banco resolve a URL a partir da versão pública e grava a referência do item, da loja e da creator antes do redirecionamento. Itens comuns continuam com seus destinos atuais. As consultas HEAD e pré-carregamentos reconhecidos retornam sem gravação. URLs de navegação ignoram parâmetros de destino enviados na solicitação.

A migração `20261209003207_affiliate_clicks` está aplicada no Supabase da Diderot. Os testes SQL com rollback passaram antes e depois da aplicação. Verificaram destino retornado, atribuição, exclusão de item comum, ausência ou retirada de oferta e bloqueio de leitura ou inserção direta pelos papéis da aplicação. A rota foi testada localmente com resposta do banco simulada. O evento representa um clique bruto, sem dado de identificação do visitante. A homologação e a publicação estão registradas no aceite abaixo.

## 08/12/2026 — MVP-005 publicado e conferido

No preview do [PR #4](https://github.com/marigranadoc/diderot-platform/pull/4), um clique em um produto fictício abriu o destino HTTPS salvo e preservou o parâmetro de referência. O Supabase confirmou exatamente um evento, atribuído ao item, à loja e à creator. Após a retirada, o mesmo endereço deixou de redirecionar e a vitrine foi restaurada. O teste de retirada não gerou outro evento.

O PR foi incorporado no commit `df7c5b1`. A Vercel aprovou o deploy e, no domínio oficial, a vitrine carregou com os links comuns preservados. A nova rota respondeu que a recomendação retirada não estava disponível. Próxima etapa do contrato: MVP-006, Campanha real.

## 09/12/2026 — MVP-006 em verificação

A rota administrativa `/admin/campanhas` permite a um administrador geral revisar o conteúdo público a partir de um rascunho de marca, publicar, pausar, retomar e encerrar. A publicação valida prazo, modalidade, vagas, entregáveis, direitos e remuneração. Cada ação grava motivo, versão e ator. A versão exibida na campanha é congelada na publicação e não acompanha edições privadas posteriores.

A descoberta em `/explorar/campanhas` lista oportunidades publicadas com prazo vigente em São Paulo. O link direto preserva os detalhes com estado pausado ou encerrado. Disponibilidade prevista para candidaturas é derivada do banco. O envio de candidatura fica no MVP-007. Briefing geral interno, links privados, estimativas de orçamento e informações da organização ficam fora da versão pública.

A migração `20261209130329_campaign_publication` está aplicada. O teste SQL com dados descartáveis e rollback passou antes e depois da aplicação, incluindo bloqueio de anunciante, revisor de catálogo e visitante no admin, validação de rascunho, congelamento, pausa, retomada, encerramento e vencimento. A homologação e a publicação estão registradas no aceite abaixo.

## 09/12/2026 — MVP-006 publicado e conferido

No preview do [PR #5](https://github.com/marigranadoc/diderot-platform/pull/5), uma campanha fictícia foi publicada por um administrador geral. A descoberta exibiu a oportunidade com vagas e condições. A pausa ocultou a oportunidade da descoberta, a retomada voltou a listá-la e o encerramento a deixou fechada para candidaturas. Os detalhes exibiram os estados correspondentes. A validação confirmou quatro registros de auditoria com versões, ator e motivos. O briefing manteve o campo privado fora da página pública e o registro de teste foi removido.

A Vercel aprovou o deploy do commit `4d52e9d`. A descoberta no [domínio oficial](https://www.shopdiderot.com/explorar/campanhas) exibiu as seções de campanhas publicadas e demonstrativas. A rota administrativa funcionou e bloqueou a sessão sem permissão geral. Não havia campanha publicada com prazo vigente. O MVP-007, Candidatura e seleção, é a próxima etapa.

## 09/12/2026 — MVP-007 validado no preview

Creators com perfil concluído podem enviar uma apresentação e um link HTTPS de portfólio por modalidade em campanhas abertas. A página `/conta/candidaturas` reúne as candidaturas e mostra a decisão, o motivo e a data. A fila administrativa em `/admin/campanhas/[id]/candidaturas` filtra por status, informa vagas preenchidas e registra a decisão final com motivo e ator.

A migração `20261209133223_campaign_applications` protege as candidaturas e serializa submissões e decisões por campanha, junto às transições de publicação. O [teste SQL](supabase/tests/campaign-applications.sql) passou com rollback antes e depois da aplicação. Cobriu acesso por perfil, isolamento entre creators, reenvio idempotente, duplicata, validação de portfólio, pausa e encerramento, limite por modalidade e decisões persistidas.

No preview do [PR #6](https://github.com/marigranadoc/diderot-platform/pull/6), a administração selecionou uma candidatura fictícia UGC e registrou a recusa de outra na modalidade Influencer. A fila mostrou os dois estados e a vaga UGC preenchida. Em outra sessão, a creator de demonstração releu os estados, as datas e os motivos em Minhas candidaturas. A campanha permaneceu pausada, sem formulário de envio. A fila foi conferida em tela de 390 px e a sessão sem permissão foi bloqueada. O teste de envio ocorreu no banco, com rollback. As decisões foram confirmadas no banco com ator e data, e o rascunho, a publicação e as candidaturas de teste foram removidos.

A Vercel aprovou o preview do código testado. O MVP-007 aguarda autorização para publicação. O próximo incremento é o MVP-008, Contratação mínima.

## 09/12/2026 — MVP-007 publicado e conferido

O [PR #6](https://github.com/marigranadoc/diderot-platform/pull/6) foi incorporado no commit `6ba2cf4` e a Vercel aprovou o deploy. No domínio oficial, a conta de creator abriu Minhas candidaturas, a rota de análise bloqueou a sessão sem permissão e a descoberta apresentou campanhas publicadas e demonstrativas. Nenhuma campanha estava aberta. O MVP-008, Contratação mínima, é a próxima etapa.

## 09/12/2026 — MVP-008 validado no preview

A administração abre a contratação a partir de uma candidatura selecionada e disponibiliza condições e remuneração, entregáveis, cronograma e revisões e licença de uso. A creator e o responsável da marca encontram a versão em `/conta/contratacoes` e registram aceites individuais, com identidade e data. Alterações geram nova versão com novos aceites. Versões anteriores e os aceites já registrados ficam disponíveis no histórico. A autorização da marca considera o responsável atual. Se ele mudar, a operação exige uma nova versão e limita o responsável anterior a consultar as versões em que foi identificado.

A migração `20261209135519_campaign_agreements` foi aplicada. O [teste SQL](supabase/tests/campaign-agreements.sql) passou com rollback antes e depois. O teste cobriu candidatura não selecionada, isolamento, obrigação de informar licença, aceites das duas partes, idempotência, bloqueio de versão desatualizada e mudança de responsável.

No preview do [PR #7](https://github.com/marigranadoc/diderot-platform/pull/7), contas demonstrativas de creator e marca registraram aceites fictícios independentes na versão 1. O banco confirmou a identidade e a data dos dois registros. Uma versão de teste mais recente ficou pendente para ambas. A tela da marca foi conferida em 390 px e o perfil de creator teve o acesso administrativo bloqueado.

A administração abriu o formulário pela candidatura selecionada, alterou a licença fictícia e disponibilizou a versão 3. A releitura confirmou a nova versão com dois aceites pendentes e a versão 1 com os dois aceites preservados. O banco confirmou a remoção da campanha, da candidatura, da contratação, das versões e dos aceites de teste.

O MVP-008 aguarda publicação. A próxima etapa do contrato é o MVP-009, Entrega e revisão.

## 09/12/2026 — MVP-008 publicado e conferido

O [PR #7](https://github.com/marigranadoc/diderot-platform/pull/7) foi incorporado no commit `c5cb2a7` e a Vercel aprovou o deploy. No domínio oficial, a conta de creator abriu Minhas contratações e a rota administrativa restringiu o acesso. A emissão, os aceites individuais e o histórico foram homologados com dados fictícios no preview. A próxima etapa é MVP-009, Entrega e revisão.

## 09/12/2026 — MVP-009 validado no preview

A entrega fica disponível na contratação com aceite das duas partes. A creator envia um arquivo privado de até 50 MB por versão. Os formatos previstos são MP4, MOV, JPEG, PNG, WebP, PDF e ZIP. O arquivo passa à fila de análise depois que o banco confirma o objeto; um envio interrompido pode continuar com o mesmo arquivo. O responsável atual da marca ou a administração pode baixar, comentar, solicitar ajuste ou aprovar. A revisão adiciona uma versão com seu próprio arquivo, vínculo à contratação aceita, data e histórico.

A migração `20261209150409_campaign_deliveries` configura o bucket privado e as permissões por projeto. O [teste SQL](supabase/tests/campaign-deliveries.sql) passou com rollback antes e depois. Verificou isolamento, metadados simulados de arquivo, envio pendente, confirmação idempotente, comentários, revisão, aprovação e conservação da versão anterior.

No preview do [PR #8](https://github.com/marigranadoc/diderot-platform/pull/8), a creator enviou um PNG fictício e a marca baixou o arquivo privado, registrou um comentário e aprovou a versão. A creator releu a aprovação. O banco confirmou o objeto, seus metadados e os dois eventos de revisão. O formulário foi conferido em 390 px. O caminho de ajuste e novo envio foi exercitado no teste SQL com rollback.

O aceite no domínio oficial está registrado abaixo.

## 09/12/2026 — MVP-009 publicado e conferido

O PNG, a pasta de teste e os registros fictícios foram removidos do Supabase. O [PR #8](https://github.com/marigranadoc/diderot-platform/pull/8) foi incorporado no commit `d33b6c5` e a Vercel aprovou o deploy. A rota Entrega e revisão abriu no domínio oficial e mostrou a mensagem de indisponibilidade para uma contratação inexistente. A próxima etapa é o MVP-010, Operação manual de pagamento.

## 09/12/2026 — MVP-010 concluído e publicado

O [PR #9](https://github.com/marigranadoc/diderot-platform/pull/9) foi incorporado à `main` no commit `5c0537b`. A [Vercel](https://vercel.com/mari-granado/diderot-platform/5jzqtE21sRAwp5HmzH5yjix77PzB) concluiu o deploy. No [domínio oficial](https://www.shopdiderot.com), a rota de pagamento respondeu com HTTP 200 e o título Pagamento da campanha.

A aprovação da entrega libera a página de pagamento. A operação registra manualmente o pagamento externo em BRL ou USD. Cada atualização guarda valor em centavos, moeda, estado, motivo, responsável e data no histórico. Marca e creator acompanham valor e estado na contratação. A referência do comprovante, a origem e o motivo interno ficam restritos à operação.

Antes de marcar como pago, o responsável confere o comprovante na fonte externa autorizada, compara o valor, a moeda e o destinatário com a contratação, e registra a origem, o identificador privado e a data confirmada. O sistema registra a conferência manual. A movimentação financeira ocorre fora da Diderot. A evidência deste incremento é registrada como referência privada do comprovante.

A migração `20261209220431_manual_campaign_payments` foi aplicada. O [teste SQL](supabase/tests/manual-campaign-payments.sql) passou com rollback antes e depois. Foram exercitados entrega ainda sem aprovação, ausência de comprovante, data futura, idempotência, gravação desatualizada, consulta sem vínculo, privacidade da evidência e conservação do histórico.

Na prévia da Vercel, a operação abriu o pagamento de uma entrega fictícia aprovada e registrou R$ 125,50 como pendente, depois como pago com uma referência fictícia. Após recarregar, a operação viu os dois eventos e a referência. A marca viu o valor e os estados sem a referência e sem formulário. A creator também acessou a tela em uma rodada anterior e a privacidade do histórico foi confirmada no teste SQL. O Supabase confirmou a remoção dos dados fictícios e dos dois eventos. A operação usa registros externos, sem movimentação financeira pela Diderot. O próximo incremento do plano é o MVP-011, Atendimento e moderação.

## 09/12/2026 — MVP-011 homologado no preview

O [Atendimento e moderação](docs/ATENDIMENTO-MODERACAO.md) reúne abertura de chamados e denúncias, triagem operacional, resposta para quem fez o relato e histórico privado da decisão. O teste SQL com dados descartáveis passou antes e depois da migração aplicada. No preview, a creator abriu uma denúncia fictícia e recuperou o mesmo protocolo após recarregar. A administração registrou a triagem, a resolução e a resposta. A creator reabriu o chamado, viu o estado Resolvido e leu a resposta. O motivo interno ficou visível apenas para a operação. A fila recusou o acesso da conta de demonstração. A publicação aguarda aprovação. A próxima etapa após o aceite do MVP-011 é o MVP-012, Homologação integrada.

## 11/12/2026 — MVP-011 publicado e MVP-012 iniciado

O [PR #10](https://github.com/marigranadoc/diderot-platform/pull/10) entrou em `main` no commit `a374acb`. A [Vercel](https://vercel.com/mari-granado/diderot-platform/5vHruTMjgceYLPK4y86Et5nPVVVD) concluiu o deploy. No domínio oficial, `/ajuda` e `/admin/atendimento` responderam com HTTP 200 e os títulos esperados.

A versão publicada iniciou a homologação integrada do MVP-012. A rodada e as pendências estão no [registro da homologação](docs/HOMOLOGACAO-MVP-0.1.md).
