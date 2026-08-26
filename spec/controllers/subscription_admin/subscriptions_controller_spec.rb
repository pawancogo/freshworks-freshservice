# frozen_string_literal: true
require 'spec_helper'

RSpec.describe SubscriptionAdmin::SubscriptionsController do
  describe '#index' do
    it 'should redirect to admin portal' do
      domain = AppConfig['base_domain'][Rails.env]
      request.host = "admin.#{domain}"
      get :index
      expect(response).to have_http_status(:redirect)
      expect(response).to redirect_to "http://admin.#{domain}/admin_sessions/login"
    end
  end
end
