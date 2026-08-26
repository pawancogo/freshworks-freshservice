# frozen_string_literal: true
require_relative '../../spec_helper'

describe Cmdb::ItemsController, type: :controller do
  include Cmdb::RedisClearHelper

  setup :activate_authlogic

  before do
    remove_total_asset_key(@account)
    @account.reload
    login_admin
  end

  describe '#redirect_to_advanced_itam' do
    it 'should redirect to Advanced ITAM device URL when conditions are met' do
      allow(controller).to receive(:web_request?).and_return(true)
      allow(controller).to receive(:current_account).and_return(@account)
      allow(@account).to receive(:itam_powered_from_device42?).and_return(true)
      allow(@account).to receive(:ham_enabled?).and_return(true)
      get :index, format: 'html'
      expect(response).to redirect_to(ItamPathHelper::D42_ITAM_URL_MAP[:device][:url])
    end
  end
end
