
-- MySQL Migration: SRC–RWCM v1.0
-- Requirements: MySQL 8.0+
SET NAMES utf8mb4;
START TRANSACTION;

CREATE TABLE IF NOT EXISTS role (
  role_id           VARCHAR(32) PRIMARY KEY,
  role_title        VARCHAR(128) NOT NULL,
  department        VARCHAR(64)  NOT NULL,
  hierarchy_level   VARCHAR(8)   NOT NULL,
  supervises_role_id VARCHAR(32),
  role_type         VARCHAR(16)  NOT NULL DEFAULT 'human',
  capability_vector BLOB,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  created_by VARCHAR(64) NOT NULL DEFAULT 'system',
  updated_by VARCHAR(64) NOT NULL DEFAULT 'system'
);
CREATE INDEX ix_role_dept ON role(department);

CREATE TABLE IF NOT EXISTS skill_node (
  skill_id          VARCHAR(32) PRIMARY KEY,
  skill_name        VARCHAR(128) NOT NULL,
  category          VARCHAR(64)  NOT NULL,
  signature         JSON         NOT NULL,
  description       TEXT         NOT NULL,
  runtime_binding   JSON         NOT NULL,
  version           VARCHAR(24)  NOT NULL,
  stability_tier    VARCHAR(16)  NOT NULL DEFAULT 'ga',
  owner_role_id     VARCHAR(32)  NOT NULL,
  is_generator      BOOLEAN      NOT NULL DEFAULT FALSE,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  created_by VARCHAR(64) NOT NULL,
  updated_by VARCHAR(64) NOT NULL
);
CREATE UNIQUE INDEX ux_skill_name_version ON skill_node(skill_name, version);

CREATE TABLE IF NOT EXISTS role_skill_map (
  role_id  VARCHAR(32) NOT NULL,
  skill_id VARCHAR(32) NOT NULL,
  permission VARCHAR(16) NOT NULL DEFAULT 'use',
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  created_by VARCHAR(64) NOT NULL DEFAULT 'system',
  updated_by VARCHAR(64) NOT NULL DEFAULT 'system',
  PRIMARY KEY(role_id, skill_id)
);

CREATE TABLE IF NOT EXISTS workflow (
  workflow_id       VARCHAR(32) PRIMARY KEY,
  workflow_name     VARCHAR(128) NOT NULL,
  objective         TEXT         NOT NULL,
  constraints       JSON         NOT NULL,
  responsible_role_id VARCHAR(32) NOT NULL,
  genome            JSON         NOT NULL,
  status            VARCHAR(16)  NOT NULL DEFAULT 'active',
  version           VARCHAR(24)  NOT NULL,
  lineage           JSON         NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  created_by VARCHAR(64) NOT NULL,
  updated_by VARCHAR(64) NOT NULL
);
CREATE UNIQUE INDEX ux_workflow_name_version ON workflow(workflow_name, version);

CREATE TABLE IF NOT EXISTS trigger_def (
  trigger_id   VARCHAR(32) PRIMARY KEY,
  workflow_id  VARCHAR(32) NOT NULL,
  trigger_type VARCHAR(24) NOT NULL,
  selector     JSON        NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  created_by VARCHAR(64) NOT NULL DEFAULT 'system',
  updated_by VARCHAR(64) NOT NULL DEFAULT 'system'
);

CREATE TABLE IF NOT EXISTS step_action (
  step_id         VARCHAR(32) PRIMARY KEY,
  workflow_id     VARCHAR(32) NOT NULL,
  sequence        INT NOT NULL,
  action_type     VARCHAR(24) NOT NULL,
  skill_id        VARCHAR(32) NOT NULL,
  parameters      JSON        NOT NULL,
  next_step_logic JSON        NOT NULL,
  timeout_ms      INT         NOT NULL DEFAULT 300000,
  retries         INT         NOT NULL DEFAULT 2,
  idempotency_key VARCHAR(64),
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  created_by VARCHAR(64) NOT NULL,
  updated_by VARCHAR(64) NOT NULL
);
CREATE INDEX ix_step_wf_sequence ON step_action(workflow_id, sequence);

CREATE TABLE IF NOT EXISTS agent (
  agent_id       VARCHAR(32) PRIMARY KEY,
  agent_name     VARCHAR(128) NOT NULL,
  agent_type     VARCHAR(24)  NOT NULL,
  role_id        VARCHAR(32)  NOT NULL,
  policy_profile JSON         NOT NULL,
  embedding      BLOB,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  created_by VARCHAR(64) NOT NULL,
  updated_by VARCHAR(64) NOT NULL
);

