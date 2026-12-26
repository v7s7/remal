-- The friends' lists. Nothing here says who somebody is: a name he chose
-- himself, the look of his hero, and his points.
CREATE TABLE IF NOT EXISTS players (
  id TEXT PRIMARY KEY,
  key TEXT NOT NULL,            -- SHA-256 of the secret that stays on his phone
  name TEXT NOT NULL DEFAULT '',
  hero INTEGER NOT NULL DEFAULT 0,
  outfit INTEGER NOT NULL DEFAULT 0,
  frame INTEGER NOT NULL DEFAULT 0,
  face INTEGER NOT NULL DEFAULT 0,   -- the picture in the frame, 0 for the head of his hero
  road INTEGER NOT NULL DEFAULT 0,   -- his furthest metres ever, his stars, his duels won
  stars INTEGER NOT NULL DEFAULT 0,
  wins INTEGER NOT NULL DEFAULT 0,
  made INTEGER NOT NULL,
  -- for the lists of the countries and the world (world.js). Who has no country is in none of them
  landed INTEGER NOT NULL DEFAULT 0, -- the day he chose his country
  top INTEGER NOT NULL DEFAULT 0,    -- the stars the server believes, and how far they may grow (lim) on a day
  lim INTEGER NOT NULL DEFAULT 0,
  limday INTEGER NOT NULL DEFAULT 0,
  week INTEGER NOT NULL DEFAULT 0,   -- the last week that brought new stars, and what he had before it
  base INTEGER NOT NULL DEFAULT 0,
  hide INTEGER NOT NULL DEFAULT 0,   -- who sees his name: 0 all, 1 word filter, 2 reported, 3 taken away, 4 fine
  land TEXT NOT NULL DEFAULT ''      -- two letters, ISO 3166-1. It comes last: the server takes it as the sign that all is there
) WITHOUT ROWID;

CREATE TABLE IF NOT EXISTS groups (
  code TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  owner TEXT NOT NULL,
  week INTEGER NOT NULL,        -- the last week and month whose medals are given
  month INTEGER NOT NULL
) WITHOUT ROWID;

CREATE TABLE IF NOT EXISTS members (
  grp TEXT NOT NULL,
  player TEXT NOT NULL,
  joined INTEGER NOT NULL,
  PRIMARY KEY (grp, player)
) WITHOUT ROWID;
CREATE INDEX IF NOT EXISTS members_player ON members (player);

-- His best counted try on the road of a day, with the run itself.
CREATE TABLE IF NOT EXISTS days (
  player TEXT NOT NULL,
  day INTEGER NOT NULL,
  points INTEGER NOT NULL,
  sent INTEGER NOT NULL DEFAULT 1,
  run TEXT NOT NULL,
  PRIMARY KEY (player, day)
) WITHOUT ROWID;

-- His furthest metres on the Endless Road in a month.
CREATE TABLE IF NOT EXISTS months (
  player TEXT NOT NULL,
  month INTEGER NOT NULL,
  metres INTEGER NOT NULL,
  PRIMARY KEY (player, month)
) WITHOUT ROWID;

-- Medals stay when the lists start again.
CREATE TABLE IF NOT EXISTS medals (
  grp TEXT NOT NULL,
  kind TEXT NOT NULL,           -- 'w' for a week, 'm' for a month
  term INTEGER NOT NULL,
  player TEXT NOT NULL,
  place INTEGER NOT NULL,
  score INTEGER NOT NULL,
  PRIMARY KEY (grp, kind, term, player)
) WITHOUT ROWID;
CREATE INDEX IF NOT EXISTS medals_player ON medals (player);

-- Who signed in with Apple ('a') or Google ('g'). Only a SHA-256 of the number
-- they give this game for him: no email and no name.
CREATE TABLE IF NOT EXISTS logins (
  kind TEXT NOT NULL,
  who TEXT NOT NULL,
  player TEXT NOT NULL,
  PRIMARY KEY (kind, who)
) WITHOUT ROWID;
CREATE INDEX IF NOT EXISTS logins_player ON logins (player);

-- The other phones of a player who signed in: each has its own secret.
CREATE TABLE IF NOT EXISTS phones (
  player TEXT NOT NULL,
  key TEXT NOT NULL,
  made INTEGER NOT NULL,
  PRIMARY KEY (player, key)
) WITHOUT ROWID;

-- His progress. rev grows by one with every save, so that two phones never
-- write over each other unseen.
CREATE TABLE IF NOT EXISTS saves (
  player TEXT PRIMARY KEY,
  rev INTEGER NOT NULL,
  day INTEGER NOT NULL,
  save TEXT NOT NULL
) WITHOUT ROWID;

-- Finished lists as JSON: 'all' for the world, and one for every country.
CREATE TABLE IF NOT EXISTS boards (
  name TEXT PRIMARY KEY,
  at INTEGER NOT NULL DEFAULT 0,     -- only for 'all': when they were counted, and for how long they hold
  wait INTEGER NOT NULL DEFAULT 0,
  week INTEGER NOT NULL DEFAULT 0,
  body TEXT NOT NULL
) WITHOUT ROWID;

-- Which country plays which in a week. Every match is here twice, once from each side.
CREATE TABLE IF NOT EXISTS matches (
  week INTEGER NOT NULL,
  land TEXT NOT NULL,
  foe TEXT NOT NULL,
  PRIMARY KEY (week, land)
) WITHOUT ROWID;

-- Names that players reported: once for each player and reporter.
CREATE TABLE IF NOT EXISTS reports (
  who TEXT NOT NULL,
  reporter TEXT NOT NULL,
  name TEXT NOT NULL,
  day INTEGER NOT NULL,
  PRIMARY KEY (who, reporter)
) WITHOUT ROWID;

-- What the owner chose for all players (live.js), and under 'code' the SHA-256 of a code that makes somebody an admin.
CREATE TABLE IF NOT EXISTS settings (
  name TEXT PRIMARY KEY,
  value TEXT NOT NULL,
  at INTEGER NOT NULL,
  who TEXT NOT NULL
) WITHOUT ROWID;

CREATE TABLE IF NOT EXISTS admins (
  player TEXT PRIMARY KEY,
  made INTEGER NOT NULL
) WITHOUT ROWID;

-- How many phones came on a day ('d'), in a week ('w') and a month ('m'), how many for the first time ('n'), and with which
-- build of the game ('bios 14'). Nothing here says which phones they were.
CREATE TABLE IF NOT EXISTS counts (
  what TEXT NOT NULL,
  term INTEGER NOT NULL,
  n INTEGER NOT NULL,
  PRIMARY KEY (what, term)
) WITHOUT ROWID;

-- How many new players came from one address in this minute (limits.js). [door] is 16 bits of a hash of the address, and
-- the lines of the last minute go with the next new player.
CREATE TABLE IF NOT EXISTS doors (
  door INTEGER PRIMARY KEY,
  turn INTEGER NOT NULL,
  n INTEGER NOT NULL
);
