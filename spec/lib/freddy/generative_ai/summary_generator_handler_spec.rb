# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Copilot::SummaryGeneratorMetricsHandler do
  let(:default_params) do
    {
      metric_type: 'viewed_ticket_summary',
      module_id: 555
    }
  end

  describe '#call' do
    context 'when user has copilot abilities role' do
      let(:user_with_role) { instance_double(User, copilot_abilities_role?: true) }

      before do
        allow(User).to receive(:current).and_return(user_with_role)
      end

      it 'sends copilot metrics with expected values' do
        handler = described_class.new(params: default_params)

        expect(handler).to receive(:log_copilot_metrics).with(
          event_type: 'viewed_ticket_summary',
          context_type: 'ticket_summary',
          ticket_ids: 555
        )

        handler.call
      end
    end

    context 'when user does not have copilot abilities role' do
      let(:user_without_role) { instance_double(User, copilot_abilities_role?: false) }

      before do
        allow(User).to receive(:current).and_return(user_without_role)
      end

      it 'does not send copilot metrics' do
        handler = described_class.new(params: default_params)

        expect(handler).not_to receive(:log_copilot_metrics)

        handler.call
      end
    end

    context 'when metric_type and module_id are not provided' do
      let(:user_with_role) { instance_double(User, copilot_abilities_role?: true) }

      before do
        allow(User).to receive(:current).and_return(user_with_role)
      end

      it 'uses default_event and nil ticket_ids' do
        handler = described_class.new(params: {}) # empty params

        expect(handler).to receive(:log_copilot_metrics).with(
          event_type: '',
          context_type: 'ticket_summary',
          ticket_ids: nil
        )

        handler.call
      end
    end
  end
end
