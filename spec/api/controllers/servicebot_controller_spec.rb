# frozen_string_literal: true
require 'rspec'
require 'spec_helper'

RSpec.describe ServicebotController, type: :controller, v2_controller: true do
  include UsersHelper
  include AgentHelper

  def gchat_spaces_raw_from_api
    [
      {
        'id' => '7839866231326663257',
        'realm_channel_id' => 'spaces/AAAAxxxxxxxx',
        'realm_channel_name' => 'IT Support'
      }
    ]
  end

  def expected_gchat_spaces_response_body
    ServicebotBlueprint.render_as_hash(
      gchat_spaces_raw_from_api,
      view: :gchat_spaces,
      root: :gchat_spaces
    )
  end

  def slack_groups_response
    [{'id' => '7839866231326666481',
      'channel_id' => 'C02EZEH4EP9',
      'channel_name' => 'general',
      'realm_channel_id' => 'C02EZEH4EP9',
      'realm_channel_name' => 'general',
      'type' => 'PUBLIC',
      'is_archived' => false,
      'is_whitelisted' => nil
     },
     {'id' => '7839866231326666482',
      'channel_id' => 'C04J10R4RGS',
      'channel_name' => 'kt-lotr',
      'realm_channel_id' => 'C04J10R4RGS',
      'realm_channel_name' => 'kt-lotr',
      'type' => 'PUBLIC',
      'is_archived' => false,
      'is_whitelisted' => nil},
     {'id' => '7839866231326666483',
      'channel_id' => 'C02G7RREJ3X',
      'channel_name' => 'private-channel',
      'realm_channel_id' => 'C02G7RREJ3X',
      'realm_channel_name' => 'private-channel',
      'type' => 'PRIVATE',
      'is_archived' => false,
      'is_whitelisted' => nil}]
  end

  def channel_realms_response_with_slack
    {
      freshservice: {
        first_name: 'Gnanasuriyan',
        last_name: 'Gnanaoli',
        status: '0',
        role: '0',
        deleted: false,
        fw_user_id: '546309859450977220'
      },
      slack: {
        first_name: 'surya',
        last_name: 'g',
        profile_image_url: 'https://secure.gravatar.com/avatar/2f49d5660849fee41d704729ea1792f0.jpg?s=48&d=https%3A%2F%2Fa.slack-edge.com%2Fdf10d%2Fimg%2Favatars%2Fava_0008-48.png',
        status: '1',
        role: '1',
        deleted: false,
        realm_user_id: 'U02EZEH38F9',
        oauth_done: true,
        oauth_url: 'https://api.freshchannel.freshpo.com/api/v2/webhook/slack/redirect/A01JPL1QGSK?channel_id=1234&app_version=2',
        version: '3'
      }
    }.with_indifferent_access
  end

  CHANNEL_REALMS_RESPONSE_WITH_TEAMS = {
    api_version: '1.0',
    data: {
      item: {
        id: '4007234146',
        email: 'mohnish.singh@freshworks.com',
        realms: {
          freshservice: {
            first_name: 'Mohnish',
            middle_name: 'test',
            last_name: 'Singh',
            status: '0',
            role: '0',
            deleted: false,
            fw_user_id: '543760451220358072'
          },
          ms_teams: {
            first_name: 'mohnish',
            middle_name: 'collab',
            last_name: 'team',
            status: '1',
            role: '2',
            deleted: false,
            realm_user_id: 'e3446eac-5263-452d-9412-886b8826735a',
            version: '1'
          }
        }
      }
    }
  }.with_indifferent_access

  SEARCH_USER_HANDLER_RESPONSE_WITH_SLACK = {
    api_version: '1.0', data: { items: [{ id: '4010878632', email: 'jack.sharma@test.com', realms:
      { slack: { first_name: 'Jack', last_name: 'Sharma', display_name: 'Jack Sharma',
                 profile_image_url: 'https://avatars.slack-edge.com/2023-05-10/5244234345334_61439a1079419a60e407_48.jpg', status: '0',
                 role: '2', deleted: false, realm_user_id: 'U089MKGJK0D', version: '1' } } }], current_page: 1, has_more: false } }.with_indifferent_access

  def msteams_group_parents_response
    [
      {
        "group_parent_id": '7319',
        "external_id": 'd06beae1-784d-4dc2-99ae-62a3e9ff8bd9',
        "name": 'Mark 8 Project Team',
        "realm_team_id": 'd06beae1-784d-4dc2-99ae-62a3e9ff8bd9',
        "realm_team_name": 'Mark 8 Project Team',
        "is_bot_present": true,
        "is_archived": false
      },
      {
        "group_parent_id": '7321',
        "external_id": 'f9daf727-5c93-4af3-95f3-f9b44e47cbbb',
        "name": 'RSC Demo Team',
        "realm_team_id": 'f9daf727-5c93-4af3-95f3-f9b44e47cbbb',
        "realm_team_name": 'RSC Demo Team',
        "is_bot_present": true,
        "is_archived": false
      }
    ]
  end

  def msteams_groups_response
    [
      {
        "id": '7839866231326764144',
        "realm_channel_id": '19:016fb132824343f8a6cea127de0ad803@thread.tacv2',
        "realm_channel_name": 'General',
        "type": 'PUBLIC',
        "is_bot_present": true,
        "is_whitelisted": false
      },
      {
        "id": '7839866231326764145',
        "realm_channel_id": '19:5d469faa68ff4d548748f1d16f43b6ad@thread.tacv2',
        "realm_channel_name": 'Digital Assets Web',
        "type": 'PUBLIC',
        "is_bot_present": true,
        "is_whitelisted": false
      }
    ]
  end

  def whitelisted_groups_response
    {
      "api_version": '1.0', "data": {
        "items": [
          {
            "id": '7839866231326767089',
            "realm_channel_id": '19:016fb132824343f8a6cea127de0ad803@thread.tacv2',
            "realm_channel_name": 'General',
            "type": 'PUBLIC',
            "is_archived": false,
            "is_bot_present": true,
            "is_whitelisted": true,
            "group_parent": { "external_id": 'd06beae1-784d-4dc2-99ae-62a3e9ff8bd9', "name": 'Mark 8 Project Team', "is_bot_present": true, "id": '7442' }
          },
          {
            "id": '7839866231326767092',
            "realm_channel_id": '19:ced9dff6402e440797be45c505b728a9@thread.tacv2',
            "realm_channel_name": 'Design',
            "type": 'PUBLIC',
            "is_archived": false,
            "is_bot_present": false,
            "is_whitelisted": true,
            "group_parent": { "external_id": 'd06beae1-784d-4dc2-99ae-62a3e9ff8bd9', "name": 'Mark 8 Project Team', "is_bot_present": true, "id": '7442' }
          }
        ]
      }
    }.with_indifferent_access
  end

  def expected_msteams_group_parents_response
    { 'msteams_group_parents' => [{ 'id' => '7319', 'name' => 'Mark 8 Project Team' }, { 'id' => '7321', 'name' => 'RSC Demo Team' }] }
  end

  def expected_msteams_groups_response
    {
      'msteams_groups' => [
        {
          'id' => '7839866231326764144',
          'is_whitelisted' => false,
          'name' => 'General'
        },
        {
          'id' => '7839866231326764145',
          'is_whitelisted' => false,
          'name' => 'Digital Assets Web'
        }
      ]
    }
  end

  before(:each) do
    setup
    stub_private_api
  end
  describe 'GET #slack_groups' do
    context 'when the slack app is integrated' do
      it 'returns the slack groups' do
        log_in(@agent)
        allow_any_instance_of(Account).to receive(:slack_app).and_return(double('InstalledApplication'))
        allow(ServiceBot::Actions::SlackGroups).to receive(:new).and_return(double('SlackGroups', call: slack_groups_response))
        get :slack_groups, params: controller_params.merge(format: :json)
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)).to eq(JSON.parse({ 'slack_groups' => slack_groups_response }.to_json))
      end
    end

    context 'when the slack app is not integrated' do
      it 'returns an error' do
        log_in(@agent)
        allow_any_instance_of(Account).to receive(:slack_app).and_return(nil)
        get :slack_groups, params: controller_params.merge(format: :json)
        expect(response).to have_http_status(:not_found)
        expect(JSON.parse(response.body)).to eq({ 'message' => 'Servicebot for Slack app is not integrated' })
      end
    end
  end

  describe 'GET #gchat_spaces' do
    context 'when the Google Chat app is integrated' do
      it 'returns gchat spaces from GchatGroups rendered with gchat_spaces view' do
        log_in(@agent)
        allow_any_instance_of(Account).to receive(:gchat_app).and_return(double('InstalledApplication'))
        allow(ServiceBot::Actions::GchatGroups).to receive(:new).and_return(
          double('GchatGroups', call: gchat_spaces_raw_from_api)
        )
        get :gchat_spaces, params: controller_params.merge(format: :json)
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)).to eq(JSON.parse(expected_gchat_spaces_response_body.to_json))
      end
    end

    context 'when the Google Chat app is not integrated' do
      it 'returns not found with gchat_not_integrated error key' do
        log_in(@agent)
        allow_any_instance_of(Account).to receive(:gchat_app).and_return(nil)
        get :gchat_spaces, params: controller_params.merge(format: :json)
        expect(response).to have_http_status(:not_found)
        # ApiApplicationController#render_base_error exposes the error token (see api/lib/error_messages.yml for copy)
        expect(JSON.parse(response.body)).to eq({ 'message' => 'gchat_not_integrated' })
      end
    end
  end

  describe 'GET #channel_user' do
    context 'when the servicebot user realms are present' do
      it 'returns the servicebot user realms' do
        log_in(@agent)
        allow(VirtualAgent::App).to receive(:new).with(name: :service_bot_slack).and_return(double('ServiceBotSlack', user_oauth_url: 'https://api.freshchannel.freshpo.com/api/v2/webhook/slack/redirect/A01JPL1QGSK?channel_id=1234&app_version=2'))
        allow(ServiceBot::Actions::ChannelUser).to receive(:new).with(params: { user_email: User.current.email }).and_return(double('ChannelUser', realms: channel_realms_response_with_slack))
        get :channel_user, params: controller_params.merge(format: :json)
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)).to eq(JSON.parse(channel_realms_response_with_slack.slice(:slack).to_json))
      end
      context ', but slack realm is not present' do
        it 'returns empty hash' do
          log_in(@agent)
          allow(ServiceBot::Actions::ChannelUser).to receive(:new).with(params: { user_email: User.current.email }).and_return(double('ChannelUser', realms: channel_realms_response_with_slack.slice('freshservice')))
          get :channel_user, params: controller_params.merge(format: :json)
          expect(response).to have_http_status(:ok)
          expect(JSON.parse(response.body)).to eq({})
        end
      end
    end

    context 'when the servicebot user realms are not present' do
      it 'returns an error' do
        log_in(@agent)
        allow(controller).to receive(:servicebot_user_realms).and_return({})
        get :channel_user, params: controller_params.merge(format: :json)
        expect(response).to have_http_status(:not_found)
        expect(JSON.parse(response.body)).to eq({ 'message' => 'User Not Found' })
      end
    end
    context 'when the msteams user realms is present' do
      it 'returns the servicebot user realms' do
        log_in(@agent)
        mock_request = double('Client.request')
        allow(mock_request).to receive(:body).and_return(CHANNEL_REALMS_RESPONSE_WITH_TEAMS)
        allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(mock_request)
        get :channel_user, params: request_params
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['ms_teams']['oauth_done']).to be_truthy
      end
    end

    context 'when the msteams user realms is not present' do
      it 'returns an error' do
        log_in(@agent)
        allow(controller).to receive(:servicebot_user_realms).and_return({})
        get :channel_user, params: request_params
        expect(response).to have_http_status(:not_found)
        expect(response.body).to eq('{"message":"User Not Found"}')
      end
    end

    context 'when business change agent tries to access channel-user API' do
      it 'should return a response with status 200' do
        stub_business_agent_addon_spec
        allow_any_instance_of(User).to receive(:business_team_addon_agent?).and_return(true)
        business_agent = add_test_agent(@account, role: Role.where(name:['IT Agent', 'SD Agent']).first.id, license_type: Agent.license_types['business_agent'])
        log_in(business_agent)
        mock_request = double('Client.request')
        allow(mock_request).to receive(:body).and_return(CHANNEL_REALMS_RESPONSE_WITH_TEAMS)
        allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(mock_request)
        get :channel_user, params: request_params
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['ms_teams']['oauth_done']).to be_truthy
      end
    end
  end

  describe 'Get #search_user' do
    context 'when get search user is called' do
      it 'returns the users matching to the given search_term' do
        log_in(@agent)
        allow_any_instance_of(ServiceBot::Collaboration::FilterUsers).to receive(:call).and_return(Faraday::Response.new(status: 200, body: SEARCH_USER_HANDLER_RESPONSE_WITH_SLACK))
        get :filter_users, params: request_params.merge({ realms: ServiceBot::Collaboration::Constants::SLACK_TOOL, search_term: 'ja' })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)).to eq(SEARCH_USER_HANDLER_RESPONSE_WITH_SLACK)
      end
    end

    context 'when business change agent tries to access filter users API' do
      it 'should return a response with status 200' do
        stub_business_agent_addon_spec
        allow_any_instance_of(User).to receive(:business_team_addon_agent?).and_return(true)
        business_agent = add_test_agent(@account, role: Role.where(name:['IT Agent', 'SD Agent']).first.id, license_type: Agent.license_types['business_agent'])
        log_in(business_agent)
        allow_any_instance_of(ServiceBot::Collaboration::FilterUsers).to receive(:call).and_return(Faraday::Response.new(status: 200, body: SEARCH_USER_HANDLER_RESPONSE_WITH_SLACK))
        get :filter_users, params: request_params.merge({ realms: ServiceBot::Collaboration::Constants::SLACK_TOOL, search_term: 'ja' })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)).to eq(SEARCH_USER_HANDLER_RESPONSE_WITH_SLACK)
      end
    end
  end

  describe 'Get #msteams_group_parents' do
    context 'when get msteams_group_parents is called' do
      it 'returns the msteams group parents' do
        log_in(@agent)
        allow(ServiceBot::Actions::GroupParents).to receive(:new).and_return(double('ServiceBot::Actions::GroupParents', fetch: msteams_group_parents_response))
        get :msteams_group_parents, params: request_params
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)).to eq(expected_msteams_group_parents_response)
      end
    end
  end

  describe 'Get #msteams_groups' do
    context 'when get msteams_groups is called' do
      it 'returns the msteams groups' do
        log_in(@agent)
        allow(ServiceBot::Actions::MsteamsGroups).to receive(:new).and_return(double('ServiceBot::Actions::MsteamsGroups', fetch: msteams_groups_response))
        get :msteams_groups, params: request_params
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)).to eq(expected_msteams_groups_response)
      end
    end
  end

  describe 'Get #whitelisted_groups' do
    context 'when get whitelisted_groups is called' do
      it 'returns the whitelisted groups of Teams that has is_bot_present true' do
        log_in(@agent)
        allow(ServiceBot::Actions::WhitelistedGroups).to receive(:new).with({channel_type: 'ms_teams' }).and_return(double('ServiceBot::Actions::WhitelistedGroups', call: Faraday::Response.new(status: 200, body: whitelisted_groups_response)))
        get :whitelisted_groups, params: request_params.merge({channel_type: 'ms_teams' })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)).to eq({'whitelisted_groups' => [{'group_parent' => {'id' => '7442', 'name' => 'Mark 8 Project Team'}, 'id' => '7839866231326767089', 'is_bot_present' => true, 'is_whitelisted' => true, 'name' => 'General'}]})
      end
    end

    context 'when servicebot is not added to any Team' do
      it 'returns empty array' do
        log_in(@agent)
        allow(ServiceBot::Actions::WhitelistedGroups).to receive(:new).with({channel_type: 'ms_teams' }).and_return(double('ServiceBot::Actions::WhitelistedGroups', call: Faraday::Response.new(status: 200, body: {'api_version': '1.0', 'data': {'items': []}})))
        get :whitelisted_groups, params: request_params.merge({channel_type: 'ms_teams' })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)).to eq({'whitelisted_groups' => []})
      end
    end
  end
end
