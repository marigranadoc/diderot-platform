import { test, expect } from '@playwright/test';
test('Jornadas: detalhe, favoritos, preço e marca', async ({ page }) => {
  await page.goto('/produto/bolsa-oliva');
  await expect(page.getByText(/Compra indisponível/)).toBeVisible();
  await page.getByRole('button', { name: 'Salvar nos favoritos' }).click();
  await page.reload();
  await expect(page.getByRole('button', { name: 'Remover dos favoritos' })).toBeVisible();
  await page.goto('/criador#catalogo');
  await page.getByText('Mais filtros', { exact: true }).click();
  await page.getByLabel('Só favoritos').check();
  await expect(page.locator('.product-grid article')).toHaveCount(1);
  await page.getByLabel('Até R$').fill('100');
  await expect(page.getByText('Nenhuma descoberta por aqui.')).toBeVisible();
  await page.getByRole('button', { name: 'Limpar filtros' }).click();
  await expect(page.locator('.product-grid article')).toHaveCount(8);
});
test('Jornadas: vitrine pública e busca', async ({ page }) => {
  await page.route('**/rest/v1/rpc/discover_shops', (r) =>
    r.fulfill({
      json: r.request().postDataJSON().p_search
        ? []
        : [
            {
              slug: 'loja-teste',
              name: 'Loja teste',
              categories: ['Moda'],
              products: 2,
              bio: 'Seleção',
              avatar: null,
            },
          ],
    }),
  );
  await page.goto('/creators');
  await expect(page.locator('.dd-directory a')).toHaveAttribute('href', '/loja/loja-teste');
  await page.getByRole('searchbox').fill('outro');
  await expect(page.getByText(/Nenhuma loja/)).toBeVisible();
});

test('Jornadas: larguras da vitrine e do produto', async ({ page }, info) => {
  for (const width of info.project.name === 'celular' ? [320, 360, 390, 430] : [768, 1024, 1440]) {
    await page.setViewportSize({ width, height: 850 });
    for (const path of ['/criador#catalogo', '/produto/bolsa-oliva', '/demo']) {
      await page.goto(path);
      await expect(page.locator('main')).toBeVisible();
      expect(
        await page.evaluate(() => document.documentElement.scrollWidth - innerWidth),
        path + ' ' + width,
      ).toBeLessThanOrEqual(0);
    }
  }
});
