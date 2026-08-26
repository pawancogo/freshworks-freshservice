# frozen_string_literal: true

require 'spec_helper'
require Rails.root.join('components/service_bot/spec/helpers/experience_helper.rb')

RSpec.describe ServiceBot::Channel::ExperienceController, type: :controller do
  routes { ServiceBot::Engine.routes }
  include ExperienceHelper
  include IntegrationsHelper

  MSTEAMS_CONFIG = { inputs: { 'agent_updated' => true, 'reply_added' => true, 'note_added' => true,
                               'status_or_priority_changed' => true, 'group_updated' => true,
                               'service_request' => true, 'agent_change_approval' => true,
                               'requester_ticket_reply_added' => true, 'requester_ticket_resolved' => true, 'requester_service_request_approval' => true, 'requester_change_approval' => true, 'ml_suggestions' => true,
                               'app_name' => 'msteams',
                               'tenant_id' => '92291-f109-4e88-9d54-2259bb87bd6c',
                               :channel_id => 7839866231326600314,
                               'msteams_setup_completed' => true, 'version' => 'V2' } }

  SLACK_CONFIG = { 'inputs' => { 'channel_id' => 345983475 }, 'notifications' => { 'ticket_status_change' => true, 'ticket_reply' => true, 'sr_approval' => true, 'change_approval' => true }, 'virtual_agent' => true }

  before do
    setup
    @current_account = @account.make_current
    @account_admin = add_test_agent(@account, { role: @account.roles.find_by(name: 'Admin')&.id })
    @account_admin.make_current
    allow_any_instance_of(Account).to receive(:installed_app_data).and_return(Integrations::InstalledApplication.new(configs: {}))
    allow_any_instance_of(Account).to receive(:installed_app_data).with(:msteams).and_return(Integrations::InstalledApplication.new(configs: MSTEAMS_CONFIG))
  end

  def channels_request(account, channel_id, event, user, action_id: nil)
    { app_users: ([{ external_user_id: user.id, role: 2, profile: ({ profile_unique_id: user.email, is_oauth_done: 1 }) }]), app_provider: ({ provider_unique_id: 'dummy', latest_version: ({ version: '2' }) }), request_id: 'ac6089bd-bf0e-4ddb-87c8-a866e72c3f6f', conversation_id: 3, client: ({ organisation_id: 123456789, account_id: account.id, channel_id: channel_id, app_version: '2' }), event: event, channel_type: 'SLACK', action_block: ({ scope: 'personal', action_id: action_id || 'SERVICEBOT_HOME_PAGE_LOAD', payload_type: 'block_actions' }), received_at: 1609828332674, subdomain: 'channel', id: 'slack', format: 'json' }
  end

  def channels_request_ms_teams(account, channel_id, event, user)
    { event: event, app_users: ([{ profile: ({ profile_unique_id: user.email, external_user_id: user.id }), user_id: user.id, email: 'sample@freshservice.com' }]), client: ({ account_id: account.id, channel_id: channel_id, organisation_id: '330237620635169486' }), channel_type: 'MS_TEAMS', action_block: ({ payload_type: 'submit', scope: 'personal', action_id: 'message', payload: ({ type: 'message', timestamp: '2022-09-08T13:15:35.560Z', localTimestamp: '2022-09-08T13:15:35.560Z', id: 'f:2021757b-ca6b-a94a-f48b-f553bbf0d1a3', channelId: 'msteams', serviceUrl: 'https://smba.trafficmanager.net/in/', from: ({ id: '29:1zO2V_D9_sOJMjOwAefXhkaR3q6OUCxxa68P5q-F3-l1xKAIxNNV725nV4j5PNeBqA4js19JIwOBu99Vnp_u5fQ', name: 'agent msint', aadObjectId: '01c56d53-7089-4047-9eb8-fd5405d58ac4' }), conversation: ({ conversationType: 'personal', tenantId: '2756e3b2-9696-4f83-be94-fb79894fd1f7', id: 'a:1j4XjeLzE22JxL1CN5jYqeqWrUxty8ysut_syprA12hAXQEXW6JOVBLLyPWVBUhaICOi7tc6ZgyHhhq5SEFOYWSNXG5lpbmzIbMyXo4_FmxBCCdNfzpxJtMPnfeD9RTdz' }), recipient: ({ id: '127', name: 'teamsoce301' }), entities: ([{ locale: 'en-US', country: 'US', platform: 'Web', timezone: 'Asia/Calcutta', type: 'clientInfo' }]), channelData: ({ tenant: ({ id: '2756e3b2-9696-4f83-be94-fb79894fd1f7' }), source: ({ name: 'message' }), legacy: ({ replyToId: '1:1vdECVIVrqcj-ell8AUGPEE9iNJjx7JmGpkbF5M2Ixxw' }) }), replyToId: '1663054593920', value: ({ data: ({ id: 'FS_SERVICE_BOT_TEAMS_OCS_TICKET_PRIVATE_NOTE_IN_DM' }), action_id: 'FS_SERVICE_BOT_TEAMS_OCS_TICKET_PRIVATE_NOTE_IN_DM', value: '{"notification_log_id":"ocs:nl:1:1:39f46e3b-6e54-43e5-b993-c2c6579b9f2a","ticket_display_id":137,"product":"freshservice"}', private_note_text: Faker::Lorem.sentence }), locale: 'en-US', localTimezone: 'Asia/Calcutta', rawTimestamp: '2022-09-08T13:15:35.56Z', rawLocalTimestamp: '2022-09-08T18:45:35.56+05:30', callerId: 'urn:botframework:azure' }) }), received_at: 1662642936860, request_id: '53e3c350-2f78-11ed-b3fe-77aff8fde866', subdomain: 'channel', id: 'msteams', format: 'json' }
  end

  def channels_msteams_payload(account, channel_id, event, user)
    { event: event, app_users: ([{ profile: ({ profile_unique_id: user.email, external_user_id: user.id }), user_id: user.id, email: 'sample@freshservice.com' }]), client: ({ account_id: account.id, channel_id: channel_id, organisation_id: '330237620635169486' }), channel_type: 'MS_TEAMS', action_block: ({ payload_type: 'submit', scope: 'personal', action_id: 'message', payload: ({ type: 'message', timestamp: '2022-09-08T13:15:35.560Z', localTimestamp: '2022-09-08T13:15:35.560Z', id: 'f:2021757b-ca6b-a94a-f48b-f553bbf0d1a3', channelId: 'msteams', serviceUrl: 'https://smba.trafficmanager.net/in/', from: ({ id: '29:1zO2V_D9_sOJMjOwAefXhkaR3q6OUCxxa68P5q-F3-l1xKAIxNNV725nV4j5PNeBqA4js19JIwOBu99Vnp_u5fQ', name: 'agent msint', aadObjectId: '01c56d53-7089-4047-9eb8-fd5405d58ac4' }), conversation: ({ conversationType: 'personal', tenantId: '2756e3b2-9696-4f83-be94-fb79894fd1f7', id: 'a:1j4XjeLzE22JxL1CN5jYqeqWrUxty8ysut_syprA12hAXQEXW6JOVBLLyPWVBUhaICOi7tc6ZgyHhhq5SEFOYWSNXG5lpbmzIbMyXo4_FmxBCCdNfzpxJtMPnfeD9RTdz' }), recipient: ({ id: '127', name: 'teamsoce301' }), entities: ([{ locale: 'en-US', country: 'US', platform: 'Web', timezone: 'Asia/Calcutta', type: 'clientInfo' }]), channelData: ({ tenant: ({ id: '2756e3b2-9696-4f83-be94-fb79894fd1f7' }), source: ({ name: 'message' }), legacy: ({ replyToId: '1:1vdECVIVrqcj-ell8AUGPEE9iNJjx7JmGpkbF5M2Ixxw' }) }), replyToId: '1663054593920', value: ({ data: ({ action_id: 'FS_SERVICE_BOT_TEAMS_OCS_TICKET_PRIVATE_NOTE_IN_DM', id: 'FS_SERVICE_BOT_TEAMS_OCS_TICKET_PRIVATE_NOTE_IN_DM' }), value: '{"notification_log_id":"ocs:nl:1:1:39f46e3b-6e54-43e5-b993-c2c6579b9f2a","ticket_display_id":137,"product":"freshservice"}', private_note_text: Faker::Lorem.sentence }), locale: 'en-US', localTimezone: 'Asia/Calcutta', rawTimestamp: '2022-09-08T13:15:35.56Z', rawLocalTimestamp: '2022-09-08T18:45:35.56+05:30', callerId: 'urn:botframework:azure' }) }), received_at: 1662642936860, request_id: '53e3c350-2f78-11ed-b3fe-77aff8fde866', subdomain: 'channel', id: 'msteams', format: 'json' }
  end

  def channels_msteams_payload_for_nil_action_id(account, channel_id, event, user)
    { event: event, app_users: ([{ profile: ({ profile_unique_id: user.email, external_user_id: user.id }), user_id: user.id, email: 'sample@freshservice.com' }]), client: ({ account_id: account.id, channel_id: channel_id, organisation_id: '330237620635169486' }), channel_type: 'MS_TEAMS', action_block: ({ payload_type: 'submit', scope: 'personal', action_id: 'message', payload: ({ type: 'message', timestamp: '2022-09-08T13:15:35.560Z', localTimestamp: '2022-09-08T13:15:35.560Z', id: 'f:2021757b-ca6b-a94a-f48b-f553bbf0d1a3', channelId: 'msteams', serviceUrl: 'https://smba.trafficmanager.net/in/', from: ({ id: '29:1zO2V_D9_sOJMjOwAefXhkaR3q6OUCxxa68P5q-F3-l1xKAIxNNV725nV4j5PNeBqA4js19JIwOBu99Vnp_u5fQ', name: 'agent msint', aadObjectId: '01c56d53-7089-4047-9eb8-fd5405d58ac4' }), conversation: ({ conversationType: 'personal', tenantId: '2756e3b2-9696-4f83-be94-fb79894fd1f7', id: 'a:1j4XjeLzE22JxL1CN5jYqeqWrUxty8ysut_syprA12hAXQEXW6JOVBLLyPWVBUhaICOi7tc6ZgyHhhq5SEFOYWSNXG5lpbmzIbMyXo4_FmxBCCdNfzpxJtMPnfeD9RTdz' }), recipient: ({ id: '127', name: 'teamsoce301' }), entities: ([{ locale: 'en-US', country: 'US', platform: 'Web', timezone: 'Asia/Calcutta', type: 'clientInfo' }]), channelData: ({ tenant: ({ id: '2756e3b2-9696-4f83-be94-fb79894fd1f7' }), source: ({ name: 'message' }), legacy: ({ replyToId: '1:1vdECVIVrqcj-ell8AUGPEE9iNJjx7JmGpkbF5M2Ixxw' }) }), replyToId: '1663054593920', value: ({ data: ({ id: 'FS_SERVICE_BOT_TEAMS_OCS_TICKET_PRIVATE_NOTE_IN_DM' }), value: '{"notification_log_id":"ocs:nl:1:1:39f46e3b-6e54-43e5-b993-c2c6579b9f2a","ticket_display_id":137,"product":"freshservice"}', private_note_text: Faker::Lorem.sentence }), locale: 'en-US', localTimezone: 'Asia/Calcutta', rawTimestamp: '2022-09-08T13:15:35.56Z', rawLocalTimestamp: '2022-09-08T18:45:35.56+05:30', callerId: 'urn:botframework:azure' }) }), received_at: 1662642936860, request_id: '53e3c350-2f78-11ed-b3fe-77aff8fde866', subdomain: 'channel', id: 'msteams', format: 'json' }
  end

  def msteams_channel_request(account, channel_id, event, user)
    { event: 'INTERACTION', app_users: ([{ profile: ({ profile_unique_id: user.email, external_user_id: user.id }), user_id: user.id }]), client: ({ account_id: account.id, channel_id: channel_id, organisation_id: '460372376810632643' }), channel_type: 'MS_TEAMS', action_block: ({ payload_type: 'task/fetch', scope: 'personal', action_id: 'invoke', payload: ({ name: 'task/fetch', type: 'invoke', replyToId: '1663307160671', value: ({ data: event, context: ({}) }) }) }), received_at: 1663307371487, version: 'channel', id: 'msteams' }
  end

  it 'create for slack' do
    allow_any_instance_of(Account).to receive(:installed_app_data).with(:service_bot_slack).and_return(Integrations::InstalledApplication.new(configs: SLACK_CONFIG))
    payload = channels_request(@current_account, 345983475, 'MESSAGE_RECEIVED', @account_admin)
    response = post_message(payload)
    expect(response).not_to be_nil
  end

  it 'create msteams' do
    event = { action_id: 'FS_SERVICE_BOT_MSTEAMS_OPEN_APPROVAL_STATUS_FORM_IN_DM', ticket_id: '334', type: 'task/fetch', approval_id: 15 }
    payload = msteams_channel_request(@current_account, 7839866231326600314, event, @account_admin)
    response = post_message(payload)
    expect(response.status).to eq(200)
  end

  it 'create for ocs msteams FS_SERVICE_BOT_TEAMS_OCS_TICKET_PRIVATE_NOTE_IN_DM action id' do
    allow_any_instance_of(Ocs::MsTeams::DmScope::Message::UpdateHook).to receive(:call).and_return(200)
    stub_account
    stub_ticket
    payload = channels_request_ms_teams(@current_account, 7839866231326600314, 'INTERACTION', @account_admin)
    response = post_message(payload)
    expect(response).not_to be_nil
  end

  it 'create for msteams' do
    allow_any_instance_of(Ocs::MsTeams::DmScope::Message::UpdateHook).to receive(:call).and_return(200)
    stub_account
    stub_ticket
    payload = channels_msteams_payload(@current_account, 7839866231326600314, 'INTERACTION', @account_admin)
    response = post_message(payload)
    expect(response).not_to be_nil
  end

  it 'create for msteams for nil action id' do
    payload = channels_msteams_payload_for_nil_action_id(@current_account, 7839866231326600314, 'INTERACTION', @account_admin)
    response = post_message(payload)
    expect(response.status).to eq(200)
  end

  it 'create without authorisation' do
    allow_any_instance_of(Account).to receive(:installed_app_data).with(:service_bot_slack).and_return(Integrations::InstalledApplication.new(configs: SLACK_CONFIG))
    payload = channels_request(@current_account, 7839866231326600314, 'MESSAGE_RECEIVED', @account_admin)
    response = post_message_without_auth(payload)
    expect(response.status).to eq(401)
  end

  it 'invalid user' do
    payload = channels_request_ms_teams(@current_account, 7839866231326600314, 'INTERACTION', @account_admin)
    payload[:app_users].first[:profile][:profile_unique_id] = 'dummy'
    payload[:app_users].first[:email] = 'dummy'
    response = post_message(payload)
    expect(response.status).to eq(202)
    expect(@response.body).to(eq(''))
  end

  it 'record not found' do
    expect(controller).to receive(:create).and_raise(ShardNotFound)
    payload = channels_request_ms_teams(@current_account, 7839866231326600314, 'INTERACTION', @account_admin)
    response = post_message(payload)
    expect(response.status).to eq(404)
  end

  context 'when workspace dropdown field changed in slack DM scope' do
    it 'calls api with FS_SERVICE_BOT_TICKET_WORKSPACE_FIELD_CHANGED_IN_DM action id' do
      allow_any_instance_of(Account).to receive(:installed_app_data).with(:service_bot_slack).and_return(Integrations::InstalledApplication.new(configs: SLACK_CONFIG))
      expect_any_instance_of(ServiceBot::ExperienceHandler::Slack::RaiseTicket::OpenTicketModal).to receive(:call).and_return(200)
      payload = channels_request(@current_account, 345983475, 'INTERACTION', @account_admin, action_id: 'FS_SERVICE_BOT_TICKET_WORKSPACE_FIELD_CHANGED_IN_DM')
      response = post_message(payload)
      expect(response.status).to eq(200)
    end
  end

  context 'when workspace dropdown field changed in slack Group scope' do
    it 'calls api with FS_SERVICE_BOT_TICKET_WORKSPACE_FIELD_CHANGED_IN_GROUP action id' do
      allow_any_instance_of(Account).to receive(:installed_app_data).with(:service_bot_slack).and_return(Integrations::InstalledApplication.new(configs: SLACK_CONFIG))
      expect_any_instance_of(ServiceBot::ExperienceHandler::Slack::RaiseTicket::OpenTicketModal).to receive(:call).and_return(200)
      payload = channels_request(@current_account, 345983475, 'INTERACTION', @account_admin, action_id: 'FS_SERVICE_BOT_TICKET_WORKSPACE_FIELD_CHANGED_IN_GROUP')
      response = post_message(payload)
      expect(response.status).to eq(200)
    end
  end

  context 'when invalid account' do
    it 'throws record not found exception' do
      account = double('Account', id: 123, organisation_domain: nil, host: nil)
      payload = channels_request(account, 345983475, 'INTERACTION', @account_admin, action_id: 'FS_SERVICE_BOT_TICKET_WORKSPACE_FIELD_CHANGED_IN_GROUP')
      response = post_message(payload)
      expect(response.status).to eq(404)
    end
  end

  context 'when channel is msteams' do
    context 'when action is FS_SERVICE_BOT_MSTEAMS_SURVEY_IN_IFRAME' do
      it 'calls ServiceBot::ExperienceHandler::Msteams::TicketSurvey' do
        event = { action_id: 'FS_SERVICE_BOT_MSTEAMS_SURVEY_IN_IFRAME', type: 'task/fetch', survey_link: 'https://www.freshworks.com/survey/123' }
        payload = msteams_channel_request(@current_account, 7839866231326600314, event, @account_admin)
        response = post_message(payload)
        expect(response.status).to eq(200)
      end
    end
  end

  describe '#channel_user' do
    before do
      allow(controller).to receive(:current_account).and_return(@account)
      allow(controller).to receive(:params).and_return(channels_request_ms_teams(@current_account, 7839866231326600314, 'INTERACTION', @account_admin))
    end

    context 'when user is found by profile_unique_id' do
      it 'sets the user' do
        allow(controller).to receive(:profile_unique_id).and_return(@agent.email)
        expect(controller.send(:channel_user)).to eq(@agent)
      end
    end

    context 'when user is found by secondary_email' do
      it 'sets the user' do
        allow(controller).to receive(:secondary_email).and_return(@agent.email)
        expect(controller.send(:channel_user)).to eq(@agent)
      end
    end

    context 'when user is not found' do
      it 'returns nil' do
        allow(controller).to receive(:profile_unique_id).and_return('nonexistent')
        allow(controller).to receive(:secondary_email).and_return('nonexistent@example.com')
        expect(controller.send(:channel_user)).to be_nil
      end
    end

    context 'when mee_use_product_email_for_channel_auth is true' do
      it 'sets the user and calls product_email' do
        allow(@current_account).to receive(:mee_use_product_email_for_channel_auth?).and_return(true)
        allow(controller).to receive(:product_email).and_return(@agent.email)
        expect(controller).to receive(:product_email)
        controller.send(:channel_user)
      end
    end

    context 'when mee_use_product_email_for_channel_auth is false' do
      it 'does not call product_email' do
        allow(@current_account).to receive(:mee_use_product_email_for_channel_auth?).and_return(false)
        expect(controller).not_to receive(:product_email)
        controller.send(:channel_user)
      end
    end
  end

  describe '#product_email' do
    before do
      allow(controller).to receive(:current_account).and_return(@account)
      allow(controller).to receive(:params).and_return(channels_request_ms_teams(@current_account, 7839866231326600314, 'INTERACTION', @account_admin))
    end
    it 'returns the user email from params' do
      expect(controller.send(:product_email)).to eq(@agent.email)
    end
  end

  describe 'Slack - MSP mode' do
    it 'create for slack', account_mode: :msp do
      allow_any_instance_of(Account).to receive(:installed_app_data).with(:service_bot_slack).and_return(Integrations::InstalledApplication.new(configs: SLACK_CONFIG))
      payload = channels_request(@current_account, 345983475, 'MESSAGE_RECEIVED', @account_admin)
      response = post_message(payload)
      expect(response).not_to be_nil
    end
  end

  describe 'MsTeams - MSP mode', account_mode: :msp do
    before do
      allow_any_instance_of(Account).to receive(:installed_app_data).with(:msteams).and_return(Integrations::InstalledApplication.new(configs: MSTEAMS_CONFIG))
    end

    let(:event) { { action_id: 'FS_SERVICE_BOT_MSTEAMS_OPEN_INCIDENT_FORM_IN_DM' } }

    it 'create msteams' do
      payload = msteams_channel_request(@current_account, 7839866231326600314, event, @account_admin)
      response = post_message(payload)
      expect(response.status).to eq(200)
    end
  end

  private

  def stub_account
    allow(Account).to receive(:current).and_return(@current_account)
  end

  def stub_ticket
    allow(Account.current.tickets).to receive(:find_by).and_return(@account.tickets.last)
  end
end
