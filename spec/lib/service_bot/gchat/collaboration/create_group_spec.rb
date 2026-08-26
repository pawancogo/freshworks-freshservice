# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Gchat::Collaboration::CreateGroup, type: :controller do
  setup :activate_authlogic

  before_all do
    @agent.make_current
  end

  before { @agent.make_current }

  let(:success_body) { { api_version: '1.0', data: { item: { id: '1' } } }.with_indifferent_access }

  describe 'GCHAT constant' do
    it 'equals "gchat"' do
      expect(described_class::GCHAT).to eq('gchat')
    end
  end

  describe '#initialize' do
    it 'sets realm_channel_name and defaults tool to gchat' do
      service = described_class.new({ realm_channel_name: 'IT Support' })
      expect(service.instance_variable_get(:@realm_channel_name)).to eq('IT Support')
      expect(service.instance_variable_get(:@tool)).to eq('gchat')
    end

    it 'allows overriding tool via params' do
      service = described_class.new({ realm_channel_name: 'IT Support', tool: 'custom_tool' })
      expect(service.instance_variable_get(:@tool)).to eq('custom_tool')
    end
  end

  describe '#call' do
    it 'posts to the create group URL and returns the response' do
      stub_request(:post, ServiceBot::Collaboration::Constants::CREATE_GROUP_URL)
        .to_return(body: success_body.to_json, status: 202, headers: { content_type: 'application/json' })

      response = described_class.new({ realm_channel_name: 'Gchat Support' }).call
      expect(response.status).to eq(202)
      expect(response.body).to eq(success_body)
    end
  end

  describe '#body (private)' do
    it 'includes realm_channel_name, realm as gchat, act_as user, type PUBLIC' do
      service = described_class.new({ realm_channel_name: 'My Space' })
      body = service.send(:body)
      expect(body[:realm_channel_name]).to eq('My Space')
      expect(body[:realm]).to eq('gchat')
      expect(body[:act_as]).to eq('user')
      expect(body[:type]).to eq('PUBLIC')
    end
  end

  describe '#url (private)' do
    it 'returns the CREATE_GROUP_URL constant' do
      service = described_class.new({ realm_channel_name: 'test' })
      expect(service.send(:url)).to eq(ServiceBot::Collaboration::Constants::CREATE_GROUP_URL)
    end
  end

  describe '#jwt_payload (private)' do
    it 'includes product, account id, expiry, server flag, and user email' do
      service = described_class.new({ realm_channel_name: 'test' })
      payload = service.send(:jwt_payload)
      expect(payload[:product]).to eq('freshservice')
      expect(payload[:product_account_id]).to eq(Account.current.id)
      expect(payload[:is_server]).to be true
      expect(payload[:exp]).to be_a(Integer)
      expect(payload[:user_email]).to eq(@agent.email)
    end
  end
end
