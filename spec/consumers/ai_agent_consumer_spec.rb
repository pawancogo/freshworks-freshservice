# frozen_string_literal: true

require 'rails_helper'

RSpec.describe AiAgentConsumer, type: :consumer do
  let_it_be(:sample_payload) do
    {
      'account_hash' => nil,
      'action' => 'create',
      'action_epoch' => 1773124297.798956,
      'actor' => {
        'id' => nil,
        'type' => 'user'
      },
      'agent_id' => '234263',
      'agent_variant_id' => '244590',
      'anchor_product' => 'freshservice',
      'anchor_product_account_id' => '2050000235',
      'bot_hash' => nil,
      'bundle_id' => 'null',
      'event_timestamp' => '2026-03-10T06:31:37.800Z',
      'metadata' => {
        'availability_state' => 'available',
        'product_agent_id' => nil
      },
      'model' => 'agent',
      'model_changes' => nil,
      'model_properties' => {
        'account_hash' => 'f3dfeac4-449d-46a4-9a6f-87700735a2be',
        'active' => true,
        'additional_properties' => {
          'external_variant_id' => 'asst_rTLs6N43vlYlNFxDPvRbqQBb',
          'external_vector_store_id' => 'vs_tRuuHz6Ek6z0cPGxO3kAJmWV'
        },
        'agent_id' => 234263,
        'agent_type' => 'CHAT',
        'agent_variant_id' => 244590,
        'bot_hash' => nil,
        'created_at' => '2026-03-10T06:31:37.737Z',
        'metadata' => {},
        'name' => 'Bot #3',
        'primary_language' => 'en',
        'profile_url' => 'avatar_12.png',
        'state' => 'ACTIVE',
        'type' => 'AI_AGENT',
        'updated_at' => '2026-03-10T06:31:37.798Z',
        'usage_state' => 'ACTIVE',
        'version_number' => '1'
      },
      'organisation_id' => '951048081987158342',
      'tenant_accounts' => [
        {
          'tenant' => 'freshservice',
          'tenant_account_id' => '2050000235'
        }
      ],
      'uuid' => 'a77a74ef-4c79-48a1-a4f0-de0036cae486'
    }
  end

  let(:account) { Account.fetch_by_id(1) }
  let(:user) { create_dummy_customer }
  let(:consumer) { described_class.new }

  let(:base_payload) do
    sample_payload.merge(
      'tenant_accounts' => [
        { 'tenant' => 'freshservice', 'tenant_account_id' => account.id.to_s }
      ],
      'model_properties' => sample_payload['model_properties'].merge(
        'agent_type' => 'CHAT',
        'agent_id' => 162511,
        'name' => 'Test AI Agent'
      ),
      'actor' => { 'type' => 'user', 'id' => user.id },
      'action_epoch' => 1767671317.610291
    )
  end

  before do
    account.make_current
    ActsAsTenant.current_tenant = account
    allow(Account).to receive(:fetch_by_id).with(account.id.to_s).and_return(account)
    allow(Account).to receive(:fetch_by_id).with('2050000235').and_return(account)
    allow(Sharding).to receive(:select_shard_of).and_yield
    allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
  end

  after do
    Account.reset_current
  end

  describe 'ALLOWED_PAYLOAD_TYPES' do
    it 'includes agent_create, agent_update, and agent_delete' do
      expect(described_class::ALLOWED_PAYLOAD_TYPES).to eq(%w[agent_create agent_update agent_delete])
    end
  end

  describe '#consume_message' do
    before do
      consumer.instance_variable_set(:@payload, base_payload)
    end

    context 'when event is not in ALLOWED_PAYLOAD_TYPES' do
      before do
        consumer.instance_variable_set(:@event, 'unknown_event')
      end

      it 'does not call SyncService' do
        expect(Karafka::AiAgent::SyncService).not_to receive(:call)
        consumer.consume_message
      end

      it 'does not call Sharding.select_shard_of' do
        expect(Sharding).not_to receive(:select_shard_of)
        consumer.consume_message
      end
    end

    context 'when event is in ALLOWED_PAYLOAD_TYPES' do
      before do
        consumer.instance_variable_set(:@event, 'agent_create')
      end

      context 'when agent_type is not CHAT' do
        before do
          base_payload['model_properties'] = base_payload['model_properties'].merge('agent_type' => 'EMAIL')
          consumer.instance_variable_set(:@payload, base_payload)
        end

        it 'does not call SyncService' do
          expect(Karafka::AiAgent::SyncService).not_to receive(:call)
          consumer.consume_message
        end
      end

      context 'when agent_type is CHAT' do
        context 'when no valid tenant found' do
          before do
            payload_no_tenant = base_payload.except('tenant_accounts').merge(
              'model_properties' => base_payload['model_properties'].except('tenant_accounts')
            )
            consumer.instance_variable_set(:@payload, payload_no_tenant)
          end

          it 'does not call SyncService' do
            expect(Karafka::AiAgent::SyncService).not_to receive(:call)
            consumer.consume_message
          end
        end

        context 'when tenant_account_id is blank' do
          before do
            base_payload['tenant_accounts'][0]['tenant_account_id'] = ''
            consumer.instance_variable_set(:@payload, base_payload)
          end

          it 'does not call SyncService' do
            expect(Karafka::AiAgent::SyncService).not_to receive(:call)
            consumer.consume_message
          end
        end

        context 'when account is not found' do
          before do
            allow(Account).to receive(:fetch_by_id).with(account.id.to_s).and_return(nil)
          end

          it 'raises an error (shard routing is expected to prevent this)' do
            expect { consumer.consume_message }.to raise_error
          end
        end

        context 'when chat_ai_agent_studio is not enabled' do
          before do
            allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(false)
          end

          it 'does not call SyncService' do
            expect(Karafka::AiAgent::SyncService).not_to receive(:call)
            consumer.consume_message
          end
        end

        context 'when actor is not present' do
          before do
            base_payload.delete('actor')
            consumer.instance_variable_set(:@payload, base_payload)
          end

          it 'does not call User.find_by' do
            expect(User).not_to receive(:find_by)
            allow(Karafka::AiAgent::SyncService).to receive(:call)
            consumer.consume_message
          end

          it 'still calls SyncService' do
            expect(Karafka::AiAgent::SyncService).to receive(:call)
            consumer.consume_message
          end
        end

        context 'when all conditions are met (happy path)' do
          it 'calls SyncService with correct parameters' do
            expect(Karafka::AiAgent::SyncService).to receive(:call).with(
              event: 'agent_create',
              payload: base_payload,
              model_properties: base_payload['model_properties'],
              model_changes: nil,
              associations: nil,
              action_epoch: base_payload['action_epoch'],
              account_id: account.id
            )
            consumer.consume_message
          end

          it 'sets account as current and ActsAsTenant' do
            expect(account).to receive(:make_current)
            expect(ActsAsTenant).to receive(:current_tenant=).with(account)
            allow(Karafka::AiAgent::SyncService).to receive(:call)
            consumer.consume_message
          end

          it 'sets current user when actor is present' do
            expect(User).to receive(:find_by).with(id: user.id).and_return(user)
            expect(user).to receive(:make_current)
            allow(Karafka::AiAgent::SyncService).to receive(:call)
            consumer.consume_message
          end
        end

        context 'when payload includes model_changes and associations' do
          let(:payload_with_changes) do
            base_payload.merge(
              'changes' => {
                'model_changes' => { 'name' => ['Old Name', 'New Name'] }
              },
              'associations' => { 'skills' => [1, 2, 3] }
            )
          end

          before do
            consumer.instance_variable_set(:@payload, payload_with_changes)
          end

          it 'passes model_changes and associations to SyncService' do
            expect(Karafka::AiAgent::SyncService).to receive(:call).with(
              event: 'agent_create',
              payload: payload_with_changes,
              model_properties: payload_with_changes['model_properties'],
              model_changes: { 'name' => ['Old Name', 'New Name'] },
              associations: { 'skills' => [1, 2, 3] },
              action_epoch: payload_with_changes['action_epoch'],
              account_id: account.id
            )
            consumer.consume_message
          end
        end

        context 'when using exact sample event payload structure' do
          before do
            consumer.instance_variable_set(:@payload, sample_payload)
            consumer.instance_variable_set(:@event, 'agent_create')
            allow(Account).to receive(:fetch_by_id).with('2050000235').and_return(account)
          end

          it 'processes the payload and calls SyncService' do
            expect(Karafka::AiAgent::SyncService).to receive(:call).with(
              event: 'agent_create',
              payload: sample_payload,
              model_properties: sample_payload['model_properties'],
              model_changes: nil,
              associations: nil,
              action_epoch: sample_payload['action_epoch'],
              account_id: account.id
            )
            consumer.consume_message
          end
        end

        context 'when SyncService raises an error' do
          before do
            allow(Karafka::AiAgent::SyncService).to receive(:call).and_raise(StandardError, 'Test error')
          end

          it 're-raises the error' do
            expect { consumer.consume_message }.to raise_error(StandardError, 'Test error')
          end

          it 'logs the error before re-raising' do
            expect(Rails.logger).to receive(:error).with(/Processing failed: Test error/)
            expect(Rails.logger).to receive(:error).with(/Backtrace:/)
            expect { consumer.consume_message }.to raise_error(StandardError)
          end
        end
      end
    end

    described_class::ALLOWED_PAYLOAD_TYPES.each do |event_type|
      context "when event is #{event_type}" do
        before do
          consumer.instance_variable_set(:@event, event_type)
        end

        it 'calls SyncService' do
          expect(Karafka::AiAgent::SyncService).to receive(:call)
          consumer.consume_message
        end
      end
    end
  end

  describe '#extract_tenant_data (private)' do
    before do
      consumer.instance_variable_set(:@payload, base_payload)
    end

    context 'when tenant_accounts is at root level' do
      it 'finds the FRESHSERVICE tenant' do
        result = consumer.send(:extract_tenant_data)
        expect(result).to eq({ 'tenant' => 'freshservice', 'tenant_account_id' => account.id.to_s })
      end
    end

    context 'when tenant_accounts is in model_properties' do
      before do
        payload_without_root_tenant = base_payload.except('tenant_accounts')
        payload_without_root_tenant['model_properties'] = base_payload['model_properties'].merge(
          'tenant_accounts' => base_payload['tenant_accounts']
        )
        consumer.instance_variable_set(:@payload, payload_without_root_tenant)
      end

      it 'finds the FRESHSERVICE tenant from model_properties' do
        result = consumer.send(:extract_tenant_data)
        expect(result).to eq({ 'tenant' => 'freshservice', 'tenant_account_id' => account.id.to_s })
      end
    end

    context 'when tenant is uppercase FRESHSERVICE' do
      before do
        payload = base_payload.deep_dup
        payload['tenant_accounts'][0]['tenant'] = 'FRESHSERVICE'
        consumer.instance_variable_set(:@payload, payload)
      end

      it 'handles case-insensitive matching' do
        result = consumer.send(:extract_tenant_data)
        expect(result).to eq({ 'tenant' => 'FRESHSERVICE', 'tenant_account_id' => account.id.to_s })
      end
    end

    context 'when tenant is mixed case FreshService' do
      before do
        payload = base_payload.deep_dup
        payload['tenant_accounts'][0]['tenant'] = 'FreshService'
        consumer.instance_variable_set(:@payload, payload)
      end

      it 'handles case-insensitive matching' do
        result = consumer.send(:extract_tenant_data)
        expect(result).to eq({ 'tenant' => 'FreshService', 'tenant_account_id' => account.id.to_s })
      end
    end

    context 'when tenant is nil' do
      before do
        payload = base_payload.deep_dup
        payload['tenant_accounts'][0]['tenant'] = nil
        consumer.instance_variable_set(:@payload, payload)
      end

      it 'returns nil and handles safe navigation' do
        result = consumer.send(:extract_tenant_data)
        expect(result).to be_nil
      end
    end

    context 'when multiple tenants exist with one being FRESHSERVICE' do
      before do
        payload = base_payload.deep_dup
        payload['tenant_accounts'] = [
          { 'tenant' => 'freshdesk', 'tenant_account_id' => '12345' },
          { 'tenant' => 'freshservice', 'tenant_account_id' => account.id.to_s },
          { 'tenant' => 'freshsales', 'tenant_account_id' => '67890' }
        ]
        consumer.instance_variable_set(:@payload, payload)
      end

      it 'finds the FRESHSERVICE tenant' do
        result = consumer.send(:extract_tenant_data)
        expect(result).to eq({ 'tenant' => 'freshservice', 'tenant_account_id' => account.id.to_s })
      end
    end

    context 'when no FRESHSERVICE tenant exists' do
      before do
        payload = base_payload.deep_dup
        payload['tenant_accounts'][0]['tenant'] = 'freshdesk'
        consumer.instance_variable_set(:@payload, payload)
      end

      it 'returns nil' do
        result = consumer.send(:extract_tenant_data)
        expect(result).to be_nil
      end
    end

    context 'when tenant_accounts is blank' do
      before do
        payload = base_payload.deep_dup
        payload.delete('tenant_accounts')
        payload['model_properties'] = payload['model_properties'].except('tenant_accounts')
        consumer.instance_variable_set(:@payload, payload)
      end

      it 'returns nil' do
        result = consumer.send(:extract_tenant_data)
        expect(result).to be_nil
      end
    end
  end

  describe '#validated_tenant_account_id (private)' do
    before do
      consumer.instance_variable_set(:@event, 'agent_create')
      consumer.instance_variable_set(:@payload, base_payload)
    end

    context 'when tenant data is present and tenant_account_id is present' do
      it 'returns the tenant_account_id' do
        result = consumer.send(:validated_tenant_account_id)
        expect(result).to eq(account.id.to_s)
      end
    end

    context 'when extract_tenant_data returns nil' do
      before do
        allow(consumer).to receive(:extract_tenant_data).and_return(nil)
        allow(Rails.logger).to receive(:warn)
      end

      it 'returns nil' do
        expect(consumer.send(:validated_tenant_account_id)).to be_nil
      end
    end

    context 'when tenant_account_id is blank' do
      before do
        allow(consumer).to receive(:extract_tenant_data).and_return('tenant_account_id' => '')
        allow(Rails.logger).to receive(:warn)
      end

      it 'returns nil' do
        expect(consumer.send(:validated_tenant_account_id)).to be_nil
      end
    end
  end

  describe '#set_current_user (private)' do
    before do
      consumer.instance_variable_set(:@payload, base_payload)
    end

    context 'when user exists and is not system user' do
      before do
        allow(User).to receive(:find_by).with(id: user.id).and_return(user)
        allow(user).to receive(:system_user?).and_return(false)
      end

      it 'sets user as current' do
        expect(user).to receive(:make_current)
        consumer.send(:set_current_user)
      end
    end

    context 'when user is system user' do
      before do
        allow(User).to receive(:find_by).with(id: user.id).and_return(user)
        allow(user).to receive(:system_user?).and_return(true)
      end

      it 'does not set user as current' do
        expect(user).not_to receive(:make_current)
        consumer.send(:set_current_user)
      end
    end

    context 'when user does not exist' do
      before do
        allow(User).to receive(:find_by).with(id: user.id).and_return(nil)
      end

      it 'does not raise an error' do
        expect { consumer.send(:set_current_user) }.not_to raise_error
      end
    end

    context 'when actor id is nil' do
      before do
        base_payload['actor']['id'] = nil
        consumer.instance_variable_set(:@payload, base_payload)
      end

      it 'does not raise an error' do
        expect { consumer.send(:set_current_user) }.not_to raise_error
      end
    end
  end

  describe '#agent_type_chat? (private)' do
    before do
      consumer.instance_variable_set(:@payload, base_payload)
    end

    context 'when agent_type is CHAT' do
      it 'returns true' do
        expect(consumer.send(:agent_type_chat?)).to be true
      end
    end

    context 'when agent_type is not CHAT' do
      before do
        base_payload['model_properties'] = base_payload['model_properties'].merge('agent_type' => 'EMAIL')
        consumer.instance_variable_set(:@payload, base_payload)
      end

      it 'returns false' do
        expect(consumer.send(:agent_type_chat?)).to be false
      end
    end

    context 'when agent_type is nil' do
      before do
        base_payload['model_properties'] = base_payload['model_properties'].except('agent_type')
        consumer.instance_variable_set(:@payload, base_payload)
      end

      it 'returns false' do
        expect(consumer.send(:agent_type_chat?)).to be false
      end
    end
  end

  describe '#log_consumer_error (private)' do
    let(:error) { StandardError.new('Something broke') }

    it 'logs the error message and backtrace' do
      allow(error).to receive(:backtrace).and_return(['line 1', 'line 2'])
      expect(Rails.logger).to receive(:error).with(/Processing failed: Something broke/)
      expect(Rails.logger).to receive(:error).with(/Backtrace:/)
      consumer.send(:log_consumer_error, error)
    end
  end
end
