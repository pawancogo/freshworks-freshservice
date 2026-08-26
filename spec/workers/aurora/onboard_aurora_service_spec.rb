# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Aurora::OnboardAuroraService do
  let(:account) { double('Account', id: 123, language: 'en') } # Mocked Account
  let(:worker) { described_class.new }

  before do
    allow(Account).to receive(:current).and_return(account)
  end

  describe '#perform' do
    context 'when onboarding succeeds' do
      it 'calls the AuroraSearchService::Client onboard_account method' do
        client = instance_double(AuroraSearchService::Client)
        allow(AuroraSearchService::Client).to receive(:new).with(account_id: account.id, base_language: 'en').and_return(client)
        expect(client).to receive(:onboard_account)
        worker.perform({})
      end
    end

    context 'when onboarding fails' do
      it 'logs the error, reports it, and raises AuroraOnboardError' do
        allow_any_instance_of(AuroraSearchService::Client).to receive(:onboard_account).and_raise(StandardError)
        expect(Sherlock::Agent).to receive(:notice_error).with(instance_of(StandardError))
        expect do
          worker.perform({})
        end.to raise_error(Aurora::OnboardAuroraService::AuroraOnboardError, /Aurora Onboarding failed for Account Id/)
      end
    end
  end
end
