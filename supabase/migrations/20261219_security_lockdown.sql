-- ============================================================
-- KPII 홈페이지 보안 조치 (2026-12-19)
-- Supabase 대시보드 > SQL Editor 에 통째로 붙여넣고 실행하세요.
--
-- 하는 일
--  1) 관리자 비밀번호가 들어 있던 admin_settings 테이블 삭제
--  2) 관리자 목록 테이블(admins)과 is_admin() 함수 생성
--  3) 모든 테이블에서 기존 정책을 지우고 새 정책 적용
--     - 누구나: 사이트 콘텐츠 읽기, 문의 접수(insert)만
--     - 관리자(admins에 등록된 로그인 계정)만: 쓰기·수정·삭제, 문의 열람
--  4) Storage(images 버킷): 누구나 읽기, 관리자만 업로드·수정·삭제
--
-- 실행 후 할 일 (README의 "관리자 계정" 참고)
--  - Authentication > Users 에서 관리자 계정 생성
--  - 아래 맨 끝 INSERT 문으로 그 계정을 admins 에 등록
--  - Authentication > Sign In / Providers 에서 "Allow new users to sign up" 끄기
-- ============================================================

begin;

-- 1) 노출된 비밀번호 저장소 제거
drop table if exists public.admin_settings cascade;

-- 2) 관리자 목록
create table if not exists public.admins (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (select 1 from public.admins where user_id = auth.uid());
$$;

revoke all on function public.is_admin() from public;
grant execute on function public.is_admin() to anon, authenticated;

-- 3) 기존 정책 전부 제거 (예전 "누구나 쓰기 허용" 정책이 남아 있으면 새 정책과 OR로 합쳐져 무력화되므로)
do $$
declare r record;
begin
  for r in
    select schemaname, tablename, policyname
    from pg_policies
    where schemaname = 'public'
      and tablename in ('admins','bbs_entries','inquiries','settings',
                        'rolling_images','member_profiles','member_companies')
  loop
    execute format('drop policy if exists %I on %I.%I', r.policyname, r.schemaname, r.tablename);
  end loop;
end $$;

-- admins: 관리자 본인만 조회, 변경은 SQL Editor(서비스 권한)에서만
alter table public.admins enable row level security;
create policy admins_select_self on public.admins
  for select to authenticated using (user_id = auth.uid());

-- 공개 콘텐츠 테이블: 읽기는 모두, 쓰기는 관리자
do $$
declare t text;
begin
  foreach t in array array['bbs_entries','settings','rolling_images','member_profiles','member_companies']
  loop
    if to_regclass('public.' || t) is not null then
      execute format('alter table public.%I enable row level security', t);
      execute format('create policy %I on public.%I for select to anon, authenticated using (true)', t || '_read_all', t);
      execute format('create policy %I on public.%I for insert to authenticated with check (public.is_admin())', t || '_admin_insert', t);
      execute format('create policy %I on public.%I for update to authenticated using (public.is_admin()) with check (public.is_admin())', t || '_admin_update', t);
      execute format('create policy %I on public.%I for delete to authenticated using (public.is_admin())', t || '_admin_delete', t);
    end if;
  end loop;
end $$;

-- 문의: 누구나 접수만, 열람·수정·삭제는 관리자
alter table public.inquiries enable row level security;
create policy inquiries_public_insert on public.inquiries
  for insert to anon, authenticated with check (status = 'new');
create policy inquiries_admin_select on public.inquiries
  for select to authenticated using (public.is_admin());
create policy inquiries_admin_update on public.inquiries
  for update to authenticated using (public.is_admin()) with check (public.is_admin());
create policy inquiries_admin_delete on public.inquiries
  for delete to authenticated using (public.is_admin());

-- 4) Storage: images 버킷 정책 재설정
--    (이 Supabase 프로젝트는 홈페이지 전용이므로 storage.objects 의 기존 정책을 모두 지웁니다)
do $$
declare r record;
begin
  for r in select policyname from pg_policies where schemaname = 'storage' and tablename = 'objects'
  loop
    execute format('drop policy if exists %I on storage.objects', r.policyname);
  end loop;
end $$;

create policy images_public_read on storage.objects
  for select to anon, authenticated using (bucket_id = 'images');
create policy images_admin_insert on storage.objects
  for insert to authenticated with check (bucket_id = 'images' and public.is_admin());
create policy images_admin_update on storage.objects
  for update to authenticated using (bucket_id = 'images' and public.is_admin())
  with check (bucket_id = 'images' and public.is_admin());
create policy images_admin_delete on storage.objects
  for delete to authenticated using (bucket_id = 'images' and public.is_admin());

commit;

-- ------------------------------------------------------------
-- 관리자 등록: Authentication > Users 에서 계정을 만든 뒤,
-- 아래 이메일을 바꿔서 한 번 실행하세요.
-- ------------------------------------------------------------
-- insert into public.admins (user_id)
-- select id from auth.users where email = '관리자이메일@example.com';
