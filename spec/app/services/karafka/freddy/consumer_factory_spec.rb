# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Karafka::Freddy::ConsumerFactory, type: :service do
  describe '.build' do
    let(:event) { 'fs_copilot_usage_metric' }
    let(:payload) { { 'model_properties' => { 'month' => '2026-01' } } }

    it 'instantiates the mapped service with event and payload' do
      expect(Karafka::Freddy::CopilotMetricService).to receive(:new).with(event: event, payload: payload).and_call_original

      instance = described_class.build(event: event, payload: payload)
      expect(instance).to be_a(Karafka::Freddy::CopilotMetricService)
    end

    it 'instantiates FeatureOnboardingService for ex_feature_onboard' do
      onboard_event = 'ex_feature_onboard'
      expect(Karafka::Freddy::FeatureOnboardingService).to receive(:new).with(event: onboard_event, payload: payload).and_call_original

      instance = described_class.build(event: onboard_event, payload: payload)
      expect(instance).to be_a(Karafka::Freddy::FeatureOnboardingService)
    end

    it 'raises when event is not in EVENT_SERVICE_MAP' do
      expect do
        described_class.build(event: 'unknown_event', payload: payload)
      end.to raise_error(ArgumentError, /Unknown Freddy copilot event/)
    end

    it 'raises when mapped service class cannot be constantized' do
      stub_const(
        'Freddy::CopilotConstants::EVENT_SERVICE_MAP',
        Freddy::CopilotConstants::EVENT_SERVICE_MAP.merge(event => 'MissingServiceClass')
      )

      expect do
        described_class.build(event: event, payload: payload)
      end.to raise_error(ArgumentError, /Unknown Freddy copilot service/)
    end
  end
end
