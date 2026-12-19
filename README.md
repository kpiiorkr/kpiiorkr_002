# 한국프로세스혁신협회 홈페이지 (kpii.or.kr)

React + Vite + TypeScript 사이트입니다. 데이터는 Supabase, 호스팅은 **GitHub Pages** 입니다.

## 수정·배포 방법 (GitHub에서 모두 처리)

1. GitHub에서 파일을 열고 연필 아이콘으로 수정합니다.
2. 저장할 때 **"Create a new branch … and start a pull request"** 를 선택합니다.
3. PR 화면에서 `Build & Deploy` 검사가 초록색(통과)인지 확인합니다.
4. **Merge** 하면 1~2분 뒤 kpii.or.kr 에 자동 반영됩니다. (Actions 탭에서 진행 상황 확인)
5. 문제가 생기면 PR 화면의 **Revert** 버튼으로 되돌린 뒤 다시 Merge 하면 이전 상태로 배포됩니다.

공지·배너·회원 정보 같은 **콘텐츠는 코드 수정 없이** 사이트의 Admin Login 후 관리자 화면에서 바꿉니다.

## 관리자 계정

관리자 로그인은 Supabase Auth(이메일 + 비밀번호)를 사용합니다.

1. Supabase 대시보드 > Authentication > Users > **Add user** 로 계정 생성
2. SQL Editor 에서 실행:
   ```sql
   insert into public.admins (user_id)
   select id from auth.users where email = '관리자이메일';
   ```
3. Authentication > Sign In / Providers 에서 **Allow new users to sign up** 을 끕니다.

관리자 해제는 `delete from public.admins where user_id = ...` 입니다.

## 데이터베이스 보안

`supabase/migrations/` 의 SQL 이 DB 보안 정책(RLS)입니다. 누구나 읽기와 문의 접수만 가능하고, 쓰기는 `admins` 에 등록된 계정만 가능합니다.

## 로컬 실행 (개발자용)

```bash
npm ci
npm run dev     # http://localhost:3000
npm run build   # dist/ 생성
```
