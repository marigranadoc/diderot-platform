import {createClient} from '@supabase/supabase-js';
import {httpsUrl} from '../../../../lib/creator-shop';

export const dynamic = 'force-dynamic';

const shopSlug = /^[a-z0-9][a-z0-9-]{1,48}[a-z0-9]$/;
const itemId = /^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/;
const headers = {'Cache-Control': 'no-store', 'Referrer-Policy': 'no-referrer'};

function message(body: string, status: number) {
  return new Response(body, {status, headers});
}

export function HEAD() {
  return new Response(null, {status: 204, headers});
}

export async function GET(request: Request, {params}: {params: Promise<{loja: string; item: string}>}) {
  const purpose = request.headers.get('sec-purpose') ?? request.headers.get('purpose') ?? '';
  const mode = request.headers.get('sec-fetch-mode');
  if (/prefetch|prerender/i.test(purpose) || (mode && mode !== 'navigate')) {
    return new Response(null, {status: 204, headers});
  }

  const {loja, item} = await params;
  if (!shopSlug.test(loja) || !itemId.test(item)) {
    return message('Esta recomendação não está disponível.', 404);
  }

  const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const key = process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY;
  if (!url || !key) return message('Não foi possível abrir a recomendação. Tente novamente.', 503);

  try {
    const db = createClient(url, key, {
      auth: {persistSession: false, autoRefreshToken: false},
      global: {fetch: (input, init) => fetch(input, {...init, cache: 'no-store', signal: AbortSignal.timeout(5000)})},
    });
    const result = await db.rpc('record_affiliate_click', {p_shop_slug: loja, p_item_id: item});
    if (result.error) {
      console.error('affiliate_click_failed', result.error.code);
      return message('Não foi possível abrir a recomendação. Tente novamente.', 503);
    }
    if (typeof result.data !== 'string' || !httpsUrl(result.data)) {
      return message('Esta recomendação não está disponível.', 404);
    }
    return new Response(null, {
      status: 302,
      headers: {...headers, Location: new URL(result.data).href},
    });
  } catch {
    console.error('affiliate_click_unavailable');
    return message('Não foi possível abrir a recomendação. Tente novamente.', 503);
  }
}
