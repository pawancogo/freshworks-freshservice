# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe DevopsPlatform::AccountService do
  let(:account_domain) { Faker::Internet.domain_name }
  it 'should call DevopsPlatform::ProxyService.new with correct params' do
    account_id = 1
    operation = 'create'
    payload = { 'key': 'value' }
    service = DevopsPlatform::AccountService.new(account_id: account_id, operation: operation, account_domain: account_domain, payload: payload)
    expect(DevopsPlatform::ProxyService).to receive(:new).with({ 'key': 'value' }, DevopsPlatform::Constants::CHANNEL_URL + DevopsPlatform::Constants::ENDPOINTS[:manage_account], :POST, { account_domain: account_domain, account_id: account_id }).and_return(double(perform: nil))
    service.call
  end

  { 'create' => :POST, 'delete' => :DELETE, 'update' => :PATCH }.each do |operation, http_method|
    it "should return correct http method for #{operation} operation" do
      service = DevopsPlatform::AccountService.new(account_id: 1, account_domain: account_domain, operation: operation)
      expect(service.send(:http_method)).to eq(http_method)
    end

    it "should return correct endpoint for #{operation} operation" do
      service = DevopsPlatform::AccountService.new(account_id: 1, account_domain: account_domain, operation: operation)
      expect(service.send(:endpoint)).to eq(DevopsPlatform::Constants::CHANNEL_URL + DevopsPlatform::Constants::ENDPOINTS[:manage_account])
    end
  end
end
