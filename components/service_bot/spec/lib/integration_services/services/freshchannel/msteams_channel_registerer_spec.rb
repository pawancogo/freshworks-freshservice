# frozen_string_literal: true

require 'spec_helper'
RSpec.describe IntegrationServices::Services::Freshchannel::MsteamsChannelRegisterer do

  def installed_app
    ms_config = {inputs: {app_name: 'msteams', tenant_id: '6cdfee3a-1922-41c3-8e74-f4ae694fae8a'}}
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

  def proxy_obj
    Faraday::Response.new(status: 200, body: {'channelId' => '1234'})
  end

  it 'successfuly call to channels teams' do
    stub_request(:get, 'https://gapi-staging.freshcloud.io/product/7/extensions/latest/freshbooks-freshservice.json').with(headers: {
      'Accept' => 'application/json; 2.0.0', 'Accept-Language' => 'en', 'Authorization' => 'Freshdesk f0b178fbc5ba349a0cb6188ee303f82c',
      'Content-Type' => 'application/json', 'Expect' => '', 'User-Agent' => 'FreshRequest/0.0.1' }).to_return(status: 200, body: '', headers: {})
    FRESHCHANNEL_CONFIG[:pod] = 'us-east-1'
    allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:save!).and_return(true)
    response = IntegrationServices::Services::Freshchannel::MsteamsChannelRegisterer.new(installed_app: installed_app).call
    expect(response).to be true
  end

  it 'sends account domain in payload' do
    IntegrationServices::Services::Freshchannel::MsteamsChannelRegisterer.new(installed_app: installed_app).send(:body).tap do |body|
      expect(body[:accountDomain]).to eq(Account.current.full_domain)
    end
  end

  it 'sends organisation id in header' do
    IntegrationServices::Services::Freshchannel::MsteamsChannelRegisterer.new(installed_app: installed_app).send(:headers).tap do |headers|
      expect(headers['ORGANISATION_ID']).to eq(Account.current.organisation_from_cache&.org_uid)
    end
  end
end