CREATE TABLE IF NOT EXISTS run_episode (
  episode_id   VARCHAR(36) PRIMARY KEY,
  workflow_id  VARCHAR(32) NOT NULL,
  trigger_id   VARCHAR(32),
  initiator_id VARCHAR(32),
  started_at   TIMESTAMP NOT NULL,
  ended_at     TIMESTAMP NULL,
  outcome      VARCHAR(24) NOT NULL DEFAULT 'running',
  metrics      JSON        NOT NULL,
  context_hash VARCHAR(64) NOT NULL
);
CREATE INDEX ix_episode_wf_time ON run_episode(workflow_id, started_at DESC);

CREATE TABLE IF NOT EXISTS step_run (
  step_run_id  VARCHAR(36) PRIMARY KEY,
  episode_id   VARCHAR(36) NOT NULL,
  step_id      VARCHAR(32) NOT NULL,
  agent_id     VARCHAR(32) NOT NULL,
  started_at   TIMESTAMP NOT NULL,
  ended_at     TIMESTAMP NULL,
  status       VARCHAR(24) NOT NULL,
  input        JSON        NOT NULL,
  output       JSON NULL,
  error        JSON NULL,
  telemetry    JSON        NOT NULL
);

CREATE TABLE IF NOT EXISTS reflection_log (
  reflection_id  VARCHAR(36) PRIMARY KEY,
  source_type    VARCHAR(24) NOT NULL,
  source_id      VARCHAR(36) NOT NULL,
  insight_type   VARCHAR(32) NOT NULL,
  insight        JSON        NOT NULL,
  learning_signal JSON       NOT NULL,
  proposed_actions JSON      NOT NULL,
  reviewer_role_id VARCHAR(32),
  created_at     TIMESTAMP   NOT NULL DEFAULT CURRENT_TIMESTAMP,
  approved_at    TIMESTAMP NULL,
  status         VARCHAR(16) NOT NULL DEFAULT 'recorded'
);
CREATE INDEX ix_reflection_status ON reflection_log(status, created_at DESC);

CREATE TABLE IF NOT EXISTS publication_queue (
  publication_id VARCHAR(36) PRIMARY KEY,
  proposal_type  VARCHAR(24) NOT NULL,
  proposal_body  JSON        NOT NULL,
  provenance     JSON        NOT NULL,
  risk_score     DECIMAL(5,2) NOT NULL,
  policy_checks  JSON        NOT NULL,
  decision       VARCHAR(16) NOT NULL DEFAULT 'pending',
  decided_by     VARCHAR(64) NULL,
  decided_at     TIMESTAMP NULL,
  published_object_id VARCHAR(32) NULL
);

CREATE TABLE IF NOT EXISTS policy (
  policy_id    VARCHAR(32) PRIMARY KEY,
  policy_name  VARCHAR(128) NOT NULL,
  scope        VARCHAR(24)  NOT NULL,
  spec         JSON         NOT NULL,
  owner_role_id VARCHAR(32) NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  created_by VARCHAR(64) NOT NULL DEFAULT 'system',
  updated_by VARCHAR(64) NOT NULL DEFAULT 'system'
);

CREATE TABLE IF NOT EXISTS ontology_node (
  node_id      VARCHAR(32) PRIMARY KEY,
  node_type    VARCHAR(24)  NOT NULL,
  label        VARCHAR(128) NOT NULL,
  attributes   JSON         NOT NULL,
  parent_id    VARCHAR(32) NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  created_by VARCHAR(64) NOT NULL DEFAULT 'system',
  updated_by VARCHAR(64) NOT NULL DEFAULT 'system'
);

CREATE TABLE IF NOT EXISTS event_bus (
  event_id     VARCHAR(36) PRIMARY KEY,
  topic        VARCHAR(128) NOT NULL,
  payload      JSON         NOT NULL,
  produced_at  TIMESTAMP    NOT NULL,
  producer_id  VARCHAR(64)  NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  created_by VARCHAR(64) NOT NULL DEFAULT 'system'
);
CREATE INDEX ix_event_topic_time ON event_bus(topic, produced_at DESC);

CREATE TABLE IF NOT EXISTS schema_registry (
  subject VARCHAR(128) PRIMARY KEY,
  version INT NOT NULL,
  format VARCHAR(16) NOT NULL,
  schema JSON NOT NULL,
  compatibility VARCHAR(16) NOT NULL DEFAULT 'backward',
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
);

COMMIT;
