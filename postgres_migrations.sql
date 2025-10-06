
-- Postgres Migration: SRC–RWCM v1.0
-- Requirements: PostgreSQL 14+, pgvector extension (for RLM embeddings)
CREATE EXTENSION IF NOT EXISTS vector;

BEGIN;

-- ROLES
CREATE TABLE IF NOT EXISTS role (
  role_id           VARCHAR(32) PRIMARY KEY,
  role_title        VARCHAR(128) NOT NULL,
  department        VARCHAR(64)  NOT NULL,
  hierarchy_level   VARCHAR(8)   NOT NULL,
  supervises_role_id VARCHAR(32),
  role_type         VARCHAR(16)  NOT NULL DEFAULT 'human',
  capability_vector BYTEA,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  created_by VARCHAR(64) NOT NULL DEFAULT 'system',
  updated_by VARCHAR(64) NOT NULL DEFAULT 'system',
  CONSTRAINT fk_role_supervises FOREIGN KEY (supervises_role_id) REFERENCES role(role_id)
);
CREATE INDEX IF NOT EXISTS ix_role_dept ON role(department);

-- SKILLS
CREATE TABLE IF NOT EXISTS skill_node (
  skill_id          VARCHAR(32) PRIMARY KEY,
  skill_name        VARCHAR(128) NOT NULL,
  category          VARCHAR(64)  NOT NULL,
  signature         JSONB        NOT NULL,
  description       TEXT         NOT NULL,
  runtime_binding   JSONB        NOT NULL,
  version           VARCHAR(24)  NOT NULL,
  stability_tier    VARCHAR(16)  NOT NULL DEFAULT 'ga',
  owner_role_id     VARCHAR(32)  NOT NULL,
  is_generator      BOOLEAN      NOT NULL DEFAULT FALSE,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  created_by VARCHAR(64) NOT NULL,
  updated_by VARCHAR(64) NOT NULL,
  CONSTRAINT fk_skill_owner_role FOREIGN KEY (owner_role_id) REFERENCES role(role_id)
);
CREATE UNIQUE INDEX IF NOT EXISTS ux_skill_name_version ON skill_node(skill_name, version);

CREATE TABLE IF NOT EXISTS role_skill_map (
  role_id  VARCHAR(32) NOT NULL,
  skill_id VARCHAR(32) NOT NULL,
  permission VARCHAR(16) NOT NULL DEFAULT 'use',
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  created_by VARCHAR(64) NOT NULL DEFAULT 'system',
  updated_by VARCHAR(64) NOT NULL DEFAULT 'system',
  PRIMARY KEY(role_id, skill_id),
  CONSTRAINT fk_rsm_role FOREIGN KEY (role_id) REFERENCES role(role_id),
  CONSTRAINT fk_rsm_skill FOREIGN KEY (skill_id) REFERENCES skill_node(skill_id)
);

-- WORKFLOWS
CREATE TABLE IF NOT EXISTS workflow (
  workflow_id       VARCHAR(32) PRIMARY KEY,
  workflow_name     VARCHAR(128) NOT NULL,
  objective         TEXT         NOT NULL,
  constraints       JSONB        NOT NULL,
  responsible_role_id VARCHAR(32) NOT NULL,
  genome            JSONB        NOT NULL,
  status            VARCHAR(16)  NOT NULL DEFAULT 'active',
  version           VARCHAR(24)  NOT NULL,
  lineage           JSONB        NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  created_by VARCHAR(64) NOT NULL,
  updated_by VARCHAR(64) NOT NULL,
  CONSTRAINT fk_wf_role FOREIGN KEY (responsible_role_id) REFERENCES role(role_id)
);
CREATE UNIQUE INDEX IF NOT EXISTS ux_workflow_name_version ON workflow(workflow_name, version);

