# frozen_string_literal: true

require 'rails_helper'

# A concrete class that includes AiAgentCommonServices for testing the module in isolation.
class TestAiAgentCommonServicesHost
  include Karafka::AiAgent::AiAgentCommonServices

  attr_reader :account_id

  def initialize(account_id)
    @account_id = account_id
  end
end

RSpec.describe Karafka::AiAgent::AiAgentCommonServices, type: :service do
  let(:account) { Account.fetch_by_id(1) }
  let(:host) { TestAiAgentCommonServicesHost.new(account.id) }

  before do
    account.make_current
  end

  after do
    Account.reset_current
  end

  let(:full_properties) do
    {
      'agent_id' => 162511,
      'name' => 'Test Bot',
      'state' => 'ACTIVE',
      'usage_state' => 'ACTIVE',
      'agent_type' => 'CHAT',
      'created_at' => '2026-03-10T06:31:37.737Z',
      'updated_at' => '2026-03-10T06:31:37.798Z',
      'profile_url' => 'test-avatar.png',
      'primary_language' => 'en',
      'agent_variant_id' => 244590,
      'additional_properties' => {
        'external_variant_id' => 'asst_abc',
        'external_vector_store_id' => 'vs_xyz'
      }
    }
  end

  describe '#transform_ai_agent_model' do
    subject(:result) { host.transform_ai_agent_model(full_properties, nil) }

    it 'sets account_id' do
      expect(result[:account_id]).to eq(account.id)
    end

    it 'sets agent_id' do
      expect(result[:agent_id]).to eq(162511)
    end

    it 'sets name' do
      expect(result[:name]).to eq('Test Bot')
    end

    it 'sets status from state' do
      expect(result[:status]).to eq(:active)
    end

    it 'sets usage_state' do
      expect(result[:usage_state]).to eq(:active)
    end

    it 'sets agent_type as downcased symbol' do
      expect(result[:agent_type]).to eq(:chat)
    end

    it 'sets created_at' do
      expect(result[:created_at]).to eq('2026-03-10T06:31:37.737Z')
    end

    it 'sets updated_at' do
      expect(result[:updated_at]).to eq('2026-03-10T06:31:37.798Z')
    end

    it 'merges profile_url into additional_properties' do
      expect(result[:additional_properties]['profile_url']).to eq('test-avatar.png')
    end

    it 'merges primary_language into additional_properties' do
      expect(result[:additional_properties]['primary_language']).to eq('en')
    end

    it 'merges agent_variant_id into additional_properties' do
      expect(result[:additional_properties]['agent_variant_id']).to eq(244590)
    end

    it 'preserves existing additional_properties' do
      expect(result[:additional_properties]['external_variant_id']).to eq('asst_abc')
      expect(result[:additional_properties]['external_vector_store_id']).to eq('vs_xyz')
    end

    context 'when optional fields are absent' do
      let(:minimal_properties) do
        { 'agent_id' => 1, 'name' => 'Min Bot', 'state' => 'ACTIVE', 'usage_state' => 'ACTIVE' }
      end
      subject(:result) { host.transform_ai_agent_model(minimal_properties, nil) }

      it 'does not set agent_type' do
        expect(result[:agent_type]).to be_nil
      end

      it 'does not set created_at' do
        expect(result[:created_at]).to be_nil
      end

      it 'does not set updated_at' do
        expect(result[:updated_at]).to be_nil
      end

      it 'has nil entries for well-known keys absent from payload' do
        expect(result[:additional_properties]).to eq(
          'profile_url' => nil,
          'primary_language' => nil,
          'agent_variant_id' => nil
        )
      end
    end
  end

  describe '#transform_ai_agent_create_model' do
    it 'is an alias for transform_ai_agent_model' do
      result_model = host.transform_ai_agent_model(full_properties, nil)
      result_create = host.transform_ai_agent_create_model(full_properties, nil)
      expect(result_create).to eq(result_model)
    end
  end

  describe '#transform_ai_agent_update_model' do
    it 'is an alias for transform_ai_agent_model' do
      result_model = host.transform_ai_agent_model(full_properties, nil)
      result_update = host.transform_ai_agent_update_model(full_properties, nil)
      expect(result_update).to eq(result_model)
    end
  end

  describe 'STATUS_MAP' do
    it 'maps active to :active' do
      result = host.transform_ai_agent_model(full_properties.merge('state' => 'active'), nil)
      expect(result[:status]).to eq(:active)
    end

    it 'maps ACTIVE (uppercase) to :active via downcase' do
      result = host.transform_ai_agent_model(full_properties.merge('state' => 'ACTIVE'), nil)
      expect(result[:status]).to eq(:active)
    end

    it 'maps inactive to :inactive' do
      result = host.transform_ai_agent_model(full_properties.merge('state' => 'inactive'), nil)
      expect(result[:status]).to eq(:inactive)
    end

    it 'maps suspended to :suspended' do
      result = host.transform_ai_agent_model(full_properties.merge('state' => 'suspended'), nil)
      expect(result[:status]).to eq(:suspended)
    end

    it 'maps disabled to :disabled' do
      result = host.transform_ai_agent_model(full_properties.merge('state' => 'disabled'), nil)
      expect(result[:status]).to eq(:disabled)
    end

  end

  describe 'USAGE_STATE_MAP' do
    it 'maps active to :active' do
      result = host.transform_ai_agent_model(full_properties.merge('usage_state' => 'active'), nil)
      expect(result[:usage_state]).to eq(:active)
    end

    it 'maps ACTIVE (uppercase) to :active via downcase' do
      result = host.transform_ai_agent_model(full_properties.merge('usage_state' => 'ACTIVE'), nil)
      expect(result[:usage_state]).to eq(:active)
    end

    it 'maps suspended to :suspended' do
      result = host.transform_ai_agent_model(full_properties.merge('usage_state' => 'suspended'), nil)
      expect(result[:usage_state]).to eq(:suspended)
    end

    context 'when usage_state is absent but state is present' do
      it 'falls back to state for usage_state mapping' do
        props = full_properties.except('usage_state').merge('state' => 'suspended')
        result = host.transform_ai_agent_model(props, nil)
        expect(result[:usage_state]).to eq(:suspended)
      end
    end
  end

  describe '#build_additional_properties (private)' do
    context 'when additional_properties in payload is nil' do
      it 'starts from empty hash' do
        props = full_properties.except('additional_properties')
        result = host.transform_ai_agent_model(props, nil)
        expect(result[:additional_properties]).to be_a(Hash)
      end
    end

    context 'when profile_url is nil' do
      it 'sets profile_url to nil in additional_properties (clears removed value)' do
        props = full_properties.merge('profile_url' => nil)
        result = host.transform_ai_agent_model(props, nil)
        expect(result[:additional_properties]).to have_key('profile_url')
        expect(result[:additional_properties]['profile_url']).to be_nil
      end
    end

    context 'when primary_language is empty string' do
      it 'does not add primary_language to additional_properties' do
        props = full_properties.merge('primary_language' => '')
        result = host.transform_ai_agent_model(props, nil)
        expect(result[:additional_properties]).not_to have_key('primary_language')
      end
    end

    context 'when agent_variant_id is nil' do
      it 'sets agent_variant_id to nil in additional_properties (clears removed value)' do
        props = full_properties.merge('agent_variant_id' => nil)
        result = host.transform_ai_agent_model(props, nil)
        expect(result[:additional_properties]).to have_key('agent_variant_id')
        expect(result[:additional_properties]['agent_variant_id']).to be_nil
      end
    end

    it 'does not mutate the original properties hash' do
      original_additional = full_properties['additional_properties'].dup
      host.transform_ai_agent_model(full_properties, nil)
      expect(full_properties['additional_properties']).to eq(original_additional)
    end
  end
end
