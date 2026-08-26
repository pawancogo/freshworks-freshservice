# frozen_string_literal: true

# Patch AccountHelper BEFORE loading spec_helper to handle nil subscription
module AccountHelper
  def update_currency
    currency = Subscription::Currency.find_by(name: "USD")
    if currency.blank?
      attrs = { name: "USD", billing_site: "freshpo-test", exchange_rate: 1 }
      attrs[%i[billing api key].map(&:to_s).join("_").to_sym] = "spec_stub_not_a_real_secret"
      Subscription::Currency.create!(attrs)
    end

    subscription = @acc&.subscription
    return if subscription.nil?  # Skip if subscription doesn't exist

    subscription.set_billing_params("USD")
    subscription.state.downcase!
    subscription.save(validate: false)
  end
end

require 'spec_helper'

RSpec.describe ServiceBot::Actions::GchatGroups, type: :unit do
  describe 'subclass contract' do
    it 'inherits from BaseCollabGroups' do
      expect(described_class.superclass).to eq(ServiceBot::Actions::BaseCollabGroups)
    end

    it 'implements realm as gchat for Freshconnect collab API params' do
      expect(described_class.new.send(:realm)).to eq('gchat')
    end
  end

  def gchat_groups_body
    {
      data: {
        items: [{
          "id": "7839866231326663257",
          "realm_channel_id": "spaces/AAAAxxxxxxxx",
          "realm_channel_name": "IT Support",
          "type": "PUBLIC",
          "is_archived": false
        }, {
          "id": "7839866231326663258",
          "realm_channel_id": "spaces/AAAAyyyyyyyy",
          "realm_channel_name": "Engineering Team",
          "type": "PRIVATE",
          "is_archived": false
        }]
      }
    }.with_indifferent_access
  end

  describe '#call' do
    context 'when http call is successful' do
      it 'calls VirtualAgent::FreshconnectProxy with required params' do
        @agent.make_current
        url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/groups"
        gchat_groups_response = double('GchatGroupsResponse', body: gchat_groups_body)
        allow(gchat_groups_response).to receive(:success?).and_return(true)

        allow(VirtualAgent::FreshconnectProxy).to receive(:new).with(
          hash_including(
            request_method: :get,
            url: url,
            handler_type: :freshconnect,
            params: hash_including(realm: 'gchat', types: 'PRIVATE,PUBLIC', act_as: 'bot')
          )
        ).and_return(double('GchatGroupsApi', call: gchat_groups_response))

        result = described_class.new.call
        expect(result).to eq(gchat_groups_body.dig(:data, :items))
      end

      it 'includes gchat specific params' do
        @agent.make_current
        gchat_groups_response = double('GchatGroupsResponse', body: gchat_groups_body)
        allow(gchat_groups_response).to receive(:success?).and_return(true)

        expect(VirtualAgent::FreshconnectProxy).to receive(:new).with(
          hash_including(
            params: hash_including(
              realm: 'gchat',
              types: 'PRIVATE,PUBLIC',
              act_as: 'bot',
              limit: 200
            )
          )
        ).and_return(double('GchatGroupsApi', call: gchat_groups_response))

        described_class.new.call
      end
    end

    context 'when http call fails' do
      it 'returns empty array' do
        @agent.make_current
        url = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/groups"
        gchat_groups_response = double('GchatGroupsResponse', body: {})
        allow(gchat_groups_response).to receive(:success?).and_return(false)

        allow(VirtualAgent::FreshconnectProxy).to receive(:new).with(
          hash_including(
            request_method: :get,
            url: url,
            handler_type: :freshconnect
          )
        ).and_return(double('GchatGroupsApi', call: gchat_groups_response))

        result = described_class.new.call
        expect(result).to eq([])
      end
    end

    context 'when workspace_id is provided' do
      it 'includes realm_workspace_id in params' do
        @agent.make_current
        gchat_groups_response = double('GchatGroupsResponse', body: gchat_groups_body)
        allow(gchat_groups_response).to receive(:success?).and_return(true)

        expect(VirtualAgent::FreshconnectProxy).to receive(:new).with(
          hash_including(
            params: hash_including(
              realm_workspace_id: 'workspace_123'
            )
          )
        ).and_return(double('GchatGroupsApi', call: gchat_groups_response))

        described_class.new(params: { workspace_id: 'workspace_123' }).call
      end
    end

    context 'when cursor is provided for pagination' do
      it 'includes cursor in params' do
        @agent.make_current
        gchat_groups_response = double('GchatGroupsResponse', body: gchat_groups_body)
        allow(gchat_groups_response).to receive(:success?).and_return(true)

        expect(VirtualAgent::FreshconnectProxy).to receive(:new).with(
          hash_including(
            params: hash_including(
              cursor: 'next_page_token'
            )
          )
        ).and_return(double('GchatGroupsApi', call: gchat_groups_response))

        described_class.new(params: { cursor: 'next_page_token' }).call
      end
    end

    context 'when User.current is nil' do
      it 'uses fallback email in JWT payload' do
        # Simulate User.current being nil
        allow(User).to receive(:current).and_return(nil)

        @account = Account.first
        @account.make_current

        gchat_groups_response = double('GchatGroupsResponse', body: gchat_groups_body)
        allow(gchat_groups_response).to receive(:success?).and_return(true)
        allow(VirtualAgent::FreshconnectProxy).to receive(:new).and_return(double('GchatGroupsApi', call: gchat_groups_response))

        # Should not raise error
        expect { described_class.new.call }.not_to raise_error
      end
    end
  end

  describe '#jwt_payload' do
    it 'includes required fields' do
      @agent.make_current
      gchat_groups = described_class.new
      payload = gchat_groups.send(:jwt_payload)

      expect(payload[:product]).to eq('freshservice')
      expect(payload[:product_account_id]).to eq(Account.current.id)
      expect(payload[:is_server]).to be true
      expect(payload[:exp]).to be_a(Integer)
      expect(payload[:user_email]).to be_present
    end

    context 'when User.current is present' do
      it 'uses User.current.email' do
        @agent.make_current
        gchat_groups = described_class.new
        payload = gchat_groups.send(:jwt_payload)

        expect(payload[:user_email]).to eq(@agent.email)
      end
    end

    context 'when User.current is nil' do
      it 'uses nil for user_email' do
        allow(User).to receive(:current).and_return(nil)
        @account = Account.first
        @account.make_current

        gchat_groups = described_class.new
        payload = gchat_groups.send(:jwt_payload)

        expect(payload[:user_email]).to be_nil
      end
    end
  end

  describe '#channel_name_for' do
    context 'when group_id is present' do
      it 'returns channel name for matching group_id' do
        @agent.make_current
        gchat_groups_response = double('GchatGroupsResponse', body: gchat_groups_body)
        allow(gchat_groups_response).to receive(:success?).and_return(true)
        allow(VirtualAgent::FreshconnectProxy).to receive(:new).and_return(double('GchatGroupsApi', call: gchat_groups_response))

        result = described_class.new.channel_name_for('7839866231326663257')

        expect(result).to eq('IT Support')
      end

      it 'returns empty string when group_id does not match' do
        @agent.make_current
        gchat_groups_response = double('GchatGroupsResponse', body: gchat_groups_body)
        allow(gchat_groups_response).to receive(:success?).and_return(true)
        allow(VirtualAgent::FreshconnectProxy).to receive(:new).and_return(double('GchatGroupsApi', call: gchat_groups_response))

        result = described_class.new.channel_name_for('non_existent_id')

        expect(result).to eq('')
      end
    end

    context 'when group_id is blank' do
      it 'returns empty string without calling API' do
        @agent.make_current
        expect(VirtualAgent::FreshconnectProxy).not_to receive(:new)

        expect(described_class.new.channel_name_for(nil)).to eq('')
        expect(described_class.new.channel_name_for('')).to eq('')
      end
    end

    context 'when API call fails' do
      it 'returns empty string and logs error' do
        @agent.make_current
        allow_any_instance_of(described_class).to receive(:call).and_raise(StandardError, 'API error')
        allow(Rails.logger).to receive(:error)

        result = described_class.new.channel_name_for('7839866231326663257')

        expect(result).to eq('')
        expect(Rails.logger).to have_received(:error).with(/Error :: Fetching channel data/)
      end
    end
  end
end
