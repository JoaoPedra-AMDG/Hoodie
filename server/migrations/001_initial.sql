CREATE TABLE people (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL UNIQUE,
  colour TEXT NOT NULL,
  accent_colour TEXT NOT NULL
);
INSERT INTO people VALUES
 ('troy','Troy','#F97316','#FFEDD5'),
 ('jude','Jude','#3B82F6','#DBEAFE'),
 ('joao','Joao','#EAB308','#FEF3C7'),
 ('bella','Bella','#EF4444','#FEE2E2'),
 ('clara','Clara','#A855F7','#F3E8FF'),
 ('gianna','Gianna','#6366F1','#E0E7FF'),
 ('rosa','Rosa','#86D9B0','#DDF5E8');
CREATE TABLE contributions (
  id TEXT PRIMARY KEY,
  author_id TEXT NOT NULL REFERENCES people(id),
  recipient_id TEXT NOT NULL REFERENCES people(id),
  entry_type TEXT NOT NULL CHECK (entry_type IN ('message','image')),
  content TEXT NOT NULL,
  generated_svg TEXT,
  generation_status TEXT NOT NULL CHECK (generation_status IN ('not_applicable','pending','generated')),
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  CHECK (author_id <> recipient_id)
);
CREATE INDEX contributions_recipient ON contributions(recipient_id, created_at);
CREATE INDEX contributions_author ON contributions(author_id);
CREATE TABLE sessions (
  token TEXT PRIMARY KEY,
  person_id TEXT REFERENCES people(id),
  role TEXT NOT NULL CHECK (role IN ('participant','organizer')),
  expires_at TEXT NOT NULL
);
CREATE TABLE artwork_drafts (
  id TEXT PRIMARY KEY,
  author_id TEXT NOT NULL REFERENCES people(id),
  recipient_id TEXT NOT NULL REFERENCES people(id),
  description TEXT NOT NULL,
  svg TEXT NOT NULL,
  created_at TEXT NOT NULL,
  CHECK (author_id <> recipient_id)
);
