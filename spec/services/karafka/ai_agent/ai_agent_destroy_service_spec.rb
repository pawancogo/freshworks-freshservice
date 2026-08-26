# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Karafka::AiAgent::AiAgentDestroyService, type: :service do
  let(:account) { Account.fetch_by_id(1) }

  let(:model_properties) do
    {
      'agent_id' => 162511,
      'name' => 'Bot To Delete',
      'state' => 'ACTIVE',
      'usage_state' => 'ACTIVE'
    }
  end

  let(:service_args) do
    {
      event: 'agent_delete',
      payload: { 'actor' => { 'type' => 'system', 'id' => nil } },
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
    context 'when agent exists' do
      let!(:existing_agent) do
        AiAgent.create!(
          account_id: account.id,
          agent_id: 162511,
          name: 'Bot To Delete',
          status: :active,
          usage_state: :active,
          agent_type: :chat
        )
      end

      it 'destroys the agent' do
        expect do
          described_class.call(**service_args)
        end.to change(AiAgent, :count).by(-1)
      end

      it 'removes the agent from the database' do
        described_class.call(**service_args)
        expect(AiAgent.find_by(account_id: account.id, agent_id: 162511)).to be_nil
      end

      it 'logs info on successful delete' do
        allow(Rails.logger).to receive(:info)
        described_class.call(**service_args)
        expect(Rails.logger).to have_received(:info).with(/AI Agent Deleted: for account_id=#{account.id} agent_id=162511/)
      end

      context 'when destroy fails' do
        before do
          allow_any_instance_of(AiAgent).to receive(:destroy!).and_raise(
            ActiveRecord::RecordNotDestroyed.new('Failed', AiAgent.new)
          )
        end

        it 'raises ActiveRecord::RecordNotDestroyed' do
          expect do
            described_class.call(**service_args)
          end.to raise_error(ActiveRecord::RecordNotDestroyed)
        end

        it 'logs the error' do
          expect(Rails.logger).to receive(:error).with(/AiAgentDestroyService Failed: account_id=#{account.id} agent_id=162511/)
          expect { described_class.call(**service_args) }.to raise_error(ActiveRecord::RecordNotDestroyed)
        end
      end
    end

    context 'when agent does not exist' do
      it 'does not raise an error' do
        expect { described_class.call(**service_args) }.not_to raise_error
      end

      it 'does not change the AiAgent count' do
        expect do
          described_class.call(**service_args)
        end.not_to change(AiAgent, :count)
      end

      it 'logs that delete was skipped' do
        allow(Rails.logger).to receive(:warn)
        described_class.call(**service_args)
        expect(Rails.logger).to have_received(:warn).with(/AiAgentDestroyService - No AiAgent found to delete for account_id=#{account.id} agent_id=162511/)
      end
    end

    context 'when model_properties has a different agent_id' do
      let!(:other_agent) do
        AiAgent.create!(
          account_id: account.id,
          agent_id: 999999,
          name: 'Other Bot',
          status: :active,
          usage_state: :active,
          agent_type: :chat
        )
      end

      it 'does not delete an unrelated agent' do
        described_class.call(**service_args)
        expect(AiAgent.find_by(agent_id: 999999, account_id: account.id)).to be_present
      end
    end
  end
end
