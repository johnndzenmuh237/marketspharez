CREATE TABLE IF NOT EXISTS users (uid TEXT PRIMARY KEY, email TEXT, name TEXT, total_earned NUMERIC(14,2) NOT NULL DEFAULT 0, plan TEXT NOT NULL DEFAULT 'Free', kyc TEXT, created_at TIMESTAMPTZ NOT NULL DEFAULT now());
CREATE TABLE IF NOT EXISTS job_state (uid TEXT NOT NULL, job_id TEXT NOT NULL, applied_at BIGINT, day_idx INT NOT NULL DEFAULT -1, done JSONB NOT NULL DEFAULT '{}', stage JSONB NOT NULL DEFAULT '{}', active INT, active_at BIGINT, stage_at BIGINT, days_completed INT NOT NULL DEFAULT 0, paid NUMERIC(14,2) NOT NULL DEFAULT 0, history JSONB NOT NULL DEFAULT '[]', PRIMARY KEY (uid, job_id));
CREATE TABLE IF NOT EXISTS transactions (id TEXT PRIMARY KEY, uid TEXT NOT NULL, type TEXT NOT NULL, descr TEXT, amount NUMERIC(14,2) NOT NULL, status TEXT, ts BIGINT NOT NULL, dest TEXT, method TEXT, account TEXT);
CREATE INDEX IF NOT EXISTS tx_uid_ts ON transactions (uid, ts DESC);
CREATE TABLE IF NOT EXISTS requests (id TEXT PRIMARY KEY, uid TEXT NOT NULL, user_name TEXT, type TEXT NOT NULL, data JSONB NOT NULL, status TEXT NOT NULL DEFAULT 'pending', admin_message TEXT NOT NULL DEFAULT '', receipt JSONB, ts BIGINT NOT NULL, reviewed_ts BIGINT);
CREATE INDEX IF NOT EXISTS req_uid ON requests (uid, ts DESC);
CREATE INDEX IF NOT EXISTS req_type_status ON requests (type, status);
CREATE TABLE IF NOT EXISTS chats (uid TEXT PRIMARY KEY, messages JSONB NOT NULL DEFAULT '[]');
ALTER TABLE job_state ADD COLUMN IF NOT EXISTS last_active BIGINT;
ALTER TABLE job_state ADD COLUMN IF NOT EXISTS base_day INT NOT NULL DEFAULT 0;
ALTER TABLE job_state ADD COLUMN IF NOT EXISTS credited JSONB NOT NULL DEFAULT '{}';
ALTER TABLE job_state ADD COLUMN IF NOT EXISTS ver INT NOT NULL DEFAULT 0;
CREATE TABLE IF NOT EXISTS work_days (uid TEXT NOT NULL, day DATE NOT NULL, PRIMARY KEY (uid, day));
INSERT INTO work_days (uid, day) SELECT DISTINCT uid, (to_timestamp(ts / 1000.0) AT TIME ZONE 'UTC')::date FROM transactions WHERE type = 'earning' ON CONFLICT DO NOTHING;
ALTER TABLE transactions ADD COLUMN IF NOT EXISTS job_id TEXT;
CREATE TABLE IF NOT EXISTS batch_done (uid TEXT NOT NULL, job_id TEXT NOT NULL, seq INT NOT NULL, ts BIGINT NOT NULL, PRIMARY KEY (uid, job_id, seq));
CREATE TABLE IF NOT EXISTS migrations (name TEXT PRIMARY KEY);
DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM migrations WHERE name = 'batch_done_v1') THEN
    UPDATE transactions SET job_id = 'advert-videos' WHERE type = 'earning' AND job_id IS NULL AND descr LIKE '%video submitted';
    UPDATE transactions t SET job_id = (SELECT j.job_id FROM job_state j WHERE j.uid = t.uid AND j.job_id <> 'advert-videos' AND j.days_completed > 0 ORDER BY j.days_completed DESC LIMIT 1) WHERE t.type = 'earning' AND t.job_id IS NULL;
    INSERT INTO batch_done (uid, job_id, seq, ts) SELECT uid, job_id, ROW_NUMBER() OVER (PARTITION BY uid, job_id ORDER BY ts), ts FROM transactions WHERE type = 'earning' AND descr LIKE '%daily batch complete' AND job_id IS NOT NULL ON CONFLICT DO NOTHING;
    INSERT INTO migrations (name) VALUES ('batch_done_v1');
  END IF;
END $$;
