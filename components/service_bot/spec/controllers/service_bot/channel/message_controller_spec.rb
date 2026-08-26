# frozen_string_literal: true

require_relative '../../../spec_helper'
require Rails.root.join('components/communication/spec/helpers/communication/zoom_helper.rb')
require Rails.root.join('components/communication/spec/helpers/communication/slack_helper.rb')
require(Rails.root.join('spec/controllers/integrations/service_bot/slack_installation_helper'))

def msteams_app_create
  allow_any_instance_of(Account).to receive(:installed_app_data).and_return(Integrations::InstalledApplication.new(configs: { inputs: { 'channel_id' => 345983475 } }))
end

def msteams_application
  Integrations::Application.find_by(name: 'msteams')
end

def teams_installed_app
  @_teams_installed_app ||= Integrations::InstalledApplication.find_by(application_id: msteams_application)
end

def msteams_workspace_app_upgraded_event_params
  { event: 'WORKSPACE_APP_UPGRADED', region: 'US', request_id: 'e310eb37-966f-4622-8d79-64e62365f270', received_at: '1709794775572', channel_type: 'MS_TEAMS', client: { application_id: '3', account_id: '1', channel_id: '7839866231326616589', owner_application_id: '3', organisation_id: '602133616274332345', channel_unique_id: 'abe92291-f109-4e88-9d54-2259bb87bd6c', account_domain: 'esm-sravan.freshttl.com', app_version: '5' }, app_users: [{ role: 1, user_id: 7839866231327378000, profile: { image: '', app_version: '2', bot: false, profile_id: 7839866231327378000, name: 'Shubham Mishra', is_bot: false, profile_unique_id: 'sample@freshservice.com', external_user_id: 'ac589211-71be-4633-b5b8-f9cdd938d057' }, email: 'sample@freshservice.com', external_user_id: '7839866231327378401' }], version: 'channel' }
end

