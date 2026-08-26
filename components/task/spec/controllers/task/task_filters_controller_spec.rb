# frozen_string_literal: true

require 'spec_helper'
require Rails.root.join('components/task/spec/helpers/task/task_filters_test_helper_methods.rb')

RSpec.describe Task::TaskFiltersController, type: :controller, v2_controller: true do
  routes { Task::Engine.routes }
  include ControllerTestHelper
  include Task::TaskFiltersTestHelperMethods
  include Ticket::TicketsTestHelper
  include GroupHelper
  include TaskHelper
  include WorkspaceHelper
  include UsersHelper

  before { setup }

  def wrap_cname(params)
    {task_filter: params }
  end

  describe '#index' do
    before(:each) do
      stub_private_api
      @agent.make_current
    end

    after(:each) do
      stub_public_api
    end

    it 'should list all default task filters' do
      get :index, controller_params
      resp = JSON.parse(response.body)
      expected_res = resp['task_filters'].map { |x| x['id'] }
      expect(expected_res & Task::FilterConstants::DEFAULT_VISIBLE_TASK_FILTERS).to be_eql(Task::FilterConstants::DEFAULT_VISIBLE_TASK_FILTERS)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'verify esm user filters based on modules' do

      current_account.task_custom_filters.esm_user_filters(User.current, :ittask)
      current_account.task_custom_filters.esm_user_filters(User.current, :change)
    ensure

    end
  end

  describe '#show' do
    before(:each) do
      stub_private_api
      @agent.make_current
    end

    after(:each) do
      stub_public_api
    end

    it 'should throw error for invalid custom filter id' do
      get :show, controller_params({id: 1000000})
      expect(response).to have_http_status(404)
    end

    it 'should thow error for invalid default filter' do
      get :show, controller_params({id: 1000000})
      expect(response).to have_http_status(404)
    end

    it 'should show response for default filter' do
      get :show, controller_params( {id: 'my_tasks'} )
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      resp = JSON.parse(response.body)
      expect(resp['task_filter']['query_hash']).to eq(Task::Filters::CustomTaskFilter::TASK_DEFAULT_FILTERS['my_tasks'])
    end

    it 'should show response for default filter for parent associated entities' do
      get :show, controller_params( {id: 'all_ticket_tasks'} )
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      resp = JSON.parse(response.body)
      expect(resp['task_filter']['query_hash']).to eq(Task::Filters::CustomTaskFilter::TASK_DEFAULT_FILTERS['all_ticket_tasks'])
    end

    it 'should show response for custom filter' do
      custom_filter = create_task_filter
      get :show, controller_params( { id: custom_filter.id } )
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      resp = JSON.parse(response.body)
      expect(resp['task_filter']['query_hash']).to eq(custom_filter.data[:data_hash])
    end

    context 'when msp_ws_multi_select is enabled' do
      shared_examples 'workspace multi select filter' do
        before do
          @account.enable_msp_ws_multi_select!
        end

        after do
          @account.clear_msp_ws_multi_select!
        end

        let(:workspaces) { Array.new(3) { create_workspaces(template_type: Workspace::TEMPLATE_TYPE[:global]) } }
        let(:additional_query_hash) do
          {
            'condition' => 'workspace_id',
            'operator' => 'is_in',
            'type' => 'default',
            'value' => workspaces.map { |ws| { id: ws.display_id.to_s } }
          }
        end
        let(:query_hash) do
          default_task_filter_query_params
        end
        let(:filter) do
          create_task_filter(query_hash: query_hash, visibility: visibility)
        end

        context 'when visibility is all_agents' do
          let(:visibility) { Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents] }

          it 'shows filter to logged in user' do
            get :show, controller_params( { id: filter.id } )
            expect(response).to have_http_status(:ok)
          end
        end

        context 'when visibility is group_agents' do
          let(:visibility) { Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents] }

          context 'when logged in user is in the group' do
            let(:filter) do
              create_task_filter(query_hash: query_hash, visibility: visibility, group_id: create_group_with_agents(@account, { agent_list: [@agent.id] }).id)
            end

            it 'shows filter' do
              get :show, controller_params( { id: filter.id } )
              expect(response).to have_http_status(:ok)
            end
          end

          context 'when logged in user is not in the group' do
            let(:filter) do
              create_task_filter(query_hash: query_hash, visibility: visibility, group_id: create_group_with_agents(@account, { agent_list: [] }).id)
            end

            it 'does not show filter' do
              get :show, controller_params( { id: filter.id } )
              expect(response).to have_http_status(:forbidden)
            end
          end
        end

        context 'when visibility is only_me' do
          let(:visibility) { Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }
          let(:filter) do
            create_task_filter(query_hash: query_hash, visibility: visibility, user_id: user.id)
          end
          let(:user) { @agent }

          it 'shows filter' do
            get :show, controller_params( { id: filter.id } )
            expect(response).to have_http_status(:ok)
          end

          context 'when logged in user is not the filter owner' do
            let(:user) { add_test_agent(@account) }

            it 'does not show filter' do
              get :show, controller_params( { id: filter.id } )
              expect(response).to have_http_status(:forbidden)
            end
          end
        end

        context 'when visibility is workspace_agents' do
          let(:visibility) { Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:workspace_agents] }
          let(:filter) do
            create_task_filter(query_hash: query_hash, visibility: visibility, workspace_id: workspaces.first.display_id)
          end

          before do
            filter.accessible.update(workspace_id: workspaces.first.display_id)
            allow_any_instance_of(User).to receive(:user_workspaces_for_privileges).and_return([workspaces.first])
          end

          it 'shows filter' do
            get :show, controller_params( { id: filter.id } )
            expect(response).to have_http_status(:ok)
          end

          context 'when logged in user is not in the workspace' do
            before do
              allow_any_instance_of(User).to receive(:user_workspaces_for_privileges).and_return([])
            end

            it 'does not show filter' do
              get :show, controller_params( { id: filter.id } )
              expect(response).to have_http_status(:forbidden)
            end
          end
        end

        context 'when visibility is multi_workspace_agents' do
          let(:visibility) { Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:multi_workspace_agents] }
          let(:additional_query_hash) do
            {
              'condition' => 'workspace_id',
              'operator' => 'is_in',
              'type' => 'default',
              'value' => workspaces.map(&:display_id).join(',')
            }
          end
          let(:query_hash) do
            default_task_filter_query_params.tap do |hash|
              hash.push(additional_query_hash)
            end
          end
          before do
            allow_any_instance_of(User).to receive(:user_workspaces_for_privileges).and_return(workspaces)
          end

          it 'shows filter' do
            get :show, controller_params( { id: filter.id } )
            expect(response).to have_http_status(:ok)
          end

          context 'when logged in user is not in the workspace' do
            before do
              allow_any_instance_of(User).to receive(:user_workspaces_for_privileges).and_return([])
            end

            it 'does not show filter' do
              get :show, controller_params( { id: filter.id } )
              expect(response).to have_http_status(:forbidden)
            end
          end
        end
      end

      context 'when account is in ITSM' do
        include_examples 'workspace multi select filter'
      end

      context 'when account is in MSP', account_mode: :msp do
        include_examples 'workspace multi select filter'

        context 'when msp_client_acl flag is enabled' do
          let(:agent_role) { create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:manage_tickets], role_type: Role::ROLE_TYPES[:data]) }

          before do
            allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
          end

          shared_examples 'accessible filter cases' do
            context '#show' do
              context 'when logged in user has access to workspace' do
                it 'shows filter' do
                  get :show, controller_params( { id: filter.id } )
                  expect(response).to have_http_status(:ok)
                end
              end

              context 'when logged in user is not in the workspace' do
                let(:agent1) { add_test_agent(@account) }

                it 'does not show filter' do
                  get :show, controller_params( { id: filter.id } )
                  expect(response).to have_http_status(:forbidden)
                end
              end
            end

            context '#index' do
              context 'when logged in user has access to workspace' do
                it 'lists the filter' do
                  get :index, controller_params
                  expect(response).to have_http_status(:ok)
                  expected_res = parsed_response['task_filters'].detect { |x| x['id'].eql?(filter.id) }
                  expect(expected_res).to be_present
                end
              end

              context 'when logged in user is not in the workspace' do
                let(:workspace_info) do
                  [
                    { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: agent_role.id }] },
                  ]
                end
                let(:agent2) { add_test_agent(@account, { role: agent_role.id, user_roles_attributes: [{ role_id: agent_role.id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }], workspace_info: workspace_info }) }

                before do
                  login_as(agent2)
                end

                it 'does not list the filter' do
                  get :index, controller_params
                  expect(response).to have_http_status(:ok)
                  expected_res = parsed_response['task_filters'].detect { |x| x['id'].eql?(filter.id) }
                  expect(expected_res).to be_nil
                end
              end
            end
          end

          context 'when visibility is workspace_agents' do
            let(:workspace_info) do
              [
                { workspace_id: workspaces.first.display_id, observer_of: [], member_of: [], roles: [{ role_id: agent_role.id }] },
              ]
            end
            let!(:agent1) { add_test_agent(@account, { role: agent_role.id, user_roles_attributes: [{ role_id: agent_role.id, workspace_id: workspaces.first.display_id }], workspace_info: workspace_info }) }
            let(:visibility) { Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:workspace_agents] }
            let(:filter) do
              create_task_filter(query_hash: query_hash, visibility: visibility, workspace_id: workspaces.first.display_id)
            end

            before do
              filter.accessible.update(workspace_id: workspaces.first.display_id)
              login_as(agent1)
            end

            include_examples 'accessible filter cases'
          end

          context 'when visibility is multi_workspace_agents' do
            let(:workspace_info) do
              workspaces.map { |workspace| { workspace_id: workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: agent_role.id }] } }
            end
            let(:user_roles_attributes)  do
              workspaces.map { |workspace| { role_id: agent_role.id, workspace_id: workspace.display_id } }
            end
            let(:agent1) { add_test_agent(@account, { role: agent_role.id, user_roles_attributes: user_roles_attributes, workspace_info: workspace_info }) }
            let(:visibility) { Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:multi_workspace_agents] }
            let(:additional_query_hash) do
              {
                'condition' => 'workspace_id',
                'operator' => 'is_in',
                'type' => 'default',
                'value' => workspaces.map(&:display_id).join(',')
              }
            end
            let(:query_hash) do
              default_task_filter_query_params.tap do |hash|
                hash.push(additional_query_hash)
              end
            end
            let!(:filter) { create_task_filter(query_hash: query_hash, visibility: visibility, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }

            before do
              login_as(agent1)
            end

            include_examples 'accessible filter cases'
          end
        end
      end
    end
  end

  describe '#create' do
    before(:each) do
      stub_private_api
      @agent.make_current
    end

    after(:each) do
      stub_public_api
    end

    def create_task_filter_params(params = {})
      {
        name: Faker::Lorem.characters(number: 5),
        query_hash: default_task_filter_query_params(params),
        order_by: 'created_at',
        order_type: 'asc',
        visibility: params[:visibility] || Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]
      }
    end

    it 'should throw validation error when required fields are not sent' do
      post :create, construct_params({}, { query_hash: [ { 'condition' => 'taskable_type', 'operator' => 'is_in', 'type' => 'default', 'value' => ['0'] } ] } )
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      error_pattern = []
      %w(name order_by order_type visibility).each do |key|
        error_pattern << bad_request_error_pattern(key, :missing_field, code: 'missing_field').stringify_keys
      end
      expect(JSON.parse(response.body)['errors']).to match_json_expression(error_pattern)
    end

    it 'should throw validation error for invalid query_hash' do
      post :create, construct_params( {}, { query_hash: 'invalid format' } )
      resp = JSON.parse(response.body)
      query_hash_error = resp['errors'].detect { |x| x['field'].eql?('query_hash') }
      expect(query_hash_error['code']).to eq('datatype_mismatch')
    end

    it 'should validate workspace_id in ESM enabled scenario' do

      post :create, construct_params( {}, { query_hash: [ { 'condition' => 'taskable_type', 'operator' => 'is_in', 'type' => 'default', 'value' => ['0'] } ] } )
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    ensure

    end

    it 'should create a filter with parent entity as all' do
      post :create, construct_params( {}, create_task_filter_params)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      res = JSON.parse(response.body)
      expect(res['task_filter']['query_hash'].map { |x| x['condition'] } ).to eq(default_task_filter_query_params.map { |x| x['condition'] } )
    end

    it 'should create a filter with ticket as parent entity' do
      post :create, construct_params( {}, create_task_filter_params( { taskable_type: Task::FilterConstants.parent_mapping_key_by_id[:ticket] } ) )
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      @account.clear_task_fields_from_cache(:ticket)
    end

    it 'should create a filter with problem as parent entity' do
      post :create, construct_params( {}, create_task_filter_params( { taskable_type: Task::FilterConstants.parent_mapping_key_by_id[:problem] } ) )
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      @account.clear_task_fields_from_cache(:problem)
    end

    it 'should create a filter with change as parent entity' do
      post :create, construct_params( {}, create_task_filter_params( { taskable_type: Task::FilterConstants.parent_mapping_key_by_id[:change] } ) )
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      @account.clear_task_fields_from_cache(:change)
    end

    it 'should create a filter with release as parent entity' do
      post :create, construct_params( {}, create_task_filter_params( { taskable_type: Task::FilterConstants.parent_mapping_key_by_id[:release] } ) )
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      @account.clear_task_fields_from_cache(:change)
    end

    it 'should create a filter with unresolved status' do
      post :create, construct_params( {}, create_task_filter_params( { taskable_type: Task::FilterConstants.parent_mapping_key_by_id[:ticket], query_hash: [ { 'condition' => 'status', 'operator' => 'is_in', 'type' => 'default', 'value' => ['0']} ] } ) )
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should not create a filter with soft deleted status' do
      create_task_custom_statuses(:ticket)
      post :create, construct_params( {}, create_task_filter_params( { taskable_type: Task::FilterConstants.parent_mapping_key_by_id[:ticket], query_hash: [ { 'condition' => 'status', 'operator' => 'is_in', 'type' => 'default', 'value' => %w[0 14]} ] } ) )
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      response_data = JSON.parse(response.body)
      expect(response_data['description']).to eql('Validation failed')
      expect(response_data['errors'][0]['message']).to eql("value: #{ErrorConstants::ERROR_MESSAGES[:invalid_task_status_ids]}")
    end

    context 'when msp_ws_multi_select is enabled' do
      shared_examples 'workspace multi select filter' do
        before do
          @account.enable_msp_ws_multi_select!

        end

        after do
          @account.clear_msp_ws_multi_select!
        end

        let(:workspaces) { Array.new(3) { create_workspaces(template_type: Workspace::TEMPLATE_TYPE[:it]) } }
        let(:additional_query_hash) do
          [
            {
              condition: 'workspace_id',
              operator: 'is_in',
              type: 'default',
              value: workspaces.map { |ws| { id: ws.display_id.to_s } }
            }
          ]
        end
        let(:params) do
          create_task_filter_params(visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:multi_workspace_agents], query_hash: additional_query_hash).tap do |hash|
            hash[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
          end
        end

        it 'creates a filter with workspace multi select' do
          post :create, construct_params( {}, params )
          expect(response).to have_http_status(:ok)
          expect(parsed_response['task_filter']['query_hash']).to include(
            {
              'condition' => 'workspace_id',
              'operator' => 'is_in',
              'ff_name' => 'default',
              'value' => workspaces.map { |ws| ws.display_id.to_s },
              'type' => 'default'
            }
          )
        end

        it 'creates a filter with access to given workspaces', testID: %w(61764676 61764680) do
          post :create, construct_params( {}, params )
          expect(response).to have_http_status(:ok)
          filter = Task::Filters::CustomTaskFilter.find(parsed_response['task_filter']['id'])
          accessibles = filter.accessibles
          expect(accessibles.size).to eq(workspaces.size)
          expect(accessibles.pluck(:workspace_id)).to include(*workspaces.map(&:display_id))
        end

        context 'when autocomplete limit is reached' do
          before do
            stub_const('Task::FilterConstants::AUTOCOMPLETE_LIMIT', 2)
          end

          it 'does not create a filter' do
            post :create, construct_params( {}, params )
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to match_json_expression([
              bad_request_error_pattern('query_hash[3]', 'value: It should only contain elements that have maximum of 2 key/value pairs', code: 'invalid_value')
            ])
          end
        end
      end

      context 'when account is in ITSM' do
        include_examples 'workspace multi select filter'

        describe 'creating filters with taskable_id conditions' do
          let(:taskable) { create_ticket }
          let(:taskable_id) { taskable.id }
          let(:additional_query_hash) do
            [
              {
                'condition' => 'taskable_id',
                'operator' => 'is_in',
                'type' => 'default',
                'value' => [{
                  'id' => taskable_id
                }]
              }
            ]
          end
          context 'when taskable_type is invalid' do
            let(:params) do
              create_task_filter_params({
                taskable_type: Faker::Number.number(digits: 2),
                query_hash: additional_query_hash
              })
            end

            it 'creates a filter with empty taskable_id meta data' do
              post :create, construct_params({}, params)
              expect(response).to have_http_status(:bad_request)
            end
          end

          context 'when taskable_type is valid' do
            let(:params) do
              create_task_filter_params({
                taskable_type: Task::FilterConstants.parent_mapping_key_by_id[:ticket],
                query_hash: additional_query_hash
              })
            end

            it 'creates a filter with valid taskable_id meta data' do
              post :create, construct_params({}, params)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['task_filter']['meta']['taskable_id']).to eq([
                {
                  'id' => taskable_id,
                  'name' => taskable.human_display_id
                }
              ])
            end
          end
        end
      end

      context 'when account is in MSP', account_mode: :msp do
        include_examples 'workspace multi select filter'
      end
    end
  end

  describe '#update' do
    before(:each) do
      stub_private_api
      @agent.make_current
    end

    after(:each) do
      stub_public_api
    end

    it 'should throw validation error for invalid filter id' do
      put :update, construct_params( { id: 12345678 } )
      expect(response).to have_http_status(404)
    end

    it 'should throw validation error when try to update empty filter name' do
      custom_filter = create_task_filter
      put :update, construct_params( { id: custom_filter.id, name: '' } )
      resp = JSON.parse(response.body)
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(resp['errors']).to match_json_expression([bad_request_error_pattern('name', 'Has 0 characters, it can have maximum of 255 characters', code: 'invalid_value')])
    end

    it 'should throw validation when try to update with invalid visibility' do
      custom_filter = create_task_filter
      put :update, construct_params( { id: custom_filter.id, visibility: 10 } )
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      resp = JSON.parse(response.body)
      expect(resp['errors']).to match_json_expression([bad_request_error_pattern('visibility', "It should be one of these values: '#{Admin::UserAccess::VISIBILITY_NAMES_BY_KEY.keys.join(',')}'", code: 'invalid_value')])
    end

    it 'should update basic task filter details' do
      custom_filter = create_task_filter
      updated_name = Faker::Lorem.characters(number: 5)
      put :update, construct_params( { id: custom_filter.id, name: updated_name, visibility: 3 } )
      resp = JSON.parse(response.body)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(resp.dig('task_filter', 'name')).to eq(updated_name)
    end

    it 'should able to update visibility with selected groups' do
      custom_filter = create_task_filter
      updated_group = create_group_with_agents(@account, { agent_list: [@agent.id] } )
      put :update, construct_params( { id: custom_filter.id, visibility: 2, group_id: updated_group.id } )
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      resp = JSON.parse(response.body)
      expect(resp.dig('task_filter', 'visibility')).to eq(2)
      expect(resp.dig('task_filter', 'group_id')).to eq(updated_group.id)
    end

    it 'should update visibility with only me' do
      custom_filter = create_task_filter(visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents])
      put :update, construct_params( { id: custom_filter.id, visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] } )
      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('task_filter', 'visibility')).to eq(Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me])
    end

    context 'when msp_ws_multi_select is enabled' do
      shared_examples 'workspace multi select filter' do
        before do
          @account.enable_msp_ws_multi_select!
        end

        after do
          @account.clear_msp_ws_multi_select!
        end

        let(:custom_filter) { create_task_filter }
        let(:workspaces) { Array.new(3) { create_workspaces(template_type: Workspace::TEMPLATE_TYPE[:global]) } }
        let(:additional_query_hash) do
          {
            condition: 'workspace_id',
            operator: 'is_in',
            type: 'default',
            value: workspaces.map { |ws| { id: ws.display_id.to_s } }
          }
        end
        let(:updated_query_hash) do
          default_task_filter_query_params.tap do |hash|
            hash.push(additional_query_hash)
          end
        end

        it 'updates a filter with workspace multi select' do
          put :update, construct_params( { id: custom_filter.id, query_hash: updated_query_hash, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID } )
          expect(response).to have_http_status(:ok)
          expect(parsed_response['task_filter']['query_hash']).to include(
            {
              'condition' => 'workspace_id',
              'operator' => 'is_in',
              'ff_name' => 'default',
              'value' => workspaces.map { |ws| ws.display_id.to_s },
              'type' => 'default'
            }
          )
        end

        context 'when autocomplete limit is reached' do
          before do
            stub_const('Task::FilterConstants::AUTOCOMPLETE_LIMIT', 2)
          end

          it 'does not update a filter' do
            put :update, construct_params( { id: custom_filter.id, query_hash: updated_query_hash, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID } )
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to match_json_expression([
              bad_request_error_pattern('query_hash[3]', 'value: It should only contain elements that have maximum of 2 key/value pairs', code: 'invalid_value')
            ])
          end
        end
      end

      context 'when account is in ITSM' do
        include_examples 'workspace multi select filter'
      end

      context 'when account is in MSP', account_mode: :msp do
        include_examples 'workspace multi select filter'
      end
    end
  end

  describe 'starred filters' do

    before(:each) do
      @agent.make_current
    end

    it 'should star task filter view' do
      task_filter_id = Task::Filters::CustomTaskFilter.default_views.first[:id]
      put :star, controller_params({ id: task_filter_id })
      resp = JSON.parse(response.body)
      expect(resp['starred_task_filters']).to be_eql([task_filter_id])
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should not star task filter for already starred views' do
      task_filter_id = Task::Filters::CustomTaskFilter.default_views.first[:id]
      put :star, controller_params({ id: task_filter_id })
      resp = JSON.parse(response.body)
      expect(resp['starred_task_filters']).to be_eql([task_filter_id])
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should unstar task filter view' do
      task_filter_id = Task::Filters::CustomTaskFilter.default_views.first[:id]
      put :unstar, controller_params({ id: task_filter_id })
      resp = JSON.parse(response.body)
      expect(resp['starred_task_filters']).to be_eql([])
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should not unstar task filter for normal filter view' do
      task_filter_id = Task::Filters::CustomTaskFilter.default_views.first[:id]
      put :unstar, controller_params({ id: task_filter_id })
      resp = JSON.parse(response.body)
      expect(resp['starred_task_filters']).to be_eql([])
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    end
  end
end
