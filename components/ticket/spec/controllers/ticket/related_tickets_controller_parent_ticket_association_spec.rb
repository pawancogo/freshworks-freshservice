# frozen_string_literal: true
# Extracted from related_tickets_controller_spec.rb (FS-317955 parent ticket association) to keep file under time threshold.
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

    # =========================================================================
    # Parent Ticket Association specs (FS-317955)
    # =========================================================================
    context 'parent ticket association (flag ON)' do
      before do
        allow(Account.current).to receive(:itsm_parent_association?).and_return(true)
      end

      it 'suggest_parent_tickets returns search results for orphan ticket' do
        ticket = create_ticket
        get(:suggest_parent_tickets, controller_params(id: ticket.display_id, search_term: @ticket.subject[0..2]))
        assert_response(200)
        response = parse_response(@response.body)
        expect(response).to have_key('search_results')
      end

      it 'suggest_parent_tickets uses search_ticket_api context' do
        ticket = create_ticket
        expect(::Search::V2::QueryHandler).to receive(:new).with(hash_including(context: :filtered_ticket_search)).and_call_original
        get(:suggest_parent_tickets, controller_params(id: ticket.display_id, search_term: @ticket.subject[0..2]))
        assert_response(200)
      end

      it 'suggest_parent_tickets blocked when ticket is already a major ticket' do
        parent_ticket = create_related_ticket({}, true)
        get(:suggest_parent_tickets, controller_params(id: parent_ticket.display_id, search_term: @ticket.subject[0..2]))
        assert_response(400)
        match_json([bad_request_error_pattern('parent_ticket', 'not_for_major_ticket', code: 'ticket_is_already_parent')])
      end

      it 'suggest_parent_tickets blocked when ticket already has a parent' do
        child_ticket = create_related_ticket({})
        get(:suggest_parent_tickets, controller_params(id: child_ticket.display_id, search_term: @ticket.subject[0..2]))
        assert_response(400)
        match_json([bad_request_error_pattern('parent_ticket', 'ticket_already_has_parent', code: 'ticket_already_has_parent')])
      end

      it 'associate_child_tickets with flag ON uses ADD_CHILD_TICKET business rule' do
        begin
          allow_any_instance_of(Account).to receive(:br_system_action_enabled?).and_return(true)
          stub_private_api
          br_create_options = { module_type: 1, flags: 13, rule_data: { form_type: 3, user_type: 1, rule_type: 3, action_data: { action: [{ name: [BusinessRules::Constants::ADD_CHILD_TICKET], property: 'disable' }] }, condition_data: { all: nil } } }
          rule = create_business_rule(br_create_options)
          parent_ticket = create_related_ticket({}, true)
          post(:associate_child_tickets, controller_params(id: parent_ticket.display_id, ticket_ids: [@ticket.display_id]))
          assert_response(400)
        ensure
          rule&.destroy
          stub_public_api
        end
      end

      # Unit: associate_parent_ticket (related_tickets_controller 53-59) — no request, doubles only
      it 'associate_parent_ticket calls render_data with success when built association saves' do
        assoc_double = double('MajorMinorTicket', save: true, errors: double(full_messages: []))
        expect(assoc_double).to receive(:association_direction=).with(:parent_added_to_child)
        build_double = double('Association')
        allow(build_double).to receive(:build).with(major_ticket_id: 99).and_return(assoc_double)
        item_double = double('Ticket')
        allow(item_double).to receive(:association).with(:major_tickets_association).and_return(build_double)
        assoc_ticket_double = double('Ticket', id: 99)

        allow(controller).to receive(:render_data)
        allow(controller).to receive(:render_errors)
        controller.instance_variable_set(:@item, item_double)
        controller.instance_variable_set(:@assoc_ticket, assoc_ticket_double)

        controller.associate_parent_ticket

        expect(controller).to have_received(:render_data).with({ success: true }, status: :ok)
        expect(controller).not_to have_received(:render_errors)
      end

      it 'associate_parent_ticket calls render_errors when built association save fails' do
        errors_double = double('Errors', full_messages: ['validation failed'])
        assoc_double = double('MajorMinorTicket', save: false, errors: errors_double)
        expect(assoc_double).to receive(:association_direction=).with(:parent_added_to_child)
        build_double = double('Association')
        allow(build_double).to receive(:build).with(major_ticket_id: 99).and_return(assoc_double)
        item_double = double('Ticket')
        allow(item_double).to receive(:association).with(:major_tickets_association).and_return(build_double)
        assoc_ticket_double = double('Ticket', id: 99)

        allow(controller).to receive(:render_data)
        allow(controller).to receive(:render_errors)
        controller.instance_variable_set(:@item, item_double)
        controller.instance_variable_set(:@assoc_ticket, assoc_ticket_double)

        controller.associate_parent_ticket

        expect(controller).to have_received(:render_errors).with(errors_double)
        expect(controller).not_to have_received(:render_data)
      end
    end

  end
end
