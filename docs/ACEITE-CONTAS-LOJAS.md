# Aceite de contas e lojas

30/11/2026 · **MVP-001: DONE. MVP-002: DONE.** Escopo fechado no [contrato](../MVP.md). Histórico e rodadas anteriores preservados no [progresso](PROGRESSO-DIDEROT.md).

| Critério | Evidência e resultado |
|---|---|
| Cadastro, confirmação e retorno | Conta criada pela UI, novo e-mail solicitado para retorno corrigido; usuária confirmou e abriu onboarding no domínio oficial. Agente observou três etapas, categoria Creator previamente escolhida, revisão, conclusão, painel e releitura após reload |
| Recuperação, login/logout e sessão | E-mail real recebido com /recuperar-acesso; senha redefinida pela usuária; novo login observado no painel pessoal, sessão após reload e logout confirmados. Retorno automático corrigido em 0e943b7, build e 4/4 testes dirigidos; deploy success |
| Perfis e onboarding | Novo creator persistiu nome/modalidades e painel após reload. Conta fictícia de descobertas salvou nome e interesses e releu no painel; marca salvou nome e releu perfil, preservando organização. Nomes fictícios originais restaurados. SQL revertido comprova isolamento e ausência de promoção administrativa por categoria/metadata |
| Foto/perfil/loja | Conta fictícia: upload real, recorte, confirmação de gravação, reload e foto no topo após publicar. Imagem ilustrativa retirada e apresentação original republicada após teste |
| Produto, coleção e post | Produto manual com upload real, coleção com associação e post com foto/associação salvos e relidos no domínio. Registros de homologação mantidos ocultos na conta fictícia |
| Publicação e rascunho | Publicação explícita confirmou releitura. Alteração privada de bio persistiu sem aparecer na vitrine. Após publicar, itens de teste ocultos não apareceram; conteúdo anterior permaneceu visível |
| Permissões e erro | Logout real: visitante abre vitrine e editor exige login. Fixture SQL com rollback comprova outro creator negado, propriedade de mídia, versões e recibos. Testes de interface comprovam preservação de campos, conflito, resposta perdida e erro de upload |
| Celular | Rodada conjunta de contratos 62/62 computador/celular; rodada final SHOP-07/18 4/4 em 20s. Navegação real 390px: rascunho salvo e relido, bio restaurada, recorte abriu e zoom/cancelamento funcionaram sem overflow. Não é teste em Safari físico |
| Compartilhar própria loja | Sessão real da dona exibiu Compartilhar loja; clique e colagem confirmaram endereço canônico. Contrato de outra conta mantém Explore minhas escolhas; 4/4 testes finais e publicação 1522db8 |
| Identidade e entrega | Favicon próprio publicado, HTTP 200 image/svg+xml. Busca sem Lovable no código/dependências. Build e check aprovados; novo HTML/CSS mobile no domínio retornam 200 |

MVP-001/002 estão concluídos dentro deste contrato. Isso não encerra MVP-003 a MVP-012 nem libera o MVP inteiro para lançamento. Não há promessa de equivalência integral à ShopMy. Rodadas simuladas, SQL revertido e navegação real continuam identificadas como provas distintas; nenhuma soma de resultados é apresentada como auditoria integral nova.

Versão da correção de recuperação: 0e943b707f94b281e0f2760c77cb828766768375. Favicon: c4d02f6e6559938495379c116735107140e7529d. Loja mobile e compartilhamento: 1522db8ae9c140858a87e6bbfdfa075c91ed4c71. Provas sem senhas, tokens, sessões ou dados privados nos documentos.
