# frozen_string_literal: true

require 'rails_helper'

RSpec.describe SkillCore::SkillsConsumer, type: :consumer do
  describe '#consume_message' do
    let(:current_user) { create_dummy_customer }
    let!(:account) { current_user.account }
    let(:model_properties) { { 'ticket_id' => 123, 'intent' => 'issue', 'entities' => 'macbook' } }
    let(:payload) { { 'model_properties' => model_properties } }
    let(:event) { 'skill.ticket.assign' }
    subject(:consumer) { described_class.new }

    before do
      allow_any_instance_of(Account).to receive(:itsm_irp_agent_skills?).and_return(true)
    end

    context 'when itsm_irp_agent_skills? returns true' do
      before do
        allow(account).to receive(:itsm_irp_agent_skills?).and_return(true)
        consumer.instance_variable_set(:@payload, payload)
        consumer.instance_variable_set(:@event, event)
      end

      it 'calls the SkillCore::SyncService with correct arguments' do
        expect(Karafka::SkillCore::SyncService).to receive(:call).with(event: event, payload: model_properties)
        consumer.consume_message
      end
    end

    context 'when itsm_irp_agent_skills? returns false' do
      before do
        allow(account).to receive(:itsm_irp_agent_skills?).and_return(false)
        consumer.instance_variable_set(:@payload, payload)
        consumer.instance_variable_set(:@event, event)
      end

      it 'does not call the SkillCore::SyncService' do
        expect(Karafka::SkillCore::SyncService).not_to receive(:call)
        consumer.consume_message
      end
    end

    context 'when event includes irp_agent_update' do
      let(:event) { 'irp_agent_update' }

      before do
        consumer.instance_variable_set(:@payload, payload)
        consumer.instance_variable_set(:@event, event)
      end

      it 'sends whole payload' do
        expect(Karafka::SkillCore::SyncService).to receive(:call).with(event: event, payload: payload)
        consumer.consume_message
      end
    end

    context 'when event includes not irp_agent_update' do
      let(:event) { nil }

      before do
        consumer.instance_variable_set(:@payload, payload)
        consumer.instance_variable_set(:@event, event)
      end

      it 'sends whole payload' do
        expect(Karafka::SkillCore::SyncService).to receive(:call).with(event: event, payload: model_properties)
        consumer.consume_message
      end
    end
  end
end
