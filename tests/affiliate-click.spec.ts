import {test, expect} from '@playwright/test';

test('AFF-01 click route rejects invalid item without honoring a supplied destination', async ({request})=>{
  const response=await request.get('/ir/clara-demonstracao/invalid?url=https://example.com/',{maxRedirects:0});
  expect(response.status()).toBe(404);
  expect(response.headers().location).toBeUndefined();
  expect(response.headers()['cache-control']).toBe('no-store');
});

test('AFF-02 prefetch and HEAD never use the click path', async ({request})=>{
  const path='/ir/clara-demonstracao/11111111-1111-4111-8111-111111111111';
  const prefetched=await request.get(path,{headers:{'sec-purpose':'prefetch;prerender'},maxRedirects:0});
  const head=await request.head(path,{maxRedirects:0});
  expect(prefetched.status()).toBe(204);
  expect(head.status()).toBe(204);
  expect(prefetched.headers().location).toBeUndefined();
  expect(head.headers().location).toBeUndefined();
});
