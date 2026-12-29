create schema seven_threads;

create table seven_threads.people (
  id text primary key,
  name text not null unique,
  colour text not null,
  accent_colour text not null
);

insert into seven_threads.people (id, name, colour, accent_colour) values
  ('troy', 'Troy', '#F97316', '#FFEDD5'),
  ('jude', 'Jude', '#3B82F6', '#DBEAFE'),
  ('joao', 'Joao', '#EAB308', '#FEF3C7'),
  ('bella', 'Bella', '#EF4444', '#FEE2E2'),
  ('clara', 'Clara', '#A855F7', '#F3E8FF'),
  ('gianna', 'Gianna', '#6366F1', '#E0E7FF'),
  ('rosa', 'Rosa', '#86D9B0', '#DDF5E8');

create table seven_threads.contributions (
  id uuid primary key default gen_random_uuid(),
  author_id text not null references seven_threads.people(id),
  recipient_id text not null references seven_threads.people(id),
  entry_type text not null check (entry_type in ('message', 'image')),
  content text not null check (char_length(content) between 1 and 4000),
  generated_svg text,
  generation_status text not null check (generation_status in ('not_applicable', 'pending', 'generated')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (author_id <> recipient_id)
);

create index contributions_recipient_idx on seven_threads.contributions(recipient_id, created_at);
create index contributions_author_idx on seven_threads.contributions(author_id);
