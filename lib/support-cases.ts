export const supportKinds = { support: 'Atendimento', report: 'Denúncia de conteúdo' } as const;
export const supportStates = {
  open: 'Aberto', review: 'Em análise', resolved: 'Resolvido', dismissed: 'Encerrado sem ação',
} as const;
export type SupportKind = keyof typeof supportKinds;
export type SupportState = keyof typeof supportStates;
export type SupportSummary = {
  id: string; kind: SupportKind; subject: string; state: SupportState; updated_at: string;
};
export type SupportCase = SupportSummary & {
  revision: number; message: string; context: string | null; created_at: string;
  history: {
    revision: number; state: SupportState; reply: string | null; created_at: string; note?: string; actor_id?: string;
  }[];
};
export const supportPageSize = 20;

export function supportError(error: unknown, operator: boolean) {
  const code = (error as { code?: string } | null)?.code;
  if (code === '42501') return operator
    ? 'Sua conta não tem permissão para atender e moderar chamados.'
    : 'Entre de novo para acessar seus chamados.';
  if (code === '40001') return 'O chamado mudou. Atualize a página antes de tentar novamente.';
  if (code === '22023') return 'Confira os campos obrigatórios e o estado atual do chamado.';
  if (code === 'P0003') return 'Você atingiu o limite de envios nesta hora. Tente novamente mais tarde.';
  return 'Não foi possível concluir a operação. Tente novamente.';
}
