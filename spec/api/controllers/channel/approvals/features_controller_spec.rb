# frozen_string_literal: true

require 'spec_helper'
require(Rails.root.join('spec/support/channel/internal/auth_helper.rb'))
module Channel
  module Approvals
    RSpec.describe FeaturesController, type: :controller, v2_controller: true do
      include ::Channel::Internal::AuthHelper

      before do
        setup
        stub_private_api
        @account.make_current
        @controller.request.env['HTTP_AUTHORIZATION'] = auth_token_for(iss: 'approvals_service')
      end

      it 'Get itil_modules_data_drop redis flag' do
        get :index, params: controller_params[:params]
        expect(response).to be_successful
        expect(parsed_response).to have_key('features')
        expect(parsed_response['features'].map { |x| x['flag_name'] }).to include('itil_modules_data_drop')
      end

      it 'Get temp flag / feature flag information' do
        get :index, params: controller_params(name: 'test_flag_1,test_flag_2')[:params]
        expect(response).to be_successful
        expect(parsed_response).to have_key('features')
        expect(parsed_response['features'].map { |x| x['flag_name'] }).to include('itil_modules_data_drop')
        expect(parsed_response['features'].map { |x| x['flag_name'] }).to include('test_flag_1')
        expect(parsed_response['features'].map { |x| x['flag_name'] }).to include('test_flag_2')
      end
    end
  end
end
