# MVP-011 — Atendimento e moderação

`/ajuda` recebe chamados de contas autenticadas. A opção Atendimento recebe assunto e relato. Denúncia de conteúdo também pede um link ou referência. A conta acompanha o próprio protocolo, o estado e as respostas. A interface abre pelo rodapé, em Atendimento.

`/admin/atendimento` é a fila para administradores gerais habilitados. A triagem move o chamado de Aberto para Em análise. A operação decide entre Resolvido e Encerrado sem ação e escreve uma resposta para o solicitante. O motivo e o identificador do operador ficam restritos à operação e são preservados no histórico. Quando a análise exigir uma mudança na plataforma, a operação a executa na ferramenta apropriada e registra o resultado no chamado.

O banco limita a abertura a dez chamados por conta por hora e mantém apenas a abertura original quando o cliente repete a mesma solicitação. O controle de revisão evita gravar uma decisão desatualizada em cima de outra. O atendimento acontece no painel, sem disparo de e-mail nem integração com serviço externo.

O [teste SQL](../supabase/tests/support-and-moderation.sql) passou com dados sintéticos e rollback. Exercitou abertura, limite, persistência, triagem, idempotência, encerramento, restrição por conta e privacidade do histórico. A homologação com as contas demo e administrativa no preview está pendente.
