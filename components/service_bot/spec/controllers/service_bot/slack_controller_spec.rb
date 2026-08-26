# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceBot::SlackController, type: :controller do
  include IntegrationsHelper
  routes { ServiceBot::Engine.routes }
  before { setup }

  before_all do
    @account.reload
    @account.make_current
  end

  describe '#show' do
    context 'when slack app is installed' do
      it 'renders features' do
        allow(ServiceBot::Actions::WhitelistedGroups).to receive(:new).with({ channel_type: 'slack', workspace_id: nil}).and_return(double('ServiceBot::Actions::WhitelistedGroups', groups: ServicebotBlueprint.render_as_hash(Faraday::Response.new(status: 200, body: { 'api_version': '1.0', 'data': { 'items': [] } })), view: :slack_groups))
        allow(@controller).to(receive(:check_privilege).and_return(true))
        install_slack_app
        get :show, format: 'json'
        expect(response.status).to eq(200)
        expect(JSON.parse(response.body).keys).to eq(%w[workspaces uninstall_in_progress installed virtual_agent_with_esm ai_agent_deployed])
      end

      it 'renders customize_button_url' do
        allow(ServiceBot::Actions::WhitelistedGroups).to receive(:new).with({ channel_type: 'slack', workspace_id: nil}).and_return(double('ServiceBot::Actions::WhitelistedGroups', groups: ServicebotBlueprint.render_as_hash(Faraday::Response.new(status: 200, body: { 'api_version': '1.0', 'data': { 'items': [] } })), view: :slack_groups))
        allow(@controller).to(receive(:check_privilege).and_return(true))
        install_slack_app(workspace_name: 'team')
        get :show, format: 'json'
        expect(response.status).to eq(200)
        expect(JSON.parse(response.body).keys).to eq(%w[workspaces uninstall_in_progress installed virtual_agent_with_esm ai_agent_deployed])
      end
    end

    context 'when whitelist groups presents' do
      let(:app_configs_double) { instance_double(ServiceBot::Slack::AppConfigs, call: app_configs_json) }
      let(:app_configs_json) { { some_key: 'some_value', whitelisted_groups: whitelisted_groups_list }.to_json }
      let(:whitelisted_groups_list) do
        [
          { 'id' => 1, 'channel_id' => '123', 'channel_name' => 'Channel 1' },
          { 'id' => 2, 'channel_id' => '234', 'channel_name' => 'Channel 2' }
        ]
      end
      let(:whitelisted_groups_service) { instance_double(ServiceBot::Actions::WhitelistedGroups, groups: whitelisted_groups_list) }
      let(:params) { { channel_type: 'slack' } }
      let(:whitelisted_groups) { ServiceBot::Actions::WhitelistedGroups.new(params) }
      let(:http_call) { instance_double('VirtualAgent::FreshconnectProxy') }
      let(:failure_response) { instance_double('Response', success?: false, body: nil) }

      it 'renders whitelist groups' do
        allow(ServiceBot::Actions::WhitelistedGroups).to receive(:new).with({ channel_type: 'slack', workspace_id: anything }).and_return(whitelisted_groups_service)
        allow(whitelisted_groups_service).to receive(:groups).and_return(whitelisted_groups_list)
        allow(@controller).to(receive(:check_privilege).and_return(true))
        install_slack_app

        # Mock Account.current and integrated_resources properly
        allow(Account).to receive(:current).and_return(@account)

        integrated_resource = double('Integrations::IntegratedResource',
                                     config_data: {},
                                     save!: true,
                                     remote_integratable_id: 'test-workspace-id')
        allow(integrated_resource).to receive(:config_data=)
        integrated_resources_relation = double('ActiveRecord::Relation')
        allow(integrated_resources_relation).to receive(:find_by).and_return(integrated_resource)
        allow(integrated_resources_relation).to receive(:one?).and_return(true)
        allow(integrated_resources_relation).to receive(:to_a).and_return([integrated_resource])
        allow(integrated_resources_relation).to receive(:map).and_return([ServiceBot::Slack::WorkspaceResource.new(resource: integrated_resource)])
        slack_app = @account.slack_app
        allow(slack_app).to receive(:integrated_resources).and_return(integrated_resources_relation)
        allow(Account.current).to receive(:slack_app).and_return(slack_app)

        get :show, format: 'json'
        expect(response.status).to eq(200)
        response_body = JSON.parse(response.body)
        expect(response_body['workspaces']).to be_present
        workspace = response_body['workspaces'].first
        virtual_agent_config = workspace['feature_configs'].find { |fc| fc['name'] == 'virtual_agent' }
        expect(virtual_agent_config['configs']['whitelisted_groups']).to eq(whitelisted_groups_list)
      end

      it 'renders empty whitelisted groups when get whitelist group call is not successful' do
        failed_service = instance_double(ServiceBot::Actions::WhitelistedGroups, groups: [])
        allow(ServiceBot::Actions::WhitelistedGroups).to receive(:new).with({ channel_type: 'slack', workspace_id: anything }).and_return(failed_service)
        allow(@controller).to(receive(:check_privilege).and_return(true))
        install_slack_app

        # Mock Account.current and integrated_resources properly
        allow(Account).to receive(:current).and_return(@account)

        integrated_resource = double('Integrations::IntegratedResource',
                                     config_data: {},
                                     save!: true,
                                     remote_integratable_id: 'test-workspace-id')
        allow(integrated_resource).to receive(:config_data=)
        integrated_resources_relation = double('ActiveRecord::Relation')
        allow(integrated_resources_relation).to receive(:find_by).and_return(integrated_resource)
        allow(integrated_resources_relation).to receive(:one?).and_return(true)
        allow(integrated_resources_relation).to receive(:to_a).and_return([integrated_resource])
        allow(integrated_resources_relation).to receive(:map).and_return([ServiceBot::Slack::WorkspaceResource.new(resource: integrated_resource)])
        slack_app = @account.slack_app
        allow(slack_app).to receive(:integrated_resources).and_return(integrated_resources_relation)
        allow(Account.current).to receive(:slack_app).and_return(slack_app)

        get :show, format: 'json'
        expect(response.status).to eq(200)
        response_body = JSON.parse(response.body)
        workspace = response_body['workspaces'].first
        virtual_agent_config = workspace['feature_configs'].find { |fc| fc['name'] == 'virtual_agent' }
        expect(virtual_agent_config['configs']['whitelisted_groups']).to eq([])
      end
    end
    context 'when slack app is not installed' do
      it 'renders only installation info' do
        allow(@controller).to(receive(:check_privilege).and_return(true))
        @account.installed_applications.with_name('service_bot_slack').destroy_all
        get :show, format: 'json'
        installed_info = %w[uninstall_in_progress installed virtual_agent_with_esm ai_agent_deployed]
        expect(JSON.parse(response.body).keys).to eq(installed_info)
      end
    end
  end

  describe '#destroy' do
    context 'when uninstall button is clicked' do
      it 'should delete the slack' do
        allow(ServiceBot::Actions::WhitelistedGroups).to receive(:new).with({ channel_type: 'slack' }).and_return(double('ServiceBot::Actions::WhitelistedGroups', groups: ServicebotBlueprint.render_as_hash(Faraday::Response.new(status: 200, body: { 'api_version': '1.0', 'data': { 'items': [] } })), view: :slack_groups))
        allow(@controller).to(receive(:check_privilege).and_return(true))
        install_slack_app
        delete :destroy
        expect(response).to have_http_status(204)
      end
      it 'should not throw error when installed app is nil' do
        allow(@controller).to(receive(:check_privilege).and_return(true))
        @account.installed_applications.with_name('service_bot_slack').destroy_all
        delete :destroy
        expect(response).to have_http_status(204)
      end
    end

    context 'when delete button is clicked' do
      it 'calls delete_slack_workspace' do
        allow(Account).to receive(:current).and_return(@account)
        remove_workspace_instance = instance_double(ServiceBot::Slack::Workspace::Remove)
        allow(ServiceBot::Slack::Workspace::Remove).to receive(:new).and_return(remove_workspace_instance)
        allow(remove_workspace_instance).to receive(:call)
        expect(remove_workspace_instance).to receive(:call)
        delete :destroy, params: { workspace_id: 'ABCD1234' }
      end
    end

  end

  def install_slack_app(options = {})
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    @account.installed_applications.with_name('service_bot_slack').destroy_all
    input_options = { 'testing_mode': false, 'notifications' => { 'ticket_status_change' => true, 'ticket_reply' => true, 'sr_approval' => true, 'change_approval' => true }, 'virtual_agent' => true, 'workspace_name' => options[:workspace_name] }
    create_installed_applications({ configs: input_options, account_id: @account.id, application_name: 'service_bot_slack' })
  end

  def installed_app_double
    user1 = create_dummy_customer
    @installed_app_double ||= instance_double(Integrations::InstalledApplication, configs: {
      "notifications": {
        "ticket_reply": true,
        "ticket_status_change": true,
        "sr_approval": true,
        "change_approval": true,
      },
      "virtual_agent": true,
      "mandate_business_rules": true,
      "va_auto_incident_creation": true,
      "testing_mode": true,
      "testing_group": {
        "channel_name": 'test channel',
        "users": [user1.id]
      }
    }
    )
  end

  def validator_double
    @_validator_double ||= double('Validator', valid?: true)
  end

  describe '#update' do
    context 'when valid' do
      context 'when whitelist service call is successful' do
        let(:update_params) do
          {
            "configs":{
              "testing_group": {
                  "channel_name": 'test channel'
              }
            }
          }
        end
        before do
          allow_any_instance_of(Account).to receive(:mee_va_legacy_cx?).and_return(true)
          allow(ServiceBot::Slack::WhitelistGroupsService).to receive(:new).and_return(double('WhitelistGroupsService', call: true))
          allow(ServiceBot::Validators::SlackValidation).to receive(:new).and_return(validator_double)
          allow_any_instance_of(Account).to receive(:installed_app_data).with(:service_bot_slack).and_return(installed_app_double)
          allow(installed_app_double).to receive(:configs=).with(instance_of(Hash)).and_return(installed_app_double.configs)
          allow(installed_app_double).to receive(:save!).and_return(true)
        end

        it 'update workspace_configs with multi slack workspace' do
          installed_application = double(Integrations::InstalledApplication, save:true)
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
          allow(workspace_resource).to receive(:configs).and_return(workspace_resource.config_data)
          allow(workspace_resource).to receive(:configs=)
          allow(workspace_resource).to receive(:save!).and_return(true)
          allow(account).to receive(:slack_app).and_return(installed_application)
          app_configs_double = instance_double(ServiceBot::Slack::AppConfigs)
          allow(ServiceBot::Slack::AppConfigs).to receive(:new).and_return(app_configs_double)
          allow(app_configs_double).to receive(:call).and_return({})
          allow(ServiceBot::Slack::WorkspaceResource).to receive(:new).with(workspace_id: 'ABCD1234').and_return(workspace_resource)
          put :update, params: {workspace_id: 'ABCD1234', collaborate: {enabled: true}, configs: {virtual_agent: true}}, format: :json
          expect(response.status).to eq(200)
        end

        it 'updates the app settings' do
          allow(ServiceBot::VaTestingConfig).to receive(:new).and_return(double('VaTestingConfig', call: { configs: {} }))
          app_configs_double = instance_double(ServiceBot::Slack::AppConfigs)
          allow(ServiceBot::Slack::AppConfigs).to receive(:new).and_return(app_configs_double)
          allow(app_configs_double).to receive(:call).and_return({ workspaces: [], installed: true, uninstall_in_progress: false, virtual_agent_with_esm: false })
          put :update, params: update_params, format: :json
          expect(JSON.parse(response.body, symbolize_names: true)).not_to be_empty
          expect(response.status).to eq(200)
        end
        it 'updates testing config' do
          service_instance = instance_double(ServiceBot::VaTestingConfig)
          expect(ServiceBot::VaTestingConfig).to receive(:new)
            .with(:slack, installed_app_double.configs, update_params[:configs])
            .and_return(service_instance)
          expect(service_instance).to receive(:call).and_return({ configs: { testing_group: { channel_name: 'test channel' } } })
          app_configs_double = instance_double(ServiceBot::Slack::AppConfigs)
          allow(ServiceBot::Slack::AppConfigs).to receive(:new).and_return(app_configs_double)
          allow(app_configs_double).to receive(:call).and_return({ workspaces: [], installed: true, uninstall_in_progress: false, virtual_agent_with_esm: false })
          put :update, params: update_params, format: :json
          expect(JSON.parse(response.body, symbolize_names: true)).not_to be_empty
          expect(installed_app_double.configs).to include(testing_group: include(channel_name: 'test channel'))
          expect(response.status).to eq(200)
        end

        it 'does not update testing config when testing_config_in_params? is false' do
          app_configs_double = instance_double(ServiceBot::Slack::AppConfigs)
          allow(ServiceBot::Slack::AppConfigs).to receive(:new).and_return(app_configs_double)
          allow(app_configs_double).to receive(:call).and_return({ workspaces: [], installed: true, uninstall_in_progress: false, virtual_agent_with_esm: false })
          put :update, params: { "configs": {
              "virtual_agent": true,
              "mandate_business_rules": true,
            },
          }, format: :json
          expect(ServiceBot::VaTestingConfig).not_to receive(:new)
          expect(response.status).to eq(200)
        end

        it 'handles exception and renders request error when VaTestingConfig raises an error' do
          allow(ServiceBot::VaTestingConfig).to receive(:new).and_raise(StandardError, 'Some error')
          allow(Rails.logger).to receive(:error)
          expect(Rails.logger).to receive(:error).with(/Failed to Update Slack Config :: Some error/)
          expect(controller).to receive(:render_request_error)
            .with(:va_config_update_failed, :unprocessable_entity, code: 'va_config_update_failed')
          put :update, params: update_params, format: :json
          expect(response.status).not_to eq(200)
        end
      end
      context 'when whitelist service call is not successful' do
        it 'renders error' do
          allow(ServiceBot::Slack::WhitelistGroupsService).to receive(:new).and_return(double('WhitelistGroupsService', call: false))
          allow(ServiceBot::Validators::SlackValidation).to receive(:new).and_return(validator_double)
          allow_any_instance_of(Account).to receive(:installed_app_data).with(:service_bot_slack).and_return(installed_app_double)
          allow(installed_app_double).to receive(:configs=).with(instance_of(Hash)).and_return(installed_app_double.configs)
          allow(installed_app_double).to receive(:save!).and_return(true)
          put :update, params: { "configs": {
            "notifications": {
              "ticket_reply": true,
              "ticket_status_change": true,
              "sr_approval": true,
              "change_approval": true,
            },
            "virtual_agent": true,
            "mandate_business_rules": true,
            "auto_incident_creation": true
          },
                                 "collaboration": {
                                   "enabled": true
                                 }
          }, format: :json
          JSON.parse(response.body, symbolize_names: true)
          expect(response.status).to eq(422)
        end
      end
    end

    context 'when invalid' do
      it 'renders error' do
        allow(ServiceBot::Slack::WhitelistGroupsService).to receive(:new).and_return(double('WhitelistGroupsService', call: true))
        allow_any_instance_of(ServiceBot::Validators::SlackValidation).to receive(:valid?).and_return(false)
        allow_any_instance_of(Account).to receive(:installed_app_data).with(:service_bot_slack).and_return(installed_app_double)
        allow(installed_app_double).to receive(:configs=).with(instance_of(Hash)).and_return(installed_app_double.configs)
        allow(installed_app_double).to receive(:save!).and_return(true)
        put :update, params: { "configs": {
          "notifications": {
            "ticket_reply": true,
            "ticket_status_change": true,
            "sr_approval": true,
            "change_approval": true,
          },
          "whitelisted_groups": [{ "id": '7839866231326801394' }, { "id": '7839866231326801720' }, { "channel_id": 'C07FQL6HS5U' }, { "channel_id": 'C07FQLPNM0E' }],
          "virtual_agent": true,
          "mandate_business_rules": true,
          "auto_incident_creation": true
        },
                               "collaboration": {
                                 "enabled": true
                               }
        }, format: :json
        expect(response.status).to eq(500)
      end
    end
  end

  describe '#update_collaboration_settings' do
    let(:collaboration_config) { double('CollaborationConfig', config: { slack: { enabled: false } }) }
    let(:params) { {} }
    subject { described_class.new }
    before do
      allow(subject).to receive(:collaboration_config).and_return(collaboration_config)
      allow(collaboration_config).to receive(:save!)
      allow(subject).to receive(:params).and_return(params)
    end

    context 'when params[:collaboration] is blank' do
      it 'does not update the collaboration configuration' do
        subject.send(:update_collaboration_settings)
        expect(collaboration_config).not_to have_received(:save!)
      end
    end

    context 'when params[:collaboration] is present' do
      let(:params) { { collaboration: { enabled: true } } }
      it 'updates the collaboration configuration and saves it' do
        workspace_resource = double(Integrations::IntegratedResource, remote_integratable_id: nil)
        allow(ServiceBot::Slack::WorkspaceResource).to receive(:new).with(workspace_id: nil).and_return(workspace_resource)
        expect(collaboration_config).to receive(:config=).with(hash_including(slack: { enabled: true, workspace_id: nil}))
        subject.send(:update_collaboration_settings)
        expect(collaboration_config).to have_received(:save!)
      end
    end

    context 'when workspace_id is present' do
      let(:params) { { collaboration: { enabled: true }, workspace_id: 'ABCD1234' } }
      it 'updates the collaboration configuration with workspace_id' do
        workspace_resource = double(
          Integrations::IntegratedResource,
          remote_integratable_id: 'ABCD1234'
        )
        allow(ServiceBot::Slack::WorkspaceResource).to receive(:new).with(workspace_id: 'ABCD1234').and_return(workspace_resource)
        expect(collaboration_config).to receive(:config=).with(hash_including(slack: { enabled: true, workspace_id: 'ABCD1234'}))
        subject.send(:update_collaboration_settings)
        expect(collaboration_config).to have_received(:save!)
      end
    end
  end

  describe '#permitted_config_params' do
    let(:allowed_params) do
      [
        :auto_incident_creation,
        :mandate_business_rules,
        :virtual_agent,
        { notifications: [:ticket_status_change, :ticket_reply, :sr_approval, :change_approval] }
      ]
    end
    before do
      stub_const('ALLOWED_CONFIG_PARAMS', allowed_params)
    end

    context 'when configs are blank' do
      it 'returns an empty hash' do
        allow(controller).to receive(:params).and_return(ActionController::Parameters.new(configs: nil))
        result = controller.send(:permitted_config_params)
        expect(result).to eq({})
      end
    end

    context 'when configs are present' do
      it 'permits allowed config params and excludes whitelisted_groups' do
        configs_params = {
          notifications: {
            ticket_status_change: true,
            ticket_reply: true
          },
          virtual_agent: true,
          mandate_business_rules: false,
          whitelisted_groups: [{ id: 'group_1' }, { id: 'group_2' }]
        }

        expected_params = {
          notifications: {
            ticket_status_change: true,
            ticket_reply: true
          },
          virtual_agent: true,
          mandate_business_rules: false
        }

        allow(controller).to receive(:params).and_return(ActionController::Parameters.new(configs: configs_params))
        result = controller.send(:permitted_config_params)
        expect(result).to eq(expected_params.with_indifferent_access)
      end
    end

    context 'when params[:opt_for_advance_va] is nil' do
      it 'does not call enable_flags or update_freddy_configs' do
        allow(controller).to receive(:params).and_return(ActionController::Parameters.new(configs: {}))
        expect(ServiceBot::GenAiConfigs).not_to receive(:enable_flags)
        expect(ServiceBot::GenAiConfigs).not_to receive(:update_freddy_configs)
        controller.send(:update_gen_ai_configs)
      end
    end

    context 'when params[:opt_for_advance_va] is true' do
      it 'calls enable_flags and update_freddy_configs with va_summarized: true' do
        allow(controller).to receive(:params).and_return(ActionController::Parameters.new({ opt_for_advance_va: true }))
        expect(ServiceBot::GenAiConfigs).to receive(:enable_flags)
        expect(ServiceBot::GenAiConfigs).to receive(:update_freddy_configs).with(va_summarized: true)
        controller.send(:update_gen_ai_configs)
      end
    end

    context 'when virtual_agent is true' do
      it 'calls enable_flags and update_freddy_configs with va_summarized: true' do
        allow_any_instance_of(Account).to receive(:mee_va_legacy_cx?).and_return(false)
        allow(controller).to receive(:params).and_return(ActionController::Parameters.new({configs: {virtual_agent: true }}))
        expect(ServiceBot::GenAiConfigs).to receive(:enable_flags)
        expect(ServiceBot::GenAiConfigs).to receive(:update_freddy_configs).with(va_summarized: true)
        controller.send(:update_gen_ai_configs)
      end
    end

    context 'when virtual_agent is false' do
      it 'doesnt calls update_freddy_configs with va_summarized: false' do
        allow_any_instance_of(Account).to receive(:mee_va_legacy_cx?).and_return(false)
        allow(controller).to receive(:params).and_return(ActionController::Parameters.new({configs: {virtual_agent: false }}))
        expect(ServiceBot::GenAiConfigs).not_to receive(:update_freddy_configs).with(va_summarized: true)
        controller.send(:update_gen_ai_configs)
      end
    end

    context 'when params[:opt_for_advance_va] is false' do
      it 'does not call update_freddy_configs' do
        allow(controller).to receive(:params).and_return(ActionController::Parameters.new({ opt_for_advance_va: false }))
        expect(ServiceBot::GenAiConfigs).not_to receive(:enable_flags)
        expect(ServiceBot::GenAiConfigs).to receive(:update_freddy_configs).with(va_summarized: false)
        controller.send(:update_gen_ai_configs)
      end
    end

    context 'when virtual agent is disabled for Slack' do
      it 'disables virtual agent for MS Teams as well' do
        allow(controller).to receive(:params).and_return(ActionController::Parameters.new({}))
        slack = instance_double(Integrations::InstalledApplication, configs: { "virtual_agent": true, })
        msteams = instance_double(Integrations::InstalledApplication, configs: { inputs: { "ml_suggestions": true, } })
        allow_any_instance_of(Account).to receive(:installed_app_data).with(:service_bot_slack).and_return(slack)
        allow_any_instance_of(Account).to receive(:installed_app_data).with(:msteams).and_return(msteams)
        expect(msteams).to receive(:save!)
        controller.send(:turn_off_msteams_ml_config)
        expect(Account.current.installed_app_data(:msteams).configs[:inputs]['ml_suggestions']).to eq(false)
      end
    end

    context 'when virtual agent is disabled for Slack and legacy flag is enabled' do
      it 'it does not disables virtual agent for MS Teams' do
        allow_any_instance_of(Account).to receive(:mee_va_legacy_cx?).and_return(true)
        allow(controller).to receive(:params).and_return(ActionController::Parameters.new({}))
        slack = instance_double(Integrations::InstalledApplication, configs: { "virtual_agent": true, })
        msteams = instance_double(Integrations::InstalledApplication, configs: { inputs: { "ml_suggestions": true, } })
        allow_any_instance_of(Account).to receive(:installed_app_data).with(:service_bot_slack).and_return(slack)
        allow_any_instance_of(Account).to receive(:installed_app_data).with(:msteams).and_return(msteams)
        controller.send(:turn_off_msteams_ml_config)
        expect(Account.current.installed_app_data(:msteams).configs[:inputs][:ml_suggestions]).to eq(true)
      end
    end

    context 'when virtual agent is disabled for Slack and MS teams instance is not present' do
      it 'it does not disables virtual agent for MS Teams as well' do
        allow(controller).to receive(:params).and_return(ActionController::Parameters.new({}))
        slack = instance_double(Integrations::InstalledApplication, configs: { "virtual_agent": true, })
        allow_any_instance_of(Account).to receive(:installed_app_data).with(:service_bot_slack).and_return(slack)
        allow_any_instance_of(Account).to receive(:installed_app_data).with(:msteams).and_return(nil)
        controller.send(:turn_off_msteams_ml_config)
        expect(Account.current.installed_app_data(:msteams)).to eq(nil)
      end
    end

    context 'when params contains opt_for_advance_va flag' do
      it 'va_summarized should return the value of  opt_for_advance_va' do
        allow(controller).to receive(:params).and_return(ActionController::Parameters.new({"opt_for_advance_va": true}))
        value = controller.send(:va_summarized)
        expect(value).to eq(true)
      end
    end

    context 'when params contains opt_for_advance_va flag' do
      it 'va_summarized should return the value of  opt_for_advance_va' do
        allow(controller).to receive(:params).and_return(ActionController::Parameters.new({"opt_for_advance_va": true}))
        value = controller.send(:va_summarized)
        expect(value).to eq(true)
      end
    end

    context 'when legacy account is disabled ' do
      it 'va_summarized should return ml_suggestion value from parameter' do
        allow_any_instance_of(Account).to receive(:mee_va_legacy_cx?).and_return(false)
        allow(controller).to receive(:permitted_config_params).and_return(ActionController::Parameters.new({"virtual_agent":true}))
        value = controller.send(:va_summarized)
        expect(value).to eq(true)
      end
    end

    context 'when legacy account is is enabled and mee_va_legacy_cx? is enabled' do
      it 'va_summarized should return false' do
        allow_any_instance_of(Account).to receive(:mee_va_legacy_cx?).and_return(true)
        allow(controller).to receive(:permitted_config_params).and_return(ActionController::Parameters.new({"virtual_agent":true}))
        value = controller.send(:va_summarized)
        expect(value).to eq(false)
      end
    end
  end

  describe '#workspaces' do
    it 'render workspaces_json' do
      params = {user_email: 'test@example.com'}
      workspace_json = { 'workspaces' => [{'id' => 'ABCD1234', 'name' => 'Workspace 1'}]}
      service_double = double('WorkspacesService', call: workspace_json)
      allow(ServiceBot::Slack::WorkspacesService).to receive(:new).with(params: an_instance_of(ActionController::Parameters)).and_return(service_double)
      get :workspaces, params: params, format: 'json'
      expect(JSON.parse(response.body)).to eq(workspace_json)
    end
  end

  describe '#ensure_workspace_access', account_mode: :msp do
    context 'when workspace_id is set to MSP_CLIENT_DISPLAY_ID (3)' do
      it 'grants access and returns HTTP 200' do
        get :show, params: { workspace_id: Client::MSP_CLIENT_DISPLAY_ID }, format: :json
        expect(response).to have_http_status(:ok)
      end
    end

    context 'when workspace_id is set to GLOBAL_WORKSPACE_DISPLAY_ID (1)' do
      it 'denies access and returns HTTP 403' do
        get :show, params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }, format: :json
        expect(response).to have_http_status(:forbidden)
      end
    end

    context 'when workspace_id parameter is missing' do
      it 'denies access and returns HTTP 403' do
        get :show, params: {}, format: :json
        expect(response).to have_http_status(:forbidden)
      end
    end
  end
end
