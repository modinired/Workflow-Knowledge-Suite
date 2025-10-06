
-- Seed data for SRC–RWCM (Postgres)
BEGIN;

-- Roles
INSERT INTO role(role_id, role_title, department, hierarchy_level, supervises_role_id, role_type, created_by, updated_by)
VALUES
('FA-IC-001','Accounts Payable Specialist','Finance','V','FA-M-001','human','seed','seed')
ON CONFLICT (role_id) DO NOTHING;
INSERT INTO role(role_id, role_title, department, hierarchy_level, supervises_role_id, role_type, created_by, updated_by)
VALUES
('FA-M-001','Finance Manager','Finance','III','FA-D-001','human','seed','seed')
ON CONFLICT (role_id) DO NOTHING;
INSERT INTO role(role_id, role_title, department, hierarchy_level, supervises_role_id, role_type, created_by, updated_by)
VALUES
('IT-M-001','IT Operations Manager','IT','III','IT-D-001','human','seed','seed')
ON CONFLICT (role_id) DO NOTHING;
INSERT INTO role(role_id, role_title, department, hierarchy_level, supervises_role_id, role_type, created_by, updated_by)
VALUES
('IT-IC-001','IT Support Technician','IT','V','IT-M-001','human','seed','seed')
ON CONFLICT (role_id) DO NOTHING;
INSERT INTO role(role_id, role_title, department, hierarchy_level, supervises_role_id, role_type, created_by, updated_by)
VALUES
('SEC-M-001','Security & Compliance Manager','Compliance','III','SEC-D-001','human','seed','seed')
ON CONFLICT (role_id) DO NOTHING;

-- Skills
INSERT INTO skill_node(skill_id, skill_name, category, signature, description, runtime_binding, version, stability_tier, owner_role_id, is_generator, created_by, updated_by)
VALUES
('SK-OCR-001','Document_Entity_Extractor','ingestion',
 '{"name":"extract","args":[{"name":"file_uri","type":"string"},{"name":"entities","type":"array<string>"},{"name":"min_confidence","type":"number","default":0.85}],"returns":{"type":"object"}}',
 'OCR/NLP for unstructured documents',
 '{"adapter":"aws_textract_v2","endpoint":"arn:aws:textract:region:acct:resource","auth":{"secret_ref":"vault:kv/prod/integrations/textract#token"},"timeouts_ms":30000}',
 '2.1.0','ga','IT-M-001',false,'seed','seed')
ON CONFLICT (skill_id) DO NOTHING;

INSERT INTO skill_node(skill_id, skill_name, category, signature, description, runtime_binding, version, stability_tier, owner_role_id, is_generator, created_by, updated_by)
VALUES
('SK-ERP-002','System_Record_Writeback','tool',
 '{"name":"write","args":[{"name":"system","type":"string"},{"name":"action","type":"string"},{"name":"data_payload","type":"object"}]}',
 'Transaction write to ERP/GL',
 '{"adapter":"sap_rest","endpoint":"https://sap.company.tld/api","auth":{"secret_ref":"vault:kv/prod/integrations/sap#token"},"timeouts_ms":20000}',
 '1.0.0','ga','FA-M-001',false,'seed','seed')
ON CONFLICT (skill_id) DO NOTHING;

INSERT INTO skill_node(skill_id, skill_name, category, signature, description, runtime_binding, version, stability_tier, owner_role_id, is_generator, created_by, updated_by)
VALUES
('SK-LOGIC-003','Compliance_Variance_Check','logic',
 '{"name":"check","args":[{"name":"lhs","type":"number"},{"name":"rhs","type":"number"},{"name":"policy","type":"string"},{"name":"tolerance","type":"number"}]}',
 'Rule/tolerance evaluation','{"adapter":"builtin"}','1.0.0','ga','SEC-M-001',false,'seed','seed')
ON CONFLICT (skill_id) DO NOTHING;

INSERT INTO skill_node(skill_id, skill_name, category, signature, description, runtime_binding, version, stability_tier, owner_role_id, is_generator, created_by, updated_by)
VALUES
('SK-COMM-004','Human_Handoff_Protocol','comm',
 '{"name":"handoff","args":[{"name":"reason_code","type":"string"},{"name":"owner_id","type":"string"},{"name":"context_log","type":"object"}]}',
 'Escalation to human with context','{"adapter":"builtin"}','1.0.0','ga','SEC-M-001',false,'seed','seed')
ON CONFLICT (skill_id) DO NOTHING;

