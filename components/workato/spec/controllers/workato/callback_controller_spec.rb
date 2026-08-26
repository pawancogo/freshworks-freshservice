# frozen_string_literal: true
require_relative '../../spec_helper'

describe Workato::CallbackController do
  routes { Workato::Engine.routes }

  before { setup }

  def setup
    super
    @account.add_feature :connector_apps
    @account.reload
    @account.clear_account_features_cache
    request.headers['HTTP_TOKEN'] = OpenSSL::HMAC.hexdigest(OpenSSL::Digest::Digest.new('sha256'), Workato::WORKATO_CONFIG[:callback_token], Workato::Constants::TOKEN_PARAM)
    agent_and_workato_client_setup
  end

  def build_addon_config
    @account.addon_configurations.connector_app_config.first_or_initialize(
      non_recurring_addon: AddonConfigConstants::NON_RECURRING_ADDONS[:connector_app_tasks],
      auto_recharge_enabled: true,
      recharge_quantity: 3
    )
  end

  def agent_and_workato_client_setup
    allow_any_instance_of(Workato::Client).to(receive(:make_rest_call).and_return({json_data: { result: {id: 1} }}))
    allow_any_instance_of(Workato::Client).to(receive(:fetch_tenant).and_return(nil))
    @test_agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent')&.id)
    log_in(@test_agent)
  end

  it 'should hit the callback for usage alert' do
    @test_agent.make_current
    allow_any_instance_of(Workato::Client).to receive(:task_usage).and_return({task_limit: 500 , task_count: 490, current_billing_period_end: (Time.zone.now + 1.day)})
    args = { type: 'usage_alert', account_id: "E#{Account.current.id}", task_utilized_percentage: 70 }
    post :send_alerts, format: 'json', params: args
    response.should be_successful
  end

  it 'should hit the callback for usage alert for 90' do
    @test_agent.make_current
    build_addon_config.save
    allow_any_instance_of(Workato::Client).to receive(:task_usage).and_return({task_limit: 500 , task_count: 490, current_billing_period_end: (Time.zone.now + 1.day)})
    args = { type: 'usage_alert', account_id: "E#{Account.current.id}", task_utilized_percentage: 90 }
    post :send_alerts, format: 'json', params: args
    response.should be_successful
  end

  it 'should hit the callback for usage alert when task count is more than task_limit' do
    @test_agent.make_current
    allow_any_instance_of(Workato::Client).to receive(:task_usage).and_return({task_limit: 500 , task_count: 510, current_billing_period_end: (Time.zone.now + 1.day)})
    args = { type: 'usage_alert', account_id: "E#{Account.current.id}", task_utilized_percentage: 70 }
    post :send_alerts, format: 'json', params: args
    response.should be_successful
  end

  it 'should render request error for invalid token' do
    @test_agent.make_current
    request.headers['HTTP_TOKEN'] = '123456qwerty'
    args = { type: 'usage_alert', account_id: "E#{Account.current.id}", task_utilized_percentage: 70 }
    post :send_alerts, format: 'json', params: args
    assert_response(401)
  end

  it 'should hit the callback for error alert' do
    @test_agent.make_current
    allow_any_instance_of(Workato::Client).to receive(:task_usage).and_return({task_limit: 500 , task_count: 490, current_billing_period_end: (Time.zone.now + 1.day)})
    args = { type: 'error_alert', account_id: "E#{Account.current.id}", alert_preference: 'true', agents: "#{Account.current.id},2" , app_name: 'BambooHR'}
    post :send_alerts, format: 'json', params: args
    response.should be_successful
  end

  it 'should not send mail when alert toggle is off for recipe errors' do
    @test_agent.make_current
    allow_any_instance_of(Workato::Client).to receive(:task_usage).and_return({task_limit: 500 , task_count: 490, current_billing_period_end: (Time.zone.now + 1.day)})
    args = { type: 'error_alert', account_id: "E#{Account.current.id}", alert_preference: 'false', agents: "#{Account.current.id},2" }
    post :send_alerts, format: 'json', params: args
    response.should be_successful
  end

  it 'should not send mail when feature is not enabled' do
    Account.current.features.connector_apps.destroy
    @test_agent.make_current
    allow_any_instance_of(Workato::Client).to receive(:task_usage).and_return({task_limit: 500 , task_count: 490, current_billing_period_end: (Time.zone.now + 1.day)})
    args = { type: 'error_alert', account_id: "E#{Account.current.id}", alert_preference: 'false', agents: "#{Account.current.id},2" }
    post :send_alerts, format: 'json', params: args
    assert_response(403)
  end

  it 'should receive callback response for other types' do
    @test_agent.make_current
    allow_any_instance_of(Workato::Client).to receive(:task_usage).and_return({task_limit: 500 , task_count: 490, current_billing_period_end: (Time.zone.now + 1.day)})
    allow(@controller).to(receive(:callback_response).and_return('Workato API Received'))
    args = { type: 'other_alert', account_id: "E#{Account.current.id}", alert_preference: 'false', agents: "#{Account.current.id},2" }
    post :send_alerts, format: 'json', params: args
    response.should be_successful
  end
end