CREATE TABLE IF NOT EXISTS trigger_def (
  trigger_id   VARCHAR(32) PRIMARY KEY,
  workflow_id  VARCHAR(32) NOT NULL,
  trigger_type VARCHAR(24) NOT NULL,
  selector     JSONB       NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  created_by VARCHAR(64) NOT NULL DEFAULT 'system',
  updated_by VARCHAR(64) NOT NULL DEFAULT 'system',
  CONSTRAINT fk_trig_wf FOREIGN KEY (workflow_id) REFERENCES workflow(workflow_id)
);

CREATE TABLE IF NOT EXISTS step_action (
  step_id         VARCHAR(32) PRIMARY KEY,
  workflow_id     VARCHAR(32) NOT NULL,
  sequence        INT NOT NULL,
  action_type     VARCHAR(24) NOT NULL,
  skill_id        VARCHAR(32) NOT NULL,
  parameters      JSONB       NOT NULL,
  next_step_logic JSONB       NOT NULL,
  timeout_ms      INT         NOT NULL DEFAULT 300000,
  retries         INT         NOT NULL DEFAULT 2,
  idempotency_key VARCHAR(64),
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  created_by VARCHAR(64) NOT NULL,
  updated_by VARCHAR(64) NOT NULL,
  CONSTRAINT fk_step_wf FOREIGN KEY (workflow_id) REFERENCES workflow(workflow_id),
  CONSTRAINT fk_step_skill FOREIGN KEY (skill_id) REFERENCES skill_node(skill_id)
);
CREATE INDEX IF NOT EXISTS ix_step_wf_sequence ON step_action(workflow_id, sequence);

-- AGENTS
CREATE TABLE IF NOT EXISTS agent (
  agent_id       VARCHAR(32) PRIMARY KEY,
  agent_name     VARCHAR(128) NOT NULL,
  agent_type     VARCHAR(24)  NOT NULL,
  role_id        VARCHAR(32)  NOT NULL,
  policy_profile JSONB        NOT NULL,
  embedding      BYTEA,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  created_by VARCHAR(64) NOT NULL,
  updated_by VARCHAR(64) NOT NULL,
  CONSTRAINT fk_agent_role FOREIGN KEY (role_id) REFERENCES role(role_id)
);

-- EXECUTION
CREATE TABLE IF NOT EXISTS run_episode (
  episode_id   VARCHAR(36) PRIMARY KEY,
  workflow_id  VARCHAR(32) NOT NULL,
  trigger_id   VARCHAR(32),
  initiator_id VARCHAR(32),
  started_at   TIMESTAMP NOT NULL,
  ended_at     TIMESTAMP,
  outcome      VARCHAR(24) NOT NULL DEFAULT 'running',
  metrics      JSONB       NOT NULL,
  context_hash VARCHAR(64) NOT NULL,
  CONSTRAINT fk_episode_wf FOREIGN KEY (workflow_id) REFERENCES workflow(workflow_id)
);
CREATE INDEX IF NOT EXISTS ix_episode_wf_time ON run_episode(workflow_id, started_at DESC);

CREATE TABLE IF NOT EXISTS step_run (
  step_run_id  VARCHAR(36) PRIMARY KEY,
  episode_id   VARCHAR(36) NOT NULL,
  step_id      VARCHAR(32) NOT NULL,
  agent_id     VARCHAR(32) NOT NULL,
  started_at   TIMESTAMP NOT NULL,
  ended_at     TIMESTAMP,
  status       VARCHAR(24) NOT NULL,
  input        JSONB       NOT NULL,
  output       JSONB,
  error        JSONB,
  telemetry    JSONB       NOT NULL,
  CONSTRAINT fk_sr_episode FOREIGN KEY (episode_id) REFERENCES run_episode(episode_id),
  CONSTRAINT fk_sr_step FOREIGN KEY (step_id) REFERENCES step_action(step_id),
  CONSTRAINT fk_sr_agent FOREIGN KEY (agent_id) REFERENCES agent(agent_id)
);

