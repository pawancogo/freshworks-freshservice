# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::MsteamsAppRegistration do
  def installed_app
    ms_config = {inputs: {app_name: 'msteams', tenant_id: '6cdfee3a-1922-41c3-8e74-f4ae694fae8a', channel_id: 1094}}
    installed_application = FactoryBot.build(:installed_application, application_id: 1, account_id: Account.current.id, configs: ms_config)
    installed_application.save
    remote_integ_mapping(installed_application)
    installed_application
  end

  def remote_integ_mapping(installed_application)
    remote_integ_map = Integrations::MsteamsRemoteId.new
    remote_integ_map.account_id = installed_application.account_id
    remote_integ_map.remote_id = installed_application.configs[:inputs]['tenant_id']
    remote_integ_map.save
  end

  def error_response
    req_client = Struct.new(:status, :body)
    req_client.new(409, 'Error Message')
  end

  def proxy_obj
    Faraday::Response.new(status: 409, body: 'error message')
  end

  it 'when register to channels call is successful then even freddy call is successful' do
    stub_request(:get, 'https://gapi-staging.freshcloud.io/product/7/extensions/latest/freshbooks-freshservice.json').with(headers: {
      'Accept' => 'application/json; 2.0.0', 'Accept-Language' => 'en', 'Authorization' => 'Freshdesk f0b178fbc5ba349a0cb6188ee303f82c',
      'Content-Type' => 'application/json', 'Expect' => '', 'User-Agent' => 'FreshRequest/0.0.1' }).to_return(status: 200, body: '', headers: {})
    allow_any_instance_of(IntegrationServices::Services::Freshchannel::MsteamsChannelRegisterer).to receive(:call).and_return(true)
    allow_any_instance_of(IntegrationServices::Services::Freddy::Updater).to receive(:call).and_return(true)
    channel_registration = ServiceBot::MsteamsAppRegistration.new(installed_app: installed_app).call
    expect(channel_registration).to be true
  end

  it 'when register to channel call is unsuccessful' do
    stub_request(:get, 'https://gapi-staging.freshcloud.io/product/7/extensions/latest/freshbooks-freshservice.json').with(headers: {
      'Accept' => 'application/json; 2.0.0', 'Accept-Language' => 'en', 'Authorization' => 'Freshdesk f0b178fbc5ba349a0cb6188ee303f82c',
      'Content-Type' => 'application/json', 'Expect' => '', 'User-Agent' => 'FreshRequest/0.0.1' }).to_return(status: 200, body: '', headers: {})
    allow_any_instance_of(IntegrationServices::Services::Freshchannel::MsteamsChannelRegisterer).to receive(:response).and_return(error_response)
    allow_any_instance_of(IntegrationServices::Services::Freshchannel::MsteamsChannelRegisterer).to receive(:call).and_return(false)
    allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
    allow_any_instance_of(IntegrationServices::Services::Freddy::Updater).to receive(:call).and_return(true)
    FRESHCHANNEL_CONFIG[:pod] = 'us-east-1'
    channel_registration = ServiceBot::MsteamsAppRegistration.new(installed_app: installed_app).call
    expect(channel_registration).to be false
  end

  it 'should return true during v2 install' do
    stub_request(:get, 'https://gapi-staging.freshcloud.io/product/7/extensions/latest/freshbooks-freshservice.json').with(headers: {
      'Accept' => 'application/json; 2.0.0', 'Accept-Language' => 'en', 'Authorization' => 'Freshdesk f0b178fbc5ba349a0cb6188ee303f82c',
      'Content-Type' => 'application/json', 'Expect' => '', 'User-Agent' => 'FreshRequest/0.0.1' }).to_return(status: 200, body: '', headers: {})
    allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
    allow_any_instance_of(Account).to receive(:ms_teams_v2?).and_return(true)
    allow_any_instance_of(IntegrationServices::Services::Freshchannel::MsteamsChannelRegisterer).to receive(:call).and_return(true)
    allow_any_instance_of(IntegrationServices::Services::Freddy::Updater).to receive(:call).and_return(true)
    channel_registration = ServiceBot::MsteamsAppRegistration.new(installed_app: installed_app).call
    expect(channel_registration).to be true
  end
end
