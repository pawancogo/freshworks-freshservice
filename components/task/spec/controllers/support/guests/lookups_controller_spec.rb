# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Support::Guests::LookupsController, type: :controller do
  describe '#require_user' do
    before do
      allow(controller).to receive(:current_user).and_return(nil)
      allow(controller).to receive(:valid_token_in_referer?).and_return(false)
    end

    context 'when current_user is present' do
      it 'does not render access denied' do
        allow(controller).to receive(:current_user).and_return('mock_user')
        controller.require_user
        expect(response).not_to have_http_status(:unauthorized)
      end
    end

    context 'when module is journey or service_catalog and token is valid' do
      it 'does not render access denied' do
        controller.params[:module] = 'journey' # Explicitly set params
        allow(controller).to receive(:valid_token_in_referer?).and_return(true)
        controller.require_user
        expect(response).not_to have_http_status(:unauthorized)
      end
    end

    context 'when neither current_user nor valid token is present' do
      it 'renders access denied' do
        controller.params[:module] = 'invalid_module' # Explicitly set params
        expect(controller).to receive(:render).with(json: { access_denied: true }, status: :unauthorized)
        controller.require_user
      end
    end
  end

  describe '#valid_token_in_referer?' do
    before do
      allow(controller).to receive(:decode_jwt_token).and_return(true)
    end

    context 'when referer contains a valid token' do
      it 'returns true' do
        request.headers['Referer'] = 'http://example.com/support/guests/journeys?token=valid_token'
        expect(controller.valid_token_in_referer?).to be true
        expect(controller).to have_received(:decode_jwt_token).with('valid_token')
      end
    end

    context 'when referer does not contain a valid token' do
      it 'returns false' do
        request.headers['Referer'] = 'http://example.com/support/guests/journeys'
        allow(controller).to receive(:decode_jwt_token).and_return(false)
        expect(controller.valid_token_in_referer?).to be false
      end
    end

    context 'when referer is nil' do
      it 'returns nil' do
        request.headers['Referer'] = nil
        expect(controller.valid_token_in_referer?).to be nil
      end
    end
  end
end
