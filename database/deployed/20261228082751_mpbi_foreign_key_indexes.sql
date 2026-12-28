create index mpbi_assignments_panelist_fk on mpbi_private.assignments(study_id,panelist_id);
create index mpbi_audit_round_fk on mpbi_private.audit_events(study_id,round_id);
create index mpbi_decision_refs_decision_fk on mpbi_private.decision_refs(study_id,decision_id,item_code,version);
create index mpbi_decision_refs_link_fk on mpbi_private.decision_refs(study_id,link_id,item_code,version);
create index mpbi_panel_identity_user_fk on mpbi_private.panel_identity(user_id);
create index mpbi_research_decisions_round_fk on mpbi_private.research_decisions(study_id,round_id);
create index mpbi_round_items_version_fk on mpbi_private.round_items(study_id,item_code,version);
create index mpbi_rounds_previous_fk on mpbi_private.rounds(study_id,previous_round_id);