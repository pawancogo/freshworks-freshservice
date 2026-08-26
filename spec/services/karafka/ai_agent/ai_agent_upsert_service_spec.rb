# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Karafka::AiAgent::AiAgentUpsertService, type: :service do
  let(:account) { Account.fetch_by_id(1) }
  let(:user) { create_dummy_customer }

  let(:model_properties) do
    {
      'agent_id' => 162511,
      'name' => 'Test Bot',
      'state' => 'ACTIVE',
      'usage_state' => 'ACTIVE',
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

  let(:system_payload) do
    { 'actor' => { 'type' => 'system', 'id' => nil } }
  end

  let(:user_payload) do
    { 'actor' => { 'type' => 'user', 'id' => user.id } }
  end

  let(:service_args) do
    {
      event: 'agent_create',
      payload: system_payload,
      model_properties: model_properties,
      model_changes: nil,
      associations: nil,
      action_epoch: 1_767_671_317.610291,
      account_id: account.id
    }
  end

  before do
    account.make_current
    ActsAsTenant.current_tenant = account
  end

  after do
    Account.reset_current
  end

  describe '#call' do
    context 'when agent does not exist yet (new record)' do
      it 'creates a new AiAgent' do
        expect do
          described_class.call(**service_args)
        end.to change(AiAgent, :count).by(1)
      end

      it 'persists the AiAgent record' do
        described_class.call(**service_args)
        expect(AiAgent.find_by(account_id: account.id, agent_id: 162511)).to be_present
      end

      it 'sets the correct name' do
        described_class.call(**service_args)
        expect(AiAgent.find_by(account_id: account.id, agent_id: 162511).name).to eq('Test Bot')
      end

      it 'sets status to active' do
        described_class.call(**service_args)
        expect(AiAgent.find_by(account_id: account.id, agent_id: 162511).status).to eq('active')
      end

      it 'sets usage_state to active' do
        described_class.call(**service_args)
        expect(AiAgent.find_by(account_id: account.id, agent_id: 162511).usage_state).to eq('active')
      end

      it 'sets the account_id' do
        described_class.call(**service_args)
        expect(AiAgent.find_by(account_id: account.id, agent_id: 162511).account_id).to eq(account.id)
      end
    end

    context 'when agent already exists (idempotent upsert)' do
      before do
        AiAgent.create!(
          account_id: account.id,
          agent_id: 162511,
          name: 'Old Bot',
          status: :active,
          usage_state: :active,
          agent_type: :chat
        )
      end

      it 'does not create a duplicate' do
        expect do
          described_class.call(**service_args)
        end.not_to change(AiAgent, :count)
      end

      it 'updates the existing record' do
        described_class.call(**service_args)
        expect(AiAgent.find_by(account_id: account.id, agent_id: 162511).name).to eq('Test Bot')
      end
    end

    context 'when actor type is user' do
      let(:service_args_with_user) { service_args.merge(payload: user_payload) }

      context 'and agent is a new record' do
        it 'sets created_by' do
          described_class.call(**service_args_with_user)
          expect(AiAgent.find_by(account_id: account.id, agent_id: 162511).created_by).to eq(user.id)
        end

        it 'sets updated_by' do
          described_class.call(**service_args_with_user)
          expect(AiAgent.find_by(account_id: account.id, agent_id: 162511).updated_by).to eq(user.id)
        end
      end

      context 'and agent already exists' do
        let!(:existing_agent) do
          AiAgent.create!(
            account_id: account.id,
            agent_id: 162511,
            name: 'Old Bot',
            status: :active,
            usage_state: :active,
            agent_type: :chat
          )
        end

        it 'does not overwrite created_by on existing record' do
          original_created_by = existing_agent.created_by
          described_class.call(**service_args_with_user)
          expect(existing_agent.reload.created_by).to eq(original_created_by)
        end

        it 'updates updated_by on existing record' do
          described_class.call(**service_args_with_user)
          expect(existing_agent.reload.updated_by).to eq(user.id)
        end
      end
    end

    context 'when actor type is not user' do
      it 'does not set created_by or updated_by' do
        described_class.call(**service_args)
        agent = AiAgent.find_by(account_id: account.id, agent_id: 162511)
        expect(agent.created_by).to be_nil
        expect(agent.updated_by).to be_nil
      end
    end

    context 'when payload has no actor key' do
      let(:service_args_no_actor) { service_args.merge(payload: {}) }

      it 'does not raise an error' do
        expect { described_class.call(**service_args_no_actor) }.not_to raise_error
      end

      it 'still creates the agent' do
        expect do
          described_class.call(**service_args_no_actor)
        end.to change(AiAgent, :count).by(1)
      end
    end

    context 'when status changes' do
      it 'maps INACTIVE to inactive' do
        props = model_properties.merge('state' => 'INACTIVE')
        described_class.call(**service_args.merge(model_properties: props))
        expect(AiAgent.find_by(account_id: account.id, agent_id: 162511).status).to eq('inactive')
      end

      it 'maps suspended to suspended' do
        props = model_properties.merge('state' => 'suspended')
        described_class.call(**service_args.merge(model_properties: props))
        expect(AiAgent.find_by(account_id: account.id, agent_id: 162511).status).to eq('suspended')
      end
    end

    context 'when AiAgent fails to save' do
      let(:invalid_agent) do
        agent = AiAgent.new
        agent.errors.add(:base, 'Something went wrong')
        agent
      end

      before do
        allow_any_instance_of(AiAgent).to receive(:save!).and_raise(
          ActiveRecord::RecordInvalid.new(invalid_agent)
        )
      end

      it 'raises ActiveRecord::RecordInvalid' do
        expect do
          described_class.call(**service_args)
        end.to raise_error(ActiveRecord::RecordInvalid)
      end

      it 'logs the error' do
        expect(Rails.logger).to receive(:error).with(/AiAgentUpsertService failed/)
        expect { described_class.call(**service_args) }.to raise_error(ActiveRecord::RecordInvalid)
      end
    end
  end
end
