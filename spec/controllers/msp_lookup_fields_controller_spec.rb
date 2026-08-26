# frozen_string_literal: true

require 'spec_helper'

describe LookupFieldsController, account_mode: :msp, type: :controller do
  include APIAuthHelper
  include LookupFieldsHelper
  include WorkspaceHelper
  include TicketHelper
  include WorkspaceTestHelper
  include ClientHelper

  setup :activate_authlogic

  before_all do
    @domain_name = "#{Faker::Lorem.characters(number: 10)}.in"
  end

  before(:each) do
    log_in(@agent)
  end

  describe 'GET #choices' do
    describe 'ticket workspace param resolution' do
      let(:primary_workspace) do
        @account.workspaces.find_by!(display_id: Workspace.primary_workspace_display_id)
      end

      let(:test_field_alias) { "lf_ws_#{Faker::Lorem.characters(number: 8)}" }
      let(:lookup_data_source) { 0 }

      before do
        @account.make_current
        allow_any_instance_of(LookupFieldsController)
          .to receive(:lookup_datasource)
                .and_return({ results: [] })
      end

      it 'uses workspace_id when present' do
        primary_workspace.make_current
        lookup_field = create_ticket_lookup_field(
          field_alias: "#{test_field_alias}_ws",
          data_source: lookup_data_source,
          workspace_id: primary_workspace.display_id
        )
        get :choices, format: 'json', params: {
          module: 'ticket',
          field_name: lookup_field.name,
          workspace_id: primary_workspace.display_id
        }
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['results']).to eq([])
      end

      it 'uses belongs_to_workspace_id when workspace_id is absent' do
        primary_workspace.make_current
        lookup_field = create_ticket_lookup_field(
          field_alias: "#{test_field_alias}_belongs",
          data_source: lookup_data_source,
          workspace_id: primary_workspace.display_id
        )
        get :choices, format: 'json', params: {
          module: 'ticket',
          field_name: lookup_field.name,
          belongs_to_workspace_id: primary_workspace.display_id
        }
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['results']).to eq([])
      end

      it 'falls back to account.ticket_fields_from_cache when no workspace is resolved' do
        @account.make_current
        lookup_field = create_ticket_lookup_field(
          field_alias: "#{test_field_alias}_global",
          data_source: lookup_data_source,
          workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        )
        get :choices, format: 'json', params: { module: 'ticket', field_name: lookup_field.name }
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['results']).to eq([])
      end
    end

    context 'when account mode is MSP', account_mode: :msp do
      context 'module is ticket' do
        context '#department lookup data sources' do
          before do
            @test_workspace = create_workspace(primary: false)
            @department_lf = create_ticket_lookup_field({ field_alias: Faker::Lorem.word, data_source: 5, workspace_id: @test_workspace.display_id })
            @local_department = @account.departments.create(name: 'test_dep1', workspace_id: @test_workspace.display_id)
            @primary_department = @account.departments.create(name: 'test_dep2', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
          end

          context 'when no workspace_id is provided' do
            let(:requester) { add_new_user(@account, { email: "#{Faker::Name.first_name}@#{@domain_name}", name: Faker::Name.first_name, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }) }

            before { log_in(requester) }

            it 'returns all departments matching the search text in user accessible workspaces' do
              get :choices, params: { q: 'test_dep', qf: 'value', module: 'ticket', field_name: @department_lf.name }
              expect(parsed_response['results'].length).to eq(1)
              expect(parsed_response['results'][0]['value']).to eq(@primary_department.name)
            end
          end

          context 'when no workspace_id is provided' do
            context 'when include_workspace is true' do
              it 'returns all matching departments' do
                get :choices, params: { q: 'test_dep', qf: 'value', module: 'ticket', field_name: @department_lf.name, include_workspace: 'true' }
                expect(parsed_response['results'].length).to eq(2)
              end
            end
          end

          it 'returns only departments belonging to the specified workspace when workspace_id is provided and include_workspace is true' do
            get :choices, params: { q: 'test_dep', qf: 'value', module: 'ticket', field_name: @department_lf.name, include_workspace: 'true', workspace_id: @test_workspace.display_id }
            expect(parsed_response['results'].length).to eq(1) # Only primary_department should be returned
            res = parsed_response['results'].first
            expect(res['id']).to eq(@local_department.id)
            expect(res['value']).to eq(@local_department.name)
          end

          context 'when multiple workspace_ids are provided', testID: %w(61761711 61761701) do
            it 'returns all departments belonging to the specified workspaces' do
              get :choices, params: { q: 'test_dep', qf: 'value', module: 'ticket', field_name: @department_lf.name, include_workspace: 'true', workspace_id: "#{@test_workspace.display_id}, #{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}" }
              expect(parsed_response['results'].length).to eq(2)
            end
          end

          context 'when msp_ws_multi_select flag is enabled' do
            before(:each) do
              @account.enable_msp_ws_multi_select!
            end

            after(:each) do
              @account.clear_msp_ws_multi_select!
            end

            context 'when workspace_name is provided and include_workspace is true', testID: %w(61761691 61761675) do
              it 'returns all departments belonging to the specified workspace' do
                get :choices, params: { q: @test_workspace.name, qf: 'value', module: 'ticket', field_name: @department_lf.name, include_workspace: 'true' }
                expect(parsed_response['results'].length).to eq(1)
                res = parsed_response['results'].first
                expect(res['id']).to eq(@local_department.id)
                expect(res['value']).to eq(@local_department.name)
              end
            end
          end

          context 'when msp_ws_multi_select flag is disabled' do
            before(:each) do
              @account.clear_msp_ws_multi_select!
            end

            context 'when workspace_name is provided and include_workspace is true' do
              it 'returns empty array' do
                get :choices, params: { q: @test_workspace.name, qf: 'value', module: 'ticket', field_name: @department_lf.name, include_workspace: 'true' }
                expect(parsed_response['results']).to be_empty
              end
            end
          end

          context 'when msp_client_acl flag is enabled' do
            let(:agent_role) { create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:manage_tickets])  }
            let(:agent) { add_agent(@account, { role: agent_role.id, user_roles_attributes: [{ role_id: agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'], workspace_id: @test_workspace.display_id }] }) }

            before do
              allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
              allow_any_instance_of(Account).to receive(:msp_ws_multi_select?).and_return(true)
              agent.make_current
              log_in(agent)
            end

            context 'when agent has access to the workspace' do
              let(:agent) { add_agent(@account) }

              before do
                agent.user_roles.find_by(workspace_id: @test_workspace.display_id).destroy
                agent.workspace_privileges.find_by(workspace_id: @test_workspace.display_id).destroy
              end

              it 'returns no results' do
                get :choices, params: { q: 'test_dep', qf: 'value', module: 'ticket', field_name: @department_lf.name, include_workspace: 'true', workspace_id: @test_workspace.display_id }
                expect(parsed_response['results']).to be_empty
              end
            end

            context 'when agent has access to the workspace' do
              it 'returns departments belonging to the workspace' do
                get :choices, params: { q: 'test_dep', qf: 'value', module: 'ticket', field_name: @department_lf.name, include_workspace: 'true', workspace_id: @test_workspace.display_id }
                expect(parsed_response['results'].length).to eq(1)
              end

              context 'when multiple workspace_ids are provided' do
                it 'returns departments belonging to the permissible workspaces' do
                  get :choices, params: { q: 'test_dep', qf: 'value', module: 'ticket', field_name: @department_lf.name, include_workspace: 'true', workspace_id: "#{@test_workspace.display_id}, #{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}" }
                  expect(parsed_response['results'].length).to eq(1)
                end
              end

              context 'when workspace_ids are not provided' do
                it 'returns departments belonging to the permissible workspaces' do
                  get :choices, params: { q: 'test_dep', qf: 'value', module: 'ticket', field_name: @department_lf.name, include_workspace: 'true' }
                  expect(parsed_response['results'].length).to eq(1)
                end
              end
            end
          end

          it 'returns an empty result if the department exists but does not belong to the specified workspace_id' do
            get :choices, params: { q: 'test_dep', qf: 'value', module: 'ticket', field_name: @department_lf.name, include_workspace: 'true', workspace_id: 99 }
            expect(parsed_response['results'].length).to be_zero # should return empty since no department belongs to workspace 99
          end

          it 'does not add workspace when department is nil' do
            allow_any_instance_of(Account).to receive(:departments).and_return(Itil::Department.none)
            results = [{ id: @local_department.id, value: @local_department.name, workspace_id: @local_department.workspace_id }]
            result = Itil::Department.lookup_choices_for('test_dep1', [{ 'name' => 'workspace_name', 'operator' => 'is', 'value' => 'test_dep' }], :departments, true)
            expect(result).to eq(results)
            result.each do |entry|
              expect(entry).not_to have_key(:workspace)
            end
          end
        end

        context '#contacts lookup data sources' do
          before do
            @requester_lf = create_ticket_lookup_field({ field_alias: Faker::Lorem.word, data_source: 1, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
            @requester1 = add_new_user(@account, { email: "#{Faker::Name.first_name}@#{@domain_name}", name: LookupFieldsHelper::REQUESTER_NAME_1, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
            @requester2 = add_new_user(@account, { email: "#{Faker::Name.first_name}@#{@domain_name}", name: LookupFieldsHelper::REQUESTER_NAME_1, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
          end

          it 'returns all requesters matching the search text, regardless of their workspace, when no belongs_to_workspace_id is provided' do
            get :choices, params: { q: LookupFieldsHelper::REQUESTER_NAME_1, qf: 'value', module: 'ticket', field_name: @requester_lf.name }
            json_response = parse_json(response)
            expect(json_response['results'].length).to eq(2) # both requesters returned
            ids = json_response['results'].map { |res| res['id'] }
            emails = json_response['results'].map { |res| res['email'] }
            expect(ids).to include(@requester1.id, @requester2.id)
            expect(emails).to include(@requester1.email, @requester2.email)
          end

          it 'returns only the requesters belonging to the specified workspace when belongs_to_workspace_id is provided and include_workspace is true' do
            get :choices, params: { q: LookupFieldsHelper::REQUESTER_NAME_1, qf: 'value', module: 'ticket', field_name: @requester_lf.name, include_workspace: 'true', belongs_to_workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
            json_response = parse_json(response)
            expect(json_response['results'].length).to eq(1) # only requester1 is in PRIMARY_WORKSPACE_DISPLAY_ID
            res = json_response['results'].first
            expect(res['id']).to eq(@requester1.id)
            expect(res['email']).to eq(@requester1.email)
          end

          context 'when msp_ws_multi_select flag is enabled' do
            before(:each) do
              @account.enable_msp_ws_multi_select!
            end

            after(:each) do
              @account.clear_msp_ws_multi_select!
            end

            context 'when workspace_name is provided and include_workspace is true', testID: %w(61761693 61761677) do
              it 'returns all requesters belonging to the specified workspace' do
                get :choices, params: { q: Workspace.primary_workspace.name, qf: 'value', module: 'ticket', field_name: @requester_lf.name, include_workspace: 'true' }
                expect(parsed_response['results'].length).to eq(2)
                expect(parsed_response['results'].map { |r| r['id'] }).to include(@requester1.id)
                res_for_requester1 = parsed_response['results'].find { |r| r['id'] == @requester1.id }
                expect(res_for_requester1).to be_present
                expect(res_for_requester1['email']).to eq(@requester1.email)
              end
            end
          end

          context 'when msp_ws_multi_select flag is disabled' do
            before(:each) do
              @account.clear_msp_ws_multi_select!
            end

            context 'when workspace_name is provided and include_workspace is true' do
              it 'returns empty array' do
                get :choices, params: { q: Workspace.primary_workspace.name, qf: 'value', module: 'ticket', field_name: @requester_lf.name, include_workspace: 'true' }
                expect(parsed_response['results']).to be_empty
              end
            end
          end

          context 'when msp_client_acl flag is enabled' do
            let(:new_workspace) { create_workspaces(template_type: Workspace::TEMPLATE_TYPE[:it]) }
            let(:agent_role) { create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:manage_tickets])  }
            let(:agent) { add_agent(@account, { role: agent_role.id, user_roles_attributes: [{ role_id: agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'], workspace_id: new_workspace.display_id }] }) }
            let!(:requester3) { add_new_user(@account, { email: "#{Faker::Name.first_name}@#{@domain_name}", name: LookupFieldsHelper::REQUESTER_NAME_1, workspace_id: new_workspace.display_id }) }

            before do
              allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
              allow_any_instance_of(Account).to receive(:msp_ws_multi_select?).and_return(true)
              agent.make_current
              log_in(agent)
            end

            context 'when agent has access to the workspace' do
              let(:agent) { add_agent(@account) }

              before do
                agent.user_roles.find_by(workspace_id: new_workspace.display_id).destroy
                agent.workspace_privileges.find_by(workspace_id: new_workspace.display_id).destroy
              end

              it 'returns no results' do
                get :choices, params: { q: LookupFieldsHelper::REQUESTER_NAME_1, qf: 'value', module: 'ticket', field_name: @requester_lf.name, include_workspace: 'true', belongs_to_workspace_id: "#{new_workspace.display_id}, #{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}" }
                expect(parsed_response['results']).to be_empty
              end
            end

            context 'when agent has access to the workspace' do
              context 'when multiple workspace_ids are provided' do
                it 'returns contacts belonging to the permissible workspaces' do
                  get :choices, params: { q: LookupFieldsHelper::REQUESTER_NAME_1, qf: 'value', module: 'ticket', field_name: @requester_lf.name, include_workspace: 'true', belongs_to_workspace_id: "#{new_workspace.display_id}, #{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}" }
                  expect(parsed_response['results'].length).to eq(1)
                end
              end

              context 'when workspace_ids are not provided' do
                it 'returns contacts belonging to the permissible workspaces' do
                  get :choices, params: { q: LookupFieldsHelper::REQUESTER_NAME_1, qf: 'value', module: 'ticket', field_name: @requester_lf.name, include_workspace: 'true' }
                  expect(parsed_response['results'].length).to eq(1)
                end
              end
            end
          end

          it 'returns an empty result if the requester exists but is not mapped to the specified belongs_to_workspace_id' do
            get :choices, params: { q: LookupFieldsHelper::REQUESTER_NAME_1, qf: 'value', module: 'ticket', field_name: @requester_lf.name, include_workspace: 'true', belongs_to_workspace_id: 99 }
            json_response = parse_json(response)
            expect(json_response['results'].length).to eq(0) # should return empty as no requester belongs to workspace 99
          end

          context 'when user does not have access to specific workspace in belongs_to_workspace_id' do
            let(:requester) { add_new_user(@account, { email: "#{Faker::Name.first_name}@#{@domain_name}", name: Faker::Name.first_name, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }) }

            before { log_in(requester) }

            it 'returns empty results' do
              get :choices, params: { q: LookupFieldsHelper::REQUESTER_NAME_1, qf: 'value', module: 'ticket', field_name: @requester_lf.name, include_workspace: 'true', belongs_to_workspace_id: Client::MSP_CLIENT_DISPLAY_ID }
              expect(parsed_response['results'].length).to be_zero
            end
          end

          it 'returns empty when only agents exist but searching for requesters' do
            @requester1.destroy
            @requester2.destroy
            @agent = add_new_user(@account, { email: 'agent@example.com', name: LookupFieldsHelper::AGENT_NAME_1, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
            get :choices, params: { q: LookupFieldsHelper::REQUESTER_NAME_1, qf: 'value', module: 'ticket', field_name: @requester_lf.name }
            json_response = parse_json(response)
            expect(json_response['results'].length).to eq(0)
          end
        end

        context '#agents lookup data sources' do
          before do
            @account.clear_msp_ws_multi_select!
            @account.workspaces.create(name: 'MSP Client', state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it]).make_current
            @agent_lf = create_ticket_lookup_field({ field_alias: Faker::Lorem.word, data_source: 1, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
            @agent1 = add_new_user(@account, { email: "#{Faker::Name.first_name}@#{@domain_name}", name: LookupFieldsHelper::AGENT_NAME_1, workspace_id: Client::MSP_CLIENT_DISPLAY_ID })
            @agent2 = add_new_user(@account, { email: "#{Faker::Name.first_name}@#{@domain_name}", name: LookupFieldsHelper::AGENT_NAME_1, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
          end

          it 'returns all agents matching the search text, regardless of their workspace, when no belongs_to_workspace_id is provided' do
            get :choices, params: { q: LookupFieldsHelper::AGENT_NAME_1, qf: 'value', module: 'ticket', field_name: @agent_lf.name }
            json_response = parse_json(response)
            expect(json_response['results'].length).to eq(2) # both agents returned
            ids = json_response['results'].map { |res| res['id'] }
            emails = json_response['results'].map { |res| res['email'] }
            expect(ids).to include(@agent1.id, @agent2.id)
            expect(emails).to include(@agent1.email, @agent2.email)
          end

          it 'returns only the agents belonging to the specified workspace when belongs_to_workspace_id is provided and include_workspace is true' do
            get :choices, params: { q: LookupFieldsHelper::AGENT_NAME_1, qf: 'value', module: 'ticket', field_name: @agent_lf.name, include_workspace: 'true', belongs_to_workspace_id: Client::MSP_CLIENT_DISPLAY_ID }
            json_response = parse_json(response)
            expect(json_response['results'].length).to eq(1) # only agent1 is in MSP_CLIENT_DISPLAY_ID
            res = json_response['results'].first
            expect(res['id']).to eq(@agent1.id)
            expect(res['email']).to eq(@agent1.email)
          end

          context 'when msp_ws_multi_select flag is enabled' do
            before(:each) do
              @account.enable_msp_ws_multi_select!
            end

            after(:each) do
              @account.clear_msp_ws_multi_select!
            end

            context 'when workspace_name is provided and include_workspace is true', testID: %w(61761694 61761678) do
              it 'returns all agents belonging to the specified workspace' do
                get :choices, params: { q: @account.workspaces.find_by(display_id: Client::MSP_CLIENT_DISPLAY_ID).name, qf: 'value', module: 'ticket', field_name: @agent_lf.name, include_workspace: 'true' }
                expect(parsed_response['results'].length).to eq(1)
                res = parsed_response['results'].first
                expect(res['id']).to eq(@agent1.id)
                expect(res['email']).to eq(@agent1.email)
              end
            end
          end

          context 'when msp_ws_multi_select flag is disabled' do
            before(:each) do
              @account.clear_msp_ws_multi_select!
            end

            context 'when workspace_name is provided and include_workspace is true' do
              it 'returns empty array' do
                get :choices, params: { q: @account.workspaces.find_by(display_id: Client::MSP_CLIENT_DISPLAY_ID).name, qf: 'value', module: 'ticket', field_name: @agent_lf.name, include_workspace: 'true' }
                expect(parsed_response['results']).to be_empty
              end
            end
          end

          it 'returns an empty result if the agents exists but is not mapped to the specified belongs_to_workspace_id' do
            get :choices, params: { q: LookupFieldsHelper::AGENT_NAME_1, qf: 'value', module: 'ticket', field_name: @agent_lf.name, include_workspace: 'true', belongs_to_workspace_id: Faker::Number.number(digits: 8) }
            json_response = parse_json(response)
            expect(json_response['results'].length).to eq(0) # should return empty as no agent belongs to workspace 99
          end

          it 'returns empty when only requesters exist but searching for agents' do
            @agent1.destroy
            @agent2.destroy
            @requester = add_new_user(@account, { email: 'requester@example.com', name: LookupFieldsHelper::REQUESTER_NAME_1, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
            get :choices, params: { q: LookupFieldsHelper::AGENT_NAME_1, qf: 'value', module: 'ticket', field_name: @agent_lf.name }
            json_response = parse_json(response)
            expect(json_response['results'].length).to eq(0)
          end
        end

        context '#locations lookup data sources' do
          before do
            @test_workspace = create_workspace(primary: false)
            @location_lf = create_ticket_lookup_field({ field_alias: Faker::Lorem.word, data_source: 0, workspace_id: @test_workspace.display_id })
            @local_location = @account.cmdb_locations.create(name: 'test_loc1', workspace_id: @test_workspace.display_id)
            @primary_location = @account.cmdb_locations.create(name: 'test_loc2', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
          end

          it 'returns all locations matching the search text, regardless of workspace, when no workspace_id is provided' do
            get :choices, params: { q: 'test_loc', qf: 'value', module: 'ticket', field_name: @location_lf.name }
            json_response = parse_json(response)
            expect(json_response['results'].length).to eq(2)
            ids = json_response['results'].map { |res| res['id'] }
            names = json_response['results'].map { |res| res['value'] }
            expect(ids).to include(@local_location.id, @primary_location.id)
            expect(names).to include(@local_location.name, @primary_location.name)
            expect(json_response['results'][0]['workspace_id'].present?).to be_truthy
            expect(json_response['results'][0].key?('workspace')).to be_falsey
          end

          context 'when msp_ws_multi_select flag is enabled' do
            before(:each) do
              @account.enable_msp_ws_multi_select!
            end

            after(:each) do
              @account.clear_msp_ws_multi_select!
            end

            context 'when workspace_name is provided and include_workspace is true', testID: %w(61761692 61761676) do
              it 'returns all locations belonging to the specified workspace' do
                get :choices, params: { q: @account.workspaces.find_by(display_id: @test_workspace.display_id).name, qf: 'value', module: 'ticket', field_name: @location_lf.name, include_workspace: 'true' }
                expect(parsed_response['results'].length).to eq(1)
                res = parsed_response['results'].first
                expect(res['id']).to eq(@local_location.id)
                expect(res['value']).to eq(@local_location.name)
              end
            end
          end

          context 'when msp_ws_multi_select flag is disabled' do
            before(:each) do
              @account.clear_msp_ws_multi_select!
            end

            context 'when workspace_name is provided and include_workspace is true' do
              it 'returns empty array' do
                get :choices, params: { q: @account.workspaces.find_by(display_id: @test_workspace.display_id).name, qf: 'value', module: 'ticket', field_name: @location_lf.name, include_workspace: 'true' }
                expect(parsed_response['results']).to be_empty
              end
            end
          end

          context 'when msp_client_acl flag is enabled' do
            let(:agent_role) { create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:manage_tickets])  }
            let(:agent) { add_agent(@account, { role: agent_role.id, user_roles_attributes: [{ role_id: agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'], workspace_id: @test_workspace.display_id }] }) }

            before do
              allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
              allow_any_instance_of(Account).to receive(:msp_ws_multi_select?).and_return(true)
              agent.make_current
              log_in(agent)
            end

            context 'when agent has access to the workspace' do
              let(:agent) { add_agent(@account) }

              before do
                agent.user_roles.find_by(workspace_id: @test_workspace.display_id).destroy
                agent.workspace_privileges.find_by(workspace_id: @test_workspace.display_id).destroy
              end

              it 'returns no results' do
                get :choices, params: { q: 'test_loc', qf: 'value', module: 'ticket', field_name: @location_lf.name, include_workspace: 'true', workspace_id: "#{@test_workspace.display_id}, #{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}" }
                expect(parsed_response['results']).to be_empty
              end
            end

            context 'when agent has access to the workspace' do
              context 'when multiple workspace_ids are provided' do
                it 'returns locations belonging to the permissible workspaces' do
                  get :choices, params: { q: 'test_loc', qf: 'value', module: 'ticket', field_name: @location_lf.name, include_workspace: 'true', workspace_id: "#{@test_workspace.display_id}, #{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}" }
                  expect(parsed_response['results'].length).to eq(1)
                end
              end

              context 'when workspace_ids are not provided' do
                it 'returns locations belonging to the permissible workspaces' do
                  get :choices, params: { q: 'test_loc', qf: 'value', module: 'ticket', field_name: @location_lf.name, include_workspace: 'true' }
                  expect(parsed_response['results'].length).to eq(1)
                end
              end
            end
          end

          it 'returns all matching locations when no workspace_id is provided but include_workspace is true' do
            get :choices, params: { q: 'test_loc', qf: 'value', module: 'ticket', field_name: @location_lf.name, include_workspace: 'true' }
            json_response = parse_json(response)
            expect(json_response['results'].length).to eq(2)
            expect(json_response['results'][0].key?('workspace')).to be_truthy
          end

          it 'returns only locations belonging to the specified workspace when workspace_id is provided and include_workspace is true' do
            get :choices, params: { q: 'test_loc', qf: 'value', module: 'ticket', field_name: @location_lf.name, include_workspace: 'true', workspace_id: @test_workspace.display_id }
            json_response = parse_json(response)
            expect(json_response['results'].length).to eq(1)
            res = json_response['results'].first
            expect(res['id']).to eq(@local_location.id)
            expect(res['value']).to eq(@local_location.name)
            expect(res['workspace']['id']).to eq(@test_workspace.display_id)
          end

          it 'returns an empty result if the location exists but does not belong to the specified workspace_id' do
            get :choices, params: { q: 'test_loc', qf: 'value', module: 'ticket', field_name: @location_lf.name, include_workspace: 'true', workspace_id: 99 }
            json_response = parse_json(response)
            expect(json_response['results'].length).to eq(0)
          end
        end
      end

      context 'module is service_catalog' do
        let(:client1) { create_client(@account, state: Workspace::WORKSPACE_STATE[:published]) }
        let(:client2) { create_client(@account, state: Workspace::WORKSPACE_STATE[:published]) }
        let(:category) { create_service_category }
        let(:user) { add_new_user(@account, workspace_id: client1.display_id) }
        let(:agent) { add_test_agent(@account, role: Role.find_by(name: 'Account Admin').id) }

        before do
          log_in(user)
          @account.features.service_catalog.create
          category
        end

        after do
          @account.features.service_catalog.destroy
        end

        context '#department lookup data sources' do
          before(:each) do
            @item = create_service_item_with_departments_lookup_fields(category.id)
            @item.update(workspace_id: client1.display_id)
            SidekiqWorker.enqueue(CatalogItemFormserv, { item_id: @item.id, to_db: true })
            @field = @item.fields.first
            @client1_department = @account.departments.create(name: 'test_sr_dep1', workspace_id: client1.display_id)
            @client2_department = @account.departments.create(name: 'test_sr_dep2', workspace_id: client2.display_id)
          end

          context 'when the requester has only client1 access' do
            it 'returns only client1 departments matching the search text in user accessible workspaces' do
              get :choices, params: { q: 'test_sr_dep', qf: 'value', module: 'service_catalog', item_id: @item.id, field_name: @field.name }
              expect(parsed_response['results'].length).to eq(1)
              expect(parsed_response['results'][0]['value']).to eq(@client1_department.name)
            end

            context 'when multiple workspace_ids are provided' do
              it 'returns only client1 departments belonging to the specified workspaces' do
                get :choices, params: { q: 'test_sr_dep', qf: 'value', module: 'service_catalog', item_id: @item.id, field_name: @field.name, workspace_id: "#{client1.display_id}, #{client2.display_id}" }
                expect(parsed_response['results'].length).to eq(1)
                expect(parsed_response['results'][0]['value']).to eq(@client1_department.name)
              end
            end
          end

          context 'when the agent has admin access' do
            before(:each) do
              log_in(agent)
            end

            context 'when multiple workspace_ids are provided' do
              it 'returns all departments belonging to the specified workspaces' do
                get :choices, params: { q: 'test_sr_dep', qf: 'value', module: 'service_catalog', item_id: @item.id, field_name: @field.name, workspace_id: "#{client1.display_id}, #{client2.display_id}" }
                expect(parsed_response['results'].length).to eq(2)
                expect(parsed_response['results'].map { |res| res['id'] }).to include(@client1_department.id, @client2_department.id)
                expect(parsed_response['results'].map { |res| res['value'] }).to include(@client1_department.name, @client2_department.name)
              end
            end
          end

          it 'returns all matching departments when workspace_id is provided' do
            get :choices, params: { q: 'test_sr_dep', qf: 'value', module: 'service_catalog', item_id: @item.id, field_name: @field.name, workspace_id: client1.display_id }
            expect(parsed_response['results'].length).to eq(1)
            expect(parsed_response['results'].first['id']).to eq(@client1_department.id)
            expect(parsed_response['results'].first['value']).to eq(@client1_department.name)
          end

          it 'returns an empty result if the department exists but does not belong to the specified workspace_id' do
            get :choices, params: { q: 'test_sr_dep', qf: 'value', module: 'service_catalog', item_id: @item.id, field_name: @field.name, workspace_id: Faker::Number.number.to_i }
            expect(parsed_response['results'].length).to be_zero
          end
        end

        context '#contacts lookup data sources' do
          before(:each) do
            @item = create_service_item_with_requester_lookup_fields(category.id)
            @item.update(workspace_id: client1.display_id)
            SidekiqWorker.enqueue(CatalogItemFormserv, { item_id: @item.id, to_db: true })
            @field = @item.fields.first
            @requester1 = add_new_user(@account, { email: "#{Faker::Name.first_name}@#{@domain_name}", name: 'sr_requester_1', workspace_id: client1.display_id })
            @requester2 = add_new_user(@account, { email: "#{Faker::Name.first_name}@#{@domain_name}", name: 'sr_requester_2', workspace_id: client2.display_id })
          end

          context 'when the requester has only client1 access' do
            it 'returns only client1 requesters matching the search text, regardless of their workspace, when no belongs_to_workspace_id is provided' do
              get :choices, params: { q: 'sr_requester', qf: 'value', module: 'service_catalog', item_id: @item.id, field_name: @field.name }
              expect(parsed_response['results'].length).to eq(1)
              expect(parsed_response['results'].map { |res| res['id'] }).to include(@requester1.id)
              expect(parsed_response['results'].map { |res| res['email'] }).to include(@requester1.email)
            end

            context 'when multiple workspace_ids are provided' do
              it 'returns only client1 belonging to the specified workspaces' do
                get :choices, params: { q: 'sr_requester', qf: 'value', module: 'service_catalog', item_id: @item.id, field_name: @field.name, belongs_to_workspace_id: "#{client1.display_id}, #{client2.display_id}" }
                expect(parsed_response['results'].length).to eq(1)
                expect(parsed_response['results'].map { |res| res['id'] }).to include(@requester1.id)
                expect(parsed_response['results'].map { |res| res['email'] }).to include(@requester1.email)
              end
            end
          end

          it 'returns only the requesters belonging to the specified workspace when belongs_to_workspace_id is provided' do
            get :choices, params: { q: 'sr_requester', qf: 'value', module: 'service_catalog', item_id: @item.id, field_name: @field.name, belongs_to_workspace_id: client1.display_id }
            expect(parsed_response['results'].length).to eq(1)
            expect(parsed_response['results'].first['id']).to eq(@requester1.id)
            expect(parsed_response['results'].first['email']).to eq(@requester1.email)
          end

          context 'when invalid belongs_to_workspace_id is provided' do
            it 'returns an empty result' do
              get :choices, params: { q: 'sr_requester', qf: 'value', module: 'service_catalog', item_id: @item.id, field_name: @field.name, belongs_to_workspace_id: Faker::Number.number.to_i }
              expect(parsed_response['results'].length).to be_zero
            end
          end
        end

        context '#locations lookup data sources' do
          before do
            @item = create_service_item_with_location_lookup_fields(category.id, { 'data_source' => 1 })
            @item.update(workspace_id: client1.display_id)
            SidekiqWorker.enqueue(CatalogItemFormserv, { item_id: @item.id, to_db: true })
            @field = @item.fields.first
            @client1_location = @account.cmdb_locations.create(name: 'test_sr_loc1', workspace_id: client1.display_id)
            @client2_location = @account.cmdb_locations.create(name: 'test_sr_loc2', workspace_id: client2.display_id)
          end

          context 'when the requester has only client1 access' do
            it 'returns all locations matching the search text, regardless of workspace, when no workspace_id is provided' do
              get :choices, params: { q: 'test_sr_loc', qf: 'value', module: 'service_catalog', item_id: @item.id, field_name: @field.name }
              expect(parsed_response['results'].length).to eq(1)
              expect(parsed_response['results'].map { |res| res['id'] }).to include(@client1_location.id)
              expect(parsed_response['results'].map { |res| res['value'] }).to include(@client1_location.name)
            end

            context 'when multiple workspace_ids are provided' do
              it 'returns all locations belonging to the specified workspaces' do
                get :choices, params: { q: 'test_sr_loc', qf: 'value', module: 'service_catalog', item_id: @item.id, field_name: @field.name, workspace_id: "#{client1.display_id}, #{client2.display_id}" }
                expect(parsed_response['results'].length).to eq(1)
                expect(parsed_response['results'].map { |res| res['id'] }).to include(@client1_location.id)
                expect(parsed_response['results'].map { |res| res['value'] }).to include(@client1_location.name)
              end
            end
          end

          context 'when the agent has admin access' do
            before(:each) do
              log_in(agent)
            end

            context 'when multiple workspace_ids are provided' do
              it 'returns all locations belonging to the specified workspaces' do
                get :choices, params: { q: 'test_sr_loc', qf: 'value', module: 'service_catalog', item_id: @item.id, field_name: @field.name, workspace_id: "#{client1.display_id}, #{client2.display_id}" }
                expect(parsed_response['results'].length).to eq(2)
                expect(parsed_response['results'].map { |res| res['id'] }).to include(@client1_location.id, @client2_location.id)
                expect(parsed_response['results'].map { |res| res['value'] }).to include(@client1_location.name, @client2_location.name)
              end
            end
          end

          it 'returns only locations that applicable to client1' do
            get :choices, params: { q: 'test_sr_loc', qf: 'value', module: 'service_catalog', item_id: @item.id, field_name: @field.name, workspace_id: client1.display_id }
            expect(parsed_response['results'].length).to eq(1)
            expect(parsed_response['results'].first['id']).to eq(@client1_location.id)
            expect(parsed_response['results'].first['value']).to eq(@client1_location.name)
          end

          context 'when user does not have access to specific client' do
            it 'returns empty results' do
              get :choices, params: { q: 'test_sr_loc', qf: 'value', module: 'service_catalog', item_id: @item.id, field_name: @field.name, workspace_id: client2.display_id }
              expect(parsed_response['results'].length).to be_zero
            end
          end

          it 'returns an empty result if the location exists but does not belong to the specified workspace_id' do
            get :choices, params: { q: 'test_sr_loc', qf: 'value', module: 'service_catalog', item_id: @item.id, field_name: @field.name, workspace_id: Faker::Number.number.to_i }
            expect(parsed_response['results'].length).to be_zero
          end

          context 'when the current user is nil' do
            before(:each) do
              allow_any_instance_of(User).to receive(:tagged_workspace_id).and_return(nil)
            end

            it 'returns empty results' do
              get :choices, params: { q: 'test_sr_loc', qf: 'value', module: 'service_catalog', item_id: @item.id, field_name: @field.name }
              expect(parsed_response['results'].length).to be_zero
            end
          end
        end
      end

      context 'Client ACL' do
        let(:client1) { create_client(@account, state: Workspace::WORKSPACE_STATE[:published]) }
        let(:client2) { create_client(@account, state: Workspace::WORKSPACE_STATE[:published]) }
        let(:it_supervisor_role) { @account.roles.find_by(name: Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME) }
        let(:user_role_attributes) do
          [
            { role_id: it_supervisor_role.id, workspace_id: [client1.display_id, client2.display_id], assignment_scope: 'entire_helpdesk' }
          ]
        end
        let!(:user) { add_agent(@account, { role: it_supervisor_role.id, user_roles_attributes: user_role_attributes }) }

        before do
          log_in(user)
          @account.enable_msp_client_acl!
        end

        after do
          @account.clear_msp_client_acl!
        end

        context 'for Department model' do
          let!(:dept1) { @account.departments.create(name: 'Dept 1', workspace_id: client1.display_id) }
          let!(:dept2) { @account.departments.create(name: 'Dept 2', workspace_id: client2.display_id) }

          context 'when user has access to all workspaces' do
            it 'returns all departments with workspace_ids' do
              result = Itil::Department.lookup_value_with_ws([dept1.id, dept2.id], :departments)
              expect(result).to eq([[dept1.id, 'Dept 1', client1.display_id], [dept2.id, 'Dept 2', client2.display_id]])
            end
          end

          context 'when user has no access to manage_tickets workspace' do

            it 'filters out departments from workspaces' do
              User.current.user_workspaces(:manage_tickets).find_by(display_id: client2.display_id).destroy
              Itil::Department.instance_variable_set(:@permissible_workspace_ids, nil)
              result = Itil::Department.lookup_value_with_ws([dept1.id, dept2.id], :departments)
              expect(result).to eq([[dept1.id, 'Dept 1', client1.display_id]])
            end
          end
        end
      end
    end
  end
end
