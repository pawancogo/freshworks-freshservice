# frozen_string_literal: true
require_relative '../../spec_helper'

module Ticket
  RSpec.describe RelatedTicketsController, type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    include(::TicketHelper)
    include(::WorkspaceHelper)
    include(::WorkspacesHelper)
    include(::BusinessRuleHelper)
    include(::Archival::LegoUtil)
    include ControllerTestHelper

    before do
      setup
      common_setup
    end
    def common_setup
      stub_private_api
      @ticket = create_ticket
      stub_request(:any, /fs-attachment-test.s3.amazonaws.com/).to_return(status: 200, body: '', headers: ({}))
      allow_any_instance_of(::Search::V2::QueryHandler).to receive(:query_results).and_return([@ticket])
    end
    def workspace_setup

      allow(Workspace).to receive(:current_workspace).and_return(@account.workspaces.primary_workspace)
      add_agent_to_workspace(@agent, privilege_list: (%w[helpdesk_actions manage_tickets]))
      allow_any_instance_of(Helpdesk::Ticket).to receive(:ticket_subject_style).and_return(nil)
    end
    it('related tickets with invalid ticket') do
      get(:fetch_child_tickets, controller_params(id: 'test'))
      assert_response(400)
      match_json([bad_request_error_pattern('id', 'It should be of type Positive Integer', code: 'datatype_mismatch')])
    end
    it('related tickets with spam ticket') do
      ticket = create_related_ticket({ spam: true }, true)
      get(:fetch_child_tickets, controller_params(id: ticket.display_id))
      assert_response(400)
      match_json([bad_request_error_pattern('related_ticket', 'related_tkts_not_allowed_for_this_tkt', code: 'invalid_value')])
    end
    it('related tickets with deleted ticket') do
      ticket = create_related_ticket({ deleted: true }, true)
      get(:fetch_child_tickets, controller_params(id: ticket.display_id))
      assert_response(400)
      match_json([bad_request_error_pattern('related_ticket', 'related_tkts_not_allowed_for_this_tkt', code: 'invalid_value')])
    end
    it('spam SR without related tkts or additional items') do
      parent_ticket = create_ticket(ticket_type: 'Service Request', spam: true)
      get(:fetch_child_tickets, controller_params(id: parent_ticket.display_id))
      assert_response(400)
      match_json([bad_request_error_pattern('related_ticket', 'related_tkts_not_allowed_for_this_tkt', code: 'invalid_value'), bad_request_error_pattern('parent_ticket', 'not_a_major_ticket', code: 'invalid_value')])
    end
    it('fetch archived child tickets') do
      begin
        (parent_ticket = create_related_ticket({}, true)
         child_ticket = update_child_ticket(parent_ticket)
         archive_child_ticket(child_ticket)
         get(:fetch_child_tickets, controller_params(id: parent_ticket.display_id, type: 'archived'))
         assert_response(200)
         response = parse_response(@response.body)
         expect(response.keys[0]).to(eq('child_tickets'))
         expect(response['child_tickets'].count).to(eq(1)))
      ensure
        parent_ticket&.destroy
        child_ticket&.destroy

      end
    end
    it('fetch archived child tickets when emp_onb_ofb_dashboard_enhancements') do
      begin
        (parent_ticket = create_related_ticket({}, true)
         child_ticket = update_child_ticket(parent_ticket)
         archive_child_ticket(child_ticket)
         get(:fetch_child_tickets, controller_params(id: parent_ticket.display_id, type: 'archived'))
         assert_response(200)
         response = parse_response(@response.body)
         expect(response.keys[0]).to(eq('child_tickets'))
         expect(response['child_tickets'].count).to(eq(1)))
      ensure
        parent_ticket&.destroy
        child_ticket&.destroy
      end
    end
    def archive_child_ticket(child_ticket)
      allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
      Archive::TicketWorker.new.perform(child_ticket.id)
    end
    def update_child_ticket(parent_ticket)
      child_ticket = parent_ticket.minor_tickets[0]
      child_ticket.updated_at = 2.years.ago
      child_ticket.status = 5
      child_ticket.save
      child_ticket
    end
    it('fetch child tickets') do
      parent_ticket = create_related_ticket({}, true)
      get(:fetch_child_tickets, controller_params(id: parent_ticket.display_id))
      assert_response(200)
      response = parse_response(@response.body)
      expect(response.keys[0]).to(eq('child_tickets'))
      expect(response['child_tickets'].count).to(eq(1))
    end

    it('fetch child tickets query_hash support') do
      parent_ticket = create_related_ticket({}, true)
      update_child_ticket(parent_ticket)
      query_hash = [{'value' => ['5'], 'condition' => 'status', 'operator' => 'is_in', 'type' => 'default'}]
      get(:fetch_child_tickets, controller_params(id: parent_ticket.display_id, query_hash: query_hash.to_json))
      assert_response(200)
      response = parse_response(@response.body)
      expect(response.keys[0]).to(eq('child_tickets'))
      expect(response['child_tickets'].count).to(eq(1))
    end
    it('fetch child tickets query_hash when filter is agent unassigned') do
      parent_ticket = create_related_ticket({}, true)
      update_child_ticket(parent_ticket)
      query_hash = [{'value' => ['-1'], 'condition' => 'responder_id', 'operator' => 'is_in', 'type' => 'default'}]
      get(:fetch_child_tickets, controller_params(id: parent_ticket.display_id, query_hash: query_hash.to_json))
      assert_response(200)
      response = parse_response(@response.body)
      expect(response.keys[0]).to(eq('child_tickets'))
      expect(response['child_tickets'].count).to(eq(1))
    end
    it('fetch child tickets query_hash when filter is agent me') do
      parent_ticket = create_related_ticket({}, true)
      update_child_ticket(parent_ticket)
      @account.users.first.make_current
      query_hash = [{'value' => ['0'], 'condition' => 'responder_id', 'operator' => 'is_in', 'type' => 'default'}]
      get(:fetch_child_tickets, controller_params(id: parent_ticket.display_id, query_hash: query_hash.to_json))
      assert_response(200)
      response = parse_response(@response.body)
      expect(response.keys[0]).to(eq('child_tickets'))
      expect(response['child_tickets'].count).to(eq(0))
    end
    it('fetch child tickets query_hash when filter is agent') do
      parent_ticket = create_related_ticket({}, true)
      update_child_ticket(parent_ticket)
      query_hash = [{'value' => [@account.users.first.id.to_s], 'condition' => 'responder_id', 'operator' => 'is_in', 'type' => 'default'}]
      get(:fetch_child_tickets, controller_params(id: parent_ticket.display_id, query_hash: query_hash.to_json))
      assert_response(200)
      response = parse_response(@response.body)
      expect(response.keys[0]).to(eq('child_tickets'))
      expect(response['child_tickets'].count).to(eq(0))
    end
    it('fetch child tickets query_hash when filter is status is unresolved') do
      parent_ticket = create_related_ticket({}, true)
      update_child_ticket(parent_ticket)
      query_hash = [{'value' => ['0'], 'condition' => 'status', 'operator' => 'is_in', 'type' => 'default'}]
      get(:fetch_child_tickets, controller_params(id: parent_ticket.display_id, query_hash: query_hash.to_json))
      assert_response(200)
      response = parse_response(@response.body)
      expect(response.keys[0]).to(eq('child_tickets'))
      expect(response['child_tickets'].count).to(eq(0))
    end
    it('fetch child tickets query_hash with invalid params') do
      parent_ticket = create_related_ticket({}, true)
      update_child_ticket(parent_ticket)
      query_hash = [{'value' => ['5'], 'operator' => 'is_in', 'type' => 'default'}]
      get(:fetch_child_tickets, controller_params(id: parent_ticket.display_id, query_hash: query_hash.to_json))
      assert_response(400)
      response = parse_response(@response.body)
      expect(response.values[1].first['code']).to(eq('invalid_value'))
      expect(response.values[1].first['message']).to(eq('condition: This field cannot be empty'))
    end
    it('fetch child tickets predecessor_ticket') do
      parent_ticket = create_related_ticket({}, true)
      parent_ticket.minor_tickets.first.successor_tickets_mappings = [TicketMappings.new(predecessor_ticket_id: parent_ticket.id)]
      get(:fetch_child_tickets, controller_params(id: parent_ticket.display_id))
      assert_response(200)
      response = parse_response(@response.body)
      expect(response.keys[0]).to(eq('child_tickets'))
      expect(response['child_tickets'].count).to(eq(1))
    end
    it('fetch child tickets query_hash support for global workspace') do
      allow(Workspace).to(receive(:multi_workspace_mode?).and_return(true))
      parent_ticket = create_related_ticket({}, true)
      update_child_ticket(parent_ticket)
      query_hash = [{'value' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, 'condition' => 'workspace_id', 'operator' => 'is', 'type' => 'default'}]
      get(:fetch_child_tickets, controller_params(id: parent_ticket.display_id, query_hash: query_hash.to_json))
      assert_response(200)
      response = parse_response(@response.body)
      expect(response.keys[0]).to(eq('child_tickets'))
      expect(response['child_tickets'].count).to(eq(1))
    end
    context 'when msp_ws_multi_select is true' do
      before do
        @account.enable_msp_ws_multi_select!
        allow(Workspace).to(receive(:multi_workspace_mode?).and_return(true))
      end

      after do
        @account.clear_msp_ws_multi_select!
      end

      let(:parent_ticket) { create_related_ticket({}, true) }
      let(:query_hash) { [{'value' => [{'id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}], 'condition' => 'workspace_id', 'operator' => 'is', 'type' => 'default'}].to_json }

      it('fetch child tickets query_hash support for global workspace') do
        update_child_ticket(parent_ticket)
        get(:fetch_child_tickets, controller_params(id: parent_ticket.display_id, query_hash: query_hash))
        expect(response).to have_http_status(:ok)
        expect(parsed_response.keys[0]).to eq('child_tickets')
        expect(parsed_response['child_tickets'].count).to eq(1)
      end
    end
    it('fetch child tickets with workspace') do
      begin
        (workspace_setup
         parent_ticket = create_related_ticket({ workspace_id: primary_workspace.display_id }, true)
         get(:fetch_child_tickets, controller_params(id: parent_ticket.display_id))
         assert_response(200)
         result = JSON.parse(response.body)['child_tickets']
         expect(primary_workspace.display_id).to(eq(result.first['workspace_id'])))
      ensure

      end
    end
    it('fetch child tickets with workspace single mode') do
      allow(Workspace).to(receive(:multi_workspace_mode?).and_return(false))
      workspace_setup
      parent_ticket = create_related_ticket({ workspace_id: primary_workspace.display_id }, true)
      get(:fetch_child_tickets, controller_params(id: parent_ticket.display_id))
      assert_response(200)
      result = JSON.parse(response.body)['child_tickets']
      expect(result.first.key?('workspace_id')).to(eq(true))
    end
    it('fetch parent ticket') do
      child_ticket = create_related_ticket({})
      get(:fetch_parent_ticket, controller_params(id: child_ticket.display_id))
      assert_response(200)
      response = parse_response(@response.body)
      expect(response.keys[0]).to(eq('parent_ticket'))
    end
    it('fetch parent ticket with workspace') do
      begin
        (workspace_setup
         child_ticket = create_related_ticket(workspace_id: primary_workspace.display_id)
         get(:fetch_parent_ticket, controller_params(id: child_ticket.display_id))
         assert_response(200)
         result = JSON.parse(response.body)['parent_ticket']
         expect(primary_workspace.display_id).to(eq(result['workspace_id'])))
      ensure

      end
    end
    it('fetch parent ticket with workspace single mode') do
      begin
        (allow(Workspace).to(receive(:multi_workspace_mode?).and_return(false))
         workspace_setup
         child_ticket = create_related_ticket(workspace_id: primary_workspace.display_id)
         get(:fetch_parent_ticket, controller_params(id: child_ticket.display_id))
         assert_response(200)
         result = JSON.parse(response.body)['parent_ticket']
         expect(result.key?('workspace_id')).to(eq(true)))
      ensure

      end
    end
    it('related tickets with orphan ticket') do
      orphan_ticket = create_ticket
      get(:fetch_child_tickets, controller_params(id: orphan_ticket.display_id))
      assert_response(400)
      match_json([bad_request_error_pattern('parent_ticket', 'not_a_major_ticket', code: 'invalid_value')])
    end
    it('assoc id with invalid value') do
      post(:associate_child_tickets, controller_params(id: @ticket.display_id, ticket_ids: (['test'])))
      assert_response(400)
      match_json(
        [bad_request_error_pattern_with_nested_field('ticket_ids', '[0]', 'It should be of type Positive Integer', code: 'datatype_mismatch')]
        )
    end
    it('associate with already associated tkt') do
      child_ticket = create_related_ticket({})
      post(:associate_child_tickets, controller_params(id: @ticket.display_id, ticket_ids: ([child_ticket.display_id])))
      result = JSON.parse(response.body)
      assert_response(207)
      expect(result['total_count']).to(eq(result['failed_count']))
      expect(result['errors'][0]['code']).to(eq('related_ticket_association_exists'))
    end
    it('associate with one already associated tkt and one valid ticket') do
      child_ticket = create_related_ticket({})
      parent_ticket = create_related_ticket({}, true)
      post(:associate_child_tickets, controller_params(id: parent_ticket.display_id, ticket_ids: ([child_ticket.display_id, @ticket.display_id])))
      result = JSON.parse(response.body)
      assert_response(207)
      expect(result['failed_count']).to(eq(1))
      expect(result['success_count']).to(eq(1))
    end
    it('associate with ticket without permission') do
      role = create_role( { name: Faker::Name.name, privilege_list: %w(manage_tickets 0 edit_ticket_properties)})
      role_arr = [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }]
      restricted_agent = add_agent(@account, name: Faker::Name.name, active: 1, user_roles_attributes: role_arr)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_agent.single_access_token, 'X')
      parent_ticket = create_related_ticket({}, true)
      parent_ticket.responder_id = restricted_agent.id
      parent_ticket.save!
      post(:associate_child_tickets, controller_params(id: parent_ticket.display_id, ticket_ids: ([@ticket.display_id])))
      result = JSON.parse(response.body)
      assert_response(207)
      expect(result['total_count']).to(eq(result['failed_count']))
      expect(result['errors'][0]['code']).to(eq('access_denied'))
    end
    it('associate child ticket') do
      parent_ticket = create_related_ticket({}, true)
      post(:associate_child_tickets, controller_params(id: parent_ticket.display_id, ticket_ids: ([@ticket.display_id])))
      assert_response(200)
      expect(@ticket.id.in?(parent_ticket.minor_tickets.map(&:id))).to(eq(true))
    end
    it('associate child ticket should fail with business rules enabled') do
      begin
        (allow_any_instance_of(Account).to(receive(:br_system_action_enabled?).and_return(true))
         stub_private_api
         br_create_options = { module_type: 1, flags: 13, rule_data: ({ form_type: 3, user_type: 1, rule_type: 3, action_data: ({ action: ([{ name: ([BusinessRules::Constants::ADD_CHILD_TICKET]), property: 'disable' }]) }), condition_data: ({ all: nil }) }) }
         rule = create_business_rule(br_create_options)
         parent_ticket = create_related_ticket({}, true)
         post(:associate_child_tickets, controller_params(id: parent_ticket.display_id, ticket_ids: ([@ticket.display_id])))
         assert_response(400))
      ensure

        rule.destroy
        parent_ticket.destroy
        stub_public_api
      end
    end
    it('single associate failure') do
      child_ticket1 = create_ticket
      child_ticket2 = create_ticket
      allow_any_instance_of(Helpdesk::MajorMinorTicket).to(receive(:save).and_return(false))
      post(:associate_child_tickets, controller_params(id: @ticket.display_id, ticket_ids: ([child_ticket1.display_id, child_ticket2.display_id])))

      assert_response(200)
    end

    it('remove minor ticket with minor tkt') do
      child_ticket = create_related_ticket
      delete(:remove_minor_ticket, controller_params(id: child_ticket.display_id, ticket_id: @ticket.display_id))
      assert_response(400)
      match_json([bad_request_error_pattern('parent_ticket', 'not_a_major_ticket', code: 'invalid_value')])
    end
    it('remove minor ticket') do
      parent_ticket = create_related_ticket({}, true)
      child_ticket = parent_ticket.minor_tickets.first
      delete(:remove_minor_ticket, controller_params(id: parent_ticket.display_id, ticket_id: child_ticket.display_id))
      assert_response(204)
      expect((not child_ticket.id.in?(parent_ticket.minor_tickets.map(&:id)))).to(be_truthy)
    end
    it('remove major ticket with major tkt') do
      parent_ticket = create_related_ticket({}, true)
      delete(:remove_major_ticket, controller_params(id: parent_ticket.display_id))
      assert_response(400)
      match_json([bad_request_error_pattern('parent_ticket', 'not_a_minor_ticket', code: 'invalid_value')])
    end
    it('remove major ticket') do
      child_ticket = create_related_ticket
      delete(:remove_major_ticket, controller_params(id: child_ticket.display_id))
      assert_response(204)
      expect(child_ticket.reload.major_ticket).to(be_nil)
      expect(child_ticket.orphan_ticket?).to(eq(true))
    end
    it('search related tickets') do
      ticket = create_ticket
      get(:suggest_child_tickets, controller_params(id: ticket.display_id, search_term: @ticket.subject[(0...3)]))
      assert_response(200)
      response = parse_response(@response.body)
      expect(response['search_results'].first['id']).to(eq(@ticket.display_id))
    end
    it('search related tickets with workspace') do
      workspace_setup
      ticket = create_ticket(workspace_id: primary_workspace.display_id)
      get(:suggest_child_tickets, controller_params(id: ticket.display_id, search_term: @ticket.subject[(0...3)]))
      assert_response(200)
      result = JSON.parse(response.body)['search_results']
      expect(primary_workspace.display_id).to(eq(result.first['workspace_id']))
    end
    it('search related tickets with workspace single mode') do
      begin
        (allow(Workspace).to(receive(:multi_workspace_mode?).and_return(false))
         workspace_setup
         ticket = create_ticket(workspace_id: primary_workspace.display_id)
         get(:suggest_child_tickets, controller_params(id: ticket.display_id, search_term: @ticket.subject[(0...3)]))
         assert_response(200)
         result = JSON.parse(response.body)['search_results']
         expect(result.first.key?('workspace_id')).to(eq(true)))
      ensure

      end
    end

    context 'when agent without edit_ticket_properties permission on workspace 2 tries to delete child ticket' do
      it 'should return 403 and not allow the agent to delete the child ticket' do
        it_agent_role = Role.find_by(name: 'IT Agent')
        manage_tickets_role = create_role(role_type: Role::ROLE_TYPES[:data], name: Faker::Name.name, privilege_list: ['manage_tickets'])
        new_workspace = create_workspace(name: 'IT 2', template_type: :it)
        ws_info = {
          workspace_info: [
            { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: it_agent_role.id }] },
            { workspace_id: new_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: manage_tickets_role.id }] }
          ]
        }
        test_agent = add_test_esm_agent(@account, ws_info)
        parent_ticket = create_related_ticket({ workspace_id: new_workspace.display_id }, true)
        child_ticket = parent_ticket.minor_tickets.first

        login_as(test_agent)

        delete(:remove_minor_ticket, controller_params(id: parent_ticket.display_id, ticket_id: child_ticket.display_id))

        assert_response(403)
      end
    end

    after do
      Account.current.tickets.destroy_all
    end
  end
end
