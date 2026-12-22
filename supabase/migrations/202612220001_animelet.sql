-- Apply once to the Anilet project. The unique index arbitrates simultaneous claims.
begin;
create table public.animelet_profiles (
  user_id uuid primary key default auth.uid() references auth.users(id) on delete cascade,
  username text not null,
  created_at timestamptz not null default now(),
  constraint valid_handle check (
    (username ~ '^[a-zA-Z0-9_]{3,24}$' and lower(username) not like 'guest%')
    or username = 'guest-' || user_id::text
  )
);
create unique index animelet_unique_name on public.animelet_profiles (lower(username));
alter table public.animelet_profiles enable row level security;
revoke all on public.animelet_profiles from anon, authenticated, public;
grant select,insert(username) on public.animelet_profiles to authenticated;
create policy read_self on public.animelet_profiles for select to authenticated using(user_id=auth.uid());
create policy claim_self on public.animelet_profiles for insert to authenticated with check (
  user_id=auth.uid() and
  case when coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
  then username='guest-' || auth.uid()::text
  else lower(username) not like 'guest%' end
);

-- Only the signed-in owner can read or advance their revision.
create table public.animelet_saves (
  user_id uuid primary key default auth.uid() references public.animelet_profiles(user_id) on delete cascade,
  body jsonb not null check(jsonb_typeof(body)='object'),
  revision bigint not null default 1,
  updated_at timestamptz not null default now()
);
alter table public.animelet_saves enable row level security;
revoke all on public.animelet_saves from anon,authenticated,public;
grant select,insert(body),update(body) on public.animelet_saves to authenticated;
create policy read_save on public.animelet_saves for select to authenticated using(user_id=auth.uid());
create policy insert_save on public.animelet_saves for insert to authenticated with check(user_id=auth.uid());
create policy change_save on public.animelet_saves for update to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());
create function public.animelet_bump() returns trigger language plpgsql set search_path='' as $$
begin
 new.revision=old.revision+1;
 new.updated_at=now();
 return new;
end; $$;
create trigger bump_revision before update on public.animelet_saves
for each row execute function public.animelet_bump();

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('animelet-journal','animelet-journal',false,8388608,array['image/jpeg']);
create policy animelet_read_photo on storage.objects for select to authenticated
using(bucket_id='animelet-journal' and split_part(name,'/',1)=auth.uid()::text);
create policy animelet_add_photo on storage.objects for insert to authenticated
with check(bucket_id='animelet-journal' and split_part(name,'/',1)=auth.uid()::text);
create policy animelet_remove_photo on storage.objects for delete to authenticated
using(bucket_id='animelet-journal' and split_part(name,'/',1)=auth.uid()::text);
commit;
