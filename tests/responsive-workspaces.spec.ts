import { test, expect } from '@playwright/test';

for (const role of ['shopper', 'creator', 'brand', 'admin'] as const) {
  test('Painel responsivo · ' + role, async ({ page }, info) => {
    const id = '11111111-1111-4111-8111-111111111111',
      org = '22222222-2222-4222-8222-222222222222';
    const user = {
      id,
      aud: 'authenticated',
      role: 'authenticated',
      email: 'qa@example.invalid',
      app_metadata: {},
      user_metadata: {},
      created_at: new Date().toISOString(),
    };
    const exp = Math.floor(Date.now() / 1000) + 3600;
    const access_token = [
      { alg: 'HS256', typ: 'JWT' },
      { sub: id, role: 'authenticated', aud: 'authenticated', exp },
      'test-only',
    ]
      .map((x) => Buffer.from(typeof x === 'string' ? x : JSON.stringify(x)).toString('base64url'))
      .join('.');
    await page.addInitScript(
      (v) => localStorage.setItem('sb-mbxpwrgfujnjonyxzvfw-auth-token', JSON.stringify(v)),
      { access_token, refresh_token: 'test-only', expires_at: exp, expires_in: 3600, token_type: 'bearer', user },
    );
    await page.route('**/auth/v1/user', (r) => r.fulfill({ json: user }));
    await page.route('**/rest/v1/**', (r) => {
      const name = new URL(r.request().url()).pathname.split('/').pop()!;
      const map: Record<string, unknown> = {
        account_profiles: {
          user_id: id,
          account_type: role === 'admin' ? 'shopper' : role,
          display_name: 'Ana Martins',
          interests: ['Moda'],
          onboarding_completed: true,
        },
        organization_members: [{ organization_id: org, role: 'owner' }],
        organizations: r.request().url().includes('id=eq.')
          ? { id: org }
          : [{ id: org, owner_user_id: id, name: 'Ateliê Aurora', website: '', description: '' }],
        creator_profiles: { professional_name: 'Ana Martins' },
        profile_photos: null,
        creator_shops: null,
        can_review_catalog: true,
      };
      if (r.request().method() === 'HEAD')
        return r.fulfill({
          headers: { 'content-range': '0-1/2', 'access-control-expose-headers': 'content-range' },
          body: '',
        });
      return r.fulfill({ json: name in map ? map[name] : [] });
    });
    const [path, ready] = {
      shopper: ['/painel/shopper', 'Minhas coleções'],
      creator: ['/painel/criador', 'Explorar oportunidades'],
      brand: ['/painel/marca/campanhas/nova', 'Título da campanha'],
      admin: ['/admin', 'Estado da revisão'],
    }[role];
    await page.goto(path);
    await expect(page.locator('main')).toContainText(ready);
    for (const width of info.project.name === 'celular' ? [320, 360, 390, 430] : [768, 1024, 1440]) {
      await page.setViewportSize({ width, height: 850 });
      await expect
        .poll(() => page.evaluate(() => document.documentElement.scrollWidth - innerWidth), {
          timeout: 1800,
          message: role + ' ' + width,
        })
        .toBeLessThanOrEqual(0);
      if (role !== 'admin' && width < 768) await expect(page.locator('.ux-mobile-nav')).toBeVisible();
    }
    if (role === 'shopper') {
      await page.getByText(/Minhas coleções/).click();
      await page.getByLabel('Nome da coleção').fill('Verão');
      await page.getByRole('button', { name: 'Criar coleção' }).click();
      await page.getByText('Escolher produtos').click();
      await page.getByRole('checkbox', { name: 'Bolsa Oliva' }).check();
      await page.reload();
      await page.getByText(/Minhas coleções/).click();
      await expect(page.getByRole('button', { name: 'Verão (1)' })).toBeVisible();
    }
  });
}
