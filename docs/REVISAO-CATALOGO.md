# Revisão privada do catálogo — MVP-003A

19/11/2026. Fatia ativa do [MVP](../MVP.md); estado em [PROGRESS](../PROGRESS.md). Complementa o [catálogo privado](CATALOGO-MARCA.md). Não é publicação comercial nem administração completa da plataforma.

## História implementada

Em `/painel/marca/produtos`, o responsável salva foto, descrição e link do produto, abre Revisão do produto e envia a versão salva. Membros consultam o estado, sem enviar ou decidir. Somente os dados dessa versão enviada passam à fila administrativa. Rascunhos nunca enviados não ficam disponíveis ao administrador de catálogo.

Em `/admin`, conta não autenticada recebe entrada; conta comum recebe Acesso restrito; administrador autorizado consulta fila por estado, lê snapshot/foto e decide com motivo de 10 a 2.000 caracteres. Pode aprovar ou solicitar ajustes em pendente e suspender uma aprovação. Decidir sobre sua própria organização é negado pelo servidor. Marca relê estado, motivo e histórico. A aprovação permanece **privada**, sem publicar anúncio, gerar comissão ou pagamento.

Alterar/arquivar o produto invalida a revisão anterior e exige reenvio da versão atual. Requisições repetidas usam recibo e não duplicam decisões; revisão otimista impede aprovar uma versão antiga. A UI verifica identidade antes/depois e relê o registro antes de anunciar confirmação. Erro preserva o motivo. Histórico é carregado sob demanda, limitado às 20 decisões recentes; a fila pagina de 20 em 20.

## Permissões e dados

- `diderot_private.platform_administrators` contém papel `general` ou `catalog_reviewer`, habilitação e data. Registro privado sem acesso direto do navegador; preferência de conta e metadata não concedem privilégios.
- `diderot_private.administrator_grant_events` registra concessões/alterações/revogações em trilha privada. Nenhuma conta recebe papel pela migração. A identidade de administrador geral indicada pela usuária foi confirmada e recebeu concessão separada autorizada; seus dados pessoais não entram nos arquivos versionáveis.
- `public.catalog_product_reviews` guarda estado/revisão e snapshot enviado; `catalog_product_review_events` guarda autoria, motivo e recibos. RLS permite consulta da organização vinculada ou revisor habilitado. Não há INSERT/UPDATE/DELETE direto para usuário autenticado.
- RPCs públicas são invoker e chamam funções privadas guardadas, com search_path explícito e grants limitados. Exigem identidade confirmada, organização responsável ou papel administrativo, transição válida e versão atual.
- Revisor acessa somente foto atualmente vinculada à versão enviada, sem acesso genérico ao bucket, arquivos sem vínculo ou ao restante do catálogo privado. Revogação é consultada no banco; decisão em andamento bloqueia a linha de concessão durante sua transação.
- Tabelas privadas de privilégios/histórico ficam intencionalmente fechadas por RLS sem políticas/grants para clientes. Avisos INFO correspondentes não são motivo para abrir leitura. Aviso anterior de proteção contra senhas vazadas permanece fora desta alteração; não declarar auditoria integral limpa.

## Arquivos e histórico SQL

[Interface](../components/CatalogReview.tsx), [contratos](../lib/catalog-reviews.ts), [rota administrativa](../app/admin/page.tsx), [testes de navegador](../tests/catalog-reviews.spec.ts) e [fixture SQL](../supabase/tests/catalog-product-reviews.sql).

[Migração inicial](../supabase/migrations/20261119212425_catalog_product_reviews.sql) e [correção incremental](../supabase/migrations/20261119212513_catalog_review_decision_reason.sql). A primeira execução de decisão na fixture revelou ambiguidade entre variável e coluna reason. Migração corretiva renomeia a variável; o histórico aplicado não foi reescrito. Fixture passou após correção e novamente após incluir negação de foto não enviada e autorrevisão.

## Evidência e limites

Antes da migração, fixture falhou por tabela inexistente; depois revelou a ambiguidade real; corrigida a causa, retornou `catalog_product_reviews_passed` após rollback. Dados Auth/organização/mídia da fixture são temporários e revertidos; nenhum e-mail, arquivo binário ou financeiro usado. A concessão ao administrador real é separada, explicitamente autorizada e persistida.

Build local com `/admin` aprovado; typecheck aprovado. Rodada inicial de navegador: 10 aprovados, 3 falhas e 19 não executados por limite de diagnóstico; falhas em nomes acessíveis dos campos, corrigidos em fonte e recompilados. Revalidação final: 32/32 aprovados, 121,1 s, sem skips/flaky, em computador/celular. Não somar rodadas nem tratar browser mock + SQL isolado como uma sessão real de escrita ponta a ponta.

Não houve deploy deste módulo. Falta homologar a jornada autenticada do administrador com escrita/releitura no ambiente apropriado. Não pedir nem armazenar senha pessoal para isso. Próxima fatia somente após conclusão ou bloqueio concreto: MVP-003B, publicação pública segura e uso do produto aprovado na loja.


[Registro consolidado de testes e limites](evidencias/revisao-catalogo-validacao.json). Conferência HTTP real somente leitura com conta fictícia de marca: navegação, três etapas/cancelamento e acesso administrativo negado em 390/1440 px, zero gravações de negócio/erros de página. Ainda falta homologação autenticada administrativa com escrita/releitura reais; não declarar DONE por combinação de mocks e SQL.


## MVP-003A — homologação real concluída em 19/11/2026

Status: DONE para a fatia privada local, sem deploy. Produto fictício criado pela interface da marca, foto enviada, salvo e enviado para revisão; estado Em análise confirmado após reload. Administrador real acessou a fila e confirmou aprovação (confirmação final feita pela usuária após encerramento do controle do navegador). Consulta no banco comprovou approved, revisão 2, produto draft e histórico submitted → approved com motivo. Script verify-review-readback.mjs confirmou na sessão real da marca a aprovação, histórico e persistência após reload, saída REAL_BRAND_DECISION_HISTORY_RELOAD_OK. Nenhuma oferta pública, produto real ou financeiro alterado. Registro fictício privado mantido para evidência; não publicar no catálogo comercial.

Evidências complementares preservadas: build aprovado, 32/32 testes dirigidos de interface e fixture SQL com rollback. Esses resultados são distintos da jornada real agora comprovada. Próxima tarefa: MVP-003B — publicação segura da versão aprovada e uso na loja do creator.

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
