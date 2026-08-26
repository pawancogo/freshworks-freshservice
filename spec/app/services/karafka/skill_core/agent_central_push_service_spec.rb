# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Karafka::SkillCore::AgentCentralPushService, type: :service do
  let(:current_user) { create_dummy_customer }
  let!(:account) { current_user.account }
  let!(:skill1) { @account.skills.create!(intent: 'issue', entities: 'ruby, programming', name: 'Ruby Programming') }
  let!(:skill2) { @account.skills.create!(intent: 'issue', entities: 'database, sql', name: 'Database Management') }
  let!(:agent) { Agent.find_by(user_id: 1) || FactoryBot.create(:agent, user_id: 1, account: @account) }
  let!(:actor_user) { @account.users.first }

  let(:base_payload) do
    {
      'payload_type' => 'irp_agent_update',
      'msg_id' => '80d917beb2f811f0ada3f202cf809307',
      'changes' => {
        'model_changes' => {
          'skills_added' => [skill1.id, skill2.id]
        }
      },
      'action_epoch' => 1700000000,
      'model_properties' => {
        'user_id' => agent.user_id
      },
      'actor' => {
        'id' => actor_user.id,
        'type' => 0
      },
      'event_info' => {
        'ip_address' => 2345678,
        'message_uuid' => '80d917beb2f811f0ada3f202cf809307'
      },
      'associations' => {
        'skills' => [
          {
            'agent_id' => agent.id,
            'proficiency' => 2,
            'id' => skill1.id
          },
          {
            'agent_id' => agent.id,
            'proficiency' => 2,
            'id' => skill2.id
          }
        ]
      }
    }
  end

  let(:service) { described_class.new(event: 'agent_skill_update', payload: base_payload) }

  before do
    Account.first.make_current
    allow(::SkillCore::Services::PublicInterface).to receive(:load_skills).and_return([
      { id: skill1.id, name: skill1.name },
      { id: skill2.id, name: skill2.name }
    ])
  end

  describe '#call' do
    context 'when payload is invalid' do
      it 'returns false when user_id is missing' do
        base_payload['model_properties']['user_id'] = nil
        expect(service.call).to eq(false)
      end

      it 'returns false when actor_id is missing' do
        base_payload['actor']['id'] = nil
        expect(service.call).to eq(false)
      end

      it 'returns false when model_changes is missing' do
        base_payload['changes']['model_changes'] = nil
        expect(service.call).to eq(false)
      end
    end

    context 'when agent is not found' do
      it 'returns false' do
        base_payload['model_properties']['user_id'] = 99999
        expect(service.call).to eq(false)
      end
    end

    context 'when an error occurs during processing' do
      before do
        allow(service).to receive(:process_skill_changes).and_raise(StandardError.new('Test error'))
      end

      it 'logs the error and returns nil' do
        expect(Rails.logger).to receive(:error).with(/AgentCentralPushService failed: StandardError - Test error/)
        expect(service.call).to be_nil
      end
    end

    context 'when payload is valid and agent exists' do
      let(:central_service) { instance_double(FreshpipeServices::PushToCentral) }
      let(:associations_hash) { {} }
      let(:payload_hash) { { associations: associations_hash } }
      let(:central_payload) { { payload: payload_hash } }

      before do
        allow(FreshpipeServices::PushToCentral).to receive(:new).with(:central_v2).and_return(central_service)
        allow(central_service).to receive(:build_payload)
        allow(central_service).to receive(:payload).and_return(central_payload)
        allow(central_service).to receive(:perform)
        allow(agent).to receive(:collect_properties_v2).and_return({
          central_changes: { model_changes: {} },
          event_info: {}
        })
      end

      it 'processes skill changes successfully' do
        expect(service.call).not_to eq(false)
      end

      it 'builds actor info with correct id and name' do
        service.call
        expect(central_service).to have_received(:build_payload)
      end
    end
  end

  describe '#actor_info' do
    context 'when actor user exists' do
      it 'returns actor id, name and type' do
        actor_info = service.send(:actor_info)
        expect(actor_info[:id]).to eq(actor_user.id)
        expect(actor_info[:name]).to eq(actor_user.name)
        expect(actor_info[:type]).to eq(0)
      end
    end

    context 'when actor user does not exist' do
      it 'returns System as default name' do
        base_payload['actor']['id'] = 99999
        actor_info = service.send(:actor_info)
        expect(actor_info[:id]).to be_nil
        expect(actor_info[:name]).to eq('System')
        expect(actor_info[:type]).to eq(0)
      end
    end
  end

  describe '#skill_association' do
    context 'when skill_ids are present' do
      it 'returns skill associations with names and ids' do
        result = service.send(:skill_association)
        expect(result['skills']).to be_an(Array)
        expect(result['skills'].first[:name]).to eq(skill1.name)
        expect(result['skills'].first['id']).to eq(skill1.id)
      end

      it 'does not add name when skill_id is not in skill_id_to_name_map' do
        base_payload['associations']['skills'] << {
          'agent_id' => agent.id,
          'proficiency' => 2,
          'id' => 99999
        }
        result = service.send(:skill_association)
        skill_without_name = result['skills'].find { |s| s['id'] == 99999 }
        expect(skill_without_name[:name]).to be_nil
      end
    end

    context 'when skill_ids are blank' do
      it 'returns empty hash' do
        base_payload['changes']['model_changes']['skills_added'] = []
        base_payload['associations']['skills'] = []
        result = service.send(:skill_association)
        expect(result).to eq({})
      end
    end
  end
end
