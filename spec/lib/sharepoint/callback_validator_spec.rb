# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Sharepoint::CallbackValidator do
  let(:consent_error) { { error: 'consent_required' } }
  let(:service_down_error) { { error: 'temporarily_unavailable' } }
  let(:account) { double('Account') }
  let(:integration) { double('Integration') }

  before do
    allow(Account).to receive(:current).and_return(account)
  end

  describe '#already_installed?' do
    context 'when sharepoint_integration is present' do
      it 'adds error to base' do
        allow(account).to receive(:sharepoint_integration).and_return(integration)
        validator = Sharepoint::CallbackValidator.new(query_params: {}, tenant_id: 'valid_params')
        validator.valid?
        expect(validator.errors[:base]).to include('sharepoint.already_installed')
      end
    end

    context 'when sharepoint_integration is not present' do
      it 'does not add error to base' do
        allow(account).to receive(:sharepoint_integration).and_return(nil)
        validator = Sharepoint::CallbackValidator.new(query_params: {}, tenant_id: 'valid_params')
        validator.valid?
        expect(validator.errors[:base]).not_to include('sharepoint.already_installed')
      end
    end
  end

  describe '#token_callback_error' do
    context 'when user accept shareporint consent' do
      it 'does not add error to base' do
        allow(account).to receive(:sharepoint_integration).and_return(integration)
        validator = Sharepoint::CallbackValidator.new(query_params: {}, tenant_id: 'valid_params')
        validator.valid?
        expect(validator.errors[:base]).not_to include('sharepoint.consent_required')
      end
    end

    context 'when user not accept shareporint consent' do
      it 'adds consent error to base' do
        allow(account).to receive(:sharepoint_integration).and_return(integration)
        validator = Sharepoint::CallbackValidator.new(query_params: consent_error, tenant_id: nil)
        validator.valid?
        expect(validator.errors[:base]).to include('sharepoint.consent_required')
      end
    end

    context 'when timeout error occured' do
      it 'adds auth failed error to base' do
        allow(account).to receive(:sharepoint_integration).and_return(integration)
        validator = Sharepoint::CallbackValidator.new(query_params: service_down_error, tenant_id: nil)
        validator.valid?
        expect(validator.errors[:base]).to include('sharepoint.auth_failed')
      end
    end
  end
end
