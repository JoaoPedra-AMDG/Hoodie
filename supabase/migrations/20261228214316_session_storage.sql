create table seven_threads.sessions (
  token text primary key,
  person_id text references seven_threads.people(id),
  role text not null check (role in ('participant', 'organizer')),
  expires_at text not null
);
