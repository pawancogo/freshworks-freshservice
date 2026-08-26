# frozen_string_literal: true

require "#{ROOT}/components/ticket/lib/ticket/route_suggestion_utility"

RSpec.describe Ticket::RouteSuggestionUtility, type: :unit do
  let(:ticket) { instance_double('Helpdesk::Ticket') }
  let(:schema_less_ticket) { instance_double('Helpdesk::SchemaLessTicket') }

  before do
    # Mock ticket associations
    allow(ticket).to receive(:schema_less_ticket).and_return(schema_less_ticket)

    # Mock present? method for nil since it's a Rails extension
    allow(nil).to receive(:present?).and_return(false)
  end

  describe '.irp_suggestion_not_received?' do
    context 'when all conditions are met' do
      before do
        allow(ticket).to receive(:responder_id).and_return(nil)
        allow(schema_less_ticket).to receive(:assignment_policy_id).and_return(double('PolicyId', present?: true))
        allow(schema_less_ticket).to receive(:irp_agent_suggestion_applied).and_return(false)
      end

      it 'returns true' do
        result = described_class.irp_suggestion_not_received?(ticket)
        expect(result).to be true
      end
    end

    context 'when agent is present' do
      before do
        allow(ticket).to receive(:responder_id).and_return(double('AgentId', present?: true))
        allow(schema_less_ticket).to receive(:assignment_policy_id).and_return(double('PolicyId', present?: true))
        allow(schema_less_ticket).to receive(:irp_agent_suggestion_applied).and_return(false)
      end

      it 'returns false' do
        result = described_class.irp_suggestion_not_received?(ticket)
        expect(result).to be false
      end
    end

    context 'when assignment policy is not present' do
      before do
        allow(ticket).to receive(:responder_id).and_return(nil)
        allow(schema_less_ticket).to receive(:assignment_policy_id).and_return(nil)
        allow(schema_less_ticket).to receive(:irp_agent_suggestion_applied).and_return(false)
      end

      it 'returns false' do
        result = described_class.irp_suggestion_not_received?(ticket)
        expect(result).to be false
      end
    end

    context 'when suggestion is already received' do
      before do
        allow(ticket).to receive(:responder_id).and_return(nil)
        allow(schema_less_ticket).to receive(:assignment_policy_id).and_return(double('PolicyId', present?: true))
        allow(schema_less_ticket).to receive(:irp_agent_suggestion_applied).and_return(true)
      end

      it 'returns false' do
        result = described_class.irp_suggestion_not_received?(ticket)
        expect(result).to be false
      end
    end

    context 'when agent is present and assignment policy is not present' do
      before do
        allow(ticket).to receive(:responder_id).and_return(double('AgentId', present?: true))
        allow(schema_less_ticket).to receive(:assignment_policy_id).and_return(nil)
        allow(schema_less_ticket).to receive(:irp_agent_suggestion_applied).and_return(false)
      end

      it 'returns false' do
        result = described_class.irp_suggestion_not_received?(ticket)
        expect(result).to be false
      end
    end

    context 'when agent is present and suggestion is already received' do
      before do
        allow(ticket).to receive(:responder_id).and_return(double('AgentId', present?: true))
        allow(schema_less_ticket).to receive(:assignment_policy_id).and_return(double('PolicyId', present?: true))
        allow(schema_less_ticket).to receive(:irp_agent_suggestion_applied).and_return(true)
      end

      it 'returns false' do
        result = described_class.irp_suggestion_not_received?(ticket)
        expect(result).to be false
      end
    end

    context 'when assignment policy is not present and suggestion is already received' do
      before do
        allow(ticket).to receive(:responder_id).and_return(nil)
        allow(schema_less_ticket).to receive(:assignment_policy_id).and_return(nil)
        allow(schema_less_ticket).to receive(:irp_agent_suggestion_applied).and_return(true)
      end

      it 'returns false' do
        result = described_class.irp_suggestion_not_received?(ticket)
        expect(result).to be false
      end
    end

    context 'when all conditions are not met' do
      before do
        allow(ticket).to receive(:responder_id).and_return(double('AgentId', present?: true))
        allow(schema_less_ticket).to receive(:assignment_policy_id).and_return(nil)
        allow(schema_less_ticket).to receive(:irp_agent_suggestion_applied).and_return(true)
      end

      it 'returns false' do
        result = described_class.irp_suggestion_not_received?(ticket)
        expect(result).to be false
      end
    end
  end

  describe 'private methods' do
    describe '#agent_not_present?' do
      context 'when responder_id is nil' do
        before do
          allow(ticket).to receive(:responder_id).and_return(nil)
        end

        it 'returns true' do
          result = described_class.send(:agent_not_present?, ticket)
          expect(result).to be true
        end
      end

      context 'when responder_id is present' do
        before do
          allow(ticket).to receive(:responder_id).and_return(double('AgentId', present?: true))
        end

        it 'returns false' do
          result = described_class.send(:agent_not_present?, ticket)
          expect(result).to be false
        end
      end

      context 'when responder_id is 0' do
        before do
          allow(ticket).to receive(:responder_id).and_return(double('AgentId', present?: false))
        end

        it 'returns false' do
          result = described_class.send(:agent_not_present?, ticket)
          expect(result).to be false
        end
      end
    end

    describe '#assignment_policy_present?' do
      context 'when assignment_policy_id is present' do
        before do
          allow(schema_less_ticket).to receive(:assignment_policy_id).and_return(double('PolicyId', present?: true))
        end

        it 'returns true' do
          result = described_class.send(:assignment_policy_present?, ticket)
          expect(result).to be true
        end
      end

      context 'when assignment_policy_id is nil' do
        before do
          allow(schema_less_ticket).to receive(:assignment_policy_id).and_return(nil)
        end

        it 'returns false' do
          result = described_class.send(:assignment_policy_present?, ticket)
          expect(result).to be false
        end
      end

      context 'when assignment_policy_id is empty string' do
        before do
          allow(schema_less_ticket).to receive(:assignment_policy_id).and_return(double('EmptyString', present?: false))
        end

        it 'returns false' do
          result = described_class.send(:assignment_policy_present?, ticket)
          expect(result).to be false
        end
      end

      context 'when assignment_policy_id is 0' do
        before do
          allow(schema_less_ticket).to receive(:assignment_policy_id).and_return(double('Zero', present?: false))
        end

        it 'returns false' do
          result = described_class.send(:assignment_policy_present?, ticket)
          expect(result).to be false
        end
      end
    end

    describe '#suggestion_not_received?' do
      context 'when irp_agent_suggestion_applied is false' do
        before do
          allow(schema_less_ticket).to receive(:irp_agent_suggestion_applied).and_return(false)
        end

        it 'returns true' do
          result = described_class.send(:suggestion_not_received?, ticket)
          expect(result).to be true
        end
      end

      context 'when irp_agent_suggestion_applied is true' do
        before do
          allow(schema_less_ticket).to receive(:irp_agent_suggestion_applied).and_return(true)
        end

        it 'returns false' do
          result = described_class.send(:suggestion_not_received?, ticket)
          expect(result).to be false
        end
      end

      context 'when irp_agent_suggestion_applied is nil' do
        before do
          allow(schema_less_ticket).to receive(:irp_agent_suggestion_applied).and_return(nil)
        end

        it 'returns true' do
          result = described_class.send(:suggestion_not_received?, ticket)
          expect(result).to be true
        end
      end
    end
  end

  describe 'edge cases' do
    context 'when ticket is nil' do
      it 'raises NoMethodError' do
        expect { described_class.irp_suggestion_not_received?(nil) }.to raise_error(NoMethodError)
      end
    end
  end

  describe 'method integration' do
    context 'when checking the complete flow' do
      before do
        allow(ticket).to receive(:responder_id).and_return(nil)
        allow(schema_less_ticket).to receive(:assignment_policy_id).and_return(double('PolicyId', present?: true))
        allow(schema_less_ticket).to receive(:irp_agent_suggestion_applied).and_return(false)
      end

      it 'calls all three private methods in sequence' do
        # Verify that the public method calls all three private methods
        expect(ticket).to receive(:responder_id).once
        expect(schema_less_ticket).to receive(:assignment_policy_id).once
        expect(schema_less_ticket).to receive(:irp_agent_suggestion_applied).once

        described_class.irp_suggestion_not_received?(ticket)
      end

      it 'returns true when all conditions are met' do
        result = described_class.irp_suggestion_not_received?(ticket)
        expect(result).to be true
      end
    end

    context 'when checking short-circuit behavior' do
      before do
        allow(ticket).to receive(:responder_id).and_return(double('AgentId', present?: true))
        # These should not be called due to short-circuit
        allow(schema_less_ticket).to receive(:assignment_policy_id).and_return(double('PolicyId', present?: true))
        allow(schema_less_ticket).to receive(:irp_agent_suggestion_applied).and_return(false)
      end

      it 'short-circuits when agent is present' do
        expect(ticket).to receive(:responder_id).once
        expect(schema_less_ticket).not_to receive(:assignment_policy_id)
        expect(schema_less_ticket).not_to receive(:irp_agent_suggestion_applied)

        described_class.irp_suggestion_not_received?(ticket)
      end
    end
  end
end
