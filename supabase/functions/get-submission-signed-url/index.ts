import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

Deno.serve(async (request) => {
  if (request.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  try {
    const authorization = request.headers.get('Authorization');
    if (!authorization?.startsWith('Bearer ')) {
      return json({ error: 'يلزم تسجيل الدخول لفتح الملف' }, 401);
    }
    const idToken = authorization.slice('Bearer '.length);
    // Verify the Firebase token with Identity Toolkit before trusting its UID.
    const identityResponse = await fetch(
      'https://identitytoolkit.googleapis.com/v1/accounts:lookup?key=AIzaSyAYJRDLk7KiHu0XkWu2_-CRPVbINtfV-aE',
      {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ idToken }),
      },
    );
    if (!identityResponse.ok) {
      return json({ error: 'جلسة Firebase غير صالحة' }, 401);
    }
    const identity = await identityResponse.json();
    const uid = typeof identity?.users?.[0]?.localId === 'string'
      ? identity.users[0].localId
      : '';
    if (!uid) return json({ error: 'جلسة Firebase غير صالحة' }, 401);

    const body = await request.json();
    const storagePath = typeof body?.storagePath === 'string'
      ? body.storagePath.trim()
      : '';
    const segments = storagePath.split('/');
    if (
      !storagePath || storagePath.startsWith('/') || storagePath.includes('\\') ||
      segments.length < 3 ||
      segments.some((part: string) => !part || part === '.' || part === '..')
    ) {
      return json({ error: 'مسار الملف غير صالح' }, 400);
    }

    // Ask Firestore for the signed-in user's own profile using their Firebase token.
    const profileUrl = `https://firestore.googleapis.com/v1/projects/tamer-academy/databases/(default)/documents/users/${encodeURIComponent(uid)}`;
    const profileResponse = await fetch(profileUrl, {
      headers: { Authorization: authorization },
    });
    if (!profileResponse.ok) {
      return json({ error: 'تعذر التحقق من حساب المستخدم في Firebase' }, 403);
    }
    const profile = await profileResponse.json();
    const role = profile?.fields?.role?.stringValue;
    const isAdmin = role === 'admin';
    const firstFolder = segments[0];
    const isOwner = firstFolder === uid || firstFolder.endsWith(`_${uid}`);
    if (!isAdmin && !isOwner) {
      return json({ error: 'لا تملك صلاحية فتح هذا الملف' }, 403);
    }

    const supabaseUrl = Deno.env.get('SUPABASE_URL');
    const serviceKey = Deno.env.get('SUBMISSIONS_SIGNING_SECRET');
    if (!supabaseUrl || !serviceKey) {
      return json({ error: 'إعداد خدمة التخزين غير مكتمل' }, 500);
    }
    const supabase = createClient(supabaseUrl, serviceKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data, error } = await supabase.storage
      .from('submissions')
      .createSignedUrl(storagePath, 300);
    if (error || !data?.signedUrl) {
      console.error('Could not sign submission object:', error?.message);
      return json({ error: 'لم يتم العثور على الملف المرفق في Supabase' }, 404);
    }
    return json({ url: data.signedUrl }, 200);
  } catch (error) {
    console.error('Submission signing failed:', error);
    return json({ error: 'تعذر إنشاء رابط مؤقت للملف' }, 500);
  }
});

function json(body: unknown, status: number): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  });
}
