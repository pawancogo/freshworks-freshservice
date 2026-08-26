# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Itil::ParentChild::PerformActionOnChildTickets do
  let(:worker) { described_class.new }

  describe '#exclude_child_ticket_check?' do
    context 'when @is_exclude_child_incidents is true' do
      before do
        worker.instance_variable_set(:@is_exclude_child_incidents, true)
      end

      it 'returns true' do
        expect(worker.exclude_child_ticket_check?).to be_truthy
      end
    end

    context 'when @is_exclude_child_incidents is false' do
      before do
        worker.instance_variable_set(:@is_exclude_child_incidents, false)
      end

      it 'returns false' do
        expect(worker.exclude_child_ticket_check?).to be_falsey
      end
    end
  end
end

RSpec.describe Itil::ParentChild::StageNotification do
  include TicketHelper
  include UsersHelper
  include Itil::ItilModuleHelper
  include Catalog::ItemHelper

  let(:worker) { described_class.new }

  before do
    @account.make_current
  end

  describe 'stage notification methods' do
    let(:requester) { add_new_user(@account) }
    let(:shared_users) { [add_test_agent(@account), add_test_agent(@account)] }
    let(:ticket) do
      ticket = create_ticket(requester_id: requester.id, workspace_id: Workspace.primary_workspace_display_id)
      ticket.cc_email = { cc_emails: shared_users.map(&:email) }
      ticket.save!
      ticket
    end
    let(:service_request) { create_service_request(requester_id: requester.id) }
    let(:requested_item) { service_request.requested_catalog_items.first }

    before do
      worker.instance_variable_set(:@account, @account)
      worker.instance_variable_set(:@service_request, service_request)
      worker.instance_variable_set(:@requested_item, requested_item)
    end

    describe '#find_stage_notification_with_fallback' do
      before do
        # Clean up any existing notifications to avoid constraint violations
        @account.email_notifications.where(
          notification_type: [Itil::EmailNotification::REQUESTED_ITEM_STAGE_CHANGE, Itil::EmailNotification::REQUESTED_ITEM_STAGE_CHANGE_CC]
        ).destroy_all
      end

      context 'when workspace-specific notification exists' do
        it 'returns the workspace-specific notification without fallback' do
          condition = { notification_type: Itil::EmailNotification::REQUESTED_ITEM_STAGE_CHANGE, workspace_id: service_request.workspace_id }

          notification = @account.email_notifications.create!(
            notification_type: Itil::EmailNotification::REQUESTED_ITEM_STAGE_CHANGE,
            workspace_id: service_request.workspace_id,
            account_id: @account.id,
            requester_notification: true,
            agent_notification: false,
            requester_template: 'Test template',
            requester_subject_template: 'Test subject'
          )

          result = worker.send(:find_stage_notification_with_fallback, condition)
          expect(result).to eq(notification)
          expect(result.workspace_id).to eq(service_request.workspace_id)
        end
      end

      context 'when workspace-specific notification does not exist' do
        context 'MSP mode with fallback strategy', account_mode: :msp do
          it 'falls back to global workspace notification' do
            condition = { notification_type: Itil::EmailNotification::REQUESTED_ITEM_STAGE_CHANGE, workspace_id: service_request.workspace_id }

            global_notification = @account.email_notifications.create!(
              notification_type: Itil::EmailNotification::REQUESTED_ITEM_STAGE_CHANGE,
              workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
              account_id: @account.id,
              requester_notification: true,
              agent_notification: false,
              requester_template: 'Global template',
              requester_subject_template: 'Global subject'
            )

            result = worker.send(:find_stage_notification_with_fallback, condition)
            expect(result).to eq(global_notification)
            expect(result.workspace_id).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
          end
        end

        context 'ITSM mode without fallback strategy' do
          it 'returns nil when no notification exists' do
            # Use a non-existent workspace ID to ensure no notification is found
            non_existent_workspace_id = 99999
            condition = { notification_type: Itil::EmailNotification::REQUESTED_ITEM_STAGE_CHANGE, workspace_id: non_existent_workspace_id }

            result = worker.send(:find_stage_notification_with_fallback, condition)
            expect(result).to be_nil
          end
        end
      end
    end

    describe '#notify_requested_item_stage_change' do
      let(:e_notification) do
        double('EmailNotification',
               get_requester_template: ['Subject {{stage}}', 'Body items: {{items_list}}, URL: {{ticket.url}}'],
               notification_type: Itil::EmailNotification::REQUESTED_ITEM_STAGE_CHANGE)
      end
      let(:captured_params) { {} }
      let(:requested_item_double) do
        double('RequestedItem',
               stage_name: 'Approved',
               cancel_reason: nil,
               item: double('Item', name: 'Default Item Name'))
      end

      before do
        allow(worker).to receive(:set_current_user)
        allow(worker).to receive(:set_locale)
        worker.instance_variable_set(:@requested_item, requested_item_double)
        allow(Itil::Notifier).to receive(:default_notification) do |params|
          captured_params.merge!(params)
          double(deliver_custom: true)
        end
      end

      it 'renders the ticket URL with the resolved portal host and protocol when multi-portal ITSM is enabled' do
        allow_any_instance_of(Account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        resolved_portal = double('Portal', host: 'p.example.com', url_protocol: 'https')

        allow(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).and_call_original
        expect(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).with(
          'resolve_template_metadata',
          ticket.requester,
          hash_including(resolution_type: :requester, requester: ticket.requester, workspace: ticket.workspace)
        ).and_return(registers: { recipient_host: 'p.example.com', resolved_portal: resolved_portal, host_protocol: 'https' })

        worker.send(:notify_requested_item_stage_change, ticket, ticket.requester, e_notification, [ticket.requester.email], ['Item A', 'Item B'])
        expect(captured_params[:email_body_html]).to include('Item A<br/>Item B')
        expect(captured_params[:email_body_html]).to match(%r{URL: https:\/\/p\.example\.com\/})
      end

      it 'returns empty template_metadata and renders fallback URL when multiple_portals_itsm_enabled? is false' do
        allow_any_instance_of(Account).to receive(:multiple_portals_itsm_enabled?).and_return(false)

        allow(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).and_call_original
        expect(WorkspaceStrategies::Helpers::PlaceholderMethods).not_to receive(:fetch).with('resolve_template_metadata', anything, anything)

        worker.send(:notify_requested_item_stage_change, ticket, ticket.requester, e_notification, [ticket.requester.email], ['Item A', 'Item B'])
        expect(captured_params[:email_body_html]).to match(%r{URL: #{Regexp.escape(ticket.url_protocol)}://#{Regexp.escape(@account.host)}/})
      end

      it 'falls back to the requested item name when items_list is nil' do
        allow_any_instance_of(Account).to receive(:multiple_portals_itsm_enabled?).and_return(false)

        worker.send(:notify_requested_item_stage_change, ticket, ticket.requester, e_notification, [ticket.requester.email])
        expect(captured_params[:email_body_html]).to include('Default Item Name')
      end
    end

    describe '#notify_requested_item_stage_change_to_sharers' do
      before do
        # Clean up any existing CC notifications to avoid constraint violations
        @account.email_notifications.where(
          notification_type: Itil::EmailNotification::REQUESTED_ITEM_STAGE_CHANGE_CC
        ).destroy_all
      end

      it 'calls find_stage_notification_with_fallback and processes sharers' do
        notification = @account.email_notifications.create!(
          notification_type: Itil::EmailNotification::REQUESTED_ITEM_STAGE_CHANGE_CC,
          workspace_id: service_request.workspace_id,
          account_id: @account.id,
          requester_notification: true,
          agent_notification: false,
          requester_template: 'CC template',
          requester_subject_template: 'CC subject'
        )

        allow(EmailHelper).to receive(:batch_emails).and_yield(['test@example.com'])
        allow(worker).to receive(:notify_requested_item_stage_change)

        expect(worker).to receive(:find_stage_notification_with_fallback)
          .with({ notification_type: Itil::EmailNotification::REQUESTED_ITEM_STAGE_CHANGE_CC, workspace_id: service_request.workspace_id })
          .and_return(notification)

        worker.send(:notify_requested_item_stage_change_to_sharers, ticket, 'test items')
      end
    end
  end
end
