# frozen_string_literal: true
require 'spec_helper'
module Freshrelease
  RSpec.describe SettingsController, type: :controller, v2_controller: true do
    include FreshreleaseConfig
    include UsersTestHelper
    include ControllerTestHelper
    include TicketHelper
    include Cmdb::ProductHelper
    include Cmdb::CmdbTestHelper

    before do
      setup
      login_admin
      @account.add_feature(:freshrelease) unless @account.features_included?(:freshrelease)
      response = double
      allow(response).to receive(:code).and_return(200)
      allow(response).to receive(:body).and_return({ freshrelease_account_domain: 'test.padayappa.in' }.to_json)
      allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_return(response)
      allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({ text: { freshrelease_account_domain: 'test.padayappa.in' }.to_json, content_type: 'application/json', status: 200 })
      params = { :email => @agent.email, :subdomain => 'test.freshrelease.com', :plan => 'forrest', :product_full_domain => 'test.freshrelease.com', 'setting' => ({ pod_info: nil }) }
      post(:signup_account, construct_params(params))
    end

    [-1, nil].each do |val|

      it 'freshrelease signup account' do
        begin
          BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
          params = { :email => @agent.email, :subdomain => 'test.freshrelease.com', :plan => 'forrest', :product_full_domain => 'test.freshrelease.com', 'setting' => ({ pod_info: nil }) }
          response = double
          allow(response).to receive(:code).and_return(200)
          allow(response).to receive(:body).and_return({ freshrelease_account_domain: 'test.padayappa.in' }.to_json)
          allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_return(response)
          allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({ text: { freshrelease_account_domain: 'test.padayappa.in' }.to_json, content_type: 'application/json', status: 200 })
          post(:signup_account, params: construct_params(params)[:params])
          assert_response(200)
        ensure

        end
      end
      it 'freshrelease link account failed' do
        begin
          BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
          response = double
          allow(response).to receive(:code).and_return(422)
          allow(response).to receive(:body).and_return({ success:false, errors: { account_full_domain: ['has already been taken'] } }.to_json)
          allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_return(response)
          allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({ text: { success:false, errors: { account_full_domain: ['has already been taken'] } }.to_json, content_type: 'application/json', status: 422 })
          params = { :email => @agent.email, :subdomain => 'test.freshrelease.com',  :plan => 'forrest', :product_full_domain => 'test.freshrelease.com', 'setting' => ({ pod_info: nil }) }
          post(:link_account, params: construct_params(params)[:params])
          assert_includes(response.body, 'has already been taken')
          assert_response(422)
        ensure

        end
      end
      it 'freshrelease fetch projects' do
        begin
          BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
          response = double
          allow(response).to receive(:code).and_return(200)
          allow(response).to receive(:body).and_return({ projects: [{ name: 'Build a Social Network', key: 'BSN' }]}.to_json)
          allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_return(response)
          allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({ text: { projects: [{ name: 'Build a Social Network', key: 'BSN' }]}.to_json, content_type: 'application/json', status: 200 })
          get(:fetch_projects, params: construct_params({ placeholder: ({ projectId: 'BSN' }), version: 'private', format: 'json' })[:params])
          assert_response(200)
          assert_includes(response.body, 'projects')
        ensure

        end
      end
      it 'freshrelease unlink account' do
        begin
          BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
          response = double
          allow(response).to receive(:code).and_return(200)
          allow(response).to receive(:body).and_return({ message: 'Unlinked successfully'  }.to_json)
          allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_return(response)
          allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({ text: { success: true }.to_json, content_type: 'application/json', status: 200 })
          params = { :subdomain => 'test.freshrelease.com', 'setting' => ({ pod_info: nil }), :email => @agent.email, :plan => 'forrest', :product_full_domain => 'test.freshrelease.com' }
          post(:unlink_account, params: construct_params(params)[:params])
          assert_includes(response.body, 'Unlinked successfully')
        ensure

        end
      end
      # it 'freshrelease add agents with email', focus: true do
      #   begin
      #     BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
      #     response = double
      #     allow(response).to receive(:code).and_return(200)
      #     allow(response).to receive(:body).and_return({ message: 'agents added'  }.to_json)
      #     allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_return(response)
      #     allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({ text: { success: true }.to_json, content_type: 'application/json', status: 200 })
      #     post(:process_models, params: { 'data' => { 'id' => 3, 'email' => 'admin@freshbugs.com', 'name' => 'Admin freshbugs' }, 'model' => 'agents', 'operation' => 'add', 'version' => 'private', 'format' => 'json', 'controller' => 'freshrelease/settings', 'action' => 'process_models', 'setting' => ({ 'data' => ([{ 'id' => 3, 'email' => 'admin@freshbugs.com', 'name' => 'Admin freshbugs' }]), 'model' => 'agents', 'operation' => 'add' }) })
      #     assert_includes(response.body, 'agents added')
      #     assert_response(200)
      #   ensure
      #   end
      # end
      it 'freshrelease add agents' do
        begin
          BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
          payload = { 'model' => 'projects', 'operation' => 'add', 'data' => ([{ 'key' => 'BSN', 'name' => 'Build a Social Network' }]), 'version' => 'private', 'format' => 'json', 'controller' => 'freshrelease/settings', 'action' => 'process_models', 'setting' => ({ 'model' => 'projects', 'operation' => 'add', 'data' => ([{ 'key' => 'BSN', 'name' => 'Build a Social Network' }]) }) }
          post :process_models, params: construct_params(payload)[:params]
          assert_response(200)
        ensure

        end
      end
      it 'freshrelease suggest issues' do
        begin
          BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
          response = double
          allow(response).to receive(:code).and_return(200)
          allow(response).to receive(:body).and_return({ success: true }.to_json)
          allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_return(response)
          allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({ text: { success: true }.to_json, content_type: 'application/json', status: 200 })
          post(:suggest_issues, params: { placeholder: ({ projectId: 'BSN', query: 'test', page: 1, limit: 30 }), _: '1571651452419', version: 'private', format: 'json' })
          assert_includes(response.body, 'true')
          assert_response(200)
        ensure

        end
      end
      it 'freshrelease fetch issue types' do
        begin
          BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
          response_hash = { issue_types: [{  id: 1312, name: 'bug', label: 'Bug' }, { id: 1310, name: 'epic', label: 'Epic' }, { id: 1314, name: 'sub_task', label: 'Sub-task' }, { id: 1313, name: 'task', label: 'Task' }, { id: 1311, name: 'user_story', label: 'User Story' }]}.to_json
          response = double
          allow(response).to receive(:code).and_return(200)
          allow(response).to receive(:body).and_return(response_hash)
          allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_return(response)
          allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({ text: response_hash, content_type: 'application/json', status: 200 })
          get :fetch_issue_types, params: construct_params({ placeholder: ({ projectId: 'BSN' }), version: 'private', format: 'json' })[:params]
          assert_includes(response.body, 'issue_types')
          assert_response(200)
        ensure

        end
      end

      it 'freshrelease suggest assignees' do
        begin
          BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
          response_hash = { users: [{ id: 1094, name: 'Admin', email: 'prathees+admin_freshbugs_com@freshdesk.com', avatar_url: nil }], meta: { total: 1, total_pages: 1, page: 1 }}.to_json
          response = double
          allow(response).to receive(:code).and_return(200)
          allow(response).to receive(:body).and_return(response_hash)
          allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_return(response)
          allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({ text: response_hash, content_type: 'application/json', status: 200 })
          get :suggest_assignees, params: construct_params({ placeholder: ({ projectId: 'BSN', query: 'admin' }), _: '1571652083115', version: 'private', format: 'json' })[:params]
          assert_includes(response.body, 'users')
          assert_response(200)
        ensure

        end
      end
      it 'freshrelease create issue' do
        begin
          BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
          response = double
          allow(response).to receive(:code).and_return(200)
          response_hash = { issue: { id: 34749, key: 'BSN-29', title: 'freshrelease_test', name: 'freshrelease_test', issue_type_id: 1312, status_id: 751, priority_id: 1087, owner_id: 1094, parent_id: nil, sub_project_id: nil, due_by: nil, position: 29, sprint_id: nil, release_id: nil, story_points: nil, reporter_id: 1094, created_at: '2019-10-21T10:06:45.000Z', eta_flag: 0, description: '', epic_id: nil, development: nil, resolved: false, updated_at: '2019-10-21T10:06:45.000Z', resolved_at: nil, started_at: nil, deleted: false, issue_type: 'Bug', status: 'Open', priority: 'Medium', status_category: 'Yet to start', transition_ids: [2815] }}.to_json
          allow(response).to receive(:body).and_return(response_hash)
          allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_return(response)
          allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({ text: response_hash, content_type: 'application/json', status: 200 })
          ticket = create_ticket(requester_id: User.current.id, responder_id: @agent.id)
          payload = { remote_resource_id: ticket.display_id, remote_resource_type: 'Incident', meta: ({ subject: 'freshrelease' }), placeholder: ({ projectId: 'BSN', resourceId: ticket.display_id, resourceType: 'Incident' }), issue: ({ project_id: 'BSN', title: 'freshrelease_test', issue_type_id: '1312', reporter_id: '1094', owner_id: '1094', authenticity_token: 'yb69IZ5J1+sKsCYAIui4O+AmqVIRhzEHSdfOz0fR5hy0YrWZCG0yoIrM0BKeG2pOntuNBYGeC6bXfV+7S3iE5g==' }), version: 'private', format: 'json', setting: ({ remote_resource_id: ticket.display_id, remote_resource_type: 'Incident', meta: ({ subject: 'freshrelease' }), placeholder: ({ projectId: 'BSN', resourceId: ticket.display_id, resourceType: 'Incident' }), issue: ({ project_id: 'BSN', title: 'freshrelease_test', issue_type_id: '1312', reporter_id: '1094', owner_id: '1094', authenticity_token: 'yb69IZ5J1+sKsCYAIui4O+AmqVIRhzEHSdfOz0fR5hy0YrWZCG0yoIrM0BKeG2pOntuNBYGeC6bXfV+7S3iE5g==' }) }) }
          post :create_issue, params: construct_params(payload)[:params]
          assert_includes(response.body, 'issue')
          assert_response(200)
        ensure

        end
      end
      it 'freshrelease create issue without access' do
        begin
          BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
          response = double
          allow(response).to receive(:code).and_return(403)
          response_hash = { issue: { id: 34749, key: 'BSN-29', title: 'freshrelease_test', name: 'freshrelease_test', issue_type_id: 1312, status_id: 751, priority_id: 1087, owner_id: 1094, parent_id: nil, sub_project_id: nil, due_by: nil, position: 29, sprint_id: nil, release_id: nil, story_points: nil, reporter_id: 1094, created_at: '2019-10-21T10:06:45.000Z', eta_flag: 0, description: '', epic_id: nil, development: nil, resolved: false, updated_at: '2019-10-21T10:06:45.000Z', resolved_at: nil, started_at: nil, deleted: false, issue_type: 'Bug', status: 'Open', priority: 'Medium', status_category: 'Yet to start', transition_ids: [2815] }}.to_json
          allow(response).to receive(:body).and_return(response_hash)
          allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_return(response)
          allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({ text: response_hash, content_type: 'application/json', status: 403 })
          allow_any_instance_of(Account).to receive(:installed_app_data).and_return(Integrations::InstalledApplication.new(configs: ({ inputs: ({ domain: 'test1.padayappa.in' }), agents: ([]), projects: ([]) })))
          ticket_id = (Account.current.tickets.permissible(User.current).last.id + 1)
          payload = { remote_resource_id: ticket_id, remote_resource_type: 'Incident', meta: ({ subject: 'freshrelease' }), placeholder: ({ projectId: 'BSN', resourceId: ticket_id, resourceType: 'Incident' }), issue: ({ project_id: 'BSN', title: 'freshrelease_test', issue_type_id: '1312', reporter_id: '1094', owner_id: '1094', authenticity_token: 'yb69IZ5J1+sKsCYAIui4O+AmqVIRhzEHSdfOz0fR5hy0YrWZCG0yoIrM0BKeG2pOntuNBYGeC6bXfV+7S3iE5g==' }), version: 'private', format: 'json', setting: ({ remote_resource_id: ticket_id, remote_resource_type: 'Incident', meta: ({ subject: 'freshrelease' }), placeholder: ({ projectId: 'BSN', resourceId: ticket_id, resourceType: 'Incident' }), issue: ({ project_id: 'BSN', title: 'freshrelease_test', issue_type_id: '1312', reporter_id: '1094', owner_id: '1094', authenticity_token: 'yb69IZ5J1+sKsCYAIui4O+AmqVIRhzEHSdfOz0fR5hy0YrWZCG0yoIrM0BKeG2pOntuNBYGeC6bXfV+7S3iE5g==' }) }) }
          post :create_issue, params: construct_params(payload)[:params]
          assert_response(403)
        ensure

        end
      end
      it 'freshrelease create issue with asset' do
        response = double
        allow(response).to receive(:code).and_return(200)
        response_hash = { issue: { id: 34749, key: 'BSN-29', title: 'freshrelease_test', name: 'freshrelease_test', issue_type_id: 1312, status_id: 751, priority_id: 1087, owner_id: 1094, parent_id: nil, sub_project_id: nil, due_by: nil, position: 29, sprint_id: nil, release_id: nil, story_points: nil, reporter_id: 1094, created_at: '2019-10-21T10:06:45.000Z', eta_flag: 0, description: '', epic_id: nil, development: nil, resolved: false, updated_at: '2019-10-21T10:06:45.000Z', resolved_at: nil, started_at: nil, deleted: false, issue_type: 'Bug', status: 'Open', priority: 'Medium', status_category: 'Yet to start', transition_ids: [2815] }}.to_json
        allow(response).to receive(:body).and_return(response_hash)
        allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_return(response)
        allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({ text: response_hash, content_type: 'application/json', status: 200 })
        asset = create_config_item(user_id: @agent.id)
        payload = { remote_resource_id: asset.display_id, remote_resource_type: 'Asset', meta: ({ subject: 'freshrelease' }), placeholder: ({ projectId: 'BSN', resourceId: asset.display_id, resourceType: 'Asset' }), issue: ({ project_id: 'BSN', title: 'freshrelease_test', issue_type_id: '1312', reporter_id: '1094', owner_id: '1094', authenticity_token: 'yb69IZ5J1+sKsCYAIui4O+AmqVIRhzEHSdfOz0fR5hy0YrWZCG0yoIrM0BKeG2pOntuNBYGeC6bXfV+7S3iE5g==' }), version: 'private', format: 'json', setting: ({ remote_resource_id: asset.display_id, remote_resource_type: 'Asset', meta: ({ subject: 'freshrelease' }), placeholder: ({ projectId: 'BSN', resourceId: asset.display_id, resourceType: 'Asset' }), issue: ({ project_id: 'BSN', title: 'freshrelease_test', issue_type_id: '1312', reporter_id: '1094', owner_id: '1094', authenticity_token: 'yb69IZ5J1+sKsCYAIui4O+AmqVIRhzEHSdfOz0fR5hy0YrWZCG0yoIrM0BKeG2pOntuNBYGeC6bXfV+7S3iE5g==' }) }) }
        post :create_issue, params: construct_params(payload)[:params]
        assert_response(200)
      end

      it 'freshrelease linked issues' do
        begin
          BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
          response = double
          allow(response).to receive(:code).and_return(200)
          response_hash = { issue: { id: 34749, key: 'BSN-29', title: 'freshrelease_test', name: 'freshrelease_test', issue_type_id: 1312, status_id: 751, priority_id: 1087, owner_id: 1094, parent_id: nil, sub_project_id: nil, due_by: nil, position: 29, sprint_id: nil, release_id: nil, story_points: nil, reporter_id: 1094, created_at: '2019-10-21T10:06:45.000Z', eta_flag: 0, description: '', epic_id: nil, development: nil, resolved: false, updated_at: '2019-10-21T10:06:45.000Z', resolved_at: nil, started_at: nil, deleted: false, issue_type: 'Bug', status: 'Open', priority: 'Medium', status_category: 'Yet to start', transition_ids: [2815] }}.to_json
          allow(response).to receive(:body).and_return(response_hash)
          allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_return(response)
          allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({ text: response_hash, content_type: 'application/json', status: 200 })
          ticket = create_ticket(requester_id: User.current.id, responder_id: @agent.id)
          payload = { 'placeholder' => ({ 'resourceId' => ticket.display_id, 'resourceType' => 'Incident' }), 'version' => 'private', 'format' => 'json' }
          post  :linked_issues, params: construct_params(payload)[:params]
          assert_includes(response.body, 'issue')
          assert_response(200)
          validate_permission_test_cases = [
            { placeholder: {'resourceId' => ticket.display_id}, expected_status: 403},
            { placeholder: { 'resourceType' => 'InvalidType' }, expected_status: 403 },
            { placeholder: { 'resourceType' => 'Incident', 'resourceId' => nil },  expected_status: 403 }
          ]

          validate_permission_test_cases.each do |test_case|
            payload['placeholder'] = test_case[:placeholder]
            allow(response).to receive(:status).and_return(test_case[:expected_status])
            post :linked_issues, params: construct_params(payload)[:params]
            expect(response.status).to eq(test_case[:expected_status])
          end
        ensure
        end
      end

      it 'freshrelease projects retrieve' do
        payload = { 'model' => 'projects', 'operation' => 'add', 'data' => ([{ 'key' => 'BSN', 'name' => 'Build a Social Network' }]), 'version' => 'private', 'format' => 'json', 'controller' => 'freshrelease/settings', 'action' => 'process_models', 'setting' => ({ 'model' => 'projects', 'operation' => 'add', 'data' => ([{ 'key' => 'BSN', 'name' => 'Build a Social Network' }]) }) }
        post :process_models, params: construct_params(payload)[:params]
        payload = { 'model' => 'projects', 'operation' => 'retrieve', 'version' => 'private', 'format' => 'json', 'controller' => 'freshrelease/settings', 'action' => 'process_models', 'setting' => ({ 'model' => 'projects', 'operation' => 'retrieve' }) }
        post :process_models, params: construct_params(payload)[:params]
        assert_response(200)
        assert_includes(response.body, 'key')
      end
      it 'freshrelease add projects' do
        payload = { 'model' => 'projects', 'operation' => 'add', 'data' => ([{ 'key' => 'BSN', 'name' => 'Build a Social Network' }]), 'version' => 'private', 'format' => 'json', 'controller' => 'freshrelease/settings', 'action' => 'process_models', 'setting' => ({ 'model' => 'projects', 'operation' => 'add', 'data' => ([{ 'key' => 'BSN', 'name' => 'Build a Social Network' }]) }) }
        post :process_models, params: construct_params(payload)[:params]
        assert_includes(response.body, 'projects added')
        assert_response(200)
      end
      it 'freshrelease remove projects' do
        payload = { 'model' => 'projects', 'operation' => 'add', 'data' => ([{ 'key' => 'BSN', 'name' => 'Build a Social Network' }]), 'version' => 'private', 'format' => 'json', 'controller' => 'freshrelease/settings', 'action' => 'process_models', 'setting' => ({ 'model' => 'projects', 'operation' => 'add', 'data' => ([{ 'key' => 'BSN', 'name' => 'Build a Social Network' }]) }) }
        post :process_models, params: construct_params(payload)[:params]
        payload = { 'key' => 'key', 'query' => 'BSN', 'model' => 'projects', 'operation' => 'remove', 'version' => 'private', 'format' => 'json', 'controller' => 'freshrelease/settings', 'action' => 'process_models', 'setting' => ({ 'key' => 'key', 'query' => 'BSN', 'model' => 'projects', 'operation' => 'remove' }) }
        post :process_models, params: construct_params(payload)[:params]
        assert_includes(response.body, 'projects removed')
        assert_response(200)
      end
      it 'freshrelease fetch issue' do
        begin
          BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
          response_data = { issue: { id: 34749, key: 'BSN-29', title: 'freshrelease_test', name: 'freshrelease_test', issue_type_id: 1312, status_id: 751, priority_id: 1087, owner_id: 1094, parent_id: nil, sub_project_id: nil, due_by: nil, position: 29, sprint_id: nil, release_id: nil, story_points: nil, reporter_id: 1094, created_at: '2019-10-21T10:06:45.000Z', eta_flag: 0, description: '', epic_id: nil, development: nil, resolved: false, updated_at: '2019-10-21T10:06:45.000Z', resolved_at: nil, started_at: nil, deleted: false, issue_type: 'Bug', status: 'Open', priority: 'Medium', status_category: 'Yet to start', transition_ids: [2815] }}.to_json
          response = double
          allow(response).to receive(:code).and_return(200)
          allow(response).to receive(:body).and_return(response_data)
          allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_return(response)
          allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({ text: response_data, content_type: 'application/json', status: 200 })
          payload = { 'placeholder' => ({ 'issueId' => 'BSN-29', 'projectId' => 'BSN' }), 'version' => 'private', 'format' => 'json', 'controller' => 'freshrelease/settings', 'action' => 'fetch_issue' }
          post :fetch_issue, params: construct_params(payload)[:params]
          assert_includes(response.body, 'issue')
          assert_response(200)
        ensure

        end
      end
      it 'freshrelease unlink account' do
        BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
        allow(response).to receive(:code).and_return(200)
        allow(response).to receive(:body).and_return({ success: true }.to_json)
        allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_return(response)
        allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({ text: { success: true }.to_json, content_type: 'application/json', status: 200 })
        payload = { 'version' => 'private', 'format' => 'json', 'controller' => 'freshrelease/settings', 'action' => 'unlink_account', 'setting' => ({}) }
        post :unlink_account, params: construct_params(payload)[:params]
        assert_includes(response.body, 'true')
        assert_response(200)
      end
      it 'freshrelease unlink account without setting param' do
        BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
        allow(response).to receive(:code).and_return(200)
        allow(response).to receive(:body).and_return({ success: true }.to_json)
        allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_return(response)
        allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({ text: { success: true }.to_json, content_type: 'application/json', status: 200 })
        payload = { 'version' => 'private', 'format' => 'json', 'controller' => 'freshrelease/settings', 'action' => 'unlink_account' }
        post :unlink_account, params: construct_params(payload)[:params].reject { |k, _v| %w[controller action].include? k }
        assert_includes(response.body, 'true')
        assert_response(200)
      end
      it 'freshrelease event notification with empty params' do
        BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
        notification_payload = { 'version' => 'private', 'format' => 'json', 'controller' => 'freshrelease/settings', 'action' => 'notifications', 'setting' => ({}) }
        post :notifications, params: construct_params(notification_payload)[:params]
        assert_response(200)
        response = JSON.parse(@response.body)
        expect(400).to(eq(response['status']))
      end
      # it 'freshrelease notifications rescue', focus: true do
      #   BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
      #   notification_payload = { 'event' => 'account_cancelled', 'version' => 'private', 'format' => 'json', 'controller' => 'freshrelease/settings', 'action' => 'notifications', 'setting' => ({}) }
      #   allow_any_instance_of(Freshrelease::SettingsController).to receive(:account_cancelled).and_raise(StandardError)
      #   post :notifications, params: construct_params(notification_payload)[:params]
      #   assert_response(500)
      # end
      it 'freshrelease account cancelled' do
        BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
        params = { 'event' => 'account_cancelled', 'version' => 'private', 'format' => 'json', 'controller' => 'freshrelease/settings', 'action' => 'notifications', 'setting' => ({}) }
        post :notifications, params: construct_params(params)[:params]
        assert_response(200)
      end
      it 'freshrelease plan change' do
        BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
        params = { 'event' => 'plan_change', :details => ({ action: 'plan_downgraded' }), 'version' => 'private', 'format' => 'json', 'controller' => 'freshrelease/settings', 'action' => 'notifications', 'setting' => ({}) }
        post :notifications, params: construct_params(params)[:params]
        assert_response(200)
        response = JSON.parse(@response.body)
        expect(200).to(eq(response['status']))
      end
      it 'freshrelease wrong plan change' do
        BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
        params = { 'event' => 'plan_change', :details => ({ action: 'plan_avenger' }), 'version' => 'private', 'format' => 'json', 'controller' => 'freshrelease/settings', 'action' => 'notifications', 'setting' => ({}) }
        post :notifications, params: construct_params(params)[:params]
        assert_response(200)
        response = JSON.parse(@response.body)
        expect(400).to(eq(response['status']))
      end
      it 'freshrelease issue changed' do
        BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
        params = { 'event' => 'issue_changed', :details => ({ action: 'issue_deleted', issue_id: 34749 }), 'version' => 'private', 'format' => 'json', 'controller' => 'freshrelease/settings', 'action' => 'notifications', 'setting' => ({}) }
        allow(Freshrelease::SettingsController).to receive(:remove_remote_resource).and_return(text: '{\'issue\':{\'id\':34749,\'key\':\'BSN-29\',\'title\':\'freshrelease_test\',\'name\':\'freshrelease_test\',\'issue_type_id\':1312,\'status_id\':751,\'priority_id\':1087,\'owner_id\':1094,\'parent_id\':null,\'sub_project_id\':null,\'due_by\':null,\'position\':29,\'sprint_id\':null,\'release_id\':null,\'story_points\':null,\'reporter_id\':1094,\'created_at\':\'2019-10-21T10:06:45.000Z\',\'eta_flag\':0,\'description\':\'\',\'epic_id\':null,\'development\':null,\'resolved\':false,\'updated_at\':\'2019-10-21T10:06:45.000Z\',\'resolved_at\':null,\'started_at\':null,\'deleted\':false,\'issue_type\':\'Bug\',\'status\':\'Open\',\'priority\':\'Medium\',\'status_category\':\'Yet to start\',\'transition_ids\':[2815]}}', content_type: 'application/json', status: 200)
        post :notifications, params: construct_params(params)[:params]
        assert_response(200)

      end
      it 'freshrelease wrong issue operation' do
        BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
        params = { 'event' => 'issue_changed', :details => ({ action: 'issue_restored' }), 'version' => 'private', 'format' => 'json', 'controller' => 'freshrelease/settings', 'action' => 'notifications', 'setting' => ({ pod_info: nil }) }
        post :notifications, params: construct_params(params)[:params]
        assert_response(200)
        response = JSON.parse(@response.body)
        expect(400).to(eq(response['status']))
      end
      it 'freshrelease project changed' do
        BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
        params = { 'event' => 'project_changed', :details => ({ action: 'project_key_changed' }), 'version' => 'private', 'format' => 'json', 'controller' => 'freshrelease/settings', 'action' => 'notifications', 'setting' => ({ pod_info: nil }) }
        post :notifications, params: construct_params(params)[:params]
        assert_response(200)
        response = JSON.parse(@response.body)
        expect(200).to(eq(response['status']))
      end
      it 'freshrelease project deleted' do
        BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
        params = { 'event' => 'project_changed', :details => ({ action: 'project_deleted' }), 'version' => 'private', 'format' => 'json', 'controller' => 'freshrelease/settings', 'action' => 'notifications', 'setting' => ({ pod_info: nil }) }
        post :notifications, params: construct_params(params)[:params]
        assert_response(200)
      end
      it 'freshrelease project wrong action' do
        BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
        params = { 'event' => 'project_changed', :details => ({ action: 'project_revamped' }), 'version' => 'private', 'format' => 'json', 'controller' => 'freshrelease/settings', 'action' => 'notifications', 'setting' => ({ pod_info: nil }) }
        post :notifications, params: construct_params(params)[:params]
        assert_response(200)
        response = JSON.parse(@response.body)
        expect(400).to(eq(response['status']))
      end
      it 'freshrelease domain changed' do
        BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
        params = { 'event' => 'domain_changed', :details => ({ action: 'domain_changed', new_domain: 'new-test.padayappa.in' }), 'version' => 'private', 'format' => 'json', 'controller' => 'freshrelease/settings', 'action' => 'notifications', 'setting' => ({ pod_info: nil }) }
        post :notifications, params: construct_params(params)[:params]
        assert_response(200)
      end
      it 'freshrelease domain changed without new domain in params' do
        BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
        params = { 'event' => 'domain_changed', :details => ({ action: 'domain_changed' }), 'version' => 'private', 'format' => 'json', 'controller' => 'freshrelease/settings', 'action' => 'notifications', 'setting' => ({ pod_info: nil }) }
        post :notifications, params: construct_params(params)[:params]
        assert_response(200)
        response = JSON.parse(@response.body)
        expect(400).to(eq(response['status']))
      end
      it 'freshrelease suggest projects' do
        BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
        response = double
        allow(response).to receive(:code).and_return(200)
        allow(response).to receive(:body).and_return({ projects: [{ id: 786, name: 'My_Projects', email: 'prathees+admin_freshbugs_com@freshdesk.com', avatar_url: nil}], meta: { total: 1, total_pages: 1, page: 1 }}.to_json)
        allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_return(response)
        allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({ text: { projects: [{ id: 786, name: 'My_Projects', email: 'prathees+admin_freshbugs_com@freshdesk.com', avatar_url: nil}], meta: { total: 1, total_pages: 1, page: 1 }}.to_json, content_type: 'application/json', status: 200 })
        get :suggest_projects, params: construct_params({ placeholder: ({ query: 'My' }), _: '1571652083115', version: 'private', format: 'json' })[:params]
        assert_includes(response.body, 'projects')
      end
      it 'freshrelease unlink issue' do
        begin
          BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
          response = double
          allow(response).to receive(:code).and_return(200)
          allow(response).to receive(:body).and_return({ success: true }.to_json)
          allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_return(response)
          allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({ text: { success: true }.to_json, content_type: 'application/json', status: 200 })
          payload = { 'placeholder' => ({ 'resourceId' => account.itil_changes.first.display_id, 'resourceType' => 'Change', 'projectId' => 'SSP' }), 'issue_id' => 'SSP-17', 'version' => 'private', 'format' => 'json', 'controller' => 'freshrelease/settings', 'action' => 'unlink_issue', 'setting' => ({ 'placeholder' => ({ 'resourceId' => '1', 'resourceType' => 'Change', 'projectId' => 'SSP' }), 'issue_id' => 'SSP-17' }) }
          post :unlink_issue, params: construct_params(payload)[:params]
          assert_includes(response.body, 'true')
          assert_response(200)
        ensure

        end
      end
      it 'freshrelease filter fr issue completed'  do
        begin
          BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
          response_body = { issue: {'id': 34749, 'key': 'BSN-29', 'title': 'freshrelease_test', 'name': 'freshrelease_test', 'issue_type_id': 1312, 'status_id': 751, 'priority_id': 1087, 'owner_id': 1094, 'parent_id': nil, 'sub_project_id': nil, 'due_by': nil, 'position': 29, 'sprint_id': nil, 'release_id': nil, 'story_points': nil, 'reporter_id': 1094, 'created_at': '2019-10-21T10:06:45.000Z', 'eta_flag': 0, 'description': '', 'epic_id': nil, 'links': {'comments': '/BSN/issues/34749/comments?include=user', 'documents': '/BSN/issues/34749/documents?include=user', 'issue_links': '/BSN/issues/34749/links', 'children': '/BSN/issues/34749/issues', 'commits': '/BSN/issues/34749/commits', 'pull_requests': '/BSN/issues/34749/pull_requests'}, 'development': nil, 'resolved': false, 'updated_at': '2019-10-21T10:06:45.000Z', 'resolved_at': nil, 'started_at': nil, 'deleted': false, 'custom_field': {}, 'following': false, 'tags': [], 'issue_type': 'Bug', 'status': 'Completed', 'priority': 'Medium', 'status_category': 'Yet to start', 'transition_ids': [2815]}, issue_types: [{'id': 1312, 'name': 'bug', 'label': 'Bug', 'type_icon': 'red-bug', 'sprintable': true, 'description': 'This is the description for Bug', 'default': true, 'editable': true, 'level': 'standard', 'form_id': 5053, 'workflow_id': 289}], users: [{'id': 1094, 'name': 'Admin', 'avatar_url': nil, 'email': 'prathees+admin_freshbugs_com@freshdesk.com', 'account_admin': true, 'confirmed': true, 'status': 1, 'user_type': 0}, {'id': 1094, 'name': 'Admin', 'avatar_url': nil, 'email': 'prathees+admin_freshbugs_com@freshdesk.com', 'account_admin': true, 'confirmed': true, 'status': 1, 'user_type': 0}], priorities: [{'id': 1087, 'name': 'medium', 'label': 'Medium', 'description': 'This is the description for Medium', 'color': '#448ee1', 'editable': false}], statuses: [{'id': 751, 'name': 'open', 'label': 'Open', 'description': 'This is the description for Open', 'status_category_id': 1, 'editable': false}]}.to_json
          response = double
          allow(response).to receive(:code).and_return(200)
          allow(response).to receive(:body).and_return(response_body)
          allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_return(response)
          allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({ text: response_body, content_type: 'application/json', status: 200 })
          allow_any_instance_of(Account).to receive(:installed_app_data).and_return(Integrations::InstalledApplication.new(configs: ({ inputs: ({ domain: 'sample@freshrelease.com' }), agents: ([]), projects: ([]) })))
          payload = { 'setting' => ({ 'query_hash' => ({ '0' => ({ 'condition' => 'owner_id', 'operator' => 'is_in', 'value' => 123455 }), '1' => ({ 'condition' => 'resolved', 'operator' => 'is', 'value' => '1' }) }), 'sort' => 'due_by', 'sort_type' => 'desc' }), 'version' => 'private', 'format' => 'json', 'controller' => 'freshrelease/settings', 'action' => 'filter_issues' }
          get :filter_issues, params: construct_params(payload)[:params]
          assert_response(200)
          assert_includes(response.body, 'issue')
          expect((JSON.parse(response.body).count > 0)).to(be_truthy)
        ensure

        end
      end
      it 'freshrelease filter fr issue due today' do
        begin
          BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
          response_body = { issue: {'id': 34749, 'key': 'BSN-29', 'title': 'freshrelease_test', 'name': 'freshrelease_test', 'issue_type_id': 1312, 'status_id': 751, 'priority_id': 1087, 'owner_id': 1094, 'parent_id': nil, 'sub_project_id': nil, 'due_by': nil, 'position': 29, 'sprint_id': nil, 'release_id': nil, 'story_points': nil, 'reporter_id': 1094, 'created_at': '2019-10-21T10:06:45.000Z', 'eta_flag': 0, 'description': '', 'epic_id': nil, 'links': {'comments': '/BSN/issues/34749/comments?include=user', 'documents': '/BSN/issues/34749/documents?include=user', 'issue_links': '/BSN/issues/34749/links', 'children': '/BSN/issues/34749/issues', 'commits': '/BSN/issues/34749/commits', 'pull_requests': '/BSN/issues/34749/pull_requests'}, 'development': nil, 'resolved': false, 'updated_at': '2019-10-21T10:06:45.000Z', 'resolved_at': nil, 'started_at': nil, 'deleted': false, 'custom_field': {}, 'following': false, 'tags': [], 'issue_type': 'Bug', 'status': 'Completed', 'priority': 'Medium', 'status_category': 'Yet to start', 'transition_ids': [2815]}, issue_types: [{'id': 1312, 'name': 'bug', 'label': 'Bug', 'type_icon': 'red-bug', 'sprintable': true, 'description': 'This is the description for Bug', 'default': true, 'editable': true, 'level': 'standard', 'form_id': 5053, 'workflow_id': 289}], users: [{'id': 1094, 'name': 'Admin', 'avatar_url': nil, 'email': 'prathees+admin_freshbugs_com@freshdesk.com', 'account_admin': true, 'confirmed': true, 'status': 1, 'user_type': 0}, {'id': 1094, 'name': 'Admin', 'avatar_url': nil, 'email': 'prathees+admin_freshbugs_com@freshdesk.com', 'account_admin': true, 'confirmed': true, 'status': 1, 'user_type': 0}], priorities: [{'id': 1087, 'name': 'medium', 'label': 'Medium', 'description': 'This is the description for Medium', 'color': '#448ee1', 'editable': false}], statuses: [{'id': 751, 'name': 'open', 'label': 'Open', 'description': 'This is the description for Open', 'status_category_id': 1, 'editable': false}]}.to_json
          response = double
          allow(response).to receive(:code).and_return(200)
          allow(response).to receive(:body).and_return(response_body)
          allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_return(response)
          allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({ text: response_body, content_type: 'application/json', status: 200 })
          allow_any_instance_of(Account).to receive(:installed_app_data).and_return(Integrations::InstalledApplication.new(configs: ({ inputs: ({ domain: 'sample@freshrelease.com' }), agents: ([]), projects: ([]) })))
          payload = { 'setting' => ({ 'query_hash' => ({ '0' => ({ 'condition' => 'owner_id', 'operator' => 'is_in', 'value' => 23145 }), '1' => ({ 'condition' => 'due_by', 'operator' => 'is_in_the_range', 'value' => ([Time.zone.now.beginning_of_day.to_s, Time.zone.now.end_of_day.to_s]) }), '2' => ({ 'condition' => 'resolved', 'operator' => 'is', 'value' => '0' }) }), 'sort' => 'due_by', 'sort_type' => 'desc' }), 'version' => 'private', 'format' => 'json', 'controller' => 'freshrelease/settings', 'action' => 'filter_issues' }
          get  :filter_issues, params: construct_params(payload)[:params]
          assert_response(200)
          assert_includes(response.body, 'issue')
          expect((JSON.parse(response.body).count > 0)).to(be_truthy)
        ensure

        end
      end
      it 'freshrelease suggest issues across projects' do
        begin
          BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
          response_data = { 'issues': [{ 'id': 786, 'name': 'My_Projects', 'email': 'prathees+admin_freshbugs_com@freshdesk.com', 'avatar_url': nil  }], 'meta': { 'total': 1, 'total_pages': 1, 'page': 1 }}.to_json
          response = double
          allow(response).to receive(:code).and_return(200)
          allow(response).to receive(:body).and_return(response_data)
          allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_return(response)
          allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({ text: response_data, content_type: 'application/json', status: 200 })
          get :suggest_all_issues, params: construct_params({ placeholder: ({ query: 'My' }), _: '1571652083115', version: 'private', format: 'json' })[:params]
          assert_includes(response.body, 'issues')
          assert_response(200)
        ensure

        end
      end
      it 'freshrelease suggest issues across projects negative test' do
        begin
          BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
          response = double
          allow(response).to receive(:code).and_return(200)
          allow(response).to receive(:body).and_return({ issues: [{ id:786, name: 'My_Projects', email: 'prathees+admin_freshbugs_com@freshdesk.com', avatar_url: nil }], meta: { total:1, total_pages:1, page:1 } }.to_json)
          allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_return(response)
          allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({ text: { issues: [{ id:786, name: 'My_Projects', email: 'prathees+admin_freshbugs_com@freshdesk.com', avatar_url: nil }], meta: { total:1, total_pages:1, page:1 } }.to_json, content_type: 'application/json', status: 200 })
          get :suggest_all_issues, params: construct_params({ placeholder: ({ query: 'gfueg778' }), _: '1571652083115', version: 'private', format: 'json' })[:params]
          expect((JSON.parse(response.body).count > 0)).to(be_truthy)
          assert_response(200)
        ensure

        end
      end
      it 'project placeholders' do
        begin
          BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
          response = double
          allow(response).to receive(:code).and_return(200)
          allow(response).to receive(:body).and_return({ 'placeholders': [{ 'name': 'key', 'label': 'Project Key', 'default': true, 'type': 'internal' }]}.to_json)
          allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_return(response)
          allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({ text: { 'placeholders': [{ 'name': 'key', 'label': 'Project Key', 'default': true, 'type': 'internal' }]}.to_json, content_type: 'application/json', status: 200 })
          allow_any_instance_of(Account).to receive(:installed_app_data).and_return(Integrations::InstalledApplication.new(configs: ({ inputs: ({ domain: 'sample@freshrelease.com' }), agents: ([]), projects: ([]) })))
          get :project_placeholders, params: construct_params({ version: 'private', format: 'json', controller: 'freshrelease/settings', action: 'project_placeholders' })[:params]
          assert_response(200)
          assert_includes(response.body, 'placeholders')
        ensure

        end
      end
      it 'project task placeholders' do
        begin
          BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
          response = double
          allow(response).to receive(:code).and_return(200)
          allow(response).to receive(:body).and_return({ 'placeholders': [{ 'name': 'display_id', 'label': 'Display ID', 'default': true, 'type': 'internal' }]}.to_json)
          allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_return(response)
          allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({ text: { 'placeholders': [{ 'name': 'display_id', 'label': 'Display ID', 'default': true, 'type': 'internal' }]}.to_json, content_type: 'application/json', status: 200 })
          allow_any_instance_of(Account).to receive(:installed_app_data).and_return(Integrations::InstalledApplication.new(configs: ({ inputs: ({ domain: 'sample@freshrelease.com' }), agents: ([]), projects: ([]) })))
          get :project_task_placeholders, params: construct_params({ version: 'private', format: 'json', controller: 'freshrelease/settings', action: 'project_task_placeholders' })[:params]
          assert_response(200)
          assert_includes(response.body, 'placeholders')
        ensure

        end
      end
      it 'user scope in payload' do
        begin
          BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
          response = double
          allow(response).to receive(:code).and_return(200)
          allow(response).to receive(:body).and_return({'issues': [{'id': 1, 'name': 'dummyProject', 'email': 'dummy@freshworks.com', 'avatar_url': nil}], 'meta': {'total': 1, 'total_pages': 1, 'page': 1}}.to_json)
          allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_return(response)
          allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({ text: {'issues': [{'id': 1, 'name': 'dummyProject', 'email': 'dummy@freshworks.com', 'avatar_url': nil}], 'meta': {'total': 1, 'total_pages': 1, 'page': 1}}.to_json, content_type: 'application/json', status: 200 })
          allow_any_instance_of(Account).to receive(:installed_app_data).and_return(Integrations::InstalledApplication.new(configs: ({ inputs: ({ domain: 'sample@freshrelease.com' }), agents: ([]), projects: ([]) })))
          allow_any_instance_of(Account).to receive(:fr_pm_enabled?).and_return(true)
          get :suggest_all_issues, params: construct_params({ placeholder: ({ query: 'Project' }), version: 'private', format: 'json', controller: 'freshrelease/settings', action: 'suggest_all_issues' })[:params]
          assert_response(200)
        ensure

        end
      end
      it 'slack status when app data present' do
        begin
          BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
          allow_any_instance_of(Account).to receive(:installed_app_data).and_return(Integrations::InstalledApplication.new(configs: ({ inputs: ({ softfone_enabled: '1', click_to_dial: '1' }) })))
          get(:slack_status, format: 'json')
          assert_response(200)
          expected = { installed: true }.to_json
          expect(expected).to(eq(response.body))
        ensure

        end
      end
      it 'slack status when app data absent' do
        begin
          BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
          allow_any_instance_of(Account).to receive(:installed_app_data).and_return(nil)
          get(:slack_status, format: 'json')
          assert_response(200)
          expected = { installed: false }.to_json
          expect(expected).to(eq(response.body))
        ensure

        end
      end
      it 'freshrelease rts integration when rts enabled' do
        begin
          BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
          extend(ChatbotSettingsHelper).create_chatbot_setting
          get(:rts, format: 'json')
          assert_response(200)
        ensure
          @account.chatbot_setting.destroy
        end
      end
      it 'freshrelease rts integration when rts disabled' do
        get(:rts, format: 'json')
        assert_response(404)
      end
      it 'freshrelease suggest statuses' do
        begin
          BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
          stub_request(:get, 'https://test.padayappa.in/fw_api/statuses/suggest?q=op&scope=unresolved').with(headers: ({ Accept: 'application/json', Authorization: /.*/, 'Content-Type': 'application/json' })).to_return(status: 200, body: { statuses: ([{ id: 1, name: 'open', label: 'Open' }]), meta: ({ total: 1, total_pages: 1, page: 1 }) }.to_json, headers: ({}))
          allow_any_instance_of(Account).to receive(:new_gen_pm_enabled?).and_return(true)
          allow_any_instance_of(Account).to receive(:freshrelease_domain).and_return('test.padayappa.in')
          get :suggest_statuses, params: construct_params({ q: 'op', scope: 'unresolved', version: 'private', format: 'json' })[:params]
          assert_response(200)
        ensure

        end
      end
      it 'freshrelease suggest priorities' do
        begin
          BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
          stub_request(:get, 'https://test1.padayappa.in/fw_api/priorities/suggest?q=hi').with(headers: ({ Accept: 'application/json', Authorization: /.*/, 'Content-Type': 'application/json' })).to_return(status: 200, body: { priorities: ([{ id: 1, name: 'high', label: 'High' }]), meta: ({ total: 1, total_pages: 1, page: 1 }) }.to_json, headers: ({}))
          allow_any_instance_of(Account).to receive(:new_gen_pm_enabled?).and_return(true)
          allow_any_instance_of(Account).to receive(:freshrelease_domain).and_return('test1.padayappa.in')
          get :suggest_priorities, params: construct_params({ q: 'hi', version: 'private', format: 'json' })[:params]
          assert_response(200)
        ensure

        end
      end
      it 'freshrelease update issue' do
        begin
          BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
          stub_request(:put, 'https://test1.padayappa.in/NAD/fw_api/issues/15').with(
            body: { 'issue': { 'story_points': '2' }, 'issue_id': '15', 'project_key': 'NAD', 'version': 'private', 'format': 'json', 'controller': 'freshrelease/settings', 'action': 'update_issue', 'setting': {}},
            headers: {
              'Accept': 'application/json',
              'Authorization': /.*/,
              'Content-Type': 'application/json',
              'X-Frontend-App': 'true' }).to_return(status: 200, body: '', headers: {})
          allow_any_instance_of(Account).to receive(:new_gen_pm_enabled?).and_return(true)
          allow_any_instance_of(Account).to receive(:freshrelease_domain).and_return('test1.padayappa.in')
          get :update_issue, params: construct_params({ project_key: 'NAD', issue_id: 15, issue: ({ story_points: 2 }), version: 'private', format: 'json' })[:params]
          assert_response(200)
        ensure

        end
      end
      it 'slack channels api' do
        get(:slack_channels, format: 'json')
        assert_response(200)
        expected = { collab_enabled: false, slack_channels: ([]) }.to_json
        expect(expected).to(eq(response.body))
      end
      it 'freshrelease list project templates' do
        begin
          BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
          stub_request(:get, 'https://test1.padayappa.in/fw_api/projects?bucket=templates&q=hi&page=1&per_page=10').with(headers: ({ Accept: 'application/json', Authorization: /.*/, 'Content-Type': 'application/json' })).to_return(status: 200, body: { projects: ([{ id: 1, key: 'FST', name: 'FS Template', start_date: nil, end_date: nil, template_flag: true, state: 'Active', status: 'Yet to start', priority: 'medium', owner_id: nil }]), meta: ({ total: 1, total_pages: 1, page: 1 }) }.to_json, headers: ({}))
          allow_any_instance_of(Account).to receive(:new_gen_pm_enabled?).and_return(true)
          allow_any_instance_of(Account).to receive(:freshrelease_domain).and_return('test1.padayappa.in')
          get(:list_project_templates, params: { scope: :templates, q: 'hi', page: 1, per_page: 10, format: :json })
          assert_response(:success)
        ensure

        end
      end
      it 'freshrelease suggest reporters' do
        begin
          BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
          stub_request(:get, 'https://test1.padayappa.in/fw_api/users/suggest?q=hi&scope=project_managers').with(headers: {
            'Accept' => 'application/json',
            'Authorization' => /.*/,
            'Content-Type' => 'application/json',
            'X-Frontend-App' => 'true'
            }).to_return(status: 200, body: { users: ([{ id: 1, name: 'Albert', email: 'albert.selvaraj@freshworks.com', business: false, time_zone: 'Chennai', uuid: '23324234324', avatar_url: nil }]), meta: ({ total: 1, total_pages: 1, page: 1 }) }.to_json, headers: {})
          allow_any_instance_of(Account).to receive(:new_gen_pm_enabled?).and_return(true)
          allow_any_instance_of(Account).to receive(:freshrelease_domain).and_return('test1.padayappa.in')
          get(:suggest_reporters, params: { scope: :project_managers, q: 'hi', format: :json })
          assert_response(:success)
        ensure

        end
      end
      it 'freshrelease suggest issues with wlm' do
        begin
          BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
          response = double
          allow(response).to receive(:code).and_return(200)
          allow(response).to receive(:body).and_return({ success: true }.to_json)
          allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_return(response)
          allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({ text: { success: true }.to_json, content_type: 'application/json', status: 200 })
          post(:suggest_issues, params: { placeholder: ({ projectId: 'BSN', query: 'test', page: 1, limit: 1 }), wlm: true, version: 'private', format: 'json' })
          assert_response(200)
        ensure

        end
      end

      it 'circuit null response handling' do
        BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
        response = double
        allow(response).to receive(:code).and_return(200)
        allow(response).to receive(:body).and_return('null')
        allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_return(response)
        allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({ text: 'null', content_type: 'application/json', status: 200 })
        post :suggest_issues, params: construct_params({ placeholder: { projectId: 'BSN', query: 'test', page: 1, limit: 1 }, wlm: true, version: 'private', format: 'json' })[:params]
        assert_response 200
      end

      it 'circuit error response handling' do
        BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, nil)
        allow_any_instance_of(Account).to receive(:new_gen_pm_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:freshrelease_domain).and_return('test1.padayappa.in')
        allow_any_instance_of(Account).to receive(:installed_app_data).and_return(Integrations::InstalledApplication.new(configs: ({ inputs: ({ domain: 'test1.padayappa.in' }), agents: ([]), projects: ([]) })))
        allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_raise(Circuitbox::OpenCircuitError, :freshrelease)
        allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({ text: { success:false, errors: { account_full_domain: ['has already been taken'] } }.to_json, content_type: 'application/json', status: 422 })
        post :suggest_issues, params: construct_params({ placeholder: { projectId: 'BSN', query: 'test', page: 1, limit: 1 }, wlm: true, version: 'private', format: 'json' })[:params]
        assert_response 408
        BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
      end

      it 'Non circuit error response handling', focus: true do
        BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, nil)
        allow_any_instance_of(Account).to receive(:new_gen_pm_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:freshrelease_domain).and_return('test1.padayappa.in')
        allow_any_instance_of(Account).to receive(:installed_app_data).and_return(Integrations::InstalledApplication.new(configs: ({ inputs: ({ domain: 'test1.padayappa.in' }), agents: ([]), projects: ([]) })))
        allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_raise(StandardError)
        allow(NewRelic::Agent).to receive(:notice_error).and_return({ status: 200, message: 'Unable to connect to the server' })
        allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({ text: { success:false, errors: { account_full_domain: ['has already been taken'] } }.to_json, content_type: 'application/json', status: 422 })
        post :suggest_issues, params: construct_params({ placeholder: { projectId: 'BSN', query: 'test', page: 1, limit: 1 }, wlm: true, version: 'private', format: 'json' })[:params]
        assert_response 200
        BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
      end

      it 'circuit bad request error response handling' do
        BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, nil)
        allow_any_instance_of(Account).to receive(:new_gen_pm_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:freshrelease_domain).and_return('test1.padayappa.in')
        allow_any_instance_of(Account).to receive(:installed_app_data).and_return(Integrations::InstalledApplication.new(configs: ({ inputs: ({ domain: 'test1.padayappa.in' }), agents: ([]), projects: ([]) })))
        allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_call_original
        stub_request(:get, "https://test1.#{FRESHRELEASE_CONFIG[:base_domain]}/BSN/fw_api/issues/suggest?limit=1&page=1&q=test").with(
          body: { 'placeholder': { 'projectId': 'BSN', 'query': 'test', 'page': 1, 'limit': 1 }, 'wlm': true }.to_json,
          headers: {
            'Accept' => '*/*',
            'Accept-Encoding' => 'gzip, deflate',
            'Authorization' => /.*/,
            'Content-Length' => '80',
            'Content-Type' => 'application/json',
            'Host' => "test1.#{FRESHRELEASE_CONFIG[:base_domain]}",
            'User-Agent' => /.*/,
            'X-Frontend-App' => 'true'
            }).to_return(status: 422, body: 'null', headers: {})
        post :suggest_issues, params: construct_params({ placeholder: { projectId: 'BSN', query: 'test', page: 1, limit: 1 }, wlm: true, version: 'private', format: 'json' })[:params]
        assert_response 200
      end

      it 'test assign multiple with bulk assign flag' do
        BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
        stub_request(:put, 'https://test1.padayappa.in/fw_api/issues/assign_multiple')
        .with(
          body: { 'owner_id': '1', 'ids': '1,2,3', 'version': 'private', 'format': 'json', 'controller': 'freshrelease/settings', 'action': 'assign_multiple', 'setting': { 'owner_id': '1', 'ids': '1,2,3'} }.to_json,
          headers: {
            'Accept': 'application/json',
            'Authorization': /.*/,
            'Content-Type': 'application/json',
            'X-Frontend-App': 'true'
            }).to_return(status: 200, body: { success: true, errors: [] }.to_json, headers: {})
        allow_any_instance_of(Account).to receive(:new_gen_pm_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:freshrelease_domain).and_return('test1.padayappa.in')
        allow_any_instance_of(Account).to receive(:installed_app_data).and_return(Integrations::InstalledApplication.new(configs: ({ inputs: ({ domain: 'test1.padayappa.in' }), agents: ([]), projects: ([]) })))
        put :assign_multiple, params: { owner_id: '1', ids: '1,2,3', version: 'private', format: 'json' }
        assert_response :success
      end

      it 'test assign multiple with bulk assign flag with error response alone' do
        begin
          BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, val)
          stub_request(:put, 'https://test1.padayappa.in/fw_api/issues/assign_multiple')
          .with(
            body: { 'owner_id': '1', 'ids': '1,2,3', 'version': 'private', 'format': 'json', 'controller': 'freshrelease/settings', 'action': 'assign_multiple', 'setting': { 'owner_id': '1', 'ids': '1,2,3'} }.to_json,
            headers: {
              'Accept': 'application/json',
              'Authorization': /.*/,
              'Content-Type': 'application/json',
              'X-Frontend-App': 'true'
              }).to_return(status: 200, body: { errors: [] }.to_json, headers: {})
          allow_any_instance_of(Account).to receive(:new_gen_pm_enabled?).and_return(true)
          allow_any_instance_of(Account).to receive(:freshrelease_domain).and_return('test1.padayappa.in')
          put :assign_multiple, params: { owner_id: '1', ids: '1,2,3', version: 'private', format: 'json' }
        rescue => e
          expect(e.message).to(eq('API raised ([])'))
        end
      end
    end
  end
end
