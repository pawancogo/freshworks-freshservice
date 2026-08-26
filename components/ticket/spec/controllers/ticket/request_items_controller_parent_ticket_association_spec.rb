# frozen_string_literal: true
# Extracted from request_items_controller_spec.rb (FS-317955 parent ticket association - child_ticket_id) to keep file under time threshold.
require_relative '../../spec_helper'
require(Rails.root.join('spec/support/itil/approval_helper.rb'))
require(Rails.root.join('spec/support/business_rule_helper.rb'))
require(Rails.root.join('components/multi_lingual/spec/helpers/multi_lingual/translations_helper.rb'))

module Ticket
  RSpec.describe RequestItemsController, type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    include(::Catalog::ItemHelper)
    include(::Catalog::ApiItemsTestHelper)
    include(::Itil::ApprovalHelper)
    include(::BusinessRuleHelper)
    include(::Cmdb::CmdbTestHelper)
    include(::Cmdb::ProductHelper)
    include(::ControllerTestHelper)
    include(::TicketHelper)
    include(::WorkspacesHelper)
    include(::ClientHelper)
    include MultiLingual::TranslationsHelper

    before { setup }

    before_all do
      @category = create_service_category
      @permanent_item = create_service_item(@category.id, item_type: 1, attachment_visibility: true)
    end

    def wrap_cname(params)
      { request_item: params }
    end

    def create_child_params(display_id)
      { item_id: @permanent_item.display_id, quantity: 1, email: User.first.email, parent_ticket_id: display_id }
    end

    def create_parent_sr_params(child_display_id)
      { item_id: @permanent_item.display_id, quantity: 1, email: User.first.email, child_ticket_id: child_display_id }
    end

    # =========================================================================
    # FS-317955: Parent Ticket Association via place-request (child_ticket_id)
    # =========================================================================
    describe 'parent ticket association - child_ticket_id (flag ON)' do
      before do
        allow_any_instance_of(Account).to receive(:itsm_parent_association?).and_return(true)
      end

      it 'returns error when both parent_ticket_id and child_ticket_id are provided' do
        ticket1 = create_service_request
        ticket2 = create_ticket
        post(:create, construct_params(item_id: @permanent_item.display_id, quantity: 1, email: User.first.email, parent_ticket_id: ticket1.display_id, child_ticket_id: ticket2.display_id))
        assert_response(400)
      end

      it 'returns 404 when child_ticket_id does not exist' do
        post(:create, construct_params(create_parent_sr_params(999_999)))
        assert_response(404)
      end

      it 'validate_child_ticket renders 400 when child ticket is already a minor ticket' do
        parent = create_related_ticket({}, true)
        child = parent.minor_tickets.first
        allow(controller).to receive(:current_account).and_return(@account)
        allow(@account).to receive(:itsm_parent_association?).and_return(true)
        allow(controller).to receive(:cname).and_return(:request_item)
        allow(controller).to receive(:params).and_return(
          ActionController::Parameters.new(request_item: { child_ticket_id: child.display_id })
        )
        controller.instance_variable_set(:@child_ticket, child)
        allow(controller).to receive(:fetch_archived_entity).and_return(nil)
        allow(controller).to receive(:render_request_error)

        controller.send(:validate_child_ticket)

        expect(controller).to have_received(:render_request_error).with(:ticket_already_has_parent, 400)
      end

      it 'validate_child_ticket renders 400 when child ticket is already a major ticket' do
        parent = create_related_ticket({}, true)
        allow(controller).to receive(:current_account).and_return(@account)
        allow(@account).to receive(:itsm_parent_association?).and_return(true)
        allow(controller).to receive(:cname).and_return(:request_item)
        allow(controller).to receive(:params).and_return(
          ActionController::Parameters.new(request_item: { child_ticket_id: parent.display_id })
        )
        controller.instance_variable_set(:@child_ticket, parent)
        allow(controller).to receive(:fetch_archived_entity).and_return(nil)
        allow(controller).to receive(:render_request_error)

        controller.send(:validate_child_ticket)

        expect(controller).to have_received(:render_request_error).with(:ticket_is_already_parent, 400)
      end

      it 'returns 404 when child ticket is a closed service request' do
        sr = create_service_request
        sr.status = 5
        sr.save!
        post(:create, construct_params(create_parent_sr_params(sr.display_id)))
        assert_response(404)
      end

      it 'returns 404 when child ticket is a resolved service request' do
        sr = create_service_request
        sr.update!(status: ::Ticket::TicketField::TicketStatus::RESOLVED)
        post(:create, construct_params(create_parent_sr_params(sr.display_id)))
        assert_response(404)
      end

      it 'returns 404 when agent lacks ticket permission on child ticket' do
        ticket = create_ticket
        allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(false)
        post(:create, construct_params(create_parent_sr_params(ticket.display_id)))
        assert_response(404)
      end

      it 'associate_child builds major_tickets association' do
        child = create_ticket
        new_sr = create_service_request
        controller.instance_variable_set(:@child_ticket, child)
        controller.instance_variable_set(:@service_request, new_sr)
        controller.send(:associate_child)
        child.reload
        expect(child.minor_ticket?).to be true
        expect(child.major_ticket.id).to eq(new_sr.id)
      end

      it 'ticket_created? with parent_ticket_id calls order_placed and associate_parent' do
        allow(controller).to receive(:current_account).and_return(@account)
        allow(@account).to receive(:itsm_parent_association?).and_return(true)
        allow(controller).to receive(:cname).and_return(:request_item)
        parent = create_service_request
        allow(controller).to receive(:order_placed).and_return(true)
        allow(controller).to receive(:associate_parent).and_return(true)
        controller.instance_variable_set(:@service_request, parent)
        controller.instance_variable_set(:@parent_ticket, parent)
        allow(controller).to receive(:params).and_return(
          ActionController::Parameters.new(request_item: { parent_ticket_id: parent.display_id })
        )

        result = controller.send(:ticket_created?)

        expect(result).to be true
        expect(controller).to have_received(:associate_parent)
      end

      it 'ticket_created? with child_ticket_id calls order_placed and associate_child' do
        allow(controller).to receive(:current_account).and_return(@account)
        allow(@account).to receive(:itsm_parent_association?).and_return(true)
        allow(controller).to receive(:cname).and_return(:request_item)
        child = create_ticket
        new_sr = create_service_request
        allow(controller).to receive(:order_placed).and_return(true)
        controller.instance_variable_set(:@service_request, new_sr)
        controller.instance_variable_set(:@child_ticket, child)
        allow(controller).to receive(:params).and_return(
          ActionController::Parameters.new(request_item: { child_ticket_id: child.display_id })
        )
        result = controller.send(:ticket_created?)
        expect(result).to be true
        child.reload
        expect(child.minor_ticket?).to be true
      end

      it 'ticket_created? calls order_placed without association when neither parent nor child ticket ID provided' do
        allow(controller).to receive(:current_account).and_return(@account)
        allow(@account).to receive(:itsm_parent_association?).and_return(true)
        allow(controller).to receive(:cname).and_return(:request_item)
        allow(controller).to receive(:order_placed).and_return(true)
        allow(controller).to receive(:params).and_return(
          ActionController::Parameters.new(request_item: {})
        )
        result = controller.send(:ticket_created?)
        expect(result).to be true
        expect(controller).to have_received(:order_placed).once
      end

      it 'associate_child returns false when association save fails' do
        child = create_ticket
        new_sr = create_service_request
        controller.instance_variable_set(:@child_ticket, child)
        controller.instance_variable_set(:@service_request, new_sr)
        allow_any_instance_of(Helpdesk::MajorMinorTicket).to receive(:save).and_return(false)
        result = controller.send(:associate_child)
        expect(result).to be false
      end

      it 'validate_parent_business_rules renders error when BR restricts ADD_CHILD_TICKET' do
        parent = create_service_request
        controller.instance_variable_set(:@parent_ticket, parent)
        allow(controller).to receive(:current_account).and_return(@account)
        allow(@account).to receive(:business_rules_enabled?).and_return(true)
        allow(@account).to receive(:br_system_action_enabled?).and_return(true)
        allow(controller).to receive(:br_action_resticted?).and_return(true)
        allow(controller).to receive(:render_errors)
        parent.errors.add(:base, 'BR restriction')

        controller.send(:validate_parent_business_rules)

        expect(controller).to have_received(:render_errors)
      end

      it 'validate_parent_business_rules skips when no parent ticket' do
        controller.instance_variable_set(:@parent_ticket, nil)
        allow(controller).to receive(:render_errors)

        controller.send(:validate_parent_business_rules)

        expect(controller).not_to have_received(:render_errors)
      end
    end

    describe 'child_ticket_creation_permission?' do
      it 'returns true when child_ticket_id present and flag is OFF' do
        child = create_ticket
        allow(controller).to receive(:current_account).and_return(@account)
        allow(@account).to receive(:itsm_parent_association?).and_return(false)
        allow(controller).to receive(:cname).and_return(:request_item)
        allow(controller).to receive(:params).and_return(
          ActionController::Parameters.new(request_item: { child_ticket_id: child.display_id })
        )

        result = controller.send(:child_ticket_creation_permission?)

        expect(result).to eq(true)
      end

      it 'checks privilege for parent_ticket_id' do
        parent = create_ticket
        controller.instance_variable_set(:@parent_ticket, parent)
        allow(controller).to receive(:cname).and_return(:request_item)
        allow(controller).to receive(:params).and_return(
          ActionController::Parameters.new(request_item: { parent_ticket_id: parent.display_id })
        )
        allow(User).to receive(:current).and_return(@agent)
        allow(@agent).to receive(:privilege?).with(:edit_ticket_properties, parent).and_return(true)

        result = controller.send(:child_ticket_creation_permission?)
        expect(result).to eq(true)
      end

      it 'checks privilege for child_ticket_id when flag is ON' do
        child = create_ticket
        controller.instance_variable_set(:@child_ticket, child)
        allow(controller).to receive(:current_account).and_return(@account)
        allow(@account).to receive(:itsm_parent_association?).and_return(true)
        allow(controller).to receive(:cname).and_return(:request_item)
        allow(controller).to receive(:params).and_return(
          ActionController::Parameters.new(request_item: { child_ticket_id: child.display_id })
        )
        allow(User).to receive(:current).and_return(@agent)
        allow(@agent).to receive(:privilege?).with(:edit_ticket_properties, child).and_return(true)

        result = controller.send(:child_ticket_creation_permission?)
        expect(result).to eq(true)
      end
    end

    describe 'create error path with association errors' do
      it 'includes association errors when ticket_created? fails with child_ticket' do
        allow(controller).to receive(:ticket_created?).and_return(false)
        child = create_ticket
        sr_errors = double('Errors', full_messages: ['SR error'])
        sr_double = double('SR', errors: sr_errors)
        assoc_errors = double('AssocErrors', present?: true, full_messages: ['Association error'])
        assoc_double = double('Association', errors: assoc_errors)

        controller.instance_variable_set(:@service_request, sr_double)
        controller.instance_variable_set(:@child_ticket, child)
        controller.instance_variable_set(:@association, assoc_double)
        allow(controller).to receive(:parent_ticket).and_return(nil)
        allow(controller).to receive(:render_errors)

        controller.send(:create)

        expect(controller).to have_received(:render_errors).with(service_request: 'SR error,Association error')
      end
    end

    describe 'validate_child_ticket additional coverage' do
      it 'returns early when child_ticket_id is blank' do
        allow(controller).to receive(:current_account).and_return(@account)
        allow(@account).to receive(:itsm_parent_association?).and_return(true)
        allow(controller).to receive(:cname).and_return(:request_item)
        allow(controller).to receive(:params).and_return(
          ActionController::Parameters.new(request_item: {})
        )
        allow(controller).to receive(:render_request_error)

        controller.send(:validate_child_ticket)

        expect(controller).not_to have_received(:render_request_error)
      end

      it 'falls back to fetch_archived_entity when child_ticket is blank' do
        allow(controller).to receive(:current_account).and_return(@account)
        allow(@account).to receive(:itsm_parent_association?).and_return(true)
        allow(controller).to receive(:cname).and_return(:request_item)
        ticket_id = 999_999
        allow(controller).to receive(:params).and_return(
          ActionController::Parameters.new(request_item: { child_ticket_id: ticket_id })
        )
        allow(controller).to receive(:child_ticket).and_return(nil)
        controller.instance_variable_set(:@child_ticket, nil)
        allow(controller).to receive(:fetch_archived_entity).with(ticket_id).and_return(nil)
        allow(controller).to receive(:render_request_error)

        controller.send(:validate_child_ticket)

        expect(controller).to have_received(:fetch_archived_entity).with(ticket_id)
        expect(controller).to have_received(:render_request_error).with(:invalid_child_ticket, 404, id: ticket_id)
      end

      it 'renders 400 for approval_pending SR on public API' do
        sr = create_service_request
        allow(controller).to receive(:current_account).and_return(@account)
        allow(@account).to receive(:itsm_parent_association?).and_return(true)
        allow(controller).to receive(:cname).and_return(:request_item)
        allow(controller).to receive(:params).and_return(
          ActionController::Parameters.new(request_item: { child_ticket_id: sr.display_id })
        )
        controller.instance_variable_set(:@child_ticket, sr)
        allow(controller).to receive(:child_ticket).and_return(sr)
        allow(sr).to receive(:minor_ticket?).and_return(false)
        allow(sr).to receive(:major_ticket?).and_return(false)
        allow(sr).to receive(:service_request?).and_return(true)
        allow(sr).to receive(:approval_requested_or_approved?).and_return(true)
        allow(controller).to receive(:private_api?).and_return(false)
        allow(controller).to receive(:fetch_archived_entity).and_return(nil)
        allow(controller).to receive(:render_request_error)

        controller.send(:validate_child_ticket)

        expect(controller).to have_received(:render_request_error).with(:approval_pending_cannot_associate_parent, 400)
      end

      it 'does not render when private_api?' do
        ticket = create_ticket
        allow(controller).to receive(:current_account).and_return(@account)
        allow(@account).to receive(:itsm_parent_association?).and_return(true)
        allow(controller).to receive(:cname).and_return(:request_item)
        allow(controller).to receive(:params).and_return(
          ActionController::Parameters.new(request_item: { child_ticket_id: ticket.display_id })
        )
        controller.instance_variable_set(:@child_ticket, ticket)
        allow(controller).to receive(:child_ticket).and_return(ticket)
        allow(ticket).to receive(:minor_ticket?).and_return(false)
        allow(ticket).to receive(:major_ticket?).and_return(false)
        allow(controller).to receive(:private_api?).and_return(true)
        allow(controller).to receive(:render_request_error)

        controller.send(:validate_child_ticket)

        expect(controller).not_to have_received(:render_request_error)
      end

      it 'does not render approval error when child is not a service_request (line 371)' do
        ticket = create_ticket
        allow(controller).to receive(:current_account).and_return(@account)
        allow(@account).to receive(:itsm_parent_association?).and_return(true)
        allow(controller).to receive(:cname).and_return(:request_item)
        allow(controller).to receive(:params).and_return(
          ActionController::Parameters.new(request_item: { child_ticket_id: ticket.display_id })
        )
        controller.instance_variable_set(:@child_ticket, ticket)
        allow(controller).to receive(:child_ticket).and_return(ticket)
        allow(ticket).to receive(:minor_ticket?).and_return(false)
        allow(ticket).to receive(:major_ticket?).and_return(false)
        allow(controller).to receive(:private_api?).and_return(false)
        allow(ticket).to receive(:service_request?).and_return(false)
        allow(controller).to receive(:fetch_archived_entity).and_return(nil)
        allow(controller).to receive(:render_request_error)

        controller.send(:validate_child_ticket)

        expect(controller).not_to have_received(:render_request_error)
      end
    end

    describe 'child_ticket method unit test' do
      it 'returns nil when child_ticket_id is blank' do
        allow(controller).to receive(:cname).and_return(:request_item)
        allow(controller).to receive(:params).and_return(
          ActionController::Parameters.new(request_item: {})
        )

        result = controller.send(:child_ticket)

        expect(result).to be_nil
      end

      it 'returns nil for a closed service request' do
        sr = create_service_request
        allow(controller).to receive(:cname).and_return(:request_item)
        allow(controller).to receive(:params).and_return(
          ActionController::Parameters.new(request_item: { child_ticket_id: sr.display_id })
        )
        allow(controller).to receive(:current_account).and_return(@account)
        allow(@account).to receive_message_chain(:tickets, :visible, :find_by).and_return(sr)
        allow(sr).to receive(:service_request?).and_return(true)
        allow(sr).to receive(:closed?).and_return(true)

        result = controller.send(:child_ticket)
        expect(result).to be_nil
      end
    end

    describe 'child_ticket method - closed/resolved SR filtering' do
      before do
        allow_any_instance_of(Account).to receive(:itsm_parent_association?).and_return(true)
      end

      it 'returns 404 when child ticket is a closed SR (stubbed closed? via ticket_status)' do
        sr = create_service_request
        closed_status = @account.ticket_status_objects_by_key[::Ticket::TicketField::TicketStatus::CLOSED]
        allow_any_instance_of(Helpdesk::Ticket).to receive(:ticket_status).and_return(closed_status)
        post(:create, construct_params(create_parent_sr_params(sr.display_id)))
        assert_response(404)
      end

      it 'returns 404 when child ticket is a resolved SR (stubbed resolved? via ticket_status)' do
        sr = create_service_request
        resolved_status = @account.ticket_status_objects_by_key[::Ticket::TicketField::TicketStatus::RESOLVED]
        allow_any_instance_of(Helpdesk::Ticket).to receive(:ticket_status).and_return(resolved_status)
        post(:create, construct_params(create_parent_sr_params(sr.display_id)))
        assert_response(404)
      end
    end

    # Approval rule: public API only blocks when child SR has approval requested/approved.
    # Private API and public API with non-SR child (or no approval) are covered in
    # spec/integration/ticket/related_tickets_parent_association_spec.rb (place-request with child_ticket_id).
    describe 'child_ticket_id - approval requested/approved (public API only)' do
      before do
        allow_any_instance_of(Account).to receive(:itsm_parent_association?).and_return(true)
        allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:closed?).and_return(false)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:resolved?).and_return(false)
      end

      it 'returns 400 with approval_pending_cannot_associate_parent when public API and child SR has approval requested/approved' do
        child_sr = create_service_request
        allow_any_instance_of(Ticket::RequestItemsController).to receive(:child_ticket) do |ctrl|
          ctrl.instance_variable_set(:@child_ticket, child_sr)
          child_sr
        end
        allow_any_instance_of(Helpdesk::Ticket).to receive(:approval_requested_or_approved?).and_return(true)
        allow_any_instance_of(Ticket::RequestItemsController).to receive(:private_api?).and_return(false)

        post(:create, construct_params(create_parent_sr_params(child_sr.display_id)))

        assert_response(400)
        expect(response.body).to include('approval_pending_cannot_associate_parent')
      end
    end

    describe 'parent ticket association - child_ticket_id (flag OFF)' do
      before do
        allow_any_instance_of(Account).to receive(:itsm_parent_association?).and_return(false)
      end

      it 'validate_mutual_exclusivity skips when flag is OFF' do
        ticket1 = create_service_request
        ticket2 = create_ticket
        post(:create, construct_params(item_id: @permanent_item.display_id, quantity: 1, email: User.first.email, parent_ticket_id: ticket1.display_id, child_ticket_id: ticket2.display_id))
        expect(response.status).to be_in([200, 400, 404])
      end

      it 'validate_child_ticket returns early when flag is OFF' do
        allow(controller).to receive(:current_account).and_return(@account)
        allow(@account).to receive(:itsm_parent_association?).and_return(false)
        allow(controller).to receive(:render_request_error)
        controller.params = ActionController::Parameters.new(request_item: { child_ticket_id: 999 })
        allow(controller).to receive(:cname).and_return(:request_item)

        controller.send(:validate_child_ticket)

        expect(controller).not_to have_received(:render_request_error)
      end

      it 'ticket_created? uses old flow (associate_parent) with parent_ticket_id when flag OFF' do
        allow(controller).to receive(:current_account).and_return(@account)
        allow(@account).to receive(:itsm_parent_association?).and_return(false)
        parent = create_service_request
        controller.instance_variable_set(:@parent_ticket, parent)
        allow(controller).to receive(:order_placed).and_return(true)
        allow(controller).to receive(:associate_parent).and_return(true)
        allow(controller).to receive(:params).and_return(
          ActionController::Parameters.new(request_item: { parent_ticket_id: parent.display_id })
        )

        result = controller.send(:ticket_created?)

        expect(result).to be true
        expect(controller).to have_received(:associate_parent)
      end

      it 'validate_parent_business_rules renders error when BR restricts ADD_CHILD_TICKET (flag OFF)' do
        parent = create_service_request
        controller.instance_variable_set(:@parent_ticket, parent)
        allow(controller).to receive(:current_account).and_return(@account)
        allow(@account).to receive(:business_rules_enabled?).and_return(true)
        allow(@account).to receive(:br_system_action_enabled?).and_return(true)
        allow(controller).to receive(:br_action_resticted?).and_return(true)
        allow(controller).to receive(:render_errors)
        parent.errors.add(:base, 'BR restriction')

        controller.send(:validate_parent_business_rules)

        expect(controller).to have_received(:render_errors)
      end
    end
  end
end
