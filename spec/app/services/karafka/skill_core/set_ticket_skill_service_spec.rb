# frozen_string_literal: true

require 'rails_helper'
require 'karafka/skill_core/set_ticket_skill_service'

describe Karafka::SkillCore::SetTicketSkillService, type: :service do
  let(:event) { 'skill_create' }
  let(:payload) { { 'ticket_id' => 1, 'entities' => %w[macbook window], 'intent' => 'issue' } }
  let(:service) { described_class.new(event: event, payload: payload) }
  let(:account) { double('Account') }
  let(:tickets) { double('Tickets') }
  let(:skills) { double('Skills') }
  let(:ticket) { double('Ticket', id: 1) }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:id).and_return(1)
    allow(account).to receive(:tickets).and_return(tickets)
    allow(account).to receive(:skills).and_return(skills)
  end

  describe '#call' do
    context 'with valid payload and ticket found' do
      before do
        allow(tickets).to receive(:find_by).with(id: 1).and_return(ticket)
      end

      context 'when skill exists' do
        before do
          allow(account).to receive(:find_skill_by_intent_and_entities).with('issue', 'macbook, window').and_return(42)
          allow(ticket).to receive(:update!).with(skill_id: 42).and_return(true)
        end

        it 'assigns the found skill to the ticket' do
          expect(ticket).to receive(:update!).with(skill_id: 42)
          service.call
        end
      end

      context 'when skill does not exist and is created' do
        before do
          allow(account).to receive(:find_skill_by_intent_and_entities).with('issue', 'macbook, window').and_return(nil)
          skill = double('Skill', id: 99)
          allow(account.skills).to receive(:create!).with(intent: 'issue', entities: 'macbook, window', name: 'issue | macbook, window').and_return(skill)
          allow(ticket).to receive(:update!).with(skill_id: 99).and_return(true)
        end

        it 'creates a new skill and assigns it to the ticket' do
          expect(account.skills).to receive(:create!).with(intent: 'issue', entities: 'macbook, window', name: 'issue | macbook, window').and_return(double('Skill', id: 99))
          expect(ticket).to receive(:update!).with(skill_id: 99)
          service.call
        end
      end

      it 'sorts and joins entities before finding/creating skill' do
        expect(account).to receive(:find_skill_by_intent_and_entities).with('issue', 'macbook, window').and_return(42)
        allow(ticket).to receive(:update!).with(skill_id: 42)
        service.call
      end
    end

    context 'with invalid payload' do
      let(:payload) { { 'ticket_id' => 1 } }
      it 'does not attempt to find ticket or assign skill' do
        expect(tickets).not_to receive(:find_by)
        expect(account).not_to receive(:find_skill_by_intent_and_entities)
        service.call
      end
    end

    context 'when ticket is not found' do
      before { allow(tickets).to receive(:find_by).with(id: 1).and_return(nil) }
      it 'does not attempt to assign skill' do
        expect(account).not_to receive(:find_skill_by_intent_and_entities)
        service.call
      end
    end

    context 'when an exception occurs during assignment' do
      before do
        allow(tickets).to receive(:find_by).with(id: 1).and_return(ticket)
        allow(account).to receive(:find_skill_by_intent_and_entities).with('issue', 'macbook, window').and_return(42)
        allow(ticket).to receive(:update!).with(skill_id: 42).and_raise(StandardError, 'fail')
        allow(Rails.logger).to receive(:error)
      end
      it 'logs the exception and re-raises it' do
        expect(Rails.logger).to receive(:error).with(/Exception while assigning skill/)
        expect { service.call }.to raise_error(StandardError, 'fail')
      end
    end
  end
end
