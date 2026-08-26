# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Freddy::FreddyCopilotMetricsConcern, type: :unit do
  let(:test_class) do
    Class.new do
      include Freddy::FreddyCopilotMetricsConcern
    end
  end

  let(:instance) { test_class.new }

  describe '#log_copilot_metrics' do
    let(:context_type) { 'similar_incident_suggester' }
    let(:event_type) { 'suggestion_available' }
    let(:ticket_ids) { '123,456' }

    it 'calls both Copilot::Metrics and VirtualAgent::Metrics' do
      copilot_metrics_instance = instance_double(Copilot::Metrics)
      virtual_agent_metrics_instance = instance_double(VirtualAgent::Metrics)

      expect(Copilot::Metrics).to receive(:new).with(
        hash_including(
          type: context_type,
          params: hash_including(
            'context' => {
              'context_type' => context_type,
              'ticket_id' => ticket_ids
            }
          ),
          source: :freshservice,
          event_type: event_type,
          freddy_message_id: '',
          submitted_response: ''
        )
      ).and_return(copilot_metrics_instance)
      expect(copilot_metrics_instance).to receive(:call)

      expect(VirtualAgent::Metrics).to receive(:new).with(
        hash_including(
          type: context_type,
          source: :freshservice,
          event_type: event_type
        )
      ).and_return(virtual_agent_metrics_instance)
      expect(virtual_agent_metrics_instance).to receive(:call)

      instance.log_copilot_metrics(
        event_type: event_type,
        context_type: context_type,
        ticket_ids: ticket_ids
      )
    end

    it 'builds params with context containing context_type and ticket_id' do
      expect(VirtualAgent::Metrics).to receive(:new).with(
        hash_including(
          params: hash_including(
            'context' => {
              'context_type' => context_type,
              'ticket_id' => ticket_ids
            }
          )
        )
      ).and_call_original

      allow_any_instance_of(VirtualAgent::Metrics).to receive(:call)
      allow_any_instance_of(Copilot::Metrics).to receive(:call)

      instance.log_copilot_metrics(
        event_type: event_type,
        context_type: context_type,
        ticket_ids: ticket_ids
      )
    end

    it 'merges extra_params into the params' do
      extra = { 'freddy_message_id' => 'msg-123', 'custom_key' => 'custom_value' }

      expect(VirtualAgent::Metrics).to receive(:new).with(
        hash_including(
          params: hash_including('custom_key' => 'custom_value'),
          freddy_message_id: 'msg-123'
        )
      ).and_call_original

      allow_any_instance_of(VirtualAgent::Metrics).to receive(:call)
      allow_any_instance_of(Copilot::Metrics).to receive(:call)

      instance.log_copilot_metrics(
        event_type: event_type,
        context_type: context_type,
        extra_params: extra
      )
    end
  end
end
