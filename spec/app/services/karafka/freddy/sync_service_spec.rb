# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Karafka::Freddy::SyncService, type: :service do
  describe '#call' do
    let(:event) { 'fs_copilot_usage_metric' }
    let(:payload) { { 'model_properties' => { 'month' => '2026-01' } } }
    let(:metric_service) { instance_double(Karafka::Freddy::CopilotMetricService, call: nil) }

    it 'delegates to ConsumerFactory with event and payload' do
      expect(Karafka::Freddy::ConsumerFactory).to receive(:build).with(event: event, payload: payload).and_return(metric_service)
      expect(metric_service).to receive(:call)

      described_class.call(event: event, payload: payload)
    end

    it 'delegates ex_feature_onboard to FeatureOnboardingService' do
      onboard_event = 'ex_feature_onboard'
      onboard_payload = {}
      onboard_service = instance_double(Karafka::Freddy::FeatureOnboardingService, call: nil)

      expect(Karafka::Freddy::ConsumerFactory).to receive(:build).with(event: onboard_event, payload: onboard_payload).and_return(onboard_service)
      expect(onboard_service).to receive(:call)

      described_class.call(event: onboard_event, payload: onboard_payload)
    end
  end
end
