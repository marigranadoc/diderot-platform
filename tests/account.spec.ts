import {test, expect} from '@playwright/test';

test('AUTH-01 acesso rejeitado apresenta erro sem simular login', async ({page}) => {
  await page.route('**/auth/v1/token?**', route=>route.fulfill({status:400,json:{error_code:'invalid_credentials',msg:'Invalid login credentials'}}));
  await page.goto('/conta');
  await page.getByLabel('E-mail',{exact:true}).fill('teste@example.invalid');
  await page.getByLabel('Senha',{exact:true}).fill('senha-invalida');
  await page.getByRole('button',{name:'Entrar',exact:true}).click();
  await expect(page.getByRole('main').getByRole('alert')).toContainText('Não foi possível entrar');
  await expect(page.getByRole('button',{name:'Sair da conta'})).toHaveCount(0);
  expect(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth)).toBe(true);
});

test('AUTH-02 contrato simulado: login, favorito, reload, remoção e logout', async ({page}) => {
  // Browser contract only. The real database test in supabase/tests/favorites.sql passed; see docs/PAINEL-CREATOR.md for evidence and limits.
  const id='11111111-1111-4111-8111-111111111111';
  const user={id,aud:'authenticated',role:'authenticated',email:'teste@example.invalid',app_metadata:{},user_metadata:{},created_at:new Date().toISOString()};
  const exp=Math.floor(Date.now()/1000)+3600;
  const token=[{alg:'HS256',typ:'JWT'},{sub:id,role:'authenticated',aud:'authenticated',exp},'test-only'].map(part=>Buffer.from(typeof part==='string'?part:JSON.stringify(part)).toString('base64url')).join('.');
  let favorites: {product_slug:string}[]=[];
  const shopKey = 'shop:clara-demonstracao:12345678-1234-4123-8123-123456789012';
  const shopItem = {shop_slug:'clara-demonstracao', item_id:shopKey.split(':')[2], name:'Produto fictício de creator', brand:'Marca fictícia', price_cents:1000};
  let shopFavorites: Array<typeof shopItem | (Omit<typeof shopItem, 'name' | 'brand' | 'price_cents'> & {name: null; brand: null; price_cents: null})> = [];
  let accountType = 'shopper';
  let failImport = true;
  let failWrite=false;
  await page.route('https://*.supabase.co/**',async route=>{
    const url=route.request().url();
    if(url.includes('/auth/v1/token')) return route.fulfill({json:{access_token:token,refresh_token:'test-refresh',expires_in:3600,expires_at:exp,token_type:'bearer',user}});
    if(url.includes('/auth/v1/user')) return route.fulfill({json:user});
    if(url.includes('/auth/v1/logout')) {expect(new URL(url).searchParams.get('scope')).toBe('local');return route.fulfill({status:204});}
    if(url.includes('/rest/v1/account_profiles'))return route.fulfill({json:{user_id:id,account_type:accountType,display_name:'Teste',city:'',interests:[],onboarding_completed:true}});
    if(url.includes('/rest/v1/profile_photos'))return route.fulfill({json:null});
    if(url.includes('/rest/v1/rpc/get_creator_shop_favorites')) return route.fulfill({json:shopFavorites});
    if(url.includes('/rest/v1/rpc/import_guest_favorites')) {
      if(failImport) return route.fulfill({status:503,json:{message:'Temporary import outage'}});
      expect(route.request().postDataJSON()).toEqual({p_user_id:id,p_keys:['bolsa-areia',shopKey]});
      favorites=[{product_slug:'bolsa-areia'}];
      shopFavorites=[shopItem];
      return route.fulfill({json:2});
    }
    if(url.includes('/rest/v1/creator_shop_favorites')&&route.request().method()==='DELETE') {
      shopFavorites=[];
      return route.fulfill({status:204});
    }
    if(url.includes('/rest/v1/favorites')) {
      const method=route.request().method();
      if(method==='GET') return route.fulfill({json:favorites});
      if(failWrite) return route.fulfill({status:503,json:{message:'Temporary test outage'}});
      if(method==='POST') {favorites=[{product_slug:route.request().postDataJSON().product_slug}];return route.fulfill({status:201,json:favorites});}
      if(method==='DELETE') {const removed=favorites;favorites=[];return route.fulfill({json:removed});}
    }
    return route.abort();
  });
  await page.goto('/criador');
  await page.getByRole('button',{name:'Salvar Bolsa Areia',exact:true}).click();
  await expect(page.getByText('1 favorito neste navegador',{exact:true})).toBeVisible();
  await page.goto('/conta');
  await page.getByLabel('E-mail',{exact:true}).fill('teste@example.invalid');
  await page.getByLabel('Senha',{exact:true}).fill('test-only-password');
  await page.getByRole('button',{name:'Entrar',exact:true}).click();
  await expect(page).toHaveURL(/painel\/shopper$/);await page.goto('/conta');
  await expect(page.getByRole('button',{name:'Sair da conta'})).toBeVisible();
  await page.getByRole('link',{name:'Explorar e salvar produtos'}).click();
  await expect(page.getByRole('button',{name:'Salvar Bolsa Areia',exact:true})).toBeVisible();
  expect(favorites).toEqual([]);
  await page.getByRole('button',{name:'Salvar Bolsa Oliva',exact:true}).click();
  await expect(page.getByText('1 favorito na sua conta',{exact:true})).toBeVisible();
  await page.reload();
  await expect(page.getByRole('button',{name:'Remover Bolsa Oliva',exact:true})).toBeVisible();
  failWrite=true;
  await page.getByRole('button',{name:'Remover Bolsa Oliva',exact:true}).click();
  await expect(page.getByRole('main').getByRole('alert')).toContainText('Não foi possível atualizar');
  await expect(page.getByRole('button',{name:'Remover Bolsa Oliva',exact:true})).toBeVisible();
  failWrite=false;
  await page.getByRole('button',{name:'Remover Bolsa Oliva',exact:true}).click();
  await expect(page.getByText('0 favoritos na sua conta',{exact:true})).toBeVisible();
  await page.reload();
  await expect(page.getByRole('button',{name:'Salvar Bolsa Oliva',exact:true})).toBeVisible();
  await page.goto('/conta');
  await page.getByRole('button',{name:'Sair da conta'}).click();
  await expect(page.getByRole('button',{name:'Entrar',exact:true})).toBeVisible();
  await page.goto('/criador');
  await expect(page.getByText('1 favorito neste navegador',{exact:true})).toBeVisible();
  await expect(page.getByRole('button',{name:'Remover Bolsa Areia',exact:true})).toBeVisible();
  await expect(page.getByRole('button',{name:'Salvar Bolsa Oliva',exact:true})).toBeVisible();
  expect(await page.evaluate(()=>JSON.parse(localStorage.getItem('diderot:guest-favorites:v1')!))).toEqual({version:1,slugs:['bolsa-areia']});

  await page.evaluate(key=>localStorage.setItem('diderot:guest-favorites:v1',JSON.stringify({version:1,slugs:['bolsa-areia',key]})),shopKey);
  await page.goto('/conta');
  await page.getByLabel('E-mail',{exact:true}).fill('teste@example.invalid');
  await page.getByLabel('Senha',{exact:true}).fill('test-only-password');
  await page.getByRole('button',{name:'Entrar',exact:true}).click();
  await expect(page).toHaveURL(/painel\/shopper$/);
  const importButton=page.getByRole('button',{name:'Importar favoritos deste navegador'});
  await importButton.click();
  await expect(page.getByRole('main').getByRole('alert')).toContainText('Não foi possível concluir a importação');
  expect(await page.evaluate(()=>JSON.parse(localStorage.getItem('diderot:guest-favorites:v1')!).slugs)).toEqual(['bolsa-areia',shopKey]);
  failImport=false;
  await importButton.click();
  await expect(page.getByRole('heading',{name:shopItem.name,exact:true})).toBeVisible();
  await expect(importButton).toHaveCount(0);
  await page.reload();
  await expect(page.getByRole('heading',{name:shopItem.name,exact:true})).toHaveCount(1);
  await expect(page.getByRole('heading',{name:'Bolsa Areia',exact:true})).toHaveCount(1);

  shopFavorites=[{...shopItem,name:null,brand:null,price_cents:null}];
  await page.reload();
  await expect(page.getByRole('heading',{name:'Produto indisponível',exact:true})).toBeVisible();
  await page.getByRole('button',{name:'Remover item indisponível dos favoritos'}).click();
  await expect(page.getByRole('heading',{name:'Produto indisponível',exact:true})).toHaveCount(0);

  accountType='creator';
  await page.goto('/conta');
  await page.getByRole('main').getByRole('link',{name:'Meus favoritos',exact:true}).click();
  await expect(page).toHaveURL(/conta\/favoritos$/);
  await expect(page.getByRole('heading',{name:'Meus favoritos',level:1})).toBeVisible();
  await expect(page.getByRole('heading',{name:'Bolsa Areia',exact:true})).toBeVisible();
  await expect(page.getByText('Este espaço ainda não está ativo na sua conta')).toHaveCount(0);
});


