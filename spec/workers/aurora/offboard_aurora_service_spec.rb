# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Aurora::OffboardAuroraService, type: :worker do
  let(:account) { double('Account', id: 123, language: 'en') } # Mocked Account
  let(:service) { described_class.new }

  before do
    allow(Account).to receive(:current).and_return(account)
  end

  describe '#perform' do
    context 'when offboarding is successful' do
      it 'calls offboard_account on AuroraSearchService::Client' do
        client_double = instance_double(AuroraSearchService::Client)
        allow(AuroraSearchService::Client).to receive(:new).with(account_id: account.id).and_return(client_double)
        expect(client_double).to receive(:offboard_account)

        service.perform({ account_id: account.id })
      end
    end

    context 'when an error occurs during offboarding' do
      let(:error_message) { 'Some error' }

      before do
        client_double = instance_double(AuroraSearchService::Client)
        allow(AuroraSearchService::Client).to receive(:new).with(account_id: account.id).and_return(client_double)
        allow(client_double).to receive(:offboard_account).and_raise(StandardError, error_message)
      end

      it 'raises an AuroraOffboardError with a custom message' do
        expect do
          service.perform({ account_id: account.id })
        end.to raise_error(Aurora::OffboardAuroraService::AuroraOffboardError, "Aurora Offboarding failed for Account Id: #{account.id}")
      end
    end
  end
end
