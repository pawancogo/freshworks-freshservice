# frozen_string_literal: true

require 'spec_helper'

RSpec.describe IntegrationServices::Services::Freshconnect::CreateProductAccount do
  def proxy_obj
    Faraday::Response.new(status: 200, body: {})
  end

  def proxy_error_obj
    Faraday::Response.new(status: 504, body: {})
  end
  describe "Create product account" do

    before do
      @chatbot_setting1 = ChatbotSetting.new(rts_account_id: "1234", rts_key: "1234", account_id: @account.id)
      allow_any_instance_of(Account).to receive(:organisation).and_return(@organisation)
    end

    it 'should successfully create a product account with rts info' do
      allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(proxy_obj)
      allow_any_instance_of(Account).to receive(:chatbot_setting).and_return(@chatbot_setting1)
      allow_any_instance_of(Account).to receive(:organisation).and_return(Organisation.new(org_uid: '1234'))
      response = IntegrationServices::Services::Freshconnect::CreateProductAccount.new.call
      expect(response.status).to be(200)
    end

    it 'should successfully create a product account without chatbot setting' do
      allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(proxy_obj)
      allow_any_instance_of(Account).to receive(:organisation).and_return(Organisation.new(org_uid: '1234'))
      response = IntegrationServices::Services::Freshconnect::CreateProductAccount.new.call
      expect(response.status).to be 200
    end

    it 'should raise error when unsuccessfull' do
      allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_raise('error')
      allow_any_instance_of(Account).to receive(:chatbot_setting).and_return(@chatbot_setting1)
      allow_any_instance_of(Account).to receive(:organisation).and_return(Organisation.new(org_uid: '1234'))
      expect(IntegrationServices::Services::Freshconnect::CreateProductAccount.new.call).to be true
    end
  end
end
