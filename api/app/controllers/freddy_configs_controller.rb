# frozen_string_literal: true

class FreddyConfigsController < ApiApplicationController
  skip_before_action :load_object, :validate_params
  before_action :check_feature

  STS_GEO_DEFAULTS = {
    geo_limitation_consent: false,
    sts_onboarded: false,
    sts_enablement_time: nil
  }.with_indifferent_access

  DEFAULT_CONFIGS = {
    va_summarize: false, multi_lingual_support: false, sa_generator: false,
    freddy_insights: false, ticket_summary: false, ticket_resolution_notes: false,
    response_suggester: false, similar_incident_suggester: false,
    ticket_field_suggester: false, writing_assistant: false, email_bot: false,
    translations: false, test_case_generator: false, freddy_post_incident_report: false,
    initiating_change_suggester: false, survey_assist: true, virtual_agent_portal: false, kbase_insights: false,
    agent_skills: false, skillset: false
  }.merge(STS_GEO_DEFAULTS).with_indifferent_access

  def show
    render_data({configs: current_configs_json})
  end

  def update
    if validator.valid?
      update_configs
      update_ml_sugggestions
      update_agent_skills
      update_skillset_config
      render_data({configs: current_configs_json})
    else
      render_custom_errors(validator, true)
    end
  end

  private

  def current_configs_json
    DEFAULT_CONFIGS.deep_merge(current_or_new_configs.config || {}).tap do |output|
      output[:ticket_field_suggester] = FreddyConfigs.ticket_field_suggester_enabled?
      output[:similar_incident_suggester] = FreddyConfigs.similar_incident_suggester_enabled?
      output[:geo_limitation_consent] = FreddyConfigs.geo_limitation_consent?
      if current_account.ai_copilot_sts_geo_slider?
        output[:sts_onboarded] = FreddyConfigs.sts_onboarded?
        output[:sts_enablement_time] = FreddyConfigs.sts_enablement_time
      end
      output[:agent_skills] = FreddyConfigs.agent_skill_routing_enabled?
      output[:skillset] = FreddyConfigs.skillset_config_enabled?
      output[:available_copilot_license_count] = current_account.available_co_pilot_count if current_account.admin_eligible_for_copilot_banner?
      output[:ai_agent_deployed_channels] = ai_agent_deployed_channels
    end
  end

  def update_configs
    current_or_new_configs.update(config: freddy_configs.deep_merge(freddy_config_params).with_indifferent_access) if freddy_config_params.present?
    FreddySuggesterConfigs.new(params: suggester_params).update
    ServiceBot::Portal::SaveConfigs.new(
      account: current_account,
      portal: current_portal,
      freddy_configs: freddy_configs
    ).call
  end

  def freddy_config_params
    permitted_params.slice(
      :va_summarize, :multi_lingual_support, :sa_generator,
      :freddy_insights, :ticket_summary, :ticket_resolution_notes,
      :response_suggester, :writing_assistant, :email_bot, :translations,
      :test_case_generator, :freddy_post_incident_report, :initiating_change_suggester, :survey_assist, :virtual_agent_portal, :kbase_insights
    )
  end

  def suggester_params
    permitted_params.slice(:ticket_field_suggester, :similar_incident_suggester)
  end

  def permitted_params
    @permitted_params ||= params.require(:freddy_config).permit(DEFAULT_CONFIGS.keys)
  end

  def check_feature
    return if current_account.freddy_config? && current_account.plan_name.in?([:enterprise, :pro, :businessteampro])
    render_request_error(:feature_not_available, :forbidden)
  end

  def freddy_configs
    current_or_new_configs.config || {}
  end

  def current_or_new_configs
    current_configs || new_configs
  end

  def current_configs
    current_account.configs.freddy
  end

  def new_configs
    current_account.configs.new(config_type: Config::TYPES[:freddy])
  end

  def validator
    @_validator ||= FreddyConfigsValidation.new(params)
  end

  def update_ml_sugggestions
    return if permitted_params[:va_summarize].nil? || current_account.mee_va_legacy_cx?
    update_slack_config
    update_msteams_config
  end

  def slack_app
    @_slack_app ||= current_account.installed_app_data(:service_bot_slack)
  end

  def update_slack_config
    return if slack_app.blank?
    update_va_for_all_workspaces
  end

  def update_va_for_all_workspaces
    va_enabled = permitted_params[:va_summarize]
    return if va_enabled && ai_agent_deployed_channels[:slack]

    ServiceBot::Slack::WorkspaceResource.all.each do |workspace|
      workspace.configs[:virtual_agent] = va_enabled
      workspace.save!
    end
  end

  def update_msteams_config
    return if msteams_app.blank?

    va_enabled = permitted_params[:va_summarize]
    return if va_enabled && ai_agent_deployed_channels[:msteams]

    msteams_app.configs[:inputs]['ml_suggestions'] = va_enabled
    msteams_app.save
  end

  def ai_agent_deployed_channels
    @_ai_agent_deployed_channels ||= current_account.chat_ai_agent_deployed_channels
  end

  def update_agent_skills
    return if permitted_params[:agent_skills].nil? || !(Account.current.itsm_irp_agent_skills? && Account.current.skill_based_routing_enabled?)

    skill_config = FreddyConfigs::agent_skills_config
    ::Config.skill = { enabled: permitted_params[:agent_skills], eligible: skill_config[:eligible], is_migration_done: false, is_computation_done: false }
  end

  def update_skillset_config
    return if permitted_params[:skillset].nil?

    skillset_config = FreddyConfigs.skillset_config
    skillset_config[:training_started_at] = Time.zone.now.utc.iso8601 if permitted_params[:skillset] && skillset_config[:training_started_at].blank?

    ::Config.skillset = skillset_config.merge(enabled: permitted_params[:skillset])
  end

  def msteams_app
    @_msteams_app ||= current_account.installed_app_data(:msteams)
  end
end
