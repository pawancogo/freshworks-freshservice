# frozen_string_literal: true
require 'spec_helper'
RSpec.describe Copilot::TranslatorMetricsHandler do
  describe '#call' do
    before do
      ticket_row = double('Helpdesk::Ticket', id: 1, workspace_id: 2)
      tickets = double('tickets')
      allow(Account).to receive(:current).and_return(double('Account', id: 1, tickets: tickets))
      allow(tickets).to receive(:find_by) { |h| (h[:display_id] == 1) ? ticket_row : nil }
    end

    let(:params) do
      {
        module_name: 'Ticket',
        module_id: 1,
        event_type: 'click',
        metric_type: 'eligible_ticket'
      }
    end

    let(:copilot_model_properties) do
      {
        id: 1,
        feature_type: 'Translator',
        feature_type_id: 5,
        action: 'eligible_ticket',
        module_id: 1,
        module_name: 'Ticket',
        event_type: 'click',
        copilot_usage_workspace: 2
      }
    end

    context 'when user has copilot role' do
      it 'sends metrics to analytics with action field' do
        allow(User).to receive(:current).and_return(double('User', id: 1, copilot_abilities_role?: true))
        expect(Freddy::GenerativeAi::PushToCentral).to receive(:new).with(model_properties: copilot_model_properties).and_return(double('PushToCentral', call: nil))
        Copilot::TranslatorMetricsHandler.new(params: params).call
      end
    end

    context 'when user has copilot role and ticket doesnt exists' do
      it 'sends metrics to analytics with empty workspace' do
        allow(User).to receive(:current).and_return(double('User', id: 1, copilot_abilities_role?: true))
        params.merge!(module_id: -1)
        copilot_model_properties.merge!(module_id: nil, copilot_usage_workspace: nil)
        expect(Freddy::GenerativeAi::PushToCentral).to receive(:new).with(model_properties: copilot_model_properties).and_return(double('PushToCentral', call: nil))
        Copilot::TranslatorMetricsHandler.new(params: params).call
      end
    end

    context 'when user has no copilot role' do
      it 'does not send metrics to analytics' do
        allow(User).to receive(:current).and_return(double('User', id: 1, copilot_abilities_role?: false))
        expect(Freddy::GenerativeAi::PushToCentral).to_not receive(:new)
        expect(VirtualAgent::Metrics).to_not receive(:new)
        Copilot::TranslatorMetricsHandler.new(params: params).call
      end
    end

    context 'action field is populated from metric_type' do
      %w[
        eligible_ticket auto_translated manual_translated reply_translated
        detected_languages_change reply_translate_turned_off reply_translate_turned_on
        preview_clicks reply_translate_turned_off_after_nudge reply_translate_failed
      ].each do |metric_type|
        it "includes action: #{metric_type} in model properties" do
          allow(User).to receive(:current).and_return(double('User', id: 1, copilot_abilities_role?: true))
          test_params = params.merge(metric_type: metric_type)

          expect(Freddy::GenerativeAi::PushToCentral).to receive(:new) do |args|
            expect(args[:model_properties][:action]).to eq(metric_type)
            double('PushToCentral', call: nil)
          end

          Copilot::TranslatorMetricsHandler.new(params: test_params).call
        end
      end
    end
  end
end
