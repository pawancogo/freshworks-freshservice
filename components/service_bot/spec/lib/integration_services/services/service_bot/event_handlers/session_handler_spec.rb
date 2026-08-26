# frozen_string_literal: true
require 'rails_helper'

RSpec.describe IntegrationServices::Services::ServiceBot::EventHandlers::SessionHandler, type: :module do
  let(:dummy_class) { Class.new { include IntegrationServices::Services::ServiceBot::EventHandlers::SessionHandler } }
  let(:dummy_instance) { dummy_class.new }
  let(:base_payload) { { channel_type: 'support_portal' } }

  describe '#handle_session' do

    before do
      allow(dummy_instance).to receive(:payload).and_return(base_payload)
    end
    context 'when session key does not exist and va_summarized is enabled' do
      it 'calls create_session and push_debit_session_event' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        dummy_instance.instance_variable_set(:@params, base_payload)
        expect(dummy_instance).to receive(:create_session)
        expect(dummy_instance).to receive(:push_debit_session_event)
        dummy_instance.handle_session
      end

      it 'sets the session_key' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        dummy_instance.instance_variable_set(:@params, base_payload)
        dummy_instance.handle_session
        expect(dummy_instance.session_key).to eq("VA_SESSION:#{Account.current.id}:#{User.current.id}")
      end

      it 'pushes debit event to central' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        allow(BaseRedis).to receive(:key_exists?).and_return(false)
        dummy_instance.instance_variable_set(:@params, base_payload)
        expect(FreshpipeServices::PushToCentral).to receive(:new).and_return(double(perform: true))
        dummy_instance.handle_session
        expect(dummy_instance.send(:central_properties)).to include({ identifier: { account_id: Account.current.freshid_account_id, org_id: Account.current.organisation.try(:org_uid), subscription_id: Account.current.subscription_from_cache.ubx_subscription_id, type: "VA_BOT_SESSION" }, event_type: "CONSUMED_EVENT", consumption_detail: { quantity: "1", units: "sessions" } })
      end
    end

    context 'when session key exists' do
      it 'does not call create_session and push_debit_session_event' do
        @agent.make_current
        allow(BaseRedis).to receive(:key_exists?).and_return(true)
        dummy_instance.instance_variable_set(:@params, base_payload)
        expect(dummy_instance).not_to receive(:create_session)
        expect(dummy_instance).not_to receive(:push_debit_session_event)
        dummy_instance.handle_session
      end
    end

    context 'when va_summarized is not enabled' do
      it 'does not call create_session and push_debit_session_event' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
        allow_any_instance_of(Account).to receive(:virtual_agent_portal_enabled?).and_return(false)
        dummy_instance.instance_variable_set(:@params, base_payload)
        expect(dummy_instance).not_to receive(:create_session)
        expect(dummy_instance).not_to receive(:push_debit_session_event)
        dummy_instance.handle_session
      end
    end
  end

  describe '#advice_payload' do
    let(:base_payload) { { message: 'test', data: 'sample' } }
    let(:session_uuid) { 'test-uuid-123' }

    before do
      @agent.make_current
      allow(dummy_instance).to receive(:payload).and_return(base_payload)
      allow(BaseRedis).to receive(:get_key).with(dummy_instance.session_key).and_return(session_uuid)
    end

    context 'when va_summarize_enabled is true' do
      it 'merges metered_session_id into payload' do
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        dummy_instance.instance_variable_set(:@params, {})

        result = dummy_instance.send(:advice_payload)

        expect(result).to eq(base_payload.merge(metered_session_id: session_uuid))
      end
    end

    context 'when va_summarize_enabled is false but channel_type is support_portal' do
      it 'merges metered_session_id into payload when virtual_agent_portal_enabled is true' do
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
        allow_any_instance_of(Account).to receive(:virtual_agent_portal_enabled?).and_return(true)
        dummy_instance.instance_variable_set(:@params, { channel_type: 'support_portal' })

        result = dummy_instance.send(:advice_payload)

        expect(result).to eq(base_payload.merge(metered_session_id: session_uuid))
      end

      it 'returns payload without merging when virtual_agent_portal_enabled is false' do
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
        allow_any_instance_of(Account).to receive(:virtual_agent_portal_enabled?).and_return(false)
        dummy_instance.instance_variable_set(:@params, { channel_type: 'support_portal' })

        result = dummy_instance.send(:advice_payload)

        expect(result).to eq(base_payload)
      end
    end

    context 'when va_summarize_enabled is false and channel_type is not support_portal' do
      it 'returns payload without merging metered_session_id' do
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
        dummy_instance.instance_variable_set(:@params, { channel_type: 'slack' })

        result = dummy_instance.send(:advice_payload)

        expect(result).to eq(base_payload)
      end
    end

    context 'when @params is nil' do
      it 'returns payload without merging when va_summarize_enabled is false' do
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
        dummy_instance.instance_variable_set(:@params, {})

        result = dummy_instance.send(:advice_payload)

        expect(result).to eq(base_payload)
      end

      it 'merges metered_session_id when va_summarize_enabled is true' do
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        dummy_instance.instance_variable_set(:@params, {})

        result = dummy_instance.send(:advice_payload)

        expect(result).to eq(base_payload.merge(metered_session_id: session_uuid))
      end
    end
  end

  describe '#payload' do
    it 'raises NotImplementedError with descriptive message' do
      expect { dummy_instance.send(:payload) }.to raise_error(
        NotImplementedError,
        "Each class must implement its own `payload` method."
      )
    end
  end
end
