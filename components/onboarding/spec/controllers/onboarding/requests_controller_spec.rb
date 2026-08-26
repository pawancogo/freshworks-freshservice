# frozen_string_literal: true

require 'spec_helper'

module Onboarding
  RSpec.describe RequestsController, type: :controller, v2_controller: true do
    routes { Onboarding::Engine.routes }
    include WorkspaceHelper
    include EmployeeOnboardingHelper

    before { setup }

    def setup
      super
      @account.reload
      @agent.make_current
      @account.features.employee_onboarding.create
      allow_any_instance_of(User).to receive(:onboarding_user?).and_return(true)
      @initiator_id = FormService::EmpOnboardingConstants::INITIATOR
      @account.employee_onboarding_form.update_active(true)
      Current.private_api = true
     end

    it 'To get Onboarding Requests status 200' do
      get :index, format: 'json', params: controller_params({'version' => 'private'})[:params]
      response.status.should eql 200
    end

    it 'To get Onboarding Requests status 200' do
      allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks).and_return(true)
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

    it 'To get Onboarding Requests status 200 with params only' do
      get :index, format: 'json', params: controller_params({'version' => 'private', 'only' => 'count'})[:params]
      response.status.should eql 200
    end

    it 'To get Onboarding Requests status 200 to fetch the filter_name' do
      get :index, format: 'json', params: controller_params({version: 'private', filter_name: 'all'})[:params]
      response.status.should eql 200
    end

    it 'To get Onboarding Requests status 200 to fetch with filter_name and cookies' do
      cookies[:filter_name] = 'my_open'
      get :index, format: 'json', params: controller_params({version: 'private', filter_name: 'my_open'})[:params]
      response.status.should eql 200
    end

    it 'To get Onboarding Requests status 200 to fetch my_open filter' do
      get :index, format: 'json', params: controller_params({version: 'private', filter_name: 'my_open'})[:params]
      response.status.should eql 200
    end

    it 'To get Onboarding Requests status 200 with cookies' do
      cookies[:filter_name] = 'my_open'
      get :index, format: 'json', params: controller_params({version: 'private'})[:params]
      response.status.should eql 200
    end

    it 'To get Onboarding Requests status 200 with filter_name' do
      get :index, format: 'json', params: controller_params({version: 'private', filter_name: '1'})[:params]
      response.status.should eql 200
    end

    it 'To get Onboarding Requests status 200 with custom_search value false' do
      allow_any_instance_of(Onboarding::RequestsController).to receive(:custom_search?).and_return(false)
      get :index, format: 'json', params: controller_params({version: 'private', filter_name: '100'})[:params]
      response.status.should eql 200
    end

    it 'To get Onboarding Requests status 200 with invalid filter_name' do
      allow_any_instance_of(Onboarding::RequestsController).to receive(:custom_search?).and_return(false)
      get :index, format: 'json', params: controller_params({version: 'private', filter_name: 'one'})[:params]
      response.status.should eql 200
    end

    it 'To get Onboarding Requests status 200 with cookies filter_name' do
      allow_any_instance_of(Onboarding::RequestsController).to receive(:custom_search?).and_return(false)
      cookies[:filter_name] = 'my_open'
      get :index, format: 'json', params: controller_params({version: 'private'})[:params]
      response.status.should eql 200
    end

    it 'To get Onboarding Requests status 200 with version' do
      allow_any_instance_of(Onboarding::RequestsController).to receive(:custom_search?).and_return(false)
      get :index, format: 'json', params: controller_params({version: 'private'})[:params]
      response.status.should eql 200
    end

    it 'To get items if any_workspace_privilege? is true' do
      allow_any_instance_of(User).to(receive(:user_workspaces).with(:view_all_onboarding_requests).and_return(true))
      form = @account.employee_onboarding_form
      @user = Account.current.users.find_by(id: 1)
      @actor_id = @initiator_id
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      get :index, format: 'json', params: controller_params({'version' => 'private'})[:params]
      response.status.should eql 200
    end

    it 'To get items if admin_task privilege is true' do
      allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks).and_return(true)
      form = @account.employee_onboarding_form
      @user = Account.current.users.find_by(id: 1)
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      get :index, format: 'json', params: controller_params({'version' => 'private'})[:params]
      response.status.should eql 200
    end

    it 'To get items if admin_task privilege is false' do
      allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks).and_return(false)
      allow_any_instance_of(User).to(receive(:user_workspaces).with(:view_all_onboarding_requests).and_return(false))
      form = @account.employee_onboarding_form
      @user = Account.current.users.find_by(id: 1)
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      get :index, format: 'json', params: controller_params({'version' => 'private'})[:params]
      response.status.should eql 200
    end

    it 'To get items allow access all is false' do
      allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks).and_return(false)
      allow_any_instance_of(User).to(receive(:user_workspaces).with(:view_all_onboarding_requests).and_return(false))
      allow_any_instance_of(User).to receive(:onboarding_user?).and_return(false)
      form = @account.employee_onboarding_form
      @user = Account.current.users.find_by(id: 1)
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      get :index, format: 'json', params: controller_params({'version' => 'private'})[:params]
      response.status.should eql 403
    end

    it 'To get api form field status 200' do
      get(:api_form_fields, controller_params(version: 'private'))
      assert_response(200)
    end

    it 'send_reminder for Onboarding Requests status 200' do
      @user = Account.current.users.find_by(id: 1)
      @actor_id = @initiator_id
      form = @account.employee_onboarding_form
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      onb_req = @account.employee_onboardings.last
      post :send_reminder, format: 'json', params: controller_params({'actor' => 1, 'version' => 'private' , 'id' => onb_req.display_id.to_s})[:params]
      response.status.should eql 200
    end

    describe 'Close & Cancel - Bulk and Single action' do

      before(:each) do
        @user = User.first
        @actor_id = @initiator_id
        form = @account.employee_onboarding_form
        form_data = construct_form_data(form.fields)
        @awaiting_info_reqs = create_onboarding_requests({count: 5, data: form_data.to_json, create_ticket: false})
        @in_progress_reqs = create_onboarding_requests({count: 5, data: form_data.to_json, create_ticket: true})
      end

      it 'Should cancel awaiting info onboarding Request' do
        post :cancel, format: 'json', params: controller_params({'version' => 'private' , 'id' => @awaiting_info_reqs.first.display_id.to_s})[:params]
        response.status.should eql 200
      end

      it 'Should close in progress onboarding Request' do
        post :close, format: 'json', params: controller_params({'version' => 'private' , 'id' => @in_progress_reqs.first.display_id.to_s})[:params]
        response.status.should eql 200
      end

      it 'Should cancel multiple Onboarding Requests without tickets' do
        post :cancel_multiple, format: 'json', params: controller_params({'version' => 'private' , 'ids' => [@awaiting_info_reqs.map(&:display_id).map(&:to_s)]})[:params]
        response.status.should eql 204
      end

      it 'Should cancel multiple Onboarding Requests and delete tickets', :sidekiq_testing_inline do
        post :cancel_multiple, format: 'json', params: controller_params({'version' => 'private' , 'ids' => [@in_progress_reqs.map(&:display_id).map(&:to_s)]})[:params]
        response.status.should eql 204
      end

      it 'Should close multiple onboarding Request with status in progress' do
        post :close_multiple, format: 'json', params: controller_params({'version' => 'private' , 'ids' => [@in_progress_reqs.map(&:display_id).map(&:to_s)]})[:params]
        response.status.should eql 204
      end

      it 'should close multiple onboarding requests and close tickets', :sidekiq_testing_inline do
        post :cancel_multiple, format: 'json', params: controller_params({'version' => 'private' , 'ids' => [@in_progress_reqs.map(&:display_id).map(&:to_s)]})[:params]
        response.status.should eql 204
      end

      it 'Should not cancel closed onboarding Request' do
        onb_req = @awaiting_info_reqs.first
        onb_req.update(status: FormService::EmpOnboardingConstants::STATUS[:closed])
        post :cancel, format: 'json', params: controller_params({'version' => 'private' , 'id' => onb_req.display_id.to_s})[:params]
        response.status.should eql 422
      end

      it 'Should not cancel cancelled onboarding Request' do
        onb_req = @awaiting_info_reqs.first
        onb_req.update(status: FormService::EmpOnboardingConstants::STATUS[:cancelled])
        post :cancel, format: 'json', params: controller_params({'version' => 'private' , 'id' => onb_req.display_id.to_s})[:params]
        response.status.should eql 422
      end

      it 'Should not close awaiting information onboarding Request' do
        post :close, format: 'json', params: controller_params({'version' => 'private' , 'id' => @awaiting_info_reqs.first.display_id.to_s})[:params]
        response.status.should eql 422
      end

      it 'Should not close closed onboarding Request' do
        onb_req = @in_progress_reqs.first
        onb_req.update(status: FormService::EmpOnboardingConstants::STATUS[:closed])
        post :close, format: 'json', params: controller_params({'version' => 'private' , 'id' => onb_req.display_id.to_s})[:params]
        response.status.should eql 422
      end

      it 'Should not cancel multiple closed Onboarding Requests' do
        @awaiting_info_reqs.each { |request| request.update(status: FormService::EmpOnboardingConstants::STATUS[:closed]) }
        post :cancel_multiple, format: 'json', params: controller_params({'version' => 'private' , 'ids' => [@awaiting_info_reqs.map(&:display_id).map(&:to_s)]})[:params]
        response.status.should eql 207
      end

      it 'Should not close multiple awaiting info Onboarding Request' do
        post :close_multiple, format: 'json', params: controller_params({'version' => 'private' , 'ids' => [@awaiting_info_reqs.map(&:display_id).map(&:to_s)]})[:params]
        response.status.should eql 207
      end
    end
    it 'send_reminder for Onboarding Requests with onboarding_supervisor role alone' do
      workspace = Workspace.primary_workspace
      role = create_role({ privilege_list: [:view_all_onboarding_requests] })
      ws_info = {
        workspace_info: [
          {workspace_id: workspace.display_id, observer_of: [], member_of: [], roles:[{role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
        ]
      }
      agent = add_agent(@account, ws_info)
      @user = Account.current.users.find_by(id: 1)
      allow(controller).to receive(:current_user).and_return(agent)
      @actor_id = @initiator_id
      form = @account.employee_onboarding_form
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      onb_req = @account.employee_onboardings.last
      post :send_reminder, format: 'json', params: controller_params({'actor' => 1, 'version' => 'private' , 'id' => onb_req.display_id.to_s})[:params]
      response.status.should eql 200
    end

    it 'should not send reminder for onboarding requests because of privilege issue' do
      workspace = Workspace.primary_workspace
      role = create_role({ privilege_list: [:view_alerts] })
      ws_info = {
        workspace_info: [
          {workspace_id: workspace.display_id, observer_of: [], member_of: [], roles:[{role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
        ]
      }
      agent = add_agent(@account, ws_info)
      @user = Account.current.users.find_by(id: 1)
      allow(controller).to receive(:current_user).and_return(agent)
      @actor_id = @initiator_id
      form = @account.employee_onboarding_form
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      onb_req = @account.employee_onboardings.last
      post :send_reminder, format: 'json', params: controller_params({'actor' => 1, 'version' => 'private' , 'id' => onb_req.display_id.to_s})[:params]
      response.status.should eql 403
    end

    it 'To pass through unless in personlaised_columns_view_concern' do
      allow_any_instance_of(Onboarding::RequestsController).to receive(:cname).and_return('change')
      get :index, format: 'json', params: controller_params({'version' => 'private'})[:params]
      response.status.should eql 200
    end

    it 'should call onboarding_engine.url_for' do # Added for Line coverage, No explicit GET API is defined.
      expect(controller).to receive_message_chain(:onboarding_engine, :url_for).with(only_path: false)
      controller.send(:engine_url_for)
    end

    it 'should call onboarding_engine.url_for' do # Added for Line coverage, No explicit GET API is defined.
      expect(controller).to receive_message_chain(:onboarding_engine, :url_for).with(only_path: false)
      controller.send(:engine_url_for)
    end

    it 'test allowed to access admin false' do
      allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks).and_return(false)
      allow_any_instance_of(User).to(receive(:user_workspaces).with(:view_all_onboarding_requests).and_return(false))
      allow_any_instance_of(User).to receive(:onboarding_user?).and_return(false)

      expect(controller.send(:allowed_to_access?)).to be false
    end

    it 'test allowed to access user nil' do
      allow(controller).to receive(:current_user).and_return(nil)
      allow_any_instance_of(User).to(receive(:user_workspaces).with(:view_all_onboarding_requests).and_return(false))
      allow_any_instance_of(User).to receive(:onboarding_user?).and_return(false)
      allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks).and_return(false)

      expect(controller.send(:allowed_to_access?)).to be nil
    end

    it 'test allowed to access onboarding user' do
      allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks).and_return(false)
      allow_any_instance_of(User).to(receive(:user_workspaces).with(:view_all_onboarding_requests).and_return(false))
      allow_any_instance_of(User).to receive(:onboarding_user?).and_return(true)

      expect(controller.send(:allowed_to_access?)).to be true
    end

    it 'get table status values' do
      allow_any_instance_of(User).to receive(:onboarding_user?).and_return(true)
      allow_any_instance_of(Onboarding::TableViewMethods).to receive(:default_table_ui_columns).and_return(Onboarding::ApiOnboardingConstants.table_ui_columns)
      table_view_obj = Object.new.extend(Onboarding::TableViewMethods)
      table_view_obj.send(:fetch_status_values)
      assert_response(200)
    end
  end
end
