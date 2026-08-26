# frozen_string_literal: true
require 'rspec'
require 'spec_helper'

RSpec.describe CollaborationConfigController, type: :controller, v2_controller: true do
  include WorkspacesHelper
  include UsersHelper
  include AgentHelper
  before do
    initial_setup
  end

  after do
    teardown
  end

  def initial_setup
    setup
    allow_any_instance_of(Account).to receive(:msteams_app).and_return(true)
    allow_any_instance_of(Account).to receive(:slack_app).and_return(true)
    ::Config.collaboration = { ms_teams: { enabled: true, allow_channel_creation: true } }
  end

  before(:each) { Config.collaboration = { ms_teams: { enabled: true, allow_channel_creation: true } } }

  it 'test_should_check_for_installation_to_be_false_when_ms_teams_is_not_configured_at_latest_version' do
    allow_any_instance_of(Account).to receive(:msteams_app).and_return(false)
    get :index, controller_params
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    expect(parsed_response['config']).to match_json_expression({ ms_teams: { enabled: true, allow_channel_creation: true, installation_status: false } })
    JSON
  end

  it 'test_should_check_for_installation_to_be_true_when_ms_teams_is_configured_at_latest_version' do
    Config.collaboration = { ms_teams: { enabled: true, allow_channel_creation: true } }
    get :index, controller_params
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    expect(parsed_response['config']).to match_json_expression({ ms_teams: { enabled: true, allow_channel_creation: true, installation_status: true } })
  end

  it 'test_should_check_collaboration_config_object_present' do
    allow(controller).to receive(:collaboration_config_object).and_return(nil)
    get :index, params: controller_params[:params]
    expect(response).to have_http_status(404)
    expect(parse_response(response.body)['message']).to eq('Collaboration config not found')
  end

  it 'test_update_enabled_should_only_turn_off_msteams' do
    Config.collaboration = { ms_teams: { enabled: true, allow_channel_creation: true } }
    put :update, construct_params({ ms_teams: { enabled: false } })
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    expect(parsed_response['config']).to match_json_expression({ ms_teams: { enabled: false, allow_channel_creation: true, installation_status: true } })
  end

  it 'test_update_enabled_for_no_change_should_work' do
    put :update, params: request_params.merge!({ ms_teams: { enabled: true } })
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    expect(parsed_response['config']).to match_json_expression({ ms_teams: { enabled: true, allow_channel_creation: true, installation_status: true } })
  end

  it 'test_updated_with_invalid_value_should_not_work' do
    put :update, params: request_params.merge!({ ms_teams: { enabled: 'some garbage value' } })
    expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
  end

  it 'test_updated_with_config_object_save_failed_should_give_some_error' do
    allow_any_instance_of(::Config).to receive(:save).and_return(false)
    allow_any_instance_of(::Config).to receive(:errors).and_return({ db: 'unable_to_get_connection' })
    put :update, params: request_params.merge!({ ms_teams: { enabled: false } })
    expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
  ensure
  end

  it 'test_updated_should_turn_off_msteams_with_esm' do

    put :update, params: request_params.merge!({ ms_teams: { enabled: false } })
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    expect(parsed_response['config']).to match_json_expression({ ms_teams: { enabled: false, allow_channel_creation: true, installation_status: true } })
  ensure

  end

  context 'when business change agent tries to access collaboration API' do
    it 'should return a response with status 200' do
      stub_business_agent_addon_spec
      allow_any_instance_of(User).to receive(:business_team_addon_agent?).and_return(true)
      business_agent = add_test_agent(@account, role: Role.where(name:['IT Agent', 'SD Agent']).first.id, license_type: Agent.license_types['business_agent'])
      log_in(business_agent)
      get :index, params: controller_params[:params]
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    end
  end

  def teardown
    ::Config.destroy_collaboration!

  end

  def wrap_cname(params = {})
    { @controller.send('nscname') => params }
  end

  context 'when slack is installed' do

    before(:each) { Config.collaboration = { slack: { enabled: true } } }

    it 'test_should_check_for_installation_to_be_false_when_slack_is_not_configured_at_latest_version' do
      allow_any_instance_of(Account).to receive(:slack_app).and_return(false)
      get :index,  params: controller_params[:params]
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(parsed_response['config']).to match_json_expression({ slack: { enabled: true, installation_status: false } })
      JSON
    end

    it 'test_should_check_for_installation_to_be_true_when_slack_is_configured_at_latest_version' do
      Config.collaboration = { slack: { enabled: true } }
      get :index,  params: controller_params[:params]
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(parsed_response['config']).to match_json_expression({ slack: { enabled: true, installation_status: true } })
    end

    it 'test_updated_should_turn_off_slack' do
      Config.collaboration = { slack: { enabled: true } }
      put :update, params: request_params.merge!({ slack: { enabled: false } })
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(parsed_response['config']).to match_json_expression({ slack: { enabled: false, installation_status: true } })
    end

    it 'test_updated_for_no_change_should_work' do
      put :update, params: request_params.merge!({ slack: { enabled: true } })
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(parsed_response['config']).to match_json_expression({ slack: { enabled: true, installation_status: true } })
    end

    it 'test_updated_with_invalid_value_should_not_work' do
      put :update, params: request_params.merge!({ slack: { enabled: 'some garbage value' } })
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'test_updated_with_config_object_save_failed_should_give_some_error' do
      allow_any_instance_of(::Config).to receive(:save).and_return(false)
      allow_any_instance_of(::Config).to receive(:errors).and_return({ db: 'unable_to_get_connection' })
      put :update, params: request_params.merge!({ slack: { enabled: false } })
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should return response for update collaboration config api when import and meeting flag is enabled for slack' do
      Config.collaboration = { ms_teams: { enabled: true, allow_channel_creation: true }, slack: { enabled: true } }
      put :update, construct_params({ slack: { enabled: false } })
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(parsed_response['config']).to match_json_expression({ ms_teams: { enabled: true, allow_channel_creation: true, installation_status: true }, slack: { enabled: false, installation_status: true } })
    end

    it 'test_updated_should_turn_off_slack_with_esm' do

      put :update, params: request_params.merge!({ slack: { enabled: false } })
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(parsed_response['config']).to match_json_expression({ slack: { enabled: false, installation_status: true } })
    ensure

    end
  end

  context 'when allow_channel_creation config is added with feature flag enabled' do
    before(:each) do
      Config.collaboration = { ms_teams: { enabled: true, allow_channel_creation: true }, slack: { enabled: true } }
    end

    it 'should return response for get collaboration config api when import and meeting flag is not enabled' do
      get :index, controller_params
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(parsed_response['config']).to match_json_expression({ ms_teams: { enabled: true, allow_channel_creation: true, installation_status: true }, slack: { enabled: true, installation_status: true } })
    end

    it 'should return response when import and meeting flag is enabled' do
      get :index, controller_params
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(parsed_response['config']).to match_json_expression({ ms_teams: { enabled: true, allow_channel_creation: true, installation_status: true }, slack: { enabled: true, installation_status: true } })
    end

    it 'should return response for update collaboration config api when import and meeting flag is enabled for zoom' do
      Config.collaboration = { ms_teams: { enabled: true, allow_channel_creation: true }, slack: { enabled: true }, zoom: {enabled: true} }
      put :update, construct_params({ zoom: { enabled: false } })
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(parsed_response['config']).to match_json_expression({ ms_teams: { enabled: true, allow_channel_creation: true, installation_status: true }, slack: { enabled: true, installation_status: true }, zoom: { enabled: false }})
    end

    it 'should update allow channel creation config when import and meeting flag is enabled' do
      put :update, construct_params({ ms_teams: { allow_channel_creation: false } })
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(parsed_response['config']).to match_json_expression({ ms_teams: { enabled: true, allow_channel_creation: false, installation_status: true }, slack: { enabled: true, installation_status: true } })
    end

    it 'should not update allow channel creation config for slack tool' do
      put :update, construct_params({ slack: { allow_channel_creation: false } })
      expect(response).to have_http_status(:bad_request)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('invalid_field')
      expect(response_body[:errors].first[:message]).to eq('Unexpected/invalid field in request')
    end

    it 'should not update allow channel creation config for zoom tool' do
      put :update, construct_params({ zoom: { allow_channel_creation: false } })
      expect(response).to have_http_status(:bad_request)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('invalid_field')
      expect(response_body[:errors].first[:message]).to eq('Unexpected/invalid field in request')
    end

    it 'should not update allow channel creation config when ms_teams app is not enabled from collaborate page' do
      Config.collaboration = { ms_teams: { enabled: false, allow_channel_creation: true }, slack: { enabled: true } }
      put :update, construct_params({ ms_teams: { allow_channel_creation: false } })
      expect(response).to have_http_status(:bad_request)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('operation_not_allowed')
      expect(response_body[:errors].first[:message]).to eq('MsTeams app is not enabled from collaborate page')
    end

    it 'should update allow channel creation config without any change' do
      put :update, params: request_params.merge!({ ms_teams: { allow_channel_creation: true } })
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(parsed_response['config']).to match_json_expression({ ms_teams: { enabled: true, allow_channel_creation: true, installation_status: true }, slack: { enabled: true, installation_status: true } })
    end

    it 'should not update when allow channel creation config value passed is other than boolean' do
      put :update, params: request_params.merge!({ ms_teams: { allow_channel_creation: 'some garbage value' } })
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should not update when allow channel creation config when save operation failed with error' do
      allow_any_instance_of(::Config).to receive(:save).and_return(false)
      allow_any_instance_of(::Config).to receive(:errors).and_return({ db: 'unable_to_get_connection' })
      put :update, params: request_params.merge!({ ms_teams: { allow_channel_creation: false } })
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should update allow channel creation config in esm case' do
      allow_any_instance_of(Account).to receive(:collab_import_and_meeting?).and_return(true)
      put :update, params: request_params.merge!({ ms_teams: { allow_channel_creation: false } })
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(parsed_response['config']).to match_json_expression({ ms_teams: { enabled: true, allow_channel_creation: false, installation_status: true }, slack: { enabled: true, installation_status: true } })
    end
  end
end
