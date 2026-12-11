# Catálogo privado da marca

19/11/2026 · Incremento 47 · Fundação do catálogo operacional, sem publicação comercial.

## Fluxo e escopo

Em /painel/marca/produtos, escolha uma organização vinculada. Responsável cadastra ou edita um produto em três etapas, confirma a prévia e salva. Membros consultam. Arquivar mantém o registro e o histórico; restaurar retorna ao rascunho. Busca por nome, filtros de estado e paginação de 20 itens usam o banco, com contagem real.

Campos: nome, descrição, categoria, SKU, preço opcional em BRL, link HTTPS, imagem, disponibilidade informada e até 30 opções textuais. O limite de preço reaproveita o existente (até R$ 1.000.000,00). Variações não têm controle individual de estoque, SKU ou preço. Fotos de produto preservam proporção, sem o recorte circular de perfil.

## Contrato e autorização

- [Dados e validação](../lib/brand-products.ts), [interface](../components/BrandProductCatalog.tsx) e [rota](../app/painel/marca/produtos/page.tsx).
- [Migração de produtos](../supabase/migrations/20261119171056_brand_product_drafts.sql): brand_products e brand_product_events, RLS por organização, SELECT para vinculados e mutações apenas por save_brand_product.
- [Fotos vinculadas](../supabase/migrations/20261119171439_brand_product_media_access.sql): estende a consulta guardada de mídia para a equipe autorizada, sem abrir uploads sem vínculo nem bucket.
- Responsável é o owner_user_id verificado no banco, com e-mail confirmado. Membros não editam nem mesmo com metadata admin. Origem de preferência de conta permanece independente.
- SKU não vazio único por organização; autoria e histórico escritos no servidor. Revisão otimista, recibos por solicitação, confirmação por releitura e descarte de respostas antigas preservam integridade e contexto.
- Fotos antigas mantidas nos snapshots do histórico não ganham acesso novo para membros após desvinculação; a autorização de mídia usa referências atuais. Remover uma foto não apaga fisicamente um arquivo.

## Estado real e testes

| Funcionalidade | Estado | Evidência |
|---|---|---|
| Cadastro, edição, arquivo e restauração | Implementado, validação de interface em andamento | [Testes de navegador](../tests/brand-products.spec.ts) |
| Persistência, recibo, conflito e histórico | SQL isolado aprovado com rollback | [Fixture SQL](../supabase/tests/brand-products.sql) |
| Leitura de membros e fotos; bloqueio entre marcas/visitantes | SQL isolado aprovado | Mesmo script, com dados temporários |
| Publicação e descoberta por creator/visitante | Pendente, sem botão fictício | Requer administração/aprovação e projeção pública |
| SKU/estoque/preço por variante, importações e comissões | Pendente | Não coberto por este incremento |

A fixture retornou brand_product_drafts_passed: criação/releitura, repetição sem duplicar, payload alterado recusado, SKU repetido, revisão antiga, campos inválidos, foto alheia, arquivo/restauração, autoria/histórico, gravação direta negada, membro sem escrita, metadata sem promoção, acesso cruzado/anon negado e conta não confirmada. Testa também leitura de foto vinculada por membro e negação a outra marca/visitante. Tudo revertido; sem upload binário, e-mail, seed ou financeiro.

Build e testes de interface ainda em conclusão. Capturas autenticadas são locais e não devem entrar no repositório público.


## Pendência de homologação — 19/11/2026

Última rodada: 1 aprovado, 3 falhas e 14 não executados. Marco main corrigido em fonte, sem revalidação. Atualização do servidor não executada por limite de uso da revisão automática de permissões. Interface ainda não concluída/publicada. [Plano de lançamento do MVP](PLANO-LANCAMENTO-MVP.md).


## Revalidação do catálogo privado — 19/11/2026

Bloqueio anterior de permissões liberado. Build aprovado. Rodada de interface 16/18 identificou preparação de teste que restaurava sessão fictícia no reload; corrigida a preparação, rodada final 18/18 aprovada em 93,3 s, sem skips. Mock de interface não prova gravação HTTP real. Revisão administrativa adicionada depois desse build é trabalho separado em verificação, com migração ainda local. [Tarefa única e próxima ação](../PROGRESS.md).


30/11/2026 — O catálogo privado, revisão e publicação separada agora estão implementados. A seleção canônica do creator usa somente produtos publicados; retirada e versão antiga são filtradas no servidor. Estado atual, 40/40 testes e limites de homologação: [revisão e publicação](REVISAO-CATALOGO.md). Os estados acima são históricos.
