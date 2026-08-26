# frozen_string_literal: true

require 'spec_helper'

module PostIncidentReport
  RSpec.describe PersonalisedColumnsViewsController, type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    include ControllerTestHelper
    before do
      setup
    end

    describe '#show' do
      before(:each) do
        stub_private_api
      end

      after(:each) do
        stub_public_api
      end

      it 'should fetch default pir headers' do
        get :show, controller_params
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expected_header_columns = Ticket::PostIncidentReport::TableViewConstants::TABLE_UI_COLUMNS.map { |x| x[:name].to_s }
        expect(JSON.parse(response.body)['headers'].map { |x| x['name'] } ).to eq(expected_header_columns)
      end

      it 'should load workspace field in ESM enabled account' do
        allow(Workspace).to(receive(:multi_workspace_mode?).and_return(true))
        get :show, controller_params
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expected_header_columns = Ticket::PostIncidentReport::TableViewConstants::TABLE_UI_COLUMNS.map { |x| x[:name].to_s } + Ticket::PostIncidentReport::TableViewConstants::WORKSPACE_UI_COLUMNS.map { |x| x[:name].to_s }
        expect(JSON.parse(response.body)['headers'].map { |x| x['name'] } ).to eq(expected_header_columns)
      end

      it 'should load approval_status field when ITOM PIR approvals are enabled' do
        get :show, controller_params
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }  # Verify approval_status column is included
        response_headers = JSON.parse(response.body)['headers']
        approval_column = response_headers.find { |h| h['name'] == 'approval_status' }
        expect(approval_column).to be_present
        expect(approval_column['position']).to eq(5) # Should be at position 5 after state

        # Verify other columns have adjusted positions
        updated_by_column = response_headers.find { |h| h['name'] == 'updated_by' }
        expect(updated_by_column['position']).to eq(6) # Should be shifted from 5 to 6
      end

      it 'should load both approval_status and workspace fields when both features are enabled' do
        allow(Workspace).to(receive(:multi_workspace_mode?).and_return(true))
        get :show, controller_params
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }

        response_headers = JSON.parse(response.body)['headers']

        # Verify approval_status column is included at position 5
        approval_column = response_headers.find { |h| h['name'] == 'approval_status' }
        expect(approval_column).to be_present
        expect(approval_column['position']).to eq(5)

        # Verify workspace column is included at the end
        workspace_column = response_headers.find { |h| h['name'] == 'workspace_id' }
        expect(workspace_column).to be_present
        max_position = response_headers.map { |h| h['position'] }.max
        expect(workspace_column['position']).to eq(max_position)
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

      it 'should save pir personalised columns' do
        request_params = {columns: {subject: 1, state: 2, updated_by: 3 } }
        post :save, construct_params(request_params)
        assert_response 200
        expect(User.current.send(:post_incident_report_personalised_columns_view).first.data_set.deep_symbolize_keys).to eq(request_params)
      end

      it 'should able to save pir personalised columns with all fields' do
        request_params = {columns: {subject: 1, display_id: 1, ticket_id: 2, state: 3, updated_by: 4, impacted_services: 5, created_at: 6, workspace_id: 7 } }
        post :save, construct_params(request_params)
        assert_response 200
        expect(User.current.send(:post_incident_report_personalised_columns_view).first.data_set.deep_symbolize_keys).to eq(request_params)
      end

      it 'should allow saving approval_status when ITOM PIR approvals are enabled' do
        request_params = {columns: {subject: 1, state: 2, approval_status: 3, updated_by: 4 } }
        post :save, construct_params(request_params)
        assert_response 200
        expect(User.current.send(:post_incident_report_personalised_columns_view).first.data_set.deep_symbolize_keys).to eq(request_params)
      end
    end

    describe '#save with frozen columns' do
      before(:each) do
        stub_private_api
      end

      after(:each) do
        stub_public_api
      end

      it 'should save pir personalised columns along with frozen columns' do
        request_params = { columns: {subject: 1, updated_by: 2 }, frozen_columns: %w(subject updated_by) }
        post :save, construct_params(request_params)
        assert_response 200
        expected_frozen_cols = JSON.parse(response.body)['headers'].select { |x| x['frozen'].eql?(true) }.map { |x| x['name'] }
        expect(request_params[:frozen_columns]).to eq(expected_frozen_cols)
      end
    end
  end
end
