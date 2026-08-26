# frozen_string_literal: true

require 'spec_helper'

describe Support::V2::VaOnPortalController, type: :controller do
  setup :activate_authlogic

  describe '#index' do
    context 'when user is logged in' do
      before do
        user = create_dummy_customer
        log_in(user)
      end

      it 'returns successful response with empty payload' do
        get :index, format: :json
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)).to eq({})
      end
    end

    context 'when user is not logged in' do
      it 'redirects to login page' do
        get :index, format: :json
        expect(response).to have_http_status(:unauthorized)
      end
    end
  end
end
