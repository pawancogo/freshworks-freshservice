# frozen_string_literal: true

require 'integration_spec_helper'

RSpec.describe 'API Status Page Services', type: :request do
  include UsersHelper
  include GroupHelper
  include RolesHelper
  include WorkspaceHelper

  before_all do
    make_account_current
  end

  let(:headers) { {} }
  let(:primary_ws) { Workspace.primary_workspace }
  let(:group) do
    make_account_current
    create_group(@account, workspace_id: primary_ws.display_id)
  end

  before do
    make_account_current do |_account|
      enable_feature(:status_page)
      enable_feature(:service_awareness)
      enable_feature(:cmdb)
    end

    # Enable multi-workspace mode
    allow(Account.current).to receive(:multi_workspace_mode?).and_return(true)
  end

  after do
    make_account_current do |_account|
      disable_feature(:status_page)
      disable_feature(:service_awareness)
      disable_feature(:cmdb)
    end
  end

  describe 'GET /api/_/status-pages/services' do
    context 'workspace authorization' do
      let(:new_ws) do
        make_account_current
        create_workspaces(
          name: 'Secondary IT Workspace',
          state: Workspace::WORKSPACE_STATE[:active],
          template_type: Workspace::TEMPLATE_TYPE[:it],
          primary: false,
          display_id: Account.current.workspaces.maximum(:display_id).to_i + 1
        )
      end
      let(:test_role) { create_role(privilege_list: %w[manage_status_page_configs]) }
      let(:ws_info) do
        {
          workspace_info: [
            { workspace_id: primary_ws.display_id, observer_of: [], member_of: [group.id], roles: [{ role_id: test_role.id }] }
          ]
        }
      end
      let(:user) { add_test_esm_agent(@account, ws_info) }

      shared_examples 'excludes unauthorized workspace' do
        # Classification: Medium Importance
        # Type: Happy Path
        # Scenario: Unauthorized workspace excluded from query
        # Impact: Ensures scoped access is enforced
        it 'excludes unauthorized workspace from search query and falls back to accessible workspaces', testID: 'TC-61800743' do
          captured_params = nil
          allow(Search::V2::QueryHandler).to receive(:new) do |params|
            captured_params = params
            double(query_results: Search::Utils.wrap_paginate([], 1, 0, 0))
          end

          query_hash = [{ 'value' => [new_ws.display_id], 'condition' => 'workspace_id', 'operator' => 'is_in' }].to_json

          get '/api/_/status-pages/services',
              params: { page: 1, per_page: 30, query_hash: query_hash },
              headers: headers

          expect(response).to have_http_status(:ok)
          expect(response.content_type).to include('application/json')

          freshquery = captured_params[:es_params][:freshquery]
          expect(freshquery).not_to include("workspace_id: #{new_ws.display_id}")
          expect(freshquery).to include("workspace_id: #{primary_ws.display_id}")
        end
      end

      context 'with header-based auth' do
        before do
          headers['Authorization'] = generate_authorization_header(user)
        end

        include_examples 'excludes unauthorized workspace'
      end

      context 'with cookie-based auth' do
        before do
          headers['HTTP_COOKIE'] = generate_cookie(user)
        end

        include_examples 'excludes unauthorized workspace'
      end

      context 'with missing or invalid auth' do
        it 'returns forbidden when no authentication is provided' do
          get '/api/_/status-pages/services',
              params: { page: 1, per_page: 30 },
              headers: headers

          expect(response).to have_http_status(:forbidden)
          expect(response.content_type).to include('application/json')
          json = JSON.parse(response.body)
          expect(json['code']).to eq('access_denied')
        end

        it 'returns forbidden when invalid Authorization header is provided' do
          headers['Authorization'] = 'Bearer invalid_token_12345'

          get '/api/_/status-pages/services',
              params: { page: 1, per_page: 30 },
              headers: headers

          expect(response).to have_http_status(:forbidden)
          expect(response.content_type).to include('application/json')
          json = JSON.parse(response.body)
          expect(json['code']).to eq('access_denied')
        end
      end
    end

    context 'empty workspace services' do
      let(:empty_ws) do
        make_account_current
        create_workspaces(
          name: 'Empty Workspace',
          state: Workspace::WORKSPACE_STATE[:active],
          template_type: Workspace::TEMPLATE_TYPE[:it],
          primary: false,
          display_id: Account.current.workspaces.maximum(:display_id).to_i + 1
        )
      end
      let(:empty_ws_group) do
        create_group(@account, workspace_id: empty_ws.display_id)
      end

      before do
        test_role = create_role(privilege_list: %w[manage_status_page_configs])
        ws_info = {
          workspace_info: [
            { workspace_id: empty_ws.display_id, observer_of: [], member_of: [empty_ws_group.id], roles: [{ role_id: test_role.id }] }
          ]
        }
        user = add_test_esm_agent(@account, ws_info)
        headers['Authorization'] = generate_authorization_header(user)
      end

      it 'returns empty service list when selected workspace has no services', testID: 'TC-61800735' do
        captured_params = nil
        allow(Search::V2::QueryHandler).to receive(:new) do |params|
          captured_params = params
          double(query_results: Search::Utils.wrap_paginate([], 1, 0, 0))
        end

        query_hash = [{ 'value' => [empty_ws.display_id], 'condition' => 'workspace_id', 'operator' => 'is_in' }].to_json

        get '/api/_/status-pages/services',
            params: { page: 1, per_page: 30, query_hash: query_hash },
            headers: headers

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to include('application/json')
        json = JSON.parse(response.body)
        expect(json['services']).to eq([])

        freshquery = captured_params[:es_params][:freshquery]
        expect(freshquery).to include("workspace_id: #{empty_ws.display_id}")
      end
    end

    context 'workspace selection' do
      let(:workspace_a) do
        make_account_current
        create_workspaces(
          name: 'Workspace A',
          state: Workspace::WORKSPACE_STATE[:active],
          template_type: Workspace::TEMPLATE_TYPE[:it],
          primary: false,
          display_id: Account.current.workspaces.maximum(:display_id).to_i + 1
        )
      end

      let(:workspace_b) do
        make_account_current
        create_workspaces(
          name: 'Workspace B',
          state: Workspace::WORKSPACE_STATE[:active],
          template_type: Workspace::TEMPLATE_TYPE[:it],
          primary: false,
          display_id: Account.current.workspaces.maximum(:display_id).to_i + 1
        )
      end

      let(:group_a) { create_group(@account, workspace_id: workspace_a.display_id) }
      let(:group_b) { create_group(@account, workspace_id: workspace_b.display_id) }

      before do
        test_role = create_role(privilege_list: %w[manage_status_page_configs])
        ws_info = {
          workspace_info: [
            { workspace_id: workspace_a.display_id, observer_of: [], member_of: [group_a.id], roles: [{ role_id: test_role.id }] },
            { workspace_id: workspace_b.display_id, observer_of: [], member_of: [group_b.id], roles: [{ role_id: test_role.id }] }
          ]
        }
        user = add_test_esm_agent(@account, ws_info)
        headers['Authorization'] = generate_authorization_header(user)
      end

      it 'updates services list based on workspace selection', testID: 'TC-61800733' do
        captured_queries = []

        allow(Search::V2::QueryHandler).to receive(:new) do |params|
          captured_queries << params[:es_params][:freshquery]
          double(query_results: Search::Utils.wrap_paginate([], 1, 0, 0))
        end

        # First request - filter by workspace_a
        query_hash_a = [{ 'value' => [workspace_a.display_id], 'condition' => 'workspace_id', 'operator' => 'is_in' }].to_json

        get '/api/_/status-pages/services',
            params: { page: 1, per_page: 30, query_hash: query_hash_a },
            headers: headers

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to include('application/json')

        # Second request - filter by workspace_b
        query_hash_b = [{ 'value' => [workspace_b.display_id], 'condition' => 'workspace_id', 'operator' => 'is_in' }].to_json

        get '/api/_/status-pages/services',
            params: { page: 1, per_page: 30, query_hash: query_hash_b },
            headers: headers

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to include('application/json')

        # Verify that the search query changed based on workspace selection
        expect(captured_queries.length).to eq(2)
        expect(captured_queries[0]).to include("workspace_id: #{workspace_a.display_id}")
        expect(captured_queries[0]).not_to include("workspace_id: #{workspace_b.display_id}")
        expect(captured_queries[1]).to include("workspace_id: #{workspace_b.display_id}")
        expect(captured_queries[1]).not_to include("workspace_id: #{workspace_a.display_id}")
      end
    end
  end
end
