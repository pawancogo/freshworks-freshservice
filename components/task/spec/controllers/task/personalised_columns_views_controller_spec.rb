# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Task::PersonalisedColumnViewsController, type: :controller, v2_controller: true do
  routes { Task::Engine.routes }
  include ControllerTestHelper
  before { setup }

  describe '#show' do
    before(:each) do
      stub_private_api
    end

    after(:each) do
      stub_public_api
    end

    it 'should fetch default task headers' do
      get :show, controller_params
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expected_header_columns = Task::ApiTasksContants::TABLE_UI_COLUMNS.map { |x| x[:name].to_s } + Task::ApiTasksContants::WORKLOAD_TABLE_UI_COLUMNS.map { |x| x[:name].to_s }
      expect(JSON.parse(response.body)['headers'].map { |x| x['name'] } ).to eq(expected_header_columns)
    end

    it 'should fetch workload columns when workload enabled' do
      allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
      get :show, controller_params
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expected_header_columns = Task::ApiTasksContants::TABLE_UI_COLUMNS.map { |x| x[:name].to_s } + Task::ApiTasksContants::WORKLOAD_TABLE_UI_COLUMNS.map { |x| x[:name].to_s }
      expect(JSON.parse(response.body)['headers'].map { |x| x['name'] } ).to eq(expected_header_columns)
    end

    it 'should load workspace field in ESM enabled account' do
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      get :show, controller_params(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expected_header_columns = Task::ApiTasksContants::TABLE_UI_COLUMNS.map { |x| x[:name].to_s }
      expected_header_columns += Task::ApiTasksContants::WORKLOAD_TABLE_UI_COLUMNS.map { |x| x[:name].to_s }
      expected_header_columns += Task::ApiTasksContants::WORKSPACE_UI_COLUMNS.map { |x| x[:name].to_s }
      expect(JSON.parse(response.body)['headers'].map { |x| x['name'] } ).to eq(expected_header_columns)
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
      post :save, construct_params( { columns: { title: 1 , display_id: 2, test_field: 3 } } )
      assert_response 400
    end

    it 'should save task personalised columns' do
      request_params = {columns: {title: 1, assigned_to: 2, status: 3 } }
      post :save, construct_params(request_params)
      assert_response 200
      expect(User.current.send(:task_personalised_columns_view).first.data_set.deep_symbolize_keys).to eq(request_params)
    end

    it 'should able to save task personalised columns with all fields' do
      request_params = {columns: {title: 1, display_id: 1, assigned_to: 2, status: 3, due_date: 4, created_at: 5, parent_id: 7, planned_start_date: 8, planned_end_date: 9, planned_effort: 10, workspace_id: 11 } }
      post :save, construct_params(request_params)
      assert_response 200
      expect(User.current.send(:task_personalised_columns_view).first.data_set.deep_symbolize_keys).to eq(request_params)
    end
  end

  describe '#save with frozen columns' do
    before(:each) do
      stub_private_api
    end

    after(:each) do
      stub_public_api
    end

    it 'should save task personalised columns along with frozen columns' do
      request_params = { columns: {title: 1, assigned_to: 2 }, frozen_columns: %w(title assigned_to) }
      post :save, construct_params(request_params)
      assert_response 200
      expected_frozen_cols = JSON.parse(response.body)['headers'].select { |x| x['frozen'].eql?(true) }.map { |x| x['name'] }
      expect(request_params[:frozen_columns]).to eq(expected_frozen_cols)
    end
  end
end
