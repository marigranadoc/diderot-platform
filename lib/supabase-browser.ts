'use client';
import {createClient, type SupabaseClient} from '@supabase/supabase-js';
let client: SupabaseClient | undefined;
export function getBrowserClient() {
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const key = process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY;
  if (!url || !key) return null;
  client ??= createClient(url, key);
  return client;
}

export async function verifiedAccountClient(userId:string){
  const db=getBrowserClient();
  if(!db)throw Error();
  const identity=await db.auth.getUser();
  if(identity.error||identity.data.user?.id!==userId)throw {code:'42501'};
  return db;
}
