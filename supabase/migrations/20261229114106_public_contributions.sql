create table public.seven_threads_contributions (
  id uuid primary key default gen_random_uuid(),
  author_id text not null references seven_threads.people(id),
  recipient_id text not null references seven_threads.people(id),
  entry_type text not null check (entry_type in ('message', 'image')),
  content text not null check (char_length(content) between 1 and 4000),
  generated_svg text,
  generation_status text not null default 'not_applicable'
    check (generation_status in ('not_applicable', 'pending', 'generated')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (author_id <> recipient_id)
);

create index seven_threads_contributions_recipient_idx
  on public.seven_threads_contributions (recipient_id, created_at);

insert into public.seven_threads_contributions
  (id, author_id, recipient_id, entry_type, content, generated_svg,
   generation_status, created_at, updated_at)
select id, author_id, recipient_id, entry_type, content, generated_svg,
       generation_status, created_at, updated_at
from seven_threads.contributions;
