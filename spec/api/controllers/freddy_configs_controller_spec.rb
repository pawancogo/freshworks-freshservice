# frozen_string_literal: true

require 'spec_helper'

STS_GEO_RESPONSE_DEFAULTS = {
  'geo_limitation_consent' => false,
  'sts_onboarded' => false,
  'sts_enablement_time' => nil
}.freeze

AI_AGENT_DEPLOYED_CHANNELS_DEFAULT = {
  'slack' => false,
  'msteams' => false,
  'gchat' => false,
  'support_portal' => false
}.freeze

FREDDY_CONFIGS_SHOW_EXTRAS = STS_GEO_RESPONSE_DEFAULTS.merge(
  'ai_agent_deployed_channels' => AI_AGENT_DEPLOYED_CHANNELS_DEFAULT
).freeze

RSpec.describe FreddyConfigsController, type: :controller do
  include IntegrationsHelper
  include ActiveSupport::Testing::TimeHelpers
  before { setup }

  before_all do
    @account.reload
    @account.make_current
    @portal = @account.main_portal_from_cache.make_current
    Config.where(config_type: Config::TYPES[:freddy]).destroy_all
  end

  before(:each) do
    allow_any_instance_of(FreddyConfigsController).to receive(:check_privilege).and_return(true)
    allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
    allow_any_instance_of(Account).to receive(:ai_copilot_sts_geo_slider?).and_return(false)
    # Isolate from fixture PI / sts_default_region so full-config snapshots match STS_GEO_RESPONSE_DEFAULTS.
    allow(FreddyConfigs).to receive(:geo_limitation_consent?).and_return(false)
  end

  context 'Updating ml_tfs Config on freddy config change' do
    it 'Updates ml_tfs config once the toggle is enabled' do
      allow_any_instance_of(Account).to receive(:ml_tfs).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_config?).and_return(true)
      put :update, format: 'json', params: { freddy_config: { ticket_field_suggester: true } }
      expect(response.status).to eq(200)
      expect(Config.ml_tfs_config[:enabled]).to eq(true)
    end
    it 'Returns if config already exists' do
      allow_any_instance_of(Account).to receive(:freddy_config?).and_return(true)
      put :update, format: 'json', params: { freddy_config: { ticket_field_suggester: false } }
      expect(response.status).to eq(200)
      expect(Config.ml_tfs_config[:enabled]).to eq(false)
    end
  end

  context 'when fetch freddy content config is called' do
    context 'when fetch freddy content config is not present' do
      it 'returns empty hash' do
        create_skill_config
        allow_any_instance_of(Account).to receive(:freddy_config?).and_return(true)
        get :show, format: 'json'
        response_body = JSON.parse(response.body).symbolize_keys
        expect(response.status).to eq(200)
        expect(response_body).to eq(configs: {
          'email_bot' => false, 'freddy_insights' => false,
          'multi_lingual_support' => false, 'response_suggester' => false, 'sa_generator' => false,
          'ticket_resolution_notes' => false, 'ticket_summary' => false, 'va_summarize' => false,
          'ticket_field_suggester' => false, 'similar_incident_suggester' => true, 'writing_assistant' => false,
          'translations' => false, 'test_case_generator' => false, 'freddy_post_incident_report' => false, 'initiating_change_suggester' => false, 'survey_assist' => true, 'virtual_agent_portal' => false, 'kbase_insights' => false, 'agent_skills' => false, 'skillset' => false
        }.merge(FREDDY_CONFIGS_SHOW_EXTRAS))
      end
    end

    context 'when fetch freddy content config is present' do
      it 'returns config hash' do
        create_freddy_config
        create_skill_config
        allow_any_instance_of(Account).to receive(:freddy_config?).and_return(true)
        get :show, format: 'json'
        response_body = JSON.parse(response.body).symbolize_keys
        expect(response.status).to eq(200)
        expect(response_body).to eq(configs: {
          'email_bot' => false, 'freddy_insights' => false,
          'multi_lingual_support' => false, 'response_suggester' => false, 'sa_generator' => false,
          'ticket_resolution_notes' => false, 'ticket_summary' => false, 'va_summarize' => false,
          'ticket_field_suggester' => false, 'similar_incident_suggester' => true, 'writing_assistant' => false,
          'translations' => false, 'test_case_generator' => false, 'freddy_post_incident_report' => false, 'initiating_change_suggester' => false, 'survey_assist' => true, 'virtual_agent_portal' => false, 'kbase_insights' => false, 'agent_skills' => false, 'skillset' => false
        }.merge(FREDDY_CONFIGS_SHOW_EXTRAS))
      end
    end

    context 'ai_agent_deployed_channels in freddy config GET' do
      before do
        create_skill_config
        allow_any_instance_of(Account).to receive(:freddy_config?).and_return(true)
      end

      it 'returns deployment flags from account when agent studio is enabled' do
        allow_any_instance_of(Account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:chat_ai_agent_deployed_channels).and_return(
          slack: true,
          msteams: false,
          gchat: true,
          support_portal: false
        )

        get :show, format: 'json'

        response_body = JSON.parse(response.body).symbolize_keys
        expect(response_body[:configs]['ai_agent_deployed_channels']).to eq(
          'slack' => true,
          'msteams' => false,
          'gchat' => true,
          'support_portal' => false
        )
      end

      it 'returns all false when agent studio is disabled' do
        allow_any_instance_of(Account).to receive(:chat_ai_agent_studio_enabled?).and_return(false)

        get :show, format: 'json'

        response_body = JSON.parse(response.body).symbolize_keys
        expect(response_body[:configs]['ai_agent_deployed_channels']).to eq(AI_AGENT_DEPLOYED_CHANNELS_DEFAULT)
      end
    end
  end

  context 'sts_onboarded in freddy config GET' do
    before do
      create_skill_config
      allow_any_instance_of(Account).to receive(:freddy_config?).and_return(true)
    end

    it 'returns sts_onboarded true when geo slider flag is on and PI stores sts_onboarded' do
      allow_any_instance_of(Account).to receive(:ai_copilot_sts_geo_slider?).and_return(true)
      Config.predictive_intelligence = {
        'ticket_response_suggestion' => {
          'similar_incidents' => { 'state' => true, 'sts_onboarded' => true }
        }
      }
      get :show, format: 'json'
      response_body = JSON.parse(response.body).symbolize_keys
      expect(response_body[:configs]['sts_onboarded']).to be(true)
      Config.destroy_predictive_intelligence!
    end

    it 'returns sts_onboarded false when geo slider flag is off even if PI has sts_onboarded' do
      Config.predictive_intelligence = {
        'ticket_response_suggestion' => {
          'similar_incidents' => { 'state' => true, 'sts_onboarded' => true }
        }
      }
      expect(FreddyConfigs).not_to receive(:sts_onboarded?)
      get :show, format: 'json'
      response_body = JSON.parse(response.body).symbolize_keys
      expect(response_body[:configs]['sts_onboarded']).to eq(false)
      Config.destroy_predictive_intelligence!
    end
  end

  context 'available_copilot_license_count' do
    before do
      @agent = @account.agents.first || add_test_agent(@account)
      allow_any_instance_of(FreddyConfigsController).to receive(:api_current_user).and_return(@agent.user)
      allow_any_instance_of(Account).to receive(:freddy_config?).and_return(true)
      @account.make_current
    end

    it 'includes available_copilot_license_count when admin_eligible_for_copilot_banner? returns true' do
      create_skill_config
      allow_any_instance_of(Account).to receive(:admin_eligible_for_copilot_banner?).and_return(true)
      allow_any_instance_of(Account).to receive(:available_co_pilot_count).and_return(25)
      get :show, format: 'json'
      response_body = JSON.parse(response.body).symbolize_keys
      expect(response.status).to eq(200)
      expect(response_body[:configs]['available_copilot_license_count']).to eq(25)
    end

    it 'does not include available_copilot_license_count when admin_eligible_for_copilot_banner? returns false' do
      create_skill_config
      allow_any_instance_of(Account).to receive(:admin_eligible_for_copilot_banner?).and_return(false)
      get :show, format: 'json'
      response_body = JSON.parse(response.body).symbolize_keys
      expect(response.status).to eq(200)
      expect(response_body[:configs]).not_to have_key(:available_copilot_license_count)
    end
  end

  context 'when temp feature flag is disabled' do
    it 'returns 403 forbidden error' do
      allow_any_instance_of(Account).to receive(:freddy_config?).and_return(false)
      get :show, format: 'json'
      response_body = JSON.parse(response.body).symbolize_keys
      expect(response.status).to eq(403)
      expect(response_body).to eq({ code: 'feature_not_available', message: 'feature_not_available' })
    end
  end

  context 'when update freddy content config is called' do
    context 'when config is not present for the account' do
      it 'creates config and returns the updated config' do
        create_skill_config
        freddy_config_cache_key = MemcacheKeys.key(:freddy, Account.current.id)
        MemcacheKeys.delete_from_cache(freddy_config_cache_key)
        allow_any_instance_of(Account).to receive(:freddy_config?).and_return(true)
        put :update, format: 'json', params: { freddy_config: { va_summarize: false } }
        response_body = JSON.parse(response.body).symbolize_keys
        expect(response.status).to eq(200)
        expect(response_body).to eq(configs: {
          'email_bot' => false, 'freddy_insights' => false,
          'multi_lingual_support' => false, 'response_suggester' => false, 'sa_generator' => false,
          'ticket_resolution_notes' => false, 'ticket_summary' => false, 'va_summarize' => false,
          'ticket_field_suggester' => false, 'similar_incident_suggester' => true, 'writing_assistant' => false,
          'translations' => false, 'test_case_generator' => false, 'freddy_post_incident_report' => false, 'initiating_change_suggester' => false, 'survey_assist' => true, 'virtual_agent_portal' => false, 'kbase_insights' => false, 'agent_skills' => false, 'skillset' => false
        }.merge(FREDDY_CONFIGS_SHOW_EXTRAS))
      end
    end

    context 'when config is already present for the account' do
      it 'updates existing config and returns the updated config' do
        create_freddy_config
        allow_any_instance_of(Account).to receive(:freddy_config?).and_return(true)
        put :update, format: 'json', params: { freddy_config: { va_summarize: true, freddy_insights: true } }
        response_body = JSON.parse(response.body).symbolize_keys
        expect(response.status).to eq(200)
        expect(response_body).to include(configs: a_hash_including({
          'email_bot' => false, 'freddy_insights' => true,
          'multi_lingual_support' => false, 'response_suggester' => false, 'sa_generator' => false,
          'ticket_resolution_notes' => false, 'ticket_summary' => false, 'va_summarize' => true,
          'ticket_field_suggester' => false, 'similar_incident_suggester' => true, 'writing_assistant' => false,
          'translations' => false, 'test_case_generator' => false, 'freddy_post_incident_report' => false, 'initiating_change_suggester' => false, 'survey_assist' => true, 'virtual_agent_portal' => false, 'kbase_insights' => false, 'agent_skills' => nil
        }.merge(FREDDY_CONFIGS_SHOW_EXTRAS)))
      end
    end

    context 'when invalid valid is passed for boolean attribute' do
      it 'returns bad request error' do
        allow_any_instance_of(Account).to receive(:freddy_config?).and_return(true)
        put :update, format: 'json', params: { freddy_config: { va_summarize: 'hello' } }
        response_body = JSON.parse(response.body).symbolize_keys
        expect(response.status).to eq(400)
        expect(response_body).to eq({ description: 'Validation failed', errors: [{ 'code' => 'datatype_mismatch', 'field' => 'va_summarize', 'message' => 'The value provided is of type String.It should be of type Boolean' }] })
      end
    end
  end

  context 'Agent Assist Features' do
    it 'Check whether response_suggester and ticket_summary config is getting saved' do
      create_freddy_config
      create_skill_config
      allow_any_instance_of(Account).to receive(:freddy_config?).and_return(true)
      put :update, format: 'json', params: { freddy_config: { response_suggester: true, ticket_summary: true } }
      response_body = JSON.parse(response.body).symbolize_keys
      expect(response.status).to eq(200)
      expect(response_body).to eq(configs: {
        'email_bot' => false, 'freddy_insights' => false,
        'multi_lingual_support' => false, 'response_suggester' => true, 'sa_generator' => false,
        'ticket_summary' => true, 'va_summarize' => false, 'ticket_field_suggester' => false,
        'ticket_resolution_notes' => false, 'similar_incident_suggester' => true, 'writing_assistant' => false,
        'translations' => false, 'test_case_generator' => false, 'freddy_post_incident_report' => false, 'initiating_change_suggester' => false, 'survey_assist' => true, 'virtual_agent_portal' => false, 'kbase_insights' => false, 'agent_skills' => false, 'skillset' => false
      }.merge(FREDDY_CONFIGS_SHOW_EXTRAS))
      expect(FreddyConfigs.response_suggester_enabled?).to eq(true)
      expect(FreddyConfigs.ticket_summary_enabled?).to eq(true)
    end

    it 'Check whether ticket_resolution_notes config is getting saved' do
      create_freddy_config
      create_skill_config
      allow_any_instance_of(Account).to receive(:freddy_config?).and_return(true)
      put :update, format: 'json', params: { freddy_config: { ticket_resolution_notes: true } }
      response_body = JSON.parse(response.body).symbolize_keys
      expect(response.status).to eq(200)
      expect(response_body).to eq(configs: {
        'email_bot' => false, 'freddy_insights' => false,
        'multi_lingual_support' => false, 'response_suggester' => false, 'sa_generator' => false,
        'similar_incident_suggester' => true, 'ticket_field_suggester' => false, 'ticket_resolution_notes' => true,
        'ticket_summary' => false, 'va_summarize' => false, 'writing_assistant' => false,
        'translations' => false, 'test_case_generator' => false, 'freddy_post_incident_report' => false, 'initiating_change_suggester' => false, 'survey_assist' => true, 'virtual_agent_portal' => false, 'kbase_insights' => false, 'agent_skills' => false, 'skillset' => false
      }.merge(FREDDY_CONFIGS_SHOW_EXTRAS))
      expect(FreddyConfigs.ticket_resolution_notes_enabled?).to eq(true)
    end
  end

  context 'Writing Assistant Feature' do
    it 'updates freddy config when writing assistant is enabled' do
      create_freddy_config
      create_skill_config
      allow_any_instance_of(Account).to receive(:freddy_config?).and_return(true)
      put :update, format: 'json', params: { freddy_config: { writing_assistant: true } }
      expect(FreddyConfigs.writing_assistant_enabled?).to be_truthy
      expect(response).to have_http_status(:ok)
      expect(parsed_response).to eq('configs' => {
        'email_bot' => false, 'freddy_insights' => false,
        'multi_lingual_support' => false, 'response_suggester' => false, 'sa_generator' => false,
        'ticket_resolution_notes' => false, 'ticket_summary' => false, 'va_summarize' => false,
        'ticket_field_suggester' => false, 'similar_incident_suggester' => true, 'writing_assistant' => true,
        'translations' => false, 'test_case_generator' => false, 'freddy_post_incident_report' => false, 'initiating_change_suggester' => false, 'survey_assist' => true, 'virtual_agent_portal' => false, 'kbase_insights' => false, 'agent_skills' => false, 'skillset' => false
      }.merge(FREDDY_CONFIGS_SHOW_EXTRAS))
    end
  end

  context 'when freddy config params not present' do
    it 'does not update freddy configs' do
      create_freddy_config
      allow_any_instance_of(Account).to receive(:freddy_config?).and_return(true)
      put :update, format: 'json', params: { freddy_config: { similar_incident_suggester: true } }
      expect(response.status).to eq(200)
      expect(controller.send(:current_or_new_configs)).not_to receive(:update)
    end
  end

  context 'Post Incident Report Generator Feature' do
    it 'updates freddy config with freddy_post_incident_report as true' do
      create_freddy_config
      allow_any_instance_of(Account).to receive(:freddy_config?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
      put :update, format: 'json', params: { freddy_config: { freddy_post_incident_report: true } }
      expect(response).to have_http_status(:ok)
      expect(parsed_response['configs']['freddy_post_incident_report']).to be_truthy
      expect(FreddyConfigs.freddy_post_incident_report_enabled?).to be_truthy
    end
  end

  context 'instrumentation metrics' do
    before(:each) do
      @agent.make_current
    end
    it 'when freddy conversation insight toggled on/off ' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:freddy_config?).and_return(true)
      put :update, format: 'json', params: { freddy_insights: true }
      expect(response).to have_http_status(:ok)
    end
  end

  context 'Initiating Change Suggester Feature' do
    it 'updates freddy config with initiating_change_suggester as true' do
      create_freddy_config
      allow_any_instance_of(Account).to receive(:freddy_config?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
      put :update, format: 'json', params: { freddy_config: { initiating_change_suggester: true } }
      expect(response).to have_http_status(:ok)
      expect(parsed_response['configs']['initiating_change_suggester']).to be_truthy
      expect(FreddyConfigs.initiating_change_suggester_enabled?).to be_truthy
    end
  end

  context 'when config is not present for the account' do
    it 'creates config and returns the updated config' do
      freddy_config_cache_key = MemcacheKeys.key(:freddy, Account.current.id)
      MemcacheKeys.delete_from_cache(freddy_config_cache_key)
      allow_any_instance_of(Account).to receive(:freddy_config?).and_return(true)
      put :update, format: 'json', params: { freddy_config: { va_summarize: false } }
      expect(response.status).to eq(200)
    end
  end

  describe '#update_ml_sugggestions' do
    context 'when va_summarize is present and mee_va_legacy_cx is not enabled' do
      it 'calls update_slack_config and update_msteams_config' do
        create_msteams_installation
        create_slack_installation
        allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
        allow_any_instance_of(Account).to receive(:freddy_config?).and_return(true)
        allow_any_instance_of(Account).to receive(:mee_va_legacy_cx?).and_return(false)
        # Mock WorkspaceResource.all to return workspaces that can be updated
        workspace1 = double('WorkspaceResource', configs: {}, save!: true)
        allow(workspace1).to receive(:configs).and_return({})
        allow(workspace1.configs).to receive(:[]=)
        allow(ServiceBot::Slack::WorkspaceResource).to receive(:all).and_return([workspace1])
        allow_any_instance_of(Account).to receive(:chat_ai_agent_deployed_channels).and_return(
          slack: false, msteams: false, gchat: false, support_portal: false
        )
        put :update, format: 'json', params: { freddy_config: { va_summarize: true } }
        expect(Account.current.installed_applications.with_name('msteams').first.configs.dig(:inputs, 'ml_suggestions')).to be true
        expect(workspace1.configs).to have_received(:[]=).with(:virtual_agent, true)
      end

      it 'does not enable virtual_agent on slack workspaces when an ai agent is deployed on slack' do
        create_msteams_installation
        create_slack_installation
        allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
        allow_any_instance_of(Account).to receive(:freddy_config?).and_return(true)
        allow_any_instance_of(Account).to receive(:mee_va_legacy_cx?).and_return(false)
        allow_any_instance_of(Account).to receive(:chat_ai_agent_deployed_channels).and_return(
          slack: true, msteams: false, gchat: false, support_portal: false
        )
        workspace1 = double('WorkspaceResource')
        allow(workspace1).to receive(:configs).and_return({})
        allow(workspace1.configs).to receive(:[]=)
        allow(workspace1).to receive(:save!)
        allow(ServiceBot::Slack::WorkspaceResource).to receive(:all).and_return([workspace1])

        put :update, format: 'json', params: { freddy_config: { va_summarize: true } }

        expect(workspace1.configs).not_to have_received(:[]=).with(:virtual_agent, true)
        expect(workspace1).not_to have_received(:save!)
      end

      it 'does not enable ml_suggestions on msteams when an ai agent is deployed on msteams' do
        create_msteams_installation
        allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
        allow_any_instance_of(Account).to receive(:freddy_config?).and_return(true)
        allow_any_instance_of(Account).to receive(:mee_va_legacy_cx?).and_return(false)
        allow_any_instance_of(Account).to receive(:chat_ai_agent_deployed_channels).and_return(
          slack: false, msteams: true, gchat: false, support_portal: false
        )
        allow(ServiceBot::Slack::WorkspaceResource).to receive(:all).and_return([])

        put :update, format: 'json', params: { freddy_config: { va_summarize: true } }

        expect(Account.current.installed_applications.with_name('msteams').first.configs.dig(:inputs, 'ml_suggestions')).to eq(false)
      end
    end

    context 'when va_summarize is not present' do
      it 'does not call update_slack_config and update_msteams_config' do
        allow(controller).to receive(:update_slack_config)
        allow(controller).to receive(:update_msteams_config)
        put :update, format: 'json', params: { freddy_config: { freddy_insights: true } }
        expect(controller).not_to have_received(:update_slack_config)
        expect(controller).not_to have_received(:update_msteams_config)
      end
    end

    context 'when mee_va_legacy_cx is enabled' do
      it 'does not call update_slack_config and update_msteams_config' do
        allow(controller).to receive(:update_slack_config)
        allow(controller).to receive(:update_msteams_config)
        allow_any_instance_of(Account).to receive(:mee_va_legacy_cx?).and_return(true)
        put :update, format: 'json', params: { freddy_config: { va_summarize: true } }
        expect(controller).not_to have_received(:update_slack_config)
        expect(controller).not_to have_received(:update_msteams_config)
      end
    end
  end

  describe '#update_slack_workspace' do
    it 'updates all the workspace virtual_agent config' do
      workspace_resource = double(
        Integrations::IntegratedResource,
        remote_integratable_id: 'ABCD1234',
        config_data: {
          workspace_name: 'TestWorkspace',
          channel_id: 12345,
          notifications: {
            ticket_status_change: true,
            ticket_reply: true,
            sr_approval: true,
            change_approval: true
          },
          virtual_agent: true
        }
      )
      allow(ServiceBot::Slack::WorkspaceResource).to receive(:all).and_return([workspace_resource])
      allow(workspace_resource).to receive(:configs=)
      allow(workspace_resource).to receive(:save!).and_return(true)
      allow(ServiceBot::Slack::CurrentWorkspace).to receive(:new).with(workspace_id: 'ABCD1234').and_return(workspace_resource)
      allow(workspace_resource).to receive(:configs).and_return(workspace_resource.config_data)
      allow(Account.current).to receive(:installed_app_data).with(:service_bot_slack).and_return(double('Integrations::InstalledApplication'))
      allow(Account.current).to receive(:installed_app_data).with(:msteams).and_return(nil)
      allow(controller).to receive(:current_account).and_return(@account)
      allow(Account).to receive(:current).and_return(@account)
      allow(Account.current).to receive(:freddy_config?).and_return(true)
      put :update, format: 'json', params: { freddy_config: { va_summarize: false } }
      expect(workspace_resource.config_data[:virtual_agent]).to eq(false)
    end

    context 'when slack_app is blank' do
      it 'doesnt update anything' do
        allow(controller).to receive(:current_account).and_return(@account)
        allow(Account).to receive(:current).and_return(@account)
        allow(Account.current).to receive(:freddy_config?).and_return(true)
        allow(Account.current).to receive(:installed_app_data).with(:service_bot_slack).and_return(nil)
        allow(Account.current).to receive(:installed_app_data).with(:msteams).and_return(nil)
        put :update, format: 'json', params: { freddy_config: { va_summarize: false } }
      end
    end
  end

  context 'when kbase_insight_v2 setting button is clicked' do
    it 'calls update on configs with kbase_insights param' do
      allow(Account).to receive(:current).and_return(@account)
      configs = double(Config, config: {'va_summarize': false})
      allow_any_instance_of(described_class).to receive(:check_feature).and_return(true)
      allow_any_instance_of(described_class).to receive(:current_or_new_configs).and_return(configs)
      expect(configs).to receive(:update).with(config: {'va_summarize': false, 'kbase_insights': true })
      put :update, format: 'json', params: { kbase_insights: true }
    end
  end

  context 'ai_copilot_sts_geo_slider is on' do
    before do
      allow_any_instance_of(Account).to receive(:ai_copilot_sts_geo_slider?).and_return(true)
      allow(FreddyConfigs).to receive(:geo_limitation_consent?).and_call_original
    end

    it 'includes geo_limitation_consent, sts_onboarded, sts_enablement_time from FreddyConfigs in show response' do
      create_skill_config
      allow_any_instance_of(Account).to receive(:freddy_config?).and_return(true)
      allow(Config).to receive(:predictive_intelligence_config).and_return(
        { 'ticket_response_suggestion' => { 'similar_incidents' => {
          'geo_limitation_consent' => true,
          'sts_onboarded' => true,
          'sts_enablement_time' => 1_700_000_000_000
        } } }
      )
      allow(Account.current).to receive(:sts_in_default_region?).and_return(false)
      get :show, format: 'json'
      configs = parsed_response['configs']
      expect(configs['geo_limitation_consent']).to be true
      expect(configs['sts_onboarded']).to be true
      expect(configs['sts_enablement_time']).to eq(1_700_000_000_000)
    end

    it 'sets geo_limitation_consent when enabling similar_incident_suggester (sts geo slider)' do
      create_freddy_config
      allow_any_instance_of(Account).to receive(:freddy_config?).and_return(true)
      allow(Account.current).to receive(:sts_in_default_region?).and_return(false)
      allow_any_instance_of(Account).to receive(:features_included?).and_wrap_original do |method, feature|
        if feature == :predictive_intelligence
          true
        else
          method.call(feature)
        end
      end
      pi_store = {
        'ticket_response_suggestion' => {
          'similar_incidents' => { 'state' => true, 'geo_limitation_consent' => false }
        }
      }
      allow(Config).to receive(:predictive_intelligence_config).and_return(pi_store)
      put :update, format: 'json', params: { freddy_config: { similar_incident_suggester: true } }
      expect(response).to have_http_status(:ok)
      expect(FreddyConfigs.geo_limitation_consent?).to be true
    end
  end

  context 'ai_copilot_sts_geo_slider is off' do
    it 'returns default geo keys (false/nil) without reading sts FreddyConfigs methods' do
      allow_any_instance_of(Account).to receive(:freddy_config?).and_return(true)
      expect(FreddyConfigs).not_to receive(:sts_onboarded?)
      expect(FreddyConfigs).not_to receive(:sts_enablement_time)
      get :show, format: 'json'
      configs = parsed_response['configs']
      expect(configs['geo_limitation_consent']).to eq(false)
      expect(configs['sts_onboarded']).to eq(false)
      expect(configs['sts_enablement_time']).to be_nil
    end
  end

  context 'when agent skill based routing button is clicked' do
    it 'calls update on configs with agent_skills param' do
      allow(Account).to receive(:current).and_return(@account)
      allow_any_instance_of(Account).to receive(:itsm_irp_agent_skills?).and_return(true)
      allow_any_instance_of(Account).to receive(:skill_based_routing_enabled?).and_return(true)
      configs = double(Config, config: {'enabled': false, eligible: false, is_migration_done: false, is_computation_done: false})
      allow_any_instance_of(described_class).to receive(:check_feature).and_return(true)
      allow_any_instance_of(described_class).to receive(:current_or_new_configs).and_return(configs)
      put :update, format: 'json', params: { agent_skills: true }
      expect(FreddyConfigs.agent_skill_routing_enabled?).to be_truthy
    end
  end

  context '#skillset' do
    before do
      allow(Account).to receive(:current).and_return(@account)
      allow(described_class).to receive(:check_feature).and_return(true)
      allow(@account).to receive(:freddy_config?).and_return(true)
      allow(@account).to receive(:freddy_skillsets_enabled?).and_return(true)
      create_skillset_config
    end

    def update_skillset(value)
      put :update, format: :json, params: { freddy_config: { skillset: value } }
    end

    def expect_skillset_config(enabled:, training_started_at:)
      config = Config.skillset_config

      expect(config[:enabled]).to eq(enabled)
      expect(config[:training_started_at]).to eq(training_started_at)
    end

    let(:t1) { Time.utc(2026, 4, 16, 10, 0, 0) }
    let(:t2) { Time.utc(2026, 4, 17, 10, 0, 0) }
    let(:t3) { Time.utc(2026, 4, 18, 10, 0, 0) }

    context 'when skillset param is nil' do
      it 'does not update config' do
        original_config = Config.skillset_config

        put :update, format: :json, params: { freddy_config: {} }

        expect(Config.skillset_config).to eq(original_config)
      end
    end

    context 'when enabling skillset for the first time' do
      it 'sets enabled true and initializes training_started_at' do
        travel_to(t1) { update_skillset(true) }

        expect(response).to have_http_status(:ok)

        expect_skillset_config(
          enabled: true,
          training_started_at: t1.iso8601
        )
      end
    end

    context 'when enabling again' do
      it 'does not overwrite training_started_at' do
        travel_to(t1) { update_skillset(true) }
        initial_time = Config.skillset_config[:training_started_at]

        travel_to(t2) { update_skillset(true) }

        expect(response).to have_http_status(:ok)

        expect_skillset_config(
          enabled: true,
          training_started_at: initial_time
        )
      end
    end

    context 'when disabling after enabling' do
      it 'sets enabled false and preserves training_started_at' do
        travel_to(t1) { update_skillset(true) }
        initial_time = Config.skillset_config[:training_started_at]

        travel_to(t2) { update_skillset(false) }

        expect(response).to have_http_status(:ok)

        expect_skillset_config(
          enabled: false,
          training_started_at: initial_time
        )
      end
    end

    context 'when re-enabling after disable' do
      it 'sets enabled true and does not reset training_started_at' do
        travel_to(t1) { update_skillset(true) }
        initial_time = Config.skillset_config[:training_started_at]

        travel_to(t2) { update_skillset(false) }
        travel_to(t3) { update_skillset(true) }

        expect(response).to have_http_status(:ok)

        expect_skillset_config(
          enabled: true,
          training_started_at: initial_time
        )
      end
    end
  end

  def create_freddy_config
    Account.current.configs.new(config_type: Config::TYPES[:freddy], config: {
      'va_summarize': false,
      'freddy_insights': false
    }).save
  end

  def create_skill_config
    Account.current.configs.new(config_type: Config::TYPES[:skill], config: {
      'enabled': false,
      'eligible': false,
      'is_migration_done': false,
      'is_computation_done': false
    }).save
  end

  def create_skillset_config
    Account.current.configs.new(config_type: Config::TYPES[:skillset], config: { enabled: false, trained: false}).save
  end

  def create_msteams_installation
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Integrations::Msteams::BotMessenger).to receive(:push_auth_key_to_bot).and_return(:true)
    @account.installed_applications.with_name('msteams').destroy_all
    input_options = { inputs: { 'app_name' => 'msteams', 'tenant_id' => 'abe92291-f109-4e88-9d54-2259bb87bd6c', :channel_id => 7839866231326600314, 'version' => 'V2', 'ml_suggestions' => false } }
    create_installed_applications({ configs: input_options, account_id: @account.id, application_name: 'msteams' })
  end

  def create_slack_installation
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    @account.installed_applications.with_name('service_bot_slack').destroy_all
    input_options = { 'notifications' => { 'ticket_status_change' => true, 'ticket_reply' => true, 'sr_approval' => true, 'change_approval' => true }, 'virtual_agent' => false, 'workspace_name' => 'sample' }
    create_installed_applications({ configs: input_options, account_id: @account.id, application_name: 'service_bot_slack' })
  end
end
