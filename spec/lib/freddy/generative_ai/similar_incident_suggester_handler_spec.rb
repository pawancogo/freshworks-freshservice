# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Copilot::SimilarIncidentSuggesterMetricsHandler do
  let(:default_params) do
    {
      metric_type: 'clicked_incident_suggestion',
      module_id: 101
    }
  end

  describe '#call' do
    context 'when user has copilot abilities role' do
      let(:user_with_access) { double('User', id: 1, copilot_abilities_role?: true) }

      before do
        allow(User).to receive(:current).and_return(user_with_access)
      end

      it 'sends copilot metrics with correct parameters' do
        handler = described_class.new(params: default_params)

        expect(handler).to receive(:log_copilot_metrics).with(
          event_type: 'clicked_incident_suggestion',
          context_type: 'similar_incident_suggester',
          ticket_ids: 101
        )

        # `call` must be sent after setting expectation
        handler.call
      end
    end

    context 'when user does not have copilot abilities role' do
      let(:user_without_access) { double('User', id: 2, copilot_abilities_role?: false) }

      before do
        allow(User).to receive(:current).and_return(user_without_access)
      end

      it 'does not send any metrics' do
        handler = described_class.new(params: default_params)

        expect(handler).not_to receive(:log_copilot_metrics)

        handler.call
      end
    end

    context 'when metric_type and module_id are not provided' do
      let(:user_with_access) { double('User', id: 3, copilot_abilities_role?: true) }

      before do
        allow(User).to receive(:current).and_return(user_with_access)
      end

      it 'uses default values for metric_type and ticket_ids' do
        handler = described_class.new(params: {}) # Empty params

        expect(handler).to receive(:log_copilot_metrics).with(
          event_type: '',
          context_type: 'similar_incident_suggester',
          ticket_ids: nil
        )

        handler.call
      end
    end
  end
end