test('AUTH-03 e-mail não confirmado oferece reenvio direto sem simular entrada',async({page})=>{
 let sent:Record<string,unknown>|null=null;
 await page.route('**/auth/v1/token?**',route=>route.fulfill({status:400,json:{error_code:'email_not_confirmed',msg:'Email not confirmed'}}));
 await page.route('**/auth/v1/resend**',route=>{sent=route.request().postDataJSON();return route.fulfill({json:{}});});
 await page.goto('/conta');await page.getByLabel('E-mail',{exact:true}).fill('confirmar@example.invalid');await page.getByLabel('Senha',{exact:true}).fill('test-only-password');await page.getByRole('button',{name:'Entrar',exact:true}).click();
 await expect(page.getByRole('main').getByRole('alert')).toContainText('Confirme seu e-mail antes de entrar');
 await page.getByLabel('E-mail',{exact:true}).fill('outro@example.invalid');await page.getByRole('button',{name:'Reenviar confirmação',exact:true}).click();
 await expect(page.getByRole('main').getByRole('status')).toContainText('Solicitação de confirmação recebida');expect(sent).toMatchObject({type:'signup',email:'confirmar@example.invalid'});await expect(page).toHaveURL(/conta$/);await expect(page.getByRole('button',{name:'Sair da conta',exact:true})).toHaveCount(0);
});