RSpec.describe ServiceBot::Channel::MessageController, type: :controller, v2_controller: true do
  routes { ServiceBot::Engine.routes }
  include Communication::ZoomHelper
  include Communication::SlackHelper
  include ServiceBot::MessageTestHelper
  include IntegrationsHelper
  include SlackInstallationHelper

  before(:each) { add_channels_headers }

  describe 'wrt zoom application' do
    before { installed_application }

    context 'with valid workspace_app_connected event params' do
      it 'invokes the respective event handler class' do
        post :message, params: workspace_app_connected_event_params, format: :json
        expect(response.status).to eq(202)
      end
    end

    context 'with valid meeting event params' do
      it 'invokes the respective event handler class' do
        post :message, params: meeting_event_params(meeting_id: Faker::Number.number(digits: 11)), format: :json
        expect(response.status).to eq(202)
      end
    end

    context 'with valid workspace disconnected event params' do
      it 'invokes the respective event handler class' do
        post :message, params: workspace_app_disconnected_event_params, format: :json
        expect(response.status).to eq(202)
      end
    end

    context 'with esm flag enabled' do
      it 'invokes the respective event handler class' do
        allow_any_instance_of(Account).to receive(:esm?).and_return(true)
        post :message, params: meeting_event_params(meeting_id: Faker::Number.number(digits: 11)), format: :json
        expect(response.status).to eq(202)
      end
    end

    context 'with esm flag not enabled' do
      it 'invokes the respective event handler class' do
        allow_any_instance_of(Account).to receive(:esm?).and_return(false)
        post :message, params: meeting_event_params(meeting_id: Faker::Number.number(digits: 11)), format: :json
        expect(response.status).to eq(202)
      end
    end

    context 'with msp feature enabled' do
      it 'invokes the respective event handler class' do
        allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(true)
        post :message, params: meeting_event_params(meeting_id: Faker::Number.number(digits: 11)), format: :json
        expect(response.status).to eq(202)
      end
    end

    context 'with msp feature not enabled' do
      it 'invokes the respective event handler class' do
        allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(false)
        post :message, params: meeting_event_params(meeting_id: Faker::Number.number(digits: 11)), format: :json
        expect(response.status).to eq(202)
      end
    end

    context 'for account with msp feature not enabled' do
      it 'invokes the respective event handler class for zoom' do
        allow_any_instance_of(Account).to receive(:esm_or_not_msp?).and_return(false)
        post :message, params: meeting_event_params(meeting_id: Faker::Number.number(digits: 11)), format: :json
        expect(response.status).to eq(202)
      end
    end

    context 'for user present in zoom and not present in FS' do
      it 'invokes the respective event handler class' do
        post :message, params: meeting_event_params(meeting_id: Faker::Number.number(digits: 11), email: Faker::Internet.email), format: :json
        expect(response.status).to eq(202)
      end
    end
  end

  describe 'wrt slack application' do
    before { slack_installed_application }
    context 'for account with msp feature not enabled for agent' do
      it 'invokes the respective event handler class for slack' do
        add_channels_headers
        allow_any_instance_of(Account).to receive(:esm_or_not_msp?).and_return(false)
        allow_any_instance_of(Account).to receive(:installed_app_data).and_return(slack_installed_application)
        post :message, params: channels_request(@account, 'test_channel_id_123', 'MESSAGE_RECEIVED', slack_installed_application, @agent), format: :json
        expect(response.status).to eq(202)
      end
    end

    context 'for account with msp feature not enabled for requester' do
      it 'invokes the respective event handler class for slack' do
        add_channels_headers
        allow_any_instance_of(Account).to receive(:esm_or_not_msp?).and_return(false)
        allow_any_instance_of(Account).to receive(:installed_app_data).and_return(slack_installed_application)
        post :message, params: channels_request(@account, 'test_channel_id_123', 'MESSAGE_RECEIVED', slack_installed_application, add_new_user(@account)), format: :json
        expect(response.status).to eq(202)
      end
    end

    context 'for event with unknown user' do
      it 'invokes Slack::NotificationsWorker' do
        add_channels_headers
        allow_any_instance_of(Account).to receive(:installed_app_data).and_return(slack_installed_application)
        post :message, params: message_received_event(email: Faker::Internet.email, channel_id: 'test_channel_id_123'), format: :json
        expect(response.status).to eq(202)
      end
    end
  end

  describe 'GCHAT channel' do
    let(:va_testing_access_validator) { instance_double(ServiceBot::Validators::VaTestingAccessValidator, valid?: true) }

    before do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:conversational_support_in_gchat_channel?).and_return(true)
      allow(ServiceBot::Validators::VaTestingAccessValidator).to receive(:new).and_return(va_testing_access_validator)
      allow_any_instance_of(ServiceBot::Channel::BaseController).to receive(:channel_user).and_return(@agent)
      allow_any_instance_of(VirtualAgent::Metrics).to receive(:call)
    end


    context 'when ex_ai_gchat integration is enabled' do
      it 'invokes Gchat MessageReceived handler' do
        handler = instance_double(IntegrationServices::Services::ServiceBot::EventHandlers::Gchat::MessageReceived, call: true)
        expect(IntegrationServices::Services::ServiceBot::EventHandlers::Gchat::MessageReceived).to receive(:new).and_return(handler)
        post :message, params: construct_params(gchat_message_received_params(account: @account, user: @agent))[:params], format: :json
        expect(response).to have_http_status(:accepted)
      end
    end

    context 'when event bypasses gchat integration gate' do
      before do
        allow_any_instance_of(Account).to receive(:conversational_support_in_gchat_channel?).and_return(false)
      end

      it 'still invokes WORKSPACE_APP_CONNECTED handler' do
        workspace_handler = instance_double(ServiceBot::Gchat::WorkspaceAppConnected, call: true)
        expect(ServiceBot::Gchat::WorkspaceAppConnected).to receive(:new).and_return(workspace_handler)
        post :message, params: construct_params(gchat_workspace_app_connected_params(account: @account, user: @agent))[:params], format: :json
        expect(response).to have_http_status(:accepted)
      end

      it 'still invokes Gchat::MessageDelivered handler for GCHAT' do
        expect(ServiceBot::EventHandlers::Gchat::MessageDelivered).to receive(:new).and_return(double(call: true))
        post :message, params: construct_params(message_delivered_event_payload(channel_type: 'GCHAT'))[:params], format: :json
        expect(response).to have_http_status(:accepted)
      end
    end
  end

  describe 'application in handler params' do
    before(:each) do
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
      allow_any_instance_of(Integrations::IntegratedResource).to receive(:marketplace_app_create).and_return(:true)
    end

    context 'when account mode is MSP', account_mode: :msp do
      before do
        allow_any_instance_of(Account).to receive(:mode).and_return('msp')
      end

      context 'when channel type is msteams' do
        let(:tenant_id) { 'abe92291-f109-4e88-9d54-2259bb87bd6c' }
        let!(:installed_app) do
          create_installed_applications({ configs: { inputs: {} }, account_id: @account.id, application_name: 'msteams'})
        end
        let!(:integrated_resource) do
          create_integrated_resource({ installed_application_id: installed_app.id, remote_integratable_id: tenant_id, local_integratable_id: 1, local_integratable_type: 'MSTEAMS', account_id: @account.id, config_data: { inputs: { msteams_setup_completed: true, tenant_id: tenant_id, version: 'V7', channel_id: 1234 } } })
        end
        let(:msteams_workspace_app_connected_event_params) do
          { event: 'WORKSPACE_APP_CONNECTED', region: 'US', request_id: 'e310eb37-966f-4622-8d79-64e62365f270', received_at: '1709794775572', channel_type: 'MS_TEAMS', client: { application_id: '3', account_id: '1', channel_id: '7839866231326616589', owner_application_id: '3', organisation_id: '602133616274332345', channel_unique_id: 'abe92291-f109-4e88-9d54-2259bb87bd6c', account_domain: 'esm-sravan.freshttl.com', app_version: '5' }, app_users: [{ role: 1, user_id: 7839866231327378000, profile: { image: '', app_version: '2', bot: false, profile_id: 7839866231327378000, name: 'Shubham Mishra', is_bot: false, profile_unique_id: 'sample@freshservice.com', external_user_id: 'ac589211-71be-4633-b5b8-f9cdd938d057' }, email: 'sample@freshservice.com', external_user_id: '7839866231327378401' }], version: 'channel' }
        end
        before do
          msteam_keys = Integrations::OauthHelper::get_oauth_keys('msteams').symbolize_keys!
          stub_request(:post, "#{msteam_keys[:bot_url]}/fs/install").to_return(status: 200, body: '', headers: {})
          allow_any_instance_of(Account).to receive(:ms_teams_v2?).and_return(true)
          allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
          allow(integrated_resource).to receive(:msteams_v2_account?).and_return(true)
        end

        it 'passes current tenant from integrated resources (multi tenant)' do
          expect(::ServiceBot::Msteams::CurrentTenant).to receive(:new).with(tenant_id: tenant_id).twice.and_return(integrated_resource)
          post :message, params: msteams_workspace_app_connected_event_params, format: :json
          expect(response.status).to eq(202)
        end
      end

      context 'when channel type is non-msteams' do
        before do
          create_installed_applications({ configs: { inputs: {} }, account_id: @account.id, application_name: 'zoom'})
        end

        it 'passes default installed_app of current channel type from installed_applications' do
          expect(::ServiceBot::Msteams::CurrentTenant).not_to receive(:new)
          post :message, params: workspace_app_connected_event_params, format: :json
          expect(response.status).to eq(202)
        end
      end
    end

    context 'when account mode is ITSM' do
      before do
        create_installed_applications({ configs: { inputs: {} }, account_id: @account.id, application_name: 'zoom'})
      end

      it 'passes default installed_app of current channel type from installed_applications' do
        expect(::ServiceBot::Msteams::CurrentTenant).not_to receive(:new)
        post :message, params: workspace_app_connected_event_params, format: :json
        expect(response.status).to eq(202)
      end
    end
  end

  context 'when valid_user? check fails for v1 user' do
    it 'it calls sync api for v1 user' do
      allow_any_instance_of(Account).to receive(:installed_app_data).and_return(msteams_installed_app)
      post :message, format: 'json', params: payload({ channel_type: 'MS_TEAMS' })
      expect(response.status).to eq(202)
    end
  end

  context 'User is not available in freshservice and and MS teams installation is not found' do
    it 'skips email sync api call' do
      post :message, format: 'json', params: payload({ channel_type: 'MS_TEAMS' })
      expect(response.status).to eq(202)
      expect(IntegrationServices::Services::Freshchannel::EmailSync).not_to receive(:call)
    end
  end

  context 'when valid_user? check fails and channel type is slack' do
    it 'it will not call sync api' do
      allow_any_instance_of(Account).to receive(:installed_app_data).and_return(msteams_installed_app)
      post :message, format: 'json', params: payload({ channel_type: 'SLACK' })
      expect(response.status).to eq(202)
      expect(IntegrationServices::Services::Freshchannel::EmailSync).not_to receive(:call)
    end
  end

  context 'when valid user is present' do
    it 'calls message_received handler' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:esm_or_not_msp?).and_return(true)
      allow_any_instance_of(Account).to receive(:installed_app_data).and_return(slack_installed_application)

      # Mock Account.current and integrated_resources properly
      allow(Account).to receive(:current).and_return(@account)

      integrated_resource = double('Integrations::IntegratedResource',
                                   config_data: {},
                                   save!: true,
                                   remote_integratable_id: nil)
      allow(integrated_resource).to receive(:config_data=)
      integrated_resources_relation = double('ActiveRecord::Relation')
      allow(integrated_resources_relation).to receive(:find_by).and_return(integrated_resource)
      allow(integrated_resources_relation).to receive(:one?).and_return(true)
      allow(slack_installed_application).to receive(:integrated_resources).and_return(integrated_resources_relation)
      allow(Account.current).to receive(:slack_app).and_return(slack_installed_application)

      expect_any_instance_of(IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived).to receive(:call).once
      post :message, format: 'json', params: payload({ channel_type: 'SLACK', user_email: User.current.email })
      expect(response.status).to eq(202)
    end
  end

  def payload(option)
    { metadata: { request_tag: '585e962a-4938-4f8d-989a-cf6a07e7368f' }, app_users: [{ role: 2, user_id: 7839866231327288000, profile: { is_oauth_done: 0, bot: false, profile_id: 7839866231327287000, name: option[:user_email], is_bot: false, profile_unique_id: option[:user_email], external_user_id: 'ac589211-71be-4633-b5b8-f9cdd938d057' }, external_user_id: '7839866231327287829' }], app_user_ids: [7839866231327288000], message: { values: {}, content: { text: '<at>ServiceBot (Freshttl)</at> hi', type: 'TEXT' } }, version: 'channel', channel_message_id: '1681910375688', ext_conversation_id: '19:5275ad16e5054c13bed2fe59d6b30150@thread.tacv2', channel_thread_id: '1681907106335', group_parent_id: 2438, group_id: 783986623132667512, received_at: 1681910376938, client: { channel_unique_id: 'abe92291-f109-4e88-9d54-2259bb87bd6c', account_id: 1, account_domain: 'acmecorp.freshttl.com', app_version: '2', org_id: 460350611790661250, owner_application_id: 3, application_id: 3, channel_id: 1094 }, event: 'MESSAGE_RECEIVED', region: 'freshttl.com', channel_type: option[:channel_type], bundle: { type: 'None' }, request_id: '585e962a-4938-4f8d-989a-cf6a07e7368f' }
  end

  def msteams_installed_app
    application_id = Integrations::Application.find_by(name: 'msteams')&.id || 35
    @ms_config = { inputs: { app_name: 'msteams', tenant_id: '6cdfee3a-1922-41c3-8e74-f4ae694fae8a', channel_id: 1094 } }
    FactoryBot.build(:installed_application, application_id: application_id, account_id: @account.id, configs: @ms_config)
  end

  describe '#call' do
    context 'when event is workspace app connected and user is invalid' do
      it 'returns 202' do
        msteams_app_create unless teams_installed_app
        @account_admin = @agent.make_current
        allow_any_instance_of(ServiceBot::Msteams::WorkspaceAppConnected).to receive(:call).and_return('success')
        payload = teams_callback(account: @account, user: @account_admin, event: 'WORKSPACE_APP_CONNECTED')
        payload[:app_users].first[:user_id] = 909090
        post_message(payload)
        expect(response.status).to eq(202)
      end
    end

    context 'when channel user is present' do
      it 'returns 202' do
        msteams_app_create unless teams_installed_app
        @account_admin = @agent.make_current
        @agent.make_current
        allow_any_instance_of(ServiceBot::Channel::BaseController).to receive(:channel_user).and_return(User.first)
        payload = teams_callback(account: @account, user: @account_admin, event: 'USER_APP_CONNECTED')
        post_message(payload)
        expect(response.status).to eq(202)
      end
    end
    context 'when channel user is not present' do
      it 'returns 202' do
        msteams_app_create unless teams_installed_app
        @account_admin = @agent.make_current
        @agent.make_current
        allow_any_instance_of(ServiceBot::Channel::BaseController).to receive(:channel_user).and_return(nil)
        allow_any_instance_of(ServiceBot::Channel::BaseController).to receive(:skip_slack_notify?).and_return(false)
        payload = teams_callback(account: @account, user: @account_admin, event: 'USER_APP_CONNECTED')
        post_message(payload)
        expect(response.status).to eq(202)
      end
    end
    context 'when account is not esm_or_not_msp?' do
      it 'returns 202' do
        allow_any_instance_of(Account).to receive(:esm_or_not_msp?).and_return(false)
        msteams_app_create unless teams_installed_app
        @account_admin = @agent.make_current
        @agent.make_current
        payload = teams_callback(account: @account, user: @account_admin, event: 'USER_APP_CONNECTED')
        post_message(payload)
        expect(response.status).to eq(202)
      end
    end

    context 'when event is workspace app connected' do
      it 'returns 202' do
        msteams_app_create unless teams_installed_app
        @account_admin = @agent.make_current
        @agent.make_current
        expect_any_instance_of(ServiceBot::Msteams::WorkspaceAppConnected).to receive(:call).once
        payload = teams_callback(account: @account, user: @account_admin, event: 'WORKSPACE_APP_CONNECTED')
        post_message(payload)
        assert_response 202
      end
    end

    context 'when invalid account' do
      it 'throws record not found exception' do
        account = double('Account', id: 123, organisation_domain: nil, host: nil)
        payload = app_mention_event_request(account: account, channel_id: 'test_channel_id_123', user: @agent)
        post_message(payload)
        expect(response.status).to eq(404)
      end

      it 'throws record not found exception' do
        allow_any_instance_of(ServiceBot::Channel::BaseController).to receive(:render_base_error).and_return('error')
        subject.send(:record_not_found, ShardNotFound.new('invalid account'), Exception.new('invalid account'))
      end
    end

    context 'when event is group deleted and channel type is msteams' do
      it 'returns 202' do
        allow(ServiceBot::EventHandlers::Msteams::GroupDeleted).to receive(:new).and_return(double('ServiceBot::EventHandlers::Msteams::GroupDeleted', call: 'success'))
        expect(ServiceBot::EventHandlers::Msteams::GroupDeleted).to receive(:new).once
        post_message(group_deleted_event_payload(@account))
        assert_response 202
      end
    end

    context 'when event is workspace app upgraded' do
      it 'calls workspace app connected event handler class and returns 202' do
        @agent.make_current
        msteams_app_create unless teams_installed_app
        allow(ServiceBot::Msteams::WorkspaceAppConnected).to receive(:new).and_return(double('ServiceBot::Msteams::WorkspaceAppConnected', call: 'success'))
        expect(ServiceBot::Msteams::WorkspaceAppConnected).to receive(:new).once
        post :message, params: msteams_workspace_app_upgraded_event_params, format: :json
        expect(response.status).to eq(202)
      end
    end

    context 'when event is workspace app disconnected without app_users (MS_TEAMS)' do
      let(:msteams_workspace_app_disconnected_params) do
        {
          event: 'WORKSPACE_APP_DISCONNECTED',
          region: 'US',
          request_id: '6a2294ee-db71-4ba9-b32e-37bd4b89491d',
          received_at: '1777229235869',
          channel_type: 'MS_TEAMS',
          client: {
            application_id: '3',
            account_id: @account.id.to_s,
            channel_id: '7839866231326636310',
            owner_application_id: '3',
            organisation_id: '771339437132498579',
            channel_unique_id: 'bf096481-f71d-4f84-aff5-279e51471f37',
            account_domain: @account.full_domain
          },
          version: 'channel'
        }
      end

      it 'returns 202 without raising when app_users is absent' do
        msteams_app_create unless teams_installed_app
        handler = instance_double(ServiceBot::EventHandlers::WorkspaceAppDisconnected, call: true)
        expect(ServiceBot::EventHandlers::WorkspaceAppDisconnected).to receive(:new).and_return(handler)
        post :message, params: msteams_workspace_app_disconnected_params, format: :json
        expect(response.status).to eq(202)
      end
    end

    context 'when event is message delivered in slack' do
      it 'returns 202' do
        @account_admin = @agent.make_current
        @agent.make_current
        expect_any_instance_of(ServiceBot::EventHandlers::MessageDelivered).to receive(:call).once
        post_message(message_delivered_event_payload({channel_type: 'SLACK'}))
        assert_response 202
      end
    end

    context 'when event is group parent deleted and channel type is msteams' do
      it 'returns 202' do
        allow(ServiceBot::EventHandlers::Msteams::GroupParentDeleted).to receive(:new).and_return(double('ServiceBot::EventHandlers::Msteams::GroupParentDeleted', call: 'success'))
        expect(ServiceBot::EventHandlers::Msteams::GroupParentDeleted).to receive(:new).once
        post_message(group_parent_deleted_event_payload(@account))
        assert_response 202
      end
    end
  end

  describe '#va_testing_access_valid?' do
    before { slack_installed_application }
    let(:va_testing_access_validator) { instance_double(ServiceBot::Validators::VaTestingAccessValidator) }
    before do
      @account_admin = @agent.make_current
      @agent.make_current
      allow_any_instance_of(ServiceBot::Channel::BaseController).to receive(:channel_user).and_return(User.first)
      allow_any_instance_of(ServiceBot::Channel::BaseController).to receive(:va_testing_access_validator).and_return(va_testing_access_validator)
    end

    context 'skip_user_verification is true ' do
      it 'returns accepted response and does not notify' do
        allow_any_instance_of(ServiceBot::Channel::BaseController).to receive(:skip_user_verification?).and_return(true)
        params = message_received_event(email: Faker::Internet.email, channel_id: 'test_channel_id_123')
        allow(controller).to receive(:notify_user_not_in_testing_group).and_call_original
        allow_any_instance_of(IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived).to receive(:call).and_return(true)
        post :message, params: params, format: :json
        expect(response.status).to eq(202)
        expect(@controller).not_to have_received(:notify_user_not_in_testing_group)
      end
    end

    context 'va_testing_access_validator.valid is true ' do
      it 'returns accepted response and does not notify' do
        params = message_received_event(email: Faker::Internet.email, channel_id: 'test_channel_id_123')
        allow(ServiceBot::Validators::VaTestingAccessValidator).to receive(:new).with(params).and_return(va_testing_access_validator)
        allow(va_testing_access_validator).to receive(:valid?).and_return(true)
        allow(controller).to receive(:notify_user_not_in_testing_group).and_call_original
        allow_any_instance_of(IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived).to receive(:call).and_return(true)
        post :message, params: params, format: :json
        expect(response.status).to eq(202)
        expect(@controller).not_to have_received(:notify_user_not_in_testing_group)
      end
    end

    context 'va_testing_access_validator.valid is false and  skip_user_verification is false' do
      it 'notifies the user and returns accepted response' do
        params = message_received_event(email: Faker::Internet.email, channel_id: 'test_channel_id_123')
        allow(ServiceBot::Validators::VaTestingAccessValidator).to receive(:new).with(params).and_return(va_testing_access_validator)
        allow(va_testing_access_validator).to receive(:valid?).and_return(false)
        allow_any_instance_of(ServiceBot::Channel::BaseController).to receive(:skip_user_verification?).and_return(false)
        allow(controller).to receive(:notify_user_not_in_testing_group).and_call_original
        post :message, params: params, format: :json
        expect(response.status).to eq(202)
        expect(@controller).to have_received(:notify_user_not_in_testing_group).once
      end
    end
  end

  describe '#product_email' do
    let(:params) { message_received_event(email: 'test@gmail.com', channel_id: 'test_channel_id_123') }
    it 'returns the user email from user_meta' do
      post :message, params: params, format: :json
      expect(controller.send(:product_email)).to eq('product_test@gmail.com')
    end
  end

  describe '#emails' do
    let(:params) { message_received_event(email: 'test@gmail.com', channel_id: 'test_channel_id_123') }
    context 'when mee_use_product_email_for_channel_auth? is true' do
      it 'includes product_email in emails' do
        allow_any_instance_of(Account).to receive(:mee_use_product_email_for_channel_auth?).and_return(true)
        post :message, params: params, format: :json
        expect(controller.send(:emails)).to include('product_test@gmail.com')
      end
    end

    context 'when mee_use_product_email_for_channel_auth? is false' do
      it 'does not include product_email in emails' do
        allow_any_instance_of(Account).to receive(:mee_use_product_email_for_channel_auth?).and_return(false)
        post :message, params: params, format: :json
        expect(controller.send(:emails)).not_to include('product_test@gmail.com')
      end
    end
  end
end
