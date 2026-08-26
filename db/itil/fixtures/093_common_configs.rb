# frozen_string_literal: true
Seeds::FixtureHandler.seed(:account, ['collaboration_config'])

Config.sla_policy = { change: { enabled: true }, problem: { enabled: true } }
# Seed Freddy copilot configs
freddy_config = {
  sa_generator: true, response_suggester: true, email_bot: true, ticket_summary: true, writing_assistant: true,
  ticket_resolution_notes: true, translations: true, test_case_generator: true, freddy_post_incident_report: true,
  initiating_change_suggester: true, survey_assist: true
}
freddy_config[:freddy_insights] = true if Account.current.freddy_insights_feature?
freddy_config[:kbase_insights] = true if Account.current.kbase_insights_temp_flag_enabled?
Config.freddy = freddy_config.with_indifferent_access
sts_enabled = Account.current.sts_in_default_region?
similar_incidents_config = {
  state: sts_enabled,
  geo_limitation_consent: sts_enabled || Account.current.ai_copilot_sts_geo_slider?
}
Config.predictive_intelligence = { ticket_response_suggestion: { similar_incidents: similar_incidents_config } }.with_indifferent_access
