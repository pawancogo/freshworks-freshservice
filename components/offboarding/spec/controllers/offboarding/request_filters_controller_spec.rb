# frozen_string_literal: true
module Offboarding
  RSpec.describe RequestFiltersController, type: :controller, v2_controller: true do
    routes { Offboarding::Engine.routes }
    include ::WorkspaceHelper
    include ::TestCaseMethods
    include ::GroupHelper

    before { setup }

    def setup
      super
      @account.reload
      @agent.make_current
    end

    def create_ofb_filter(args)
      visibility = {visibility: (args[:visibility] || Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents])}
      params = {filter_name: Faker::Name.name}.merge(args.symbolize_keys!)
      wf_filter = Offboarding::Filters::CustomRequestFilter.deserialize_from_params(params)
      wf_filter.visibility = visibility
      wf_filter.model_class_name = 'Offboarding::OffboardingRequest'
      wf_filter.save
      wf_filter
    end

    it 'offboarding request my filter method' do
      account = Account.current
      user = User.first
      key = MemcacheKeys.multi_key(:user_employee_offboarding_filters, account.id, user.id)
      MemcacheKeys.delete_from_cache(key)
      account.custom_offboarding_request_filters.my_request_filters(user, :offboardingrequest, account)
      MemcacheKeys.delete_from_cache(key)
      account.custom_offboarding_request_filters.my_request_filters(user, :offboardingrequest, account)
      # account.custom_offboarding_request_filters.my_request_filters(user, :offboardingrequest, account, 'dummy')
      MemcacheKeys.delete_from_cache(key)
    end

    it 'should clear_cache_on_create_and_delete - for only_me visibility' do
      allow_any_instance_of(Account).to receive(:offboarding_activity_center?).and_return(true)
      filter = create_ofb_filter({visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]})
      filter.clear_cache_on_create_and_delete
    end

    it 'Offboarding Request Filters show' do
      account = Account.current
      account.features.offboarding.create
      account.build_employee_offboarding_form(name: 'Employee Offboarding Form', fields: []).save! if account.employee_offboarding_form.blank?

      allow_any_instance_of(Account).to receive(:offboarding_activity_center?).and_return(true)
      allow_any_instance_of(User).to receive(:offboarding_user?).and_return(true)
      allow_any_instance_of(User).to(receive(:user_workspaces).with(:view_all_offboarding_requests).and_return(true))
      params = {
            id: 'my_open',
            query_hash: [{condition: 'requester_id', operator: 'is_in', value: ['11'], type: 'default'}]
            }
      get :show, construct_params(params)
      response.status.should eql 200
    end

    it 'Offboarding Request Filters show no privilage for all filter' do
      account = Account.current
      account.features.offboarding.create
      account.build_employee_offboarding_form(name: 'Employee Offboarding Form', fields: []).save! if account.employee_offboarding_form.blank?

      allow_any_instance_of(Account).to receive(:offboarding_activity_center?).and_return(true)
      allow_any_instance_of(User).to receive(:offboarding_user?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks).and_return(false)
      allow_any_instance_of(User).to(receive(:user_workspaces).with(:view_all_offboarding_requests).and_return(false))
      params = {
            id: 'my_open',
            query_hash: [{condition: 'requester_id', operator: 'is_in', value: ['11'], type: 'default'}]
            }
      get :show, construct_params(params)
      response.status.should eql 200
    end

    it 'should clear_cache_on_create_and_delete - for all visibility' do

      allow_any_instance_of(Account).to receive(:offboarding_activity_center?).and_return(true)
      filter = create_ofb_filter({visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]})
      filter.clear_cache_on_create_and_delete
    end

    it 'should clear_cache_on_create_and_delete - when visibility is not present ' do

      allow_any_instance_of(Account).to receive(:offboarding_activity_center?).and_return(true)
      filter = create_ofb_filter({visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]})
      filter.visibility = nil
      filter.set_cache_accessible
      filter.clear_cache_on_create_and_delete
    end

    it 'Offboarding Request Filters status 404' do
      allow_any_instance_of(User).to receive(:offboarding_user?).and_return(true)
      allow_any_instance_of(User).to(receive(:user_workspaces).with(:view_all_offboarding_requests).and_return(true))
      params = {
            id: 0,
            query_hash: [{condition: 'requester_id', operator: 'is_in', value: ['11'], type: 'default'}]
            }
      get :show, construct_params(params)
      response.status.should eql 404
    end

    it 'Offboarding request filters index' do
      allow_any_instance_of(User).to receive(:offboarding_user?).and_return(true)
      allow_any_instance_of(User).to(receive(:user_workspaces).with(:view_all_offboarding_requests).and_return(true))
      get :index, controller_params
      response.status.should eql 200
    end

    it 'Onboarding request filters index admin_task' do
      allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks).and_return(true)
      allow_any_instance_of(User).to(receive(:user_workspaces).with(:view_all_offboarding_requests).and_return(true))
      get :index, controller_params
      response.status.should eql 200
    end

    it 'should create Offboarding request filters' do
      post :create, construct_params({name: 'check1', visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents], query_hash: [{value: [{id: 6}], condition: 'requester_id', operator: 'is_in', type: 'default'}], order_by: 'created_at', order_type: 'desc'})
      response.status.should eql 200
    end

    it 'should not create Offboarding request filters with invalid params' do
      allow_any_instance_of(User).to receive(:offboarding_user?).and_return(true)
      allow_any_instance_of(User).to(receive(:user_workspaces).with(:view_all_offboarding_requests).and_return(true))
      post :create, construct_params({name: 'check1', message: 'OffboardingRequest', visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents], query_hash: [{condition: 'requester_id', operator: 'is_in', value: ['11'], type: 'default'}]})
      response.status.should eql 400
    end

    it 'should update Offboarding request filters' do
      filter = create_ofb_filter({visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]})
      put :update, construct_params(id: filter.id, name: 'check1123')
      response.status.should eql 200
    end

    it 'should update Offboarding request filters with only me' do
      filter = create_ofb_filter({visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]})
      put :update, construct_params(id: filter.id, visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me])
      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('offboarding_request_filter', 'visibility')).to eq(Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me])
    end

    it 'should destroy Offboarding request filters' do
      filter = create_ofb_filter({visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]})
      delete :destroy, construct_params(id: filter.id)
      response.status.should eql 204
    end

    it 'should not destroy Offboarding request filters default view' do
      allow_any_instance_of(User).to receive(:offboarding_user?).and_return(true)
      allow_any_instance_of(User).to(receive(:user_workspaces).with(:view_all_offboarding_requests).and_return(true))
      delete :destroy, construct_params(id: 'my_open')
      response.status.should eql 403
    end

    it 'should star Offboarding request filters' do
      filter = create_ofb_filter({visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]})
      put :star, construct_params(id: filter.id)
      response.status.should eql 200
    end
  end
end
