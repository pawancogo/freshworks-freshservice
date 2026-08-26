# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe StatusPage::ProxyService do
  describe 'perform' do
    before do
      allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return('')
    end

    it 'should make request call' do
      expect_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).once
      described_class.new({ status_page: {} }, StatusPage::Constants::ENDPOINTS[:status_page], :POST).perform
    end

    it 'should generate JWT for status_page client' do
      proxy = described_class.new({ }, StatusPage::Constants::ENDPOINTS[:status_page], :GET)
      headers = proxy.send(:headers)
      type, auth_token = headers['Authorization'].split
      data, _headers = JWT.decode(auth_token, AuthHelper.singleton_class::SERVICE_CONFIGS[:status_page])
      expect(type).to eq('Bearer')
      expect(data['iss']).to eq('freshservice')
    end

    it 'sets the Host header if host is provided' do
      host = Faker::Internet.domain_name
      proxy = described_class.new({}, StatusPage::Constants::ENDPOINTS[:status_page], :GET, { host: host })
      headers = proxy.send(:headers)
      expect(headers['Host']).to eq(host)
    end

    it 'sets the X-Status-Page-Account-Id header if sp_account_id is provided' do
      sp_account_id = 123
      proxy = described_class.new({}, StatusPage::Constants::ENDPOINTS[:status_page], :GET, { sp_account_id: sp_account_id })
      headers = proxy.send(:headers)
      expect(headers['X-Status-Page-Account-Id']).to eq(sp_account_id)
    end

    it 'sets the run-as-user header if run_as_user is provided' do
      user_id = Faker::Number.number(digits: 2)
      proxy = described_class.new({}, StatusPage::Constants::ENDPOINTS[:status_page], :GET, { run_as_user: user_id })
      headers = proxy.send(:headers)
      expect(headers['run-as-user']).to eq(user_id)
    end

    it 'sets the X-API-Type header if original_path is provided' do
      proxy = described_class.new({}, StatusPage::Constants::ENDPOINTS[:status_page], :GET, { api_type: 'channel' })
      headers = proxy.send(:headers)
      expect(headers['X-API-Type']).to eq('channel')
    end

    it 'sets the X-API-Type header to private if private_api? is true' do
      allow(Current).to receive(:private_api?).and_return(true)
      proxy = described_class.new({}, StatusPage::Constants::ENDPOINTS[:status_page], :GET)
      headers = proxy.send(:headers)
      expect(headers['X-API-Type']).to eq('private')
    end

    it 'sets the X-API-Type header to v2 if private_api? is false' do
      allow(Current).to receive(:private_api?).and_return(false)
      proxy = described_class.new({}, StatusPage::Constants::ENDPOINTS[:status_page], :GET)
      headers = proxy.send(:headers)
      expect(headers['X-API-Type']).to eq('v2')
    end
  end
end
