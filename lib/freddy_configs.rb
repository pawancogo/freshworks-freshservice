# frozen_string_literal: true

module FreddyConfigs
  class << self
    DEFAULT_CONFIGS = { va_summarize: false, sa_generator: false, response_suggester: false,
      ticket_summary: false, ticket_resolution_notes: false, freddy_insights: false,
      writing_assistant: false, email_bot: false, translations: false, test_case_generator: false,
      freddy_post_incident_report: false, initiating_change_suggester: false, survey_assist: true, virtual_agent_portal: false }.with_indifferent_access

    DEFAULT_ML_TFS_FIELDS_LIST = Helpdesk::MlTicketFieldSuggester::I18N_TFS_FIELDS.keys.map { |key| key.to_s }

    def va_summary_enabled?
      DEFAULT_CONFIGS.deep_merge(configs)['va_summarize']
    end

    def virtual_agent_portal_enabled?
      DEFAULT_CONFIGS.deep_merge(configs)['virtual_agent_portal']
    end

    def email_bot_enabled?
      DEFAULT_CONFIGS.deep_merge(configs)['email_bot']
    end

    def sa_generator_enabled?
      DEFAULT_CONFIGS.deep_merge(configs)['sa_generator']
    end

    def freddy_insights?
      freddy_config = Config.find_by(config_type: ::Config::TYPES[:freddy])
      (freddy_config&.config || DEFAULT_CONFIGS)[:freddy_insights]
    end

    def kbase_insights?
      DEFAULT_CONFIGS.deep_merge(configs)['kbase_insights']
    end
    def response_suggester_enabled?
      DEFAULT_CONFIGS.deep_merge(configs)['response_suggester']
    end

    def ticket_summary_enabled?
      DEFAULT_CONFIGS.deep_merge(configs)['ticket_summary']
    end

    def writing_assistant_enabled?
      DEFAULT_CONFIGS.deep_merge(configs)['writing_assistant']
    end

    def ticket_resolution_notes_enabled?
      DEFAULT_CONFIGS.deep_merge(configs)['ticket_resolution_notes']
    end

    def survey_assist_enabled?
      DEFAULT_CONFIGS.deep_merge(configs)['survey_assist']
    end

    def translations?
      DEFAULT_CONFIGS.deep_merge(configs)['translations']
    end

    def similar_incident_suggester_enabled?
      (similar_incident_config && similar_incident_config['state'].boolean?) ? similar_incident_config['state'] : false
    end

    def agent_skill_routing_enabled?
      agent_skills_config.dig('enabled')
    end

    def agent_skills_config
      (Config.skill_config || {}).with_indifferent_access
    end

    def skillset_config_enabled?
      !!skillset_config.dig(:enabled)
    end

    def skillset_training_completed?
      !!skillset_config.dig(:trained)
    end

    def skillset_config
      (Config.skillset_config || {}).with_indifferent_access
    end

    def can_toggle_ticket_field_suggester?
      (
        (Account.current.features_included?(:ml_tfs)) ||
        (Account.current.paying? && !Account.current.subscription.v3_plan?) ||
        Account.current.subscription.enterprise_plan?
      ) && (!User.current.business_agent? && (Account.current.mee_tfs_v2_ui_erm? || ticket_field_suggester_config.present?))
    end

    def ticket_field_suggester_enabled?
      !!ticket_field_suggester_config[:enabled]
    end

    def test_case_generator_enabled?
      DEFAULT_CONFIGS.deep_merge(configs)['test_case_generator']
    end

    def canned_response_config?
      predictive_intelligence_config.dig('ticket_response_suggestion', 'canned_response').present?
    end

    def solution_article_config?
      predictive_intelligence_config.dig('ticket_response_suggestion', 'solution_article').present?
    end

    def similar_incident_config
      predictive_intelligence_config.dig('ticket_response_suggestion', 'similar_incidents')
    end

    def sts_onboarded?
      similar_incident_config&.dig('sts_onboarded') || false
    end

    def geo_limitation_consent?
      Account.current.sts_in_default_region? || similar_incident_config&.dig('geo_limitation_consent') || false
    end

    def sts_enablement_time
      similar_incident_config&.dig('sts_enablement_time')
    end

    def predictive_intelligence_config
      (Config.predictive_intelligence_config || {}).with_indifferent_access
    end

    def ticket_field_suggester_config
      (Config.ml_tfs_config || default_ticket_field_suggester_config).with_indifferent_access
    end

    def freddy_post_incident_report_enabled?
      Account.current.freddy_copilot_addon? && DEFAULT_CONFIGS.deep_merge(configs)['freddy_post_incident_report']
    end

    def initiating_change_suggester_enabled?
      Account.current.freddy_copilot_addon? && DEFAULT_CONFIGS.deep_merge(configs)['initiating_change_suggester']
    end

    def insights_enablement_time
      DEFAULT_CONFIGS.deep_merge(configs)['insights_enablement_time']
    end

    def update_configs(params = {})
      config = Account.current.configs.freddy || Account.current.configs.new(config_type: ::Config::TYPES[:freddy])
      freddy_config = config.config || {}
      Account.current.configs.freddy = freddy_config.deep_merge(params).with_indifferent_access
    end

    private

    def configs
      Config.freddy_config || {}
    end

    def default_ticket_field_suggester_config
      return {} unless Account.current.mee_tfs_v2_ui_erm?
      {
        fields: DEFAULT_ML_TFS_FIELDS_LIST,
        eligible_fields: DEFAULT_ML_TFS_FIELDS_LIST,
        threshold: 'high',
        enabled: false
      }
    end
  end
end
