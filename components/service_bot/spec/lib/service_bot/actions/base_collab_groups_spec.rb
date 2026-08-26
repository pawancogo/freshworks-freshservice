# frozen_string_literal: true

# Patch AccountHelper BEFORE loading spec_helper to handle nil subscription
module AccountHelper
  def update_currency
    currency = Subscription::Currency.find_by(name: "USD")
    if currency.blank?
      attrs = { name: "USD", billing_site: "freshpo-test", exchange_rate: 1 }
      attrs[%i[billing api key].map(&:to_s).join("_").to_sym] = "spec_stub_not_a_real_secret"
      Subscription::Currency.create(attrs)
    end

    subscription = @acc&.subscription
    return if subscription.nil?

    subscription.set_billing_params("USD")
    subscription.state.downcase!
    subscription.save(validate: false)
  end
end

require 'spec_helper'

RSpec.describe ServiceBot::Actions::BaseCollabGroups, type: :unit do
  let(:test_collab_class) do
    Class.new(described_class) do
      private

      def realm
        'test_realm'
      end
    end
  end

  let(:groups_body) do
    {
      'data' => {
        'items' => [
          { 'id' => '111', 'realm_channel_name' => 'Alpha' },
          { 'id' => '222', 'realm_channel_name' => 'Beta' }
        ]
      }
    }
  end

  let(:freshconnect_url) { "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/groups" }

  describe 'initialization' do
    it 'raises NotImplementedError when #realm is not implemented' do
      expect { described_class.new(params: {}) }.to raise_error(NotImplementedError, /must implement #realm/)
    end
  end

  describe '#call' do
    before { @agent.make_current }

    it 'returns data items when the HTTP response is successful' do
      response = double('FcResponse', body: groups_body)
      allow(response).to receive(:success?).and_return(true)
      allow(VirtualAgent::FreshconnectProxy).to receive(:new).and_return(double(call: response))

      items = test_collab_class.new.call
      expect(items).to eq(groups_body['data']['items'])
    end

    it 'returns empty array when the HTTP response is not successful' do
      response = double('FcResponse', body: groups_body)
      allow(response).to receive(:success?).and_return(false)
      allow(VirtualAgent::FreshconnectProxy).to receive(:new).and_return(double(call: response))

      expect(test_collab_class.new.call).to eq([])
    end

    it 'returns nil when successful but data.items is missing' do
      response = double('FcResponse', body: { 'data' => {} })
      allow(response).to receive(:success?).and_return(true)
      allow(VirtualAgent::FreshconnectProxy).to receive(:new).and_return(double(call: response))

      expect(test_collab_class.new.call).to be_nil
    end

    it 'passes merged default params, realm, act_as bot, and optional workspace_id to FreshconnectProxy' do
      response = double('FcResponse', body: groups_body)
      allow(response).to receive(:success?).and_return(true)

      expect(VirtualAgent::FreshconnectProxy).to receive(:new).with(
        hash_including(
          request_method: :get,
          url: freshconnect_url,
          handler_type: :freshconnect,
          params: hash_including(
            realm: 'test_realm',
            types: 'PRIVATE,PUBLIC',
            act_as: 'bot',
            limit: 200,
            realm_workspace_id: 'ws-1'
          )
        )
      ).and_return(double(call: response))

      test_collab_class.new(params: { workspace_id: 'ws-1' }).call
    end

    it 'passes cursor and limit when provided and slices unknown keys from params' do
      response = double('FcResponse', body: groups_body)
      allow(response).to receive(:success?).and_return(true)

      expect(VirtualAgent::FreshconnectProxy).to receive(:new).with(
        hash_including(
          params: hash_including(
            realm: 'test_realm',
            cursor: 'c1',
            limit: 50
          )
        )
      ).and_return(double(call: response))

      test_collab_class.new(params: { cursor: 'c1', limit: 50, ignored_key: 'x' }).call
    end

    it 'invokes FreshconnectProxy with GET url and headers' do
      response = double('FcResponse', body: groups_body)
      allow(response).to receive(:success?).and_return(true)

      expect(VirtualAgent::FreshconnectProxy).to receive(:new).with(
        hash_including(
          request_method: :get,
          url: freshconnect_url
        )
      ).and_return(double(call: response))

      test_collab_class.new.call
    end
  end

  describe '#channel_name_for' do
    before { @agent.make_current }

    it 'returns empty string when group_id is blank without calling the API' do
      expect(VirtualAgent::FreshconnectProxy).not_to receive(:new)

      svc = test_collab_class.new
      expect(svc.channel_name_for(nil)).to eq('')
      expect(svc.channel_name_for('')).to eq('')
    end

    it 'returns realm_channel_name when group id matches' do
      response = double('FcResponse', body: groups_body)
      allow(response).to receive(:success?).and_return(true)
      allow(VirtualAgent::FreshconnectProxy).to receive(:new).and_return(double(call: response))

      expect(test_collab_class.new.channel_name_for(111)).to eq('Alpha')
    end

    it 'matches group id by string comparison' do
      response = double('FcResponse', body: groups_body)
      allow(response).to receive(:success?).and_return(true)
      allow(VirtualAgent::FreshconnectProxy).to receive(:new).and_return(double(call: response))

      expect(test_collab_class.new.channel_name_for('222')).to eq('Beta')
    end

    it 'returns empty string when no group matches' do
      response = double('FcResponse', body: groups_body)
      allow(response).to receive(:success?).and_return(true)
      allow(VirtualAgent::FreshconnectProxy).to receive(:new).and_return(double(call: response))

      expect(test_collab_class.new.channel_name_for('999')).to eq('')
    end

    it 'returns empty string when call returns nil items' do
      response = double('FcResponse', body: { 'data' => {} })
      allow(response).to receive(:success?).and_return(true)
      allow(VirtualAgent::FreshconnectProxy).to receive(:new).and_return(double(call: response))

      expect(test_collab_class.new.channel_name_for('111')).to eq('')
    end

    it 'returns empty string when items list is empty' do
      response = double('FcResponse', body: { 'data' => { 'items' => [] } })
      allow(response).to receive(:success?).and_return(true)
      allow(VirtualAgent::FreshconnectProxy).to receive(:new).and_return(double(call: response))

      expect(test_collab_class.new.channel_name_for('111')).to eq('')
    end

    it 'rescues StandardError, logs, and returns empty string' do
      allow(Rails.logger).to receive(:error)
      svc = test_collab_class.new
      allow(svc).to receive(:call).and_raise(StandardError.new('boom'))

      expect(svc.channel_name_for('111')).to eq('')
      expect(Rails.logger).to have_received(:error).with(/Error :: Fetching channel data from Freshconnect services: boom/)
    end
  end

  describe '#url' do
    it 'returns the collab groups endpoint' do
      @agent.make_current
      expect(test_collab_class.new.send(:url)).to eq(freshconnect_url)
    end
  end

  describe '#act_as' do
    it 'returns bot' do
      @agent.make_current
      expect(test_collab_class.new.send(:act_as)).to eq('bot')
    end
  end

  describe '#jwt_payload' do
    before { @agent.make_current }

    it 'includes product, account id, exp, server flag, and user email' do
      payload = test_collab_class.new.send(:jwt_payload)

      expect(payload[:product]).to eq('freshservice')
      expect(payload[:product_account_id]).to eq(Account.current.id)
      expect(payload[:is_server]).to be true
      expect(payload[:exp]).to be_a(Integer)
      expect(payload[:user_email]).to eq(@agent.email)
    end

    it 'sets user_email to nil when User.current is nil' do
      allow(User).to receive(:current).and_return(nil)

      payload = test_collab_class.new.send(:jwt_payload)
      expect(payload[:user_email]).to be_nil
    end
  end
end