-- REFLECTION & PUBLICATION
CREATE TABLE IF NOT EXISTS reflection_log (
  reflection_id  VARCHAR(36) PRIMARY KEY,
  source_type    VARCHAR(24) NOT NULL,
  source_id      VARCHAR(36) NOT NULL,
  insight_type   VARCHAR(32) NOT NULL,
  insight        JSONB       NOT NULL,
  learning_signal JSONB      NOT NULL,
  proposed_actions JSONB     NOT NULL,
  reviewer_role_id VARCHAR(32),
  created_at     TIMESTAMP   NOT NULL DEFAULT CURRENT_TIMESTAMP,
  approved_at    TIMESTAMP,
  status         VARCHAR(16) NOT NULL DEFAULT 'recorded'
);
CREATE INDEX IF NOT EXISTS ix_reflection_status ON reflection_log(status, created_at DESC);

CREATE TABLE IF NOT EXISTS publication_queue (
  publication_id VARCHAR(36) PRIMARY KEY,
  proposal_type  VARCHAR(24) NOT NULL,
  proposal_body  JSONB       NOT NULL,
  provenance     JSONB       NOT NULL,
  risk_score     NUMERIC(5,2) NOT NULL,
  policy_checks  JSONB       NOT NULL,
  decision       VARCHAR(16) NOT NULL DEFAULT 'pending',
  decided_by     VARCHAR(64),
  decided_at     TIMESTAMP,
  published_object_id VARCHAR(32)
);

-- POLICY | ONTOLOGY | EVENTS | REGISTRY | RLM
CREATE TABLE IF NOT EXISTS policy (
  policy_id    VARCHAR(32) PRIMARY KEY,
  policy_name  VARCHAR(128) NOT NULL,
  scope        VARCHAR(24)  NOT NULL,
  spec         JSONB        NOT NULL,
  owner_role_id VARCHAR(32) NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  created_by VARCHAR(64) NOT NULL DEFAULT 'system',
  updated_by VARCHAR(64) NOT NULL DEFAULT 'system',
  CONSTRAINT fk_policy_owner_role FOREIGN KEY (owner_role_id) REFERENCES role(role_id)
);

CREATE TABLE IF NOT EXISTS ontology_node (
  node_id      VARCHAR(32) PRIMARY KEY,
  node_type    VARCHAR(24)  NOT NULL,
  label        VARCHAR(128) NOT NULL,
  attributes   JSONB        NOT NULL,
  parent_id    VARCHAR(32),
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  created_by VARCHAR(64) NOT NULL DEFAULT 'system',
  updated_by VARCHAR(64) NOT NULL DEFAULT 'system'
);

CREATE TABLE IF NOT EXISTS event_bus (
  event_id     VARCHAR(36) PRIMARY KEY,
  topic        VARCHAR(128) NOT NULL,
  payload      JSONB        NOT NULL,
  produced_at  TIMESTAMP    NOT NULL,
  producer_id  VARCHAR(64)  NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  created_by VARCHAR(64) NOT NULL DEFAULT 'system'
);
CREATE INDEX IF NOT EXISTS ix_event_topic_time ON event_bus(topic, produced_at DESC);

CREATE TABLE IF NOT EXISTS schema_registry (
  subject VARCHAR(128) PRIMARY KEY,
  version INT NOT NULL,
  format VARCHAR(16) NOT NULL CHECK (format IN ('json','avro')),
  schema JSONB NOT NULL,
  compatibility VARCHAR(16) NOT NULL DEFAULT 'backward',
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS rlm_embedding (
  emb_id VARCHAR(36) PRIMARY KEY,
  source_type VARCHAR(24) NOT NULL,
  source_id VARCHAR(36) NOT NULL,
  vector VECTOR(1024) NOT NULL,
  metadata JSONB NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE INDEX IF NOT EXISTS ix_rlm_stype ON rlm_embedding(source_type);

COMMIT;
