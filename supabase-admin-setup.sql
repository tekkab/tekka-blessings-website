-- Tekka Blessings website admin: run in Supabase SQL Editor.
-- Uses the existing public.admin_roles(user_id, email, role) table.
create or replace function public.is_tekka_site_admin()
returns boolean language sql stable security definer set search_path = public
as $$
  select exists (
    select 1 from public.admin_roles
    where user_id = auth.uid() and role in ('super_admin','admin')
  );
$$;
grant execute on function public.is_tekka_site_admin() to authenticated;

create table if not exists public.songs (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  description text,
  audio_url text,
  youtube_url text,
  status text not null default 'draft' check (status in ('draft','published')),
  created_at timestamptz not null default now()
);
create table if not exists public.blog_posts (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  excerpt text,
  body text,
  status text not null default 'draft' check (status in ('draft','published')),
  created_at timestamptz not null default now()
);
create table if not exists public.contact_enquiries (
  id uuid primary key default gen_random_uuid(),
  name text,
  email text,
  category text,
  message text,
  created_at timestamptz not null default now()
);

alter table public.songs enable row level security;
alter table public.blog_posts enable row level security;
alter table public.contact_enquiries enable row level security;

drop policy if exists "Public can read published songs" on public.songs;
create policy "Public can read published songs" on public.songs for select using (status = 'published');
drop policy if exists "Admins manage songs" on public.songs;
create policy "Admins manage songs" on public.songs for all to authenticated using (public.is_tekka_site_admin()) with check (public.is_tekka_site_admin());

drop policy if exists "Public can read published posts" on public.blog_posts;
create policy "Public can read published posts" on public.blog_posts for select using (status = 'published');
drop policy if exists "Admins manage posts" on public.blog_posts;
create policy "Admins manage posts" on public.blog_posts for all to authenticated using (public.is_tekka_site_admin()) with check (public.is_tekka_site_admin());

drop policy if exists "Admins read enquiries" on public.contact_enquiries;
create policy "Admins read enquiries" on public.contact_enquiries for select to authenticated using (public.is_tekka_site_admin());
drop policy if exists "Public submit enquiries" on public.contact_enquiries;
create policy "Public submit enquiries" on public.contact_enquiries for insert to anon, authenticated with check (true);

insert into storage.buckets (id, name, public) values ('site-media','site-media',true)
on conflict (id) do nothing;
drop policy if exists "Public view site media" on storage.objects;
create policy "Public view site media" on storage.objects for select using (bucket_id = 'site-media');
drop policy if exists "Admins upload site media" on storage.objects;
create policy "Admins upload site media" on storage.objects for insert to authenticated with check (bucket_id = 'site-media' and public.is_tekka_site_admin());
drop policy if exists "Admins update site media" on storage.objects;
create policy "Admins update site media" on storage.objects for update to authenticated using (bucket_id = 'site-media' and public.is_tekka_site_admin()) with check (bucket_id = 'site-media' and public.is_tekka_site_admin());
drop policy if exists "Admins delete site media" on storage.objects;
create policy "Admins delete site media" on storage.objects for delete to authenticated using (bucket_id = 'site-media' and public.is_tekka_site_admin());

-- Ensure the known administrator's role remains assigned in admin_roles.
-- Existing user_id must match the auth.users record; do not insert a guessed UUID.
