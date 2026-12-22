import {expect,test} from '@playwright/test';

test('CMP-PUB-01 publicação, pausa, retomada e encerramento consultam a versão confirmada',async({page})=>{
  await page.route("**/rest/v1/rpc/campaign_review_states",r=>r.fulfill({json:{}}));
  const userId='11111111-1111-4111-8111-111111111111';
  const campaignId='22222222-2222-4222-8222-222222222222';
  const user={id:userId,aud:'authenticated',role:'authenticated',email:'fixture@example.invalid',app_metadata:{},user_metadata:{},created_at:'2026-11-01T00:00:00Z'};
  const exp=Math.floor(Date.now()/1000)+3600;
  const accessToken=[{alg:'HS256',typ:'JWT'},{sub:userId,role:'authenticated',aud:'authenticated',exp},'test-only'].map(part=>Buffer.from(typeof part==='string'?part:JSON.stringify(part)).toString('base64url')).join('.');
  await page.addInitScript(session=>localStorage.setItem('sb-mbxpwrgfujnjonyxzvfw-auth-token',JSON.stringify(session)),{
    access_token:accessToken,refresh_token:'test-refresh',expires_in:3600,expires_at:exp,token_type:'bearer',user,
  });
  let state='draft',version=0;
  const snapshot={
    id:campaignId,title:'Campanha de teste',brand:'Marca de teste',campaign_type:'ugc',category:'Beleza',
    description:'Briefing de homologação',objective:'Demonstrar o fluxo',starts_on:'2027-01-20',ends_on:'2027-02-03',
    application_deadline:'2027-01-10',
    slots:[{modality:'ugc',quantity:2,requirements:{languages:'Português'},deliverables:{videos:2},
      rights:{organic:true,channels:'Instagram',territory:'Brasil',duration_months:3},
      compensation:{production_fee_cents:30000,payment_terms:'30 dias após aprovação'}}],
  };
  await page.route('https://*.supabase.co/**',async route=>{
    const url=route.request().url();
    if(url.includes('/auth/v1/user'))return route.fulfill({json:user});
    if(url.includes('/account_profiles'))return route.fulfill({json:{user_id:userId,account_type:'shopper',display_name:'Teste',city:'',interests:[],onboarding_completed:true}});
    if(url.includes('/profile_photos'))return route.fulfill({json:null});
    if(url.includes('/rpc/read_campaign_admin')){
      return route.fulfill({json:route.request().postDataJSON().p_id
        ?{snapshot,state,draft_revision:1,version,published_revision:version?1:null,errors:[]}
        :[{id:campaignId,title:snapshot.title,brand:snapshot.brand,state}]});
    }
    if(url.includes('/rpc/set_campaign_publication')){
      const payload=route.request().postDataJSON();
      expect(payload).toMatchObject({p_id:campaignId,p_version:version,p_draft_revision:1,p_reason:'Motivo da homologação'});
      state=({publish:'published',pause:'paused',resume:'published',close:'closed'} as Record<string,string>)[payload.p_action];
      version++;
      return route.fulfill({json:{id:campaignId,state,version}});
    }
    return route.abort();
  });
  await page.goto('/admin/campanhas');
  await page.getByRole('button',{name:'Revisar Campanha de teste',exact:true}).click();
  await expect(page.getByRole('heading',{name:'UGC · 2 vagas',exact:true})).toBeVisible();
  await expect(page.getByText('Brasil',{exact:true})).toBeVisible();
  const reason=page.getByRole('textbox',{name:'Motivo da ação',exact:true});
  for(const [label,confirmed] of [
    ['Publicar campanha','Publicada'],['Pausar campanha','Pausada'],
    ['Retomar campanha','Publicada'],['Encerrar campanha','Encerrada'],
  ]){
    if(label==='Encerrar campanha')await page.getByRole('combobox',{name:'Ação',exact:true}).selectOption('close');
    const button=page.getByRole('button',{name:label,exact:true});
    await expect(button).toBeDisabled();
    await reason.fill('Motivo da homologação');
    await button.click();
    await expect(page.getByRole('status')).toHaveText('Estado confirmado: '+confirmed+'.');
  }
  await expect(reason).toHaveCount(0);
  await expect(page.getByRole('link',{name:'Ver página da campanha'})).toHaveAttribute('href','/campanhas/'+campaignId);
  expect(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth)).toBe(true);
});
