-- Private storage for student homework and exercise attachments.
-- Enable Firebase Auth as a Supabase Third-Party Auth provider first.
-- Firebase project ID: tamer-academy

insert into storage.buckets (
  id,
  name,
  public,
  file_size_limit,
  allowed_mime_types
)
values (
  'submissions',
  'submissions',
  false,
  10485760,
  array[
    'image/png', 'image/jpeg', 'image/webp', 'application/pdf',
    'text/plain', 'text/x-python', 'text/x-dart', 'application/javascript',
    'text/html', 'text/css', 'text/javascript', 'text/jsx', 'application/jsx',
    'application/json'
  ]
)
on conflict (id) do update set
  public = false,
  file_size_limit = 10485760,
  allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "Submission owner can upload" on storage.objects;
drop policy if exists "Submission owner or admin can read" on storage.objects;
drop policy if exists "Submission owner can delete" on storage.objects;

create policy "Submission owner can upload"
on storage.objects for insert to anon, authenticated
with check (
  bucket_id = 'submissions'
  and (storage.foldername(name))[1] = (auth.jwt() ->> 'sub')
  and auth.jwt() ->> 'iss' = 'https://securetoken.google.com/tamer-academy'
);

create policy "Submission owner or admin can read"
on storage.objects for select to anon, authenticated
using (
  bucket_id = 'submissions'
  and auth.jwt() ->> 'iss' = 'https://securetoken.google.com/tamer-academy'
  and (
    (storage.foldername(name))[1] = (auth.jwt() ->> 'sub')
    or auth.jwt() ->> 'app_role' = 'admin'
  )
);

create policy "Submission owner can delete"
on storage.objects for delete to anon, authenticated
using (
  bucket_id = 'submissions'
  and (storage.foldername(name))[1] = (auth.jwt() ->> 'sub')
  and auth.jwt() ->> 'iss' = 'https://securetoken.google.com/tamer-academy'
);