INSERT INTO skill_node(skill_id, skill_name, category, signature, description, runtime_binding, version, stability_tier, owner_role_id, is_generator, created_by, updated_by)
VALUES
('SK-COMM-005','Standard_Notification','comm',
 '{"name":"send","args":[{"name":"channel","type":"string"},{"name":"recipient","type":"string"},{"name":"template_id","type":"string"},{"name":"data","type":"object"}]}',
 'Email/Slack/SMS notifications','{"adapter":"builtin"}','1.0.0','ga','SEC-M-001',false,'seed','seed')
ON CONFLICT (skill_id) DO NOTHING;

-- Workflow + Steps (WF-FIN-001)
INSERT INTO workflow(workflow_id, workflow_name, objective, constraints, responsible_role_id, genome, status, version, lineage, created_by, updated_by)
VALUES
('WF-FIN-001','Automated Invoice Processing','Record invoices to GL with compliant PO matching and notifications',
 '{"latency_ms":600000,"max_error_rate":0.005,"policy_tags":["sox","pii_redaction"]}',
 'FA-IC-001',
 '{"goals":["capture_invoice","validate_po","book_entry","notify_vendor"],"resources":["sap","ap_inbox","vendor_master"],"predicates":["amount_within_tolerance","vendor_active"]}',
 'active','1.3.0','{"derived_from":[],"proposal_reason":"initial_enterprise_pack"}','seed','seed')
ON CONFLICT (workflow_id) DO NOTHING;

INSERT INTO step_action(step_id, workflow_id, sequence, action_type, skill_id, parameters, next_step_logic, timeout_ms, retries, idempotency_key, created_by, updated_by)
VALUES
('F-01','WF-FIN-001',1,'data_extraction','SK-OCR-001','{"entities":["vendor_id","amount","po_id"]}','{"goto":"F-02"}',20000,1,'wf_fin_001_f01_v1','seed','seed')
ON CONFLICT (step_id) DO NOTHING;

INSERT INTO step_action(step_id, workflow_id, sequence, action_type, skill_id, parameters, next_step_logic, timeout_ms, retries, idempotency_key, created_by, updated_by)
VALUES
('F-02','WF-FIN-001',2,'logic_check','SK-LOGIC-003','{"check":"po_match","tolerance":0.05}','{"if":[{"expr":"pass==true","goto":"F-04"},{"expr":"pass==false","goto":"F-03"}],"on_error":"F-03"}',20000,1,'wf_fin_001_f02_v1','seed','seed')
ON CONFLICT (step_id) DO NOTHING;

INSERT INTO step_action(step_id, workflow_id, sequence, action_type, skill_id, parameters, next_step_logic, timeout_ms, retries, idempotency_key, created_by, updated_by)
VALUES
('F-03','WF-FIN-001',3,'handoff','SK-COMM-004','{"reason":"PO_MISMATCH","owner":"FA-M-001"}','{"await":"human"}',300000,0,'wf_fin_001_f03_v1','seed','seed')
ON CONFLICT (step_id) DO NOTHING;

INSERT INTO step_action(step_id, workflow_id, sequence, action_type, skill_id, parameters, next_step_logic, timeout_ms, retries, idempotency_key, created_by, updated_by)
VALUES
('F-04','WF-FIN-001',4,'tool_call','SK-ERP-002','{"system":"SAP","action":"Book_Invoice"}','{"goto":"F-05"}',30000,1,'wf_fin_001_f04_v1','seed','seed')
ON CONFLICT (step_id) DO NOTHING;

INSERT INTO step_action(step_id, workflow_id, sequence, action_type, skill_id, parameters, next_step_logic, timeout_ms, retries, idempotency_key, created_by, updated_by)
VALUES
('F-05','WF-FIN-001',5,'notify','SK-COMM-005','{"channel":"email","recipient":"vendor"}','{"end":true}',10000,0,'wf_fin_001_f05_v1','seed','seed')
ON CONFLICT (step_id) DO NOTHING;

-- Policies
INSERT INTO policy(policy_id, policy_name, scope, spec, owner_role_id, created_by, updated_by)
VALUES
('POL-PUBLISH-001','Publishing Gates','publishing','{"require_tests":true,"min_confidence":0.85,"risk_threshold":0.40,"mandatory_reviewers":["QA-M-001","SEC-M-001"],"audit_trail":true}','SEC-M-001','seed','seed')
ON CONFLICT (policy_id) DO NOTHING;

COMMIT;
