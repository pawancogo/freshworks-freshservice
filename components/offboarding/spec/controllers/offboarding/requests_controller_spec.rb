# frozen_string_literal: true

require 'spec_helper'
require_relative '../../offboarding_helper'

module Offboarding
  RSpec.describe RequestsController, type: :controller, v2_controller: true do
    routes { Offboarding::Engine.routes }
    include OffboardingHelper
    include ::WorkspaceHelper

    before { setup }

    def setup
      super
      @account.reload
      @agent.make_current
      @account.features.offboarding.create
      allow_any_instance_of(User).to receive(:offboarding_user?).and_return(true)
      account.build_employee_offboarding_form(name: 'Employee Offboarding Form', fields: []).save! if account.employee_offboarding_form.blank?
      @initiator_id = Offboarding::Constants::INITIATOR
      login_admin
      Current.private_api = true
      create_v2_fields_and_actors
    end

    it 'To get Offboarding Requests status 200' do
      get :index, format: 'json', params: controller_params({'version' => 'private'})[:params]
      response.status.should eql 200
    end

    it 'should set view preference as table view' do
      put :set_view_preference, construct_params({ view_preference: 'table'})
      assert_response 204
    end

    it 'should not set view preference as table view' do
      put :set_view_preference, construct_params({ view_preference: nil})
      assert_response 400
    end

    it 'To get Offboarding Requests status 200 with params only' do
      get :index, format: 'json', params: controller_params({'version' => 'private', 'only' => 'count'})[:params]
      response.status.should eql 200
    end

    it 'To get Offboarding Requests status 200 to fetch the filter_name' do
      get :index, format: 'json', params: controller_params({version: 'private', filter_name: 'all'})[:params]
      response.status.should eql 200
    end

    it 'To get Offboarding Requests status 200 to fetch with filter_name and cookies' do
      cookies[:filter_name] = 'my_open'
      get :index, format: 'json', params: controller_params({version: 'private', filter_name: 'my_open'})[:params]
      response.status.should eql 200
    end

    it 'To get Offboarding Requests status 200 to fetch my_open filter' do
      get :index, format: 'json', params: controller_params({version: 'private', filter_name: 'my_open'})[:params]
      response.status.should eql 200
    end

    it 'To get Offboarding Requests status 200 to fetch with cookies filter name' do
      cookies[:filter_name] = 'my_open'
      get :index, format: 'json', params: controller_params({version: 'private'})[:params]
      response.status.should eql 200
    end

    it 'To get Offboarding Requests status 200 with filter_name' do
      get :index, format: 'json', params: controller_params({version: 'private', filter_name: '1'})[:params]
      response.status.should eql 200
    end

    it 'To get Offboarding Requests status 200 with custom_search value false' do
      allow_any_instance_of(Offboarding::RequestsController).to receive(:custom_search?).and_return(false)
      get :index, format: 'json', params: controller_params({version: 'private', filter_name: '100'})[:params]
      response.status.should eql 200
    end

    it 'To get Offboarding Requests status 200 with invalid filter_name' do
      allow_any_instance_of(Offboarding::RequestsController).to receive(:custom_search?).and_return(false)
      get :index, format: 'json', params: controller_params({version: 'private', filter_name: 'one'})[:params]
      response.status.should eql 200
    end

    it 'To get Offboarding Requests status 200 with cookies filter_name' do
      allow_any_instance_of(Offboarding::RequestsController).to receive(:custom_search?).and_return(false)
      cookies[:filter_name] = 'my_open'
      get :index, format: 'json', params: controller_params({version: 'private'})[:params]
      response.status.should eql 200
    end

    it 'To get Offboarding Requests status 200 with custom_search value false' do
      allow_any_instance_of(Offboarding::RequestsController).to receive(:custom_search?).and_return(false)
      get :index, format: 'json', params: controller_params({version: 'private'})[:params]
      response.status.should eql 200
    end

    it 'To get items if any_workspace_privilege? is true' do
      get :index, format: 'json', params: controller_params({'version' => 'private'})[:params]
      response.status.should eql 200
    end

    it 'To get items if admin_task is true' do
      allow_any_instance_of(User).to receive(:is_account_admin?).and_return(true)
      allow_any_instance_of(User).to receive(:is_admin?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks).and_return(true)
      get :index, format: 'json', params: controller_params({'version' => 'private'})[:params]
      response.status.should eql 200
    end

    it 'To get items if admin_task is false' do
      allow_any_instance_of(User).to receive(:offboarding_user?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks).and_return(false)
      allow_any_instance_of(User).to(receive(:user_workspaces).with(:view_all_offboarding_requests).and_return(false))
      get :index, format: 'json', params: controller_params({'version' => 'private'})[:params]
      response.status.should eql 200
    end

    it 'To get items if allow access is not set ' do
      allow(controller).to receive(:current_user).and_return(nil)
      allow_any_instance_of(User).to receive(:offboarding_user?).and_return(false)
      allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks).and_return(false)
      allow_any_instance_of(User).to(receive(:user_workspaces).with(:view_all_offboarding_requests).and_return(false))
      expect(controller.send(:allowed_to_access?)).to be nil
    end

    it 'To get items if allow access user false ' do
      allow_any_instance_of(User).to receive(:offboarding_user?).and_return(false)
      allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks).and_return(false)
      allow_any_instance_of(User).to(receive(:user_workspaces).with(:view_all_offboarding_requests).and_return(false))
      get :index, format: 'json', params: controller_params({'version' => 'private'})[:params]
      response.status.should eql 403
    end

    it 'To get api form field status 200' do
      get(:api_form_fields, controller_params(version: 'private'))
      assert_response(200)
    end

    it 'send_reminder for Offboarding Requests status 200' do
      account.build_offboarding_asset_form(name: 'Offboarding Asset Form', fields: []).save! if account.offboarding_asset_form.blank?
      allow_any_instance_of(Support::OffboardingRequestBuilderHelper).to receive(:controller_path).and_return('offboarding/requests')
      @user = Account.current.users.find_by(id: 1)
      @actor_id = @initiator_id
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      create_offboarding_request(form_data.to_json)
      offb_req = @account.offboarding_requests.last
      post :send_reminder, format: 'json', params: controller_params({'actor' => @initiator_id, 'version' => 'private' , 'id' => offb_req.display_id.to_s})[:params]
      response.status.should eql 200
    end

    describe 'Close & Cancel - Bulk and Single action' do

      before(:each) do
        @user = User.first
        @actor_id = @initiator_id
        form = @account.employee_offboarding_form.actor_form(@initiator_id)
        form_data = construct_form_data(form.fields)
        @awaiting_info_reqs = create_offboarding_requests({count: 5, data: form_data.to_json, create_ticket: false})
        @in_progress_reqs = create_offboarding_requests({count: 5, data: form_data.to_json, create_ticket: true})
      end

      it 'Should cancel awaiting info offboarding Request' do
        post :cancel, format: 'json', params: controller_params({'version' => 'private' , 'id' => @awaiting_info_reqs.first.display_id.to_s})[:params]
        response.status.should eql 200
      end

      it 'Should close in progress offboarding Request' do
        post :close, format: 'json', params: controller_params({'version' => 'private' , 'id' => @in_progress_reqs.first.display_id.to_s})[:params]
        response.status.should eql 200
      end

      it 'Should cancel multiple offboarding Requests without tickets' do
        post :cancel_multiple, format: 'json', params: controller_params({'version' => 'private' , 'ids' => [@awaiting_info_reqs.map(&:display_id).map(&:to_s)]})[:params]
        response.status.should eql 204
      end

      it 'Should cancel multiple offboarding Requests and delete tickets', :sidekiq_testing_inline do
        post :cancel_multiple, format: 'json', params: controller_params({'version' => 'private' , 'ids' => [@in_progress_reqs.map(&:display_id).map(&:to_s)]})[:params]
        response.status.should eql 204
      end

      it 'Should close multiple offboarding Request with status in progress' do
        post :close_multiple, format: 'json', params: controller_params({'version' => 'private' , 'ids' => [@in_progress_reqs.map(&:display_id).map(&:to_s)]})[:params]
        response.status.should eql 204
      end

      it 'should close multiple offboarding requests and close tickets', :sidekiq_testing_inline do
        post :cancel_multiple, format: 'json', params: controller_params({'version' => 'private' , 'ids' => [@in_progress_reqs.map(&:display_id).map(&:to_s)]})[:params]
        response.status.should eql 204
      end

      it 'Should not cancel closed offboarding Request' do
        eof_req = @awaiting_info_reqs.first
        eof_req.update(status: Offboarding::Constants::STATUS[:closed])
        post :cancel, format: 'json', params: controller_params({'version' => 'private' , 'id' => eof_req.display_id.to_s})[:params]
        response.status.should eql 422
      end

      it 'Should not cancel cancelled offboarding Request' do
        eof_req = @awaiting_info_reqs.first
        eof_req.update(status: Offboarding::Constants::STATUS[:cancelled])
        post :cancel, format: 'json', params: controller_params({'version' => 'private' , 'id' => eof_req.display_id.to_s})[:params]
        response.status.should eql 422
      end

      it 'Should not close awaiting information offboarding Request' do
        post :close, format: 'json', params: controller_params({'version' => 'private' , 'id' => @awaiting_info_reqs.first.display_id.to_s})[:params]
        response.status.should eql 422
      end

      it 'Should not close closed offboarding Request' do
        eof_req = @in_progress_reqs.first
        eof_req.update(status: Offboarding::Constants::STATUS[:closed])
        post :close, format: 'json', params: controller_params({'version' => 'private' , 'id' => eof_req.display_id.to_s})[:params]
        response.status.should eql 422
      end

      it 'Should not cancel multiple closed offboarding Requests' do
        @awaiting_info_reqs.each { |request| request.update(status: Offboarding::Constants::STATUS[:closed]) }
        post :cancel_multiple, format: 'json', params: controller_params({'version' => 'private' , 'ids' => [@awaiting_info_reqs.map(&:display_id).map(&:to_s)]})[:params]
        response.status.should eql 207
      end

      it 'Should not close multiple awaiting info offboarding Request' do
        post :close_multiple, format: 'json', params: controller_params({'version' => 'private' , 'ids' => [@awaiting_info_reqs.map(&:display_id).map(&:to_s)]})[:params]
        response.status.should eql 207
      end
    end

    it 'should not send reminder for offboarding requests because of privilege issue' do
      workspace = Workspace.primary_workspace
      role = create_role({ privilege_list: [:view_alerts] })
      ws_info = {
        workspace_info: [
          {workspace_id: workspace.display_id, observer_of: [], member_of: [], roles:[{role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
        ]
      }
      @user = Account.current.users.find_by(id: 1)
      agent = add_agent(@account, ws_info)
      allow(controller).to receive(:current_user).and_return(agent)
      account.build_offboarding_asset_form(name: 'Offboarding Asset Form', fields: []).save! if account.offboarding_asset_form.blank?
      allow_any_instance_of(Support::OffboardingRequestBuilderHelper).to receive(:controller_path).and_return('offboarding/requests')
      @actor_id = @initiator_id
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      create_offboarding_request(form_data.to_json)
      offb_req = @account.offboarding_requests.last
      post :send_reminder, format: 'json', params: controller_params({'actor' => @initiator_id, 'version' => 'private' , 'id' => offb_req.display_id.to_s})[:params]
      response.status.should eql 403
    end

    it 'send_reminder for Offboarding Requests with offboarding_supervisor role alone' do
      workspace = Workspace.primary_workspace
      role = create_role({ privilege_list: [:view_all_offboarding_requests] })
      ws_info = {
        workspace_info: [
          {workspace_id: workspace.display_id, observer_of: [], member_of: [], roles:[{role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
        ]
      }
      @user = Account.current.users.find_by(id: 1)
      agent = add_agent(@account, ws_info)
      allow(controller).to receive(:current_user).and_return(agent)
      account.build_offboarding_asset_form(name: 'Offboarding Asset Form', fields: []).save! if account.offboarding_asset_form.blank?
      allow_any_instance_of(Support::OffboardingRequestBuilderHelper).to receive(:controller_path).and_return('offboarding/requests')
      @actor_id = @initiator_id
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      create_offboarding_request(form_data.to_json)
      offb_req = @account.offboarding_requests.last
      post :send_reminder, format: 'json', params: controller_params({'actor' => @initiator_id, 'version' => 'private' , 'id' => offb_req.display_id.to_s})[:params]
      response.status.should eql 200
    end

    it 'To pass through unless in personlaised_columns_view_concern' do
      allow_any_instance_of(Offboarding::RequestsController).to receive(:cname).and_return('change')
      get :index, format: 'json', params: controller_params({'version' => 'private'})[:params]
      response.status.should eql 200
    end

    it 'get form fields' do
      allow_any_instance_of(User).to receive(:offboarding_user?).and_return(true)
      get :api_form_fields, params: controller_params({'version' => 'private'})[:params]
      assert_response(200)
      JSON.parse(response.body)
    end

    it 'get table status values' do
      allow_any_instance_of(User).to receive(:offboarding_user?).and_return(true)
      allow_any_instance_of(Offboarding::TableViewMethods).to receive(:default_table_ui_columns).and_return(Offboarding::ApiOffboardingConstants.table_ui_columns)
      table_view_obj = Object.new.extend(Offboarding::TableViewMethods)
      table_view_obj.send(:fetch_status_values)
      assert_response(200)
    end
  end
end
