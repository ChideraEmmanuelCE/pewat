-- Pewat standalone core schema. This migration intentionally precedes the
-- learning-workflow migrations that extend these base tables.
create extension if not exists pgcrypto;
create schema if not exists private;

do $$ begin create type public.account_role as enum ('student','teacher','operations'); exception when duplicate_object then null; end $$;
do $$ begin create type public.assignment_status as enum ('active','completed','cancelled'); exception when duplicate_object then null; end $$;
do $$ begin create type public.enrolment_status as enum ('pending_payment','active','cancelled','refunded'); exception when duplicate_object then null; end $$;
do $$ begin create type public.payment_status as enum ('initialized','success','failed','refunded'); exception when duplicate_object then null; end $$;
do $$ begin create type public.teacher_status as enum ('pending','approved','suspended'); exception when duplicate_object then null; end $$;

create table public.profiles (
 id uuid primary key references auth.users(id) on delete cascade,
 full_name text not null default '', email text not null default '', phone text, avatar_url text,
 role public.account_role not null default 'student', is_active boolean not null default true,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table public.student_profiles (
 user_id uuid primary key references public.profiles(id) on delete cascade,
 date_of_birth date, age_at_registration smallint check(age_at_registration between 5 and 16),
 guardian_name text, guardian_email text, guardian_phone text, school_name text, notes text,
 created_at timestamptz not null default now()
);
create table public.teacher_profiles (
 user_id uuid primary key references public.profiles(id) on delete cascade,
 bio text, qualifications text, subjects text[] not null default '{}',
 student_capacity integer not null default 10 check(student_capacity between 1 and 100),
 status public.teacher_status not null default 'pending', reviewed_at timestamptz,
 reviewed_by uuid references public.profiles(id) on delete set null, created_at timestamptz not null default now()
);
create table public.subjects (
 id uuid primary key default gen_random_uuid(), name text not null unique, description text,
 is_active boolean not null default true, sort_order integer not null default 0, created_at timestamptz not null default now()
);
create table public.lessons (
 id uuid primary key default gen_random_uuid(), subject_id uuid not null references public.subjects(id),
 title text not null, description text, content text, video_url text,
 age_min smallint not null default 5 check(age_min between 5 and 16),
 age_max smallint not null default 16 check(age_max between 5 and 16),
 is_published boolean not null default false, created_by uuid references public.profiles(id) on delete set null,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table public.enrolments (
 id uuid primary key default gen_random_uuid(), student_id uuid not null references public.profiles(id) on delete cascade,
 status public.enrolment_status not null default 'pending_payment',
 amount_kobo integer not null default 500000 check(amount_kobo >= 0),
 currency text not null default 'NGN' check(currency='NGN'), activated_at timestamptz,
 created_at timestamptz not null default now()
);
create table public.payments (
 id uuid primary key default gen_random_uuid(), enrolment_id uuid not null references public.enrolments(id) on delete cascade,
 student_id uuid not null references public.profiles(id) on delete cascade, provider text not null default 'paystack',
 reference text not null unique, amount_kobo integer not null check(amount_kobo > 0),
 currency text not null default 'NGN' check(currency='NGN'),
 status public.payment_status not null default 'initialized', provider_transaction_id text,
 paid_at timestamptz, raw_response jsonb, created_at timestamptz not null default now()
);
create table public.assignments (
 id uuid primary key default gen_random_uuid(), student_id uuid not null references public.profiles(id) on delete cascade,
 teacher_id uuid references public.profiles(id) on delete set null, subject_id uuid not null references public.subjects(id),
 status public.assignment_status not null default 'active', assigned_at timestamptz not null default now(),
 completed_at timestamptz, assigned_by uuid references public.profiles(id) on delete set null
);
create table public.attendance (
 id uuid primary key default gen_random_uuid(), assignment_id uuid not null references public.assignments(id) on delete cascade,
 lesson_id uuid references public.lessons(id) on delete set null,
 student_id uuid not null references public.profiles(id) on delete cascade,
 teacher_id uuid not null references public.profiles(id) on delete cascade,
 attended_on date not null default current_date, status text not null, notes text,
 recorded_at timestamptz not null default now()
);
create table public.notifications (
 id uuid primary key default gen_random_uuid(), user_id uuid not null references public.profiles(id) on delete cascade,
 title text not null, message text not null, category text not null default 'general',
 is_read boolean not null default false, created_at timestamptz not null default now()
);
create table public.questions (
 id uuid primary key default gen_random_uuid(), student_id uuid not null references public.profiles(id) on delete cascade,
 subject_id uuid not null references public.subjects(id), lesson_id uuid references public.lessons(id) on delete set null,
 topic text not null, question text not null, answer text, answered_by uuid references public.profiles(id) on delete set null,
 answered_at timestamptz, created_at timestamptz not null default now()
);
create table public.operations_audit_log (
 id uuid primary key default gen_random_uuid(), actor_id uuid references public.profiles(id) on delete set null,
 action text not null, target_type text not null, target_id uuid, reason text, created_at timestamptz not null default now()
);

create or replace function private.is_operations()
returns boolean language sql stable security definer set search_path=''
as $$ select exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='operations' and p.is_active); $$;
revoke all on function private.is_operations() from public, anon, authenticated;
grant usage on schema private to authenticated;
grant execute on function private.is_operations() to authenticated;

create index profiles_role_idx on public.profiles(role);
create index assignments_student_idx on public.assignments(student_id);
create index assignments_teacher_idx on public.assignments(teacher_id);
create index questions_student_created_idx on public.questions(student_id,created_at desc);
create index notifications_user_created_idx on public.notifications(user_id,created_at desc);
create index payments_student_idx on public.payments(student_id,created_at desc);

alter table public.profiles enable row level security;
alter table public.student_profiles enable row level security;
alter table public.teacher_profiles enable row level security;
alter table public.subjects enable row level security;
alter table public.lessons enable row level security;
alter table public.enrolments enable row level security;
alter table public.payments enable row level security;
alter table public.assignments enable row level security;
alter table public.attendance enable row level security;
alter table public.notifications enable row level security;
alter table public.questions enable row level security;
alter table public.operations_audit_log enable row level security;
revoke all on all tables in schema public from anon, authenticated;
grant all on all tables in schema public to service_role;
grant usage, select on all sequences in schema public to service_role;

insert into public.subjects(name,description,sort_order) values
 ('Mathematics','Build confidence in numbers, reasoning and problem solving.',1),
 ('English Language','Develop reading, writing, grammar and communication skills.',2)
on conflict(name) do update set is_active=true,description=excluded.description,sort_order=excluded.sort_order;
