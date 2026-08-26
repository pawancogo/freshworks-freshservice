# frozen_string_literal: true
module Onboarding
	RSpec.describe RequestFiltersController, type: :controller, v2_controller: true do
	   routes { Onboarding::Engine.routes }
     include WorkspaceHelper
     include TestCaseMethods

     before { setup }

	  def setup
	    super
	    @account.reload
	    @agent.make_current
	  end

    before(:each) do
      @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
    end

    def wrap_cname(params)
      { request_filter_controller: params }
    end

    def create_onb_filter(args)
      visibility = {visibility: (args[:visibility] || Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents])}
      params = {filter_name: Faker::Name.name}.merge(args.symbolize_keys!)
      wf_filter = Onboarding::Filters::CustomRequestFilter.deserialize_from_params(params)
      wf_filter.visibility = visibility
      wf_filter.model_class_name = 'OnboardingRequest'
      wf_filter.save
      wf_filter
    end

    it 'Onboarding Request Filters show' do

      allow_any_instance_of(Account).to receive(:onboarding_activity_center?).and_return(true)
      allow_any_instance_of(User).to receive(:onboarding_user?).and_return(true)
      allow_any_instance_of(User).to(receive(:user_workspaces).with(:view_all_onboarding_requests).and_return(true))
      params = {
            id: 'my_open',
            query_hash: [{condition: 'requester_id', operator: 'is_in', value: ['11'], type: 'default'}]
            }
      get :show, construct_params(params)
      response.status.should eql 200
    end

    it 'Onboarding Request Filters status 404' do
      allow_any_instance_of(User).to receive(:onboarding_user?).and_return(true)
      allow_any_instance_of(User).to(receive(:user_workspaces).with(:view_all_onboarding_requests).and_return(true))
      params = {
            id: 0,
            query_hash: [{condition: 'requester_id', operator: 'is_in', value: ['11'], type: 'default'}]
            }
      get :show, construct_params(params)
      response.status.should eql 404
    end

    it 'Onboarding Request Filters show no privilege all filter' do
      allow_any_instance_of(Account).to receive(:onboarding_activity_center?).and_return(true)
      allow_any_instance_of(User).to receive(:onboarding_user?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks).and_return(false)
      allow_any_instance_of(User).to(receive(:user_workspaces).with(:view_all_onboarding_requests).and_return(false))
      params = {
            id: 'my_open',
            query_hash: [{condition: 'requester_id', operator: 'is_in', value: ['11'], type: 'default'}]
            }
      get :show, construct_params(params)
      response.status.should eql 200
    end

    it 'Onboarding Request Filters show no admin privilege all filter' do
      allow_any_instance_of(Account).to receive(:onboarding_activity_center?).and_return(true)
      allow_any_instance_of(User).to receive(:onboarding_user?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks).and_return(true)
      allow_any_instance_of(User).to(receive(:user_workspaces).with(:view_all_onboarding_requests).and_return(true))
      params = {
            id: 'my_open',
            query_hash: [{condition: 'requester_id', operator: 'is_in', value: ['11'], type: 'default'}]
            }
      get :show, construct_params(params)
      response.status.should eql 200
    end

    it 'Onboarding request filters index admin_task' do
      allow_any_instance_of(User).to receive(:admin_task?).and_return(true)
      allow_any_instance_of(User).to(receive(:user_workspaces).with(:view_all_onboarding_requests).and_return(true))
      get :index, controller_params
      response.status.should eql 200
    end

    it 'Onboarding request filters index' do
      allow_any_instance_of(User).to receive(:onboarding_user?).and_return(true)
      allow_any_instance_of(User).to(receive(:user_workspaces).with(:view_all_onboarding_requests).and_return(true))
      get :index, controller_params
      response.status.should eql 200
    end

    it 'should create Onboarding request filters' do
      post :create, construct_params({name: 'check1', visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents], query_hash: [{value: [{id: 6}], condition: 'requester_id', operator: 'is_in', type: 'default'}], order_by: 'created_at', order_type: 'desc'})
      response.status.should eql 200
    end

    it 'should not create onboarding request filters with invalid params' do
      allow_any_instance_of(User).to receive(:onboarding_user?).and_return(true)
      allow_any_instance_of(User).to(receive(:user_workspaces).with(:view_all_onboarding_requests).and_return(true))
      post :create, construct_params({name: 'check1', message: 'OnboardingRequest', visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents], query_hash: [{condition: 'requester_id', operator: 'is_in', value: ['11'], type: 'default'}]})
      response.status.should eql 400
    end

    it 'should update Onboarding request filters' do
      filter = create_onb_filter({visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]})
      put :update, construct_params(id: filter.id, name: 'check1123')
      response.status.should eql 200
    end

    it 'should destroy Onboarding request filters' do
      filter = create_onb_filter({visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]})
      delete :destroy, construct_params(id: filter.id)
      response.status.should eql 204
    end

    it 'should not destroy Onboarding request filters for not having privilege' do
      allow_any_instance_of(User).to receive(:onboarding_user?).and_return(true)
      allow_any_instance_of(User).to(receive(:user_workspaces).with(:view_all_onboarding_requests).and_return(true))
      delete :destroy, construct_params(id: 'my_open')
      response.status.should eql 403
    end

    it 'should star Onboarding request filters' do
      filter = create_onb_filter({visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]})
      put :star, construct_params(id: filter.id)
      response.status.should eql 200
    end

    it 'should star Onboarding request filters admin privilege' do
      allow_any_instance_of(User).to receive(:admin_task?).and_return(true)
      filter = create_onb_filter({visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]})
      expect_any_instance_of(Onboarding::RequestFiltersController).to receive(:check_visibility).and_call_original
      put :star, construct_params(id: filter.id)
      response.status.should eql 200
    end

    it 'should not be able to star Onboarding request filters without privilege' do
      allow_any_instance_of(User).to receive(:onboarding_user?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks).and_return(false)
      filter = create_onb_filter({visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]})
      expect_any_instance_of(Onboarding::RequestFiltersController).to receive(:check_visibility).and_call_original
      put :star, construct_params(id: filter.id)
      response.status.should eql 403
    end
  end
end
