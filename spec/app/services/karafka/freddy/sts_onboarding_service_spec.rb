# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Karafka::Freddy::StsOnboardingService, type: :service do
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

    context 'when Account.current is nil' do
      before { allow(Account).to receive(:current).and_return(nil) }

      it 'returns immediately without touching predictive intelligence' do
        expect(Config).not_to receive(:predictive_intelligence=)

        service.call
      end
    end

    context 'when account is current' do
      before { account.make_current }

      it 'sets sts_onboarded true under ticket_response_suggestion similar_incidents' do
        expect(Config).to receive(:predictive_intelligence=).with(
          hash_including(
            'ticket_response_suggestion' => hash_including(
              'similar_incidents' => hash_including('sts_onboarded' => true)
            )
          )
        )

        service.call
      end

      it 'logs training completion with account and event' do
        allow(Rails.logger).to receive(:info)
        allow(Config).to receive(:predictive_intelligence=)

        service.call

        expect(Rails.logger).to have_received(:info).with(
          "[StsOnboardingService] received training completion event account_id=#{account.id} event=#{event}"
        )
      end

      it 'preserves existing predictive intelligence keys' do
        Config.predictive_intelligence = {
          'ticket_response_suggestion' => {
            'similar_incidents' => { 'state' => true },
            'canned_response' => { 'state' => true }
          }
        }

        service.call

        expect(Config.predictive_intelligence_config.dig('ticket_response_suggestion', 'similar_incidents', 'sts_onboarded')).to be(true)
        expect(Config.predictive_intelligence_config.dig('ticket_response_suggestion', 'canned_response', 'state')).to be(true)
        Config.destroy_predictive_intelligence!
      end

      context 'when action is not onboard' do
        let(:payload) do
          super().merge('action' => 'offboard')
        end

        it 'does not update predictive intelligence config' do
          expect(Config).not_to receive(:predictive_intelligence=)

          service.call
        end
      end

      context 'when action is missing' do
        let(:payload) do
          super().except('action')
        end

        it 'does not update predictive intelligence config' do
          expect(Config).not_to receive(:predictive_intelligence=)

          service.call
        end
      end

      context 'when action is onboard as a symbol key' do
        let(:payload) do
          {
            'product' => 'freshservice',
            'model_properties' => {
              'account_id' => account.id,
              'name' => central_similar_incident_name
            }
          }.merge(action: :onboard)
        end

        it 'sets sts_onboarded true' do
          expect(Config).to receive(:predictive_intelligence=)

          service.call
        end
      end
    end
  end
end
