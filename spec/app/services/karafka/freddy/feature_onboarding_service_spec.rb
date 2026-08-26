# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Karafka::Freddy::FeatureOnboardingService, type: :service do
  let(:current_user) { create_dummy_customer }
  let!(:account) { current_user.account }
  let(:event) { 'ex_feature_onboard' }
  let(:central_similar_incident_name) { Freddy::CopilotConstants::CENTRAL_FEATURE_MAPPING[:similar_incident_suggester] }
  let(:payload) do
    {
      'product' => 'freshservice',
      'action' => 'onboard',
      'model_properties' => {
        'account_id' => account.id,
        'name' => central_similar_incident_name
      }
    }
  end

  describe '#call' do
    subject(:service) { described_class.new(event: event, payload: payload) }

    before { account.make_current }

    it 'delegates similar-incident onboard to StsOnboardingService' do
      sts_double = instance_double(Karafka::Freddy::StsOnboardingService, call: nil)
      expect(Karafka::Freddy::StsOnboardingService).to receive(:new).with(
        event: event,
        payload: kind_of(Hash)
      ).and_return(sts_double)
      expect(sts_double).to receive(:call)

      service.call
    end

    it 'resolves name when model_properties uses symbol keys' do
      service_sym = described_class.new(
        event: event,
        payload: {
          'action' => 'onboard',
          'model_properties' => { name: central_similar_incident_name }
        }
      )
      sts_double = instance_double(Karafka::Freddy::StsOnboardingService, call: nil)
      expect(Karafka::Freddy::StsOnboardingService).to receive(:new).and_return(sts_double)

      service_sym.call

      expect(sts_double).to have_received(:call)
    end

    context 'when model_properties name is unknown' do
      let(:payload) do
        {
          'action' => 'onboard',
          'model_properties' => { 'account_id' => account.id, 'name' => 'other_central_feature' }
        }
      end

      it 'raises ArgumentError' do
        expect { service.call }.to raise_error(ArgumentError, /Unknown Freddy copilot onboarding service/)
      end
    end

    context 'when model_properties is missing' do
      let(:payload) { { 'action' => 'onboard' } }

      it 'does not delegate to StsOnboardingService' do
        expect(Karafka::Freddy::StsOnboardingService).not_to receive(:new)

        service.call
      end
    end

    context 'when onboard service class does not resolve' do
      before do
        stub_const(
          'Karafka::Freddy::FeatureOnboardingService::ONBOARD_SERVICE_BY_CENTRAL_NAME',
          { central_similar_incident_name => 'MissingOnboardServiceClass' }
        )
      end

      it 'raises ArgumentError' do
        expect { service.call }.to raise_error(
          ArgumentError,
          /Unknown Freddy copilot onboarding service: Karafka::Freddy::MissingOnboardServiceClass/
        )
      end
    end
  end
end
