# frozen_string_literal: true

class IntegrationServices::Services::Freddy::Updater
  include ServiceBot::Constants

  def initialize(action = nil, application_name = nil)
    @action = action
    @application_name = application_name
    @account = Account.current
  end

  def call
    http_call
  end

  private

  def headers
    { 'authorization' => "Bearer #{::Freddy.jwt_token}",
      'Content-Type' => 'application/json' }
  end

  def url
    "#{MlServiceConfig[:freddy_advice][:base_path]}#{MlServiceConfig[:freddy_advice][:registration_path]}"
  end

  def payload
    {
      bots: [
        {
          account_id: @account.id,
          name: @account.name,
          domain: @account.full_domain,
          add_features: add_features,
          remove_features: remove_features,
          group_id: @account.main_portal_from_cache.id
        }
      ]
    }
  end

  def add_features
    [].tap do |features|
      features << FREDDY_VIRTUAL_AGENT_FEATURE
      features << FREDDY_EMAIL_SUGGESTER if @account.features_included?(:sas)
      features << FREDDY_REPLY_SUGGESTER
      features << FREDDY_TICKET_SUMMARY
      features << KBASE_INSIGHTS_V2 if kbase_insights_toggle_on?
      features << FS_VA_GEN_AI if @account.va_summarize_enabled? || @account.virtual_agent_portal_enabled?
      features << :fs_agent_assist_similar_incident if FreddyConfigs.similar_incident_suggester_enabled?
      features << :fs_kb_insights if !@account.freddy_insights_enabled? && @account.legacy_kb_insights? # when flag is switched off, add fs_kb_insights feature for legacy customers.
      features << COLLABORATION_CONVERSATION_SUMMARY if @account.can_install_conversation_summary?
      features << :freddy_translations if FreddyConfigs.translations?
      features << :test_case_generator if FreddyConfigs.test_case_generator_enabled?
      # For the writing assistant features to work, in Freddy, 'content_enhancement' feature should be enabled for the account.
      features << :content_enhancement if FreddyConfigs.writing_assistant_enabled?
      features << :post_incident_report if FreddyConfigs.freddy_post_incident_report_enabled?
      features << :related_changes if FreddyConfigs.initiating_change_suggester_enabled?
    end
  end

  def remove_features
    [].tap  do |output|
      output << KBASE_INSIGHTS_V2 unless kbase_insights_toggle_on?
      output << :fs_agent_assist_similar_incident unless FreddyConfigs.similar_incident_suggester_enabled?
      output << :content_enhancement unless FreddyConfigs.writing_assistant_enabled?
      output << :fs_kb_insights if @account.freddy_insights_enabled? && @account.legacy_kb_insights? # when flag is switched on, remove fs_kb_insights feature for legacy customers.
      output << :freddy_translations unless FreddyConfigs.translations?
      output << :test_case_generator unless FreddyConfigs.test_case_generator_enabled?
      output << :post_incident_report unless FreddyConfigs.freddy_post_incident_report_enabled?
      output << :related_changes unless FreddyConfigs.initiating_change_suggester_enabled?
    end
  end

  def http_call
    VirtualAgent::FreddyProxy.new(
      request_method: :put,
      url: url,
      headers: headers,
      body: payload,
      handler_type: :freddy).call
  end

  def kbase_insights_toggle_on?
    is_toggle_eligible = @account.kbase_insights_toggle_eligible?
    Rails.logger.info("ESM kbase_insights_toggle_on? flag debugging: #{@account.freddy_copilot_addon?} #{@account.addons_from_cache} #{::FreddyConfigs.kbase_insights?}") if
     !is_toggle_eligible && @account.esm_cloud_type?
    is_toggle_eligible ? FreddyConfigs.kbase_insights? : @account.freddy_insights_enabled?
  end
end
