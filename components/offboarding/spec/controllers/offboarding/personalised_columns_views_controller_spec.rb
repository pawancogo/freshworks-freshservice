# frozen_string_literal: true

require 'spec_helper'

module Offboarding
  RSpec.describe PersonalisedColumnsViewsController, type: :controller, v2_controller: true do
    routes { Offboarding::Engine.routes }
    include ControllerTestHelper
    before { setup }

    describe '#show' do
      before(:each) do
        stub_private_api
      end

      after(:each) do
        stub_public_api
      end

      it 'should fetch default offboarding headers' do
        get :show, controller_params
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expected_header_columns = Offboarding::ApiOffboardingConstants::TABLE_UI_COLUMNS.map { |x| x[:name].to_s }
        expect(JSON.parse(response.body)['headers'].map { |x| x['name'] }.take(6)).to eq(expected_header_columns)
      end
    end

    describe '#save' do
      before(:each) do
        stub_private_api
      end

      after(:each) do
        stub_public_api
      end

      it 'should throw error when empty params are sent' do
        post :save, construct_params( { columns: {} } )
        assert_response 400
      end

      it 'should throw validation error when unknown columns sent in request' do
        post :save, construct_params( { columns: { id: 1 , reporting_manager_id: 2, onb_form: 3 } } )
        assert_response 400
      end

      it 'should save offboarding personalised columns' do
        request_params = {columns: {subject: 1, display_id: 2, status: 3 } }
        post :save, construct_params(request_params)
        assert_response 200
        expect(User.current.send(:offboarding_request_personalised_columns_view).first.data_set.deep_symbolize_keys).to eq(request_params)
      end
    end

    describe '#allowed_to_access?' do

      it 'when Allowed to access with no privilage' do
        allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks).and_return(false)
        allow_any_instance_of(User).to(receive(:user_workspaces).with(:view_all_offboarding_requests).and_return(false))
        allow_any_instance_of(User).to receive(:offboarding_user?).and_return(false)

        expect(controller.send(:allowed_to_access?)).to be false
      end

      it 'when Allowed to access with all privilage' do
        allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks).and_return(true)
        allow_any_instance_of(User).to(receive(:user_workspaces).with(:view_all_offboarding_requests).and_return(false))
        allow_any_instance_of(User).to receive(:offboarding_user?).and_return(false)

        expect(controller.send(:allowed_to_access?)).to be true
      end

      it 'when Allowed to accesscurrent user nil' do
        allow(controller).to receive(:current_user).and_return(nil)
        allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks).and_return(false)
        allow_any_instance_of(User).to(receive(:user_workspaces).with(:view_all_offboarding_requests).and_return(false))
        allow_any_instance_of(User).to receive(:offboarding_user?).and_return(false)

        expect(controller.send(:allowed_to_access?)).to be nil
      end
    end
  end
end
