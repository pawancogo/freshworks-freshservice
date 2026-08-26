# frozen_string_literal: true

require 'spec_helper'
require_relative 'payload_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Dm, type: :controller do
  include GchatStaticActionsPayloadHelper

  before do
    allow(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(instance_double(ServiceBot::Freddy::ConvSummary, call: nil))
    allow(ServiceBot::Gchat::RaiseTicketPortalUrl).to receive(:build).and_return('https://example.com/raise')
    # Keep pre-existing examples on the POST branch of the streaming mixin; individual
    # examples that exercise the PUT path stub BaseRedis explicitly.
    allow(BaseRedis).to receive(:get_key).and_return(nil)
    allow(BaseRedis).to receive(:remove_key)

    user = instance_double(User, name: 'Requester', email: 'sample@freshservice.com')
    allow(user).to receive(:first_name).with(strip: true).and_return('Requester')
    tickets_rel = instance_double('UserTicketsRelation')
    allow(user).to receive(:tickets).and_return(tickets_rel)
    allow(tickets_rel).to receive(:exclude_archived_ws).and_return(tickets_rel)
    allow(tickets_rel).to receive(:visible).and_return(tickets_rel)
    allow(tickets_rel).to receive(:includes).and_return(tickets_rel)
    allow(tickets_rel).to receive(:non_onboarding).and_return(tickets_rel)
    allow(tickets_rel).to receive(:send).and_return(tickets_rel)
    allow(tickets_rel).to receive(:order).and_return(tickets_rel)
    allow(tickets_rel).to receive(:limit).and_return([])
    allow(User).to receive(:current).and_return(user)

    approval_handler = instance_double(ServiceBot::Approval::ServiceHandler, pending_approvals_with_meta: { approvals: [] })
    allow(ServiceBot::Approval::ServiceHandler).to receive(:new).and_return(approval_handler)
  end

  describe '#call' do
    it 'posts static message via PostMessage with dm_payload' do
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: 'success'))
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(
        instance_double(ServiceBot::Actions::MessagePayloadFactory, dm_payload: { realm: 'gchat', user_email: 'sample@freshservice.com' })
      )

      dm = described_class.new(params: static_action_params(scope: 'DM', action: 'greeting_with_educate_user'))
      expect(dm.call).to eq('success')

      expect(ServiceBot::Actions::PostMessage).to have_received(:new) do |args|
        expect(args[:payload]).to include(realm: 'gchat', user_email: 'sample@freshservice.com')
        expect(args[:payload]).not_to have_key(:group_id)
      end
    end

    context 'when static action is greeting_with_educate_user' do
      it 'builds payload with correct template and template_params' do
        allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: 'success'))
        allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_call_original

        dm = described_class.new(params: static_action_params(scope: 'DM', action: 'greeting_with_educate_user'))
        dm.call

        expect(ServiceBot::Actions::MessagePayloadFactory).to have_received(:new).with(
          context: hash_including(scope: 'DM', channel_type: 'gchat', user_email: 'sample@freshservice.com'),
          template: :gchat_educate_user,
          template_params: hash_including(
            :user_name, :trace_id, :query_text, :conversation_id,
            :gchat_my_open_tickets_action_parameter_value, :gchat_my_approvals_action_parameter_value
          )
        )
      end
    end

    context 'when static action is educate_user' do
      it 'builds payload with gchat_educate_user template' do
        allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: 'success'))
        allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_call_original

        dm = described_class.new(params: static_action_params(scope: 'DM', action: 'educate_user'))
        dm.call

        expect(ServiceBot::Actions::MessagePayloadFactory).to have_received(:new).with(
          context: hash_including(channel_type: 'gchat'),
          template: :gchat_educate_user,
          template_params: hash_including(
            :user_name, :trace_id, :query_text, :conversation_id,
            :gchat_my_open_tickets_action_parameter_value, :gchat_my_approvals_action_parameter_value
          )
        )
      end
    end

    context 'when static action is report_incident' do
      it 'builds payload with gchat_static_raise_a_ticket template' do
        allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: 'success'))
        allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_call_original

        dm = described_class.new(params: static_action_params(scope: 'DM', action: 'report_incident'))
        dm.call

        expect(ServiceBot::Actions::MessagePayloadFactory).to have_received(:new).with(
          context: hash_including(channel_type: 'gchat'),
          template: :gchat_static_raise_a_ticket,
          template_params: hash_including(:user_name, :trace_id, :query_text, :conversation_id, :raise_ticket_portal_url)
        )
      end
    end

    context 'when static action is show_my_tickets' do
      it 'builds payload with gchat_ticket_list or gchat_goto_home_page template and ticket params' do
        allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: 'success'))
        allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_call_original

        dm = described_class.new(params: static_action_params(scope: 'DM', action: 'show_my_tickets'))
        dm.call

        expect(ServiceBot::Actions::MessagePayloadFactory).to have_received(:new).with(
          context: hash_including(channel_type: 'gchat'),
          template: be_in([:gchat_ticket_list, :gchat_goto_home_page, :gchat_simple_message]),
          template_params: hash_including(:user_name, :trace_id, :query_text, :conversation_id)
        )
      end
    end

    context 'when static action is show_my_approvals' do
      it 'builds payload with gchat_approval_list or gchat_goto_home_page template' do
        allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: 'success'))
        allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_call_original

        dm = described_class.new(params: static_action_params(scope: 'DM', action: 'show_my_approvals'))
        dm.call

        expect(ServiceBot::Actions::MessagePayloadFactory).to have_received(:new).with(
          context: hash_including(channel_type: 'gchat'),
          template: be_in([:gchat_approval_list, :gchat_goto_home_page, :gchat_simple_message]),
          template_params: hash_including(:user_name, :trace_id, :query_text, :conversation_id)
        )
      end
    end

    context 'when static action is show_specific_ticket' do
      it 'builds payload with gchat_ticket_list template' do
        allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: 'success'))
        allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_call_original

        dm = described_class.new(params: static_action_params(scope: 'DM', action: 'show_specific_ticket'))
        dm.call

        expect(ServiceBot::Actions::MessagePayloadFactory).to have_received(:new).with(
          context: hash_including(channel_type: 'gchat'),
          template: :gchat_ticket_list,
          template_params: hash_including(:user_name, :trace_id, :query_text, :conversation_id, :message)
        )
      end
    end

    context 'when static action is filter_my_tickets' do
      it 'builds payload with gchat_ticket_list template and default message params' do
        allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: 'success'))
        allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_call_original

        dm = described_class.new(params: static_action_params(scope: 'DM', action: 'filter_my_tickets'))
        dm.call

        expect(ServiceBot::Actions::MessagePayloadFactory).to have_received(:new).with(
          context: hash_including(channel_type: 'gchat'),
          template: :gchat_ticket_list,
          template_params: hash_including(:user_name, :trace_id, :query_text, :conversation_id, :message)
        )
      end
    end
  end

  # Guards the real bug seen with gchat static actions: before adding the streaming mixin
  # the Dm handler always POSTed a fresh card, leaving the loading "One moment..." card
  # on screen alongside the final response instead of replacing it.
  describe 'streaming integration with loading card' do
    before do
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(
        instance_double(ServiceBot::Actions::MessagePayloadFactory, dm_payload: { realm: 'gchat', user_email: 'sample@freshservice.com' })
      )
      # +Account.current.features_included?(:custom_translations)+ is hit by every
      # +I18n.t+ via +CustomTranslate.enabled?+. The result is cached in
      # +Thread.current[:custom_labels]+, so under most random orderings a
      # neighbour test populates the cache first and the bare double is never
      # queried -- but with seeds where these examples run first (e.g. 55182)
      # the missing stub trips +#<Double "Account"> received unexpected message
      # :features_included?+. Stub it explicitly to make these examples
      # order-independent.
      account = double('Account', id: 1732874743)
      allow(account).to receive(:features_included?).and_return(false)
      allow(Account).to receive(:current).and_return(account)
    end

    it 'UPDATEs in place (PUT) when a typing card is cached in Redis, merging stream_id into the payload' do
      allow(BaseRedis).to receive(:get_key).and_return('spaces/abc.messages/xyz')
      update_instance = instance_double(ServiceBot::Actions::UpdateMessage, call: 'success')
      expect(ServiceBot::Actions::UpdateMessage).to receive(:new).with(
        payload: hash_including(realm: 'gchat', stream_id: 'spaces/abc.messages/xyz')
      ).and_return(update_instance)
      expect(ServiceBot::Actions::PostMessage).not_to receive(:new)

      described_class.new(params: static_action_params(scope: 'DM', action: 'show_my_pending_tickets')).call
    end

    it 'POSTs a fresh card when Redis has no typing entry' do
      expect(ServiceBot::Actions::PostMessage).to receive(:new).and_return(
        instance_double(ServiceBot::Actions::PostMessage, call: 'success')
      )
      expect(ServiceBot::Actions::UpdateMessage).not_to receive(:new)

      described_class.new(params: static_action_params(scope: 'DM', action: 'show_my_pending_tickets')).call
    end
  end

  describe 'Tickets module (show_my_tickets_params with non-empty list)' do
    let(:ticket_double) do
      double('Ticket',
             human_display_id: 'INC-10',
             subject: 'Printer issue',
             ticket_status: double('Status', name: 'Open'),
             status_name: 'Open',
             responder: double('Agent', name: 'John'),
             created_at: Time.zone.parse('2024-01-15 10:00:00'),
             id: 1)
    end

    before do
      allow(ServiceBot::Helpers::Ticket::UrlHelper).to receive(:support_ticket_url).and_return('https://example.com/t/1')
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: 'success'))
    end

    it 'builds ticket list with status, assigned_to, and created_at fields' do
      tickets_rel = instance_double('TicketRelation')
      allow(User.current).to receive(:tickets).and_return(tickets_rel)
      allow(tickets_rel).to receive(:exclude_archived_ws).and_return(tickets_rel)
      allow(tickets_rel).to receive(:visible).and_return(tickets_rel)
      allow(tickets_rel).to receive(:includes).and_return(tickets_rel)
      allow(tickets_rel).to receive(:non_onboarding).and_return(tickets_rel)
      allow(tickets_rel).to receive(:send).and_return(tickets_rel)
      allow(tickets_rel).to receive(:order).and_return(tickets_rel)
      allow(tickets_rel).to receive(:limit).and_return([ticket_double])

      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_call_original

      dm = described_class.new(params: static_action_params(scope: 'DM', action: 'show_my_tickets'))
      dm.call

      expect(ServiceBot::Actions::MessagePayloadFactory).to have_received(:new).with(
        hash_including(
          template_params: hash_including(
            tickets: array_including(
              hash_including(id: 'INC-10', subject: 'Printer issue', status: 'Open', assigned_to: 'John')
            )
          )
        )
      )
    end

    it 'includes empty_tickets_template_params and sets @_gchat_raise_a_ticket_for_empty when no tickets' do
      dm = described_class.new(params: static_action_params(scope: 'DM', action: 'show_my_tickets'))
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_call_original
      dm.call
      expect(dm.instance_variable_get(:@_gchat_raise_a_ticket_for_empty)).to be true
    end

    it 'returns correct message text for closed tickets' do
      dm = described_class.new(params: static_action_params(scope: 'DM', action: 'show_my_tickets'))
      message = dm.send(:tickets_list_message_text, status: :resolved, count: 3)
      expect(message).to include('3')
    end

    it 'returns correct message text for open tickets' do
      dm = described_class.new(params: static_action_params(scope: 'DM', action: 'show_my_tickets'))
      message = dm.send(:tickets_list_message_text, status: :open, count: 5)
      expect(message).to include('5')
    end

    it 'falls back to status_name when ticket_status is nil' do
      ticket_no_status = double('Ticket',
                                human_display_id: 'INC-20',
                                subject: 'No status ticket',
                                ticket_status: nil,
                                status_name: 'Resolved',
                                responder: nil,
                                created_at: Time.zone.parse('2024-02-01 09:00:00'),
                                id: 2)
      allow(ServiceBot::Helpers::Ticket::UrlHelper).to receive(:support_ticket_url).and_return('https://example.com/t/2')

      tickets_rel = instance_double('TicketRelation')
      allow(User.current).to receive(:tickets).and_return(tickets_rel)
      allow(tickets_rel).to receive(:exclude_archived_ws).and_return(tickets_rel)
      allow(tickets_rel).to receive(:visible).and_return(tickets_rel)
      allow(tickets_rel).to receive(:includes).and_return(tickets_rel)
      allow(tickets_rel).to receive(:non_onboarding).and_return(tickets_rel)
      allow(tickets_rel).to receive(:send).and_return(tickets_rel)
      allow(tickets_rel).to receive(:order).and_return(tickets_rel)
      allow(tickets_rel).to receive(:limit).and_return([ticket_no_status])

      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_call_original

      dm = described_class.new(params: static_action_params(scope: 'DM', action: 'show_my_tickets'))
      dm.call

      expect(ServiceBot::Actions::MessagePayloadFactory).to have_received(:new).with(
        hash_including(
          template_params: hash_including(
            tickets: array_including(
              hash_including(status: 'Resolved', assigned_to: 'None')
            )
          )
        )
      )
    end
  end

  describe 'Approvals module (show_my_approvals_params with non-empty list)' do
    let(:approval_double) do
      double('Approval',
             created_at: Time.zone.parse('2024-01-20 14:00:00'),
             try: nil,
             user: nil,
             respond_to?: false,
             is_a?: false,
             public_url: 'https://example.com/approvals/1',
             approvable: nil)
    end

    let(:approval_hash) do
      {
        approval_id: 100,
        human_display_id: 'APR-100',
        subject: 'Laptop approval',
        assigned_to: 'Manager',
        ticket_url: 'https://example.com/approvals/1'
      }
    end

    before do
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: 'success'))
    end

    it 'builds approval list with correct fields for non-empty list' do
      approval_handler = instance_double(ServiceBot::Approval::ServiceHandler,
                                         pending_approvals_with_meta: { approvals: [approval_double] })
      allow(ServiceBot::Approval::ServiceHandler).to receive(:new).and_return(approval_handler)

      allow(Itil::ApprovalBlueprint).to receive(:render_as_hash).and_return(
        { approvals: [approval_hash] }
      )

      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_call_original

      dm = described_class.new(params: static_action_params(scope: 'DM', action: 'show_my_approvals'))
      dm.call

      expect(ServiceBot::Actions::MessagePayloadFactory).to have_received(:new).with(
        hash_including(
          template_params: hash_including(
            approvals: array_including(hash_including(approval_id: 100)),
            approvals_count: 1
          )
        )
      )
    end

    it 'returns approval_list_empty_params when approvals list is blank' do
      dm = described_class.new(params: static_action_params(scope: 'DM', action: 'show_my_approvals'))
      result = dm.send(:show_my_approvals_params)
      expect(result[:approvals]).to eq([])
      expect(result[:approvals_count]).to eq(0)
    end

    it 'format_approval_created_at returns nil for nil created_at' do
      dm = described_class.new(params: static_action_params(scope: 'DM', action: 'show_my_approvals'))
      expect(dm.send(:format_approval_created_at, nil)).to be_nil
    end

    it 'format_approval_created_at formats Time object' do
      dm = described_class.new(params: static_action_params(scope: 'DM', action: 'show_my_approvals'))
      time = Time.zone.parse('2024-01-20 14:00:00')
      result = dm.send(:format_approval_created_at, time)
      expect(result).to be_a(String)
      expect(result).to include('Jan')
    end

    it 'format_approval_created_at parses string created_at' do
      dm = described_class.new(params: static_action_params(scope: 'DM', action: 'show_my_approvals'))
      result = dm.send(:format_approval_created_at, '2024-01-20T14:00:00Z')
      expect(result).to be_a(String)
    end

    it 'gchat_approval_requested_for_name returns nil when approvable is not a Helpdesk::Ticket' do
      dm = described_class.new(params: static_action_params(scope: 'DM', action: 'show_my_approvals'))
      approval = double('Approval', approvable: double('SR', is_a?: false))
      allow(approval).to receive(:try).with(:approvable).and_return(approval.approvable)
      expect(dm.send(:gchat_approval_requested_for_name, approval)).to be_nil
    end

    it 'assigned_to_for_approval returns hash value when key present' do
      dm = described_class.new(params: static_action_params(scope: 'DM', action: 'show_my_approvals'))
      result = dm.send(:assigned_to_for_approval, approval_hash: { assigned_to: 'John' }, approval: double('A'))
      expect(result).to eq('John')
    end

    it 'assigned_to_for_approval returns nil when approval has no approvable' do
      dm = described_class.new(params: static_action_params(scope: 'DM', action: 'show_my_approvals'))
      approval = double('Approval', respond_to?: false, approvable: nil)
      allow(approval).to receive(:respond_to?).with(:approvable).and_return(true)
      allow(approval).to receive(:approvable).and_return(nil)
      result = dm.send(:assigned_to_for_approval, approval_hash: {}, approval: approval)
      expect(result).to be_nil
    end

    # Covers the +gchat_approval_public_url+ type-dispatch on +Payload+. GChat
    # is service-only for approvals (the listing path always goes through the
    # central microservice), so the +Approval::Record::Base+ branch is the only
    # production-reachable one; the +.try+ fallback exists for forward-compat
    # with unknown shapes (test fixtures, future approval product changes).
    #
    # Self-contained -- builds its own Account/User stubs so this group is safe
    # to interleave with the streaming examples (real Account.current would
    # otherwise carry +:approvals+ stubs across to neighboring tests).
    describe '#gchat_approval_public_url (private)' do
      let(:dm) { described_class.new(params: static_action_params(scope: 'DM', action: 'show_my_approvals')) }
      let(:fake_account) { double('Account', id: 1) }
      let(:fake_user) { double('User', id: 99, name: 'Requester', email: 'r@x.com') }

      before do
        allow(Account).to receive(:current).and_return(fake_account)
        allow(User).to receive(:current).and_return(fake_user)
      end

      it 'calls public_url() with no args when the approval is a service-shaped Approval::Record::Base' do
        record = double('Approval::Record::Base', public_url: 'https://example.com/svc/1')
        allow(record).to receive(:is_a?).with(::Approval::Record::Base).and_return(true)
        expect(dm.send(:gchat_approval_public_url, record)).to eq('https://example.com/svc/1')
      end

      it 'falls back to .try(:public_url) for an unknown shape (test-double / future backend)' do
        weird = double('Weird')
        allow(weird).to receive(:is_a?).with(::Approval::Record::Base).and_return(false)
        allow(weird).to receive(:try).with(:public_url).and_return('https://example.com/weird')
        expect(dm.send(:gchat_approval_public_url, weird)).to eq('https://example.com/weird')
      end
    end

    # NOTE: +approvals_list_from_service(status:)+ lives on the
    # +StaticActions::Payload+ module (only included by +Group::CheckDmThenDm+),
    # NOT on the +Approvals+ module that +Dm+ includes. Dm has the no-arg
    # +approvals_list_from_service+ from +Approvals+, which is already covered
    # in +approvals_spec.rb+. Coverage for the keyword-arg +Payload+ version is
    # in +group/check_dm_then_dm_spec.rb+.
  end

  # Pin the +action.eql?('report_incident')+ branch in +#message+ that calls
  # +ConvSummary+ before the payload is built. This is what writes the freddy
  # conversation summary (used by agents to triage tickets created from chat)
  # so a regression where +report_incident+ stops triggering ConvSummary would
  # silently lose that audit trail.
  describe '#message side-effect for report_incident' do
    it 'invokes ConvSummary for report_incident actions' do
      conv = instance_double(ServiceBot::Freddy::ConvSummary, call: nil)
      allow(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(conv)
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: 'ok'))
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_call_original

      expect(conv).to receive(:call).at_least(:once)
      described_class.new(params: static_action_params(scope: 'DM', action: 'report_incident')).call
    end

    it 'does NOT invoke ConvSummary for non-report_incident actions' do
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: 'ok'))
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_call_original
      expect(ServiceBot::Freddy::ConvSummary).not_to receive(:new)
      described_class.new(params: static_action_params(scope: 'DM', action: 'show_my_tickets')).call
    end
  end

  # +show_my_closed_tickets+ / +show_my_pending_tickets+ are dispatched by the
  # branchy +#template_params+ (lines 54-55). Only +show_my_tickets+ was being
  # exercised, leaving these scope/status combos untested. Pin them so a typo
  # in either branch (e.g. swapping +:resolved+ <-> +:open+ scope) is caught.
  describe '#template_params action dispatch (closed / pending)' do
    let(:tickets_rel) { instance_double('TicketsRel') }

    before do
      allow(User.current).to receive(:tickets).and_return(tickets_rel)
      allow(tickets_rel).to receive(:exclude_archived_ws).and_return(tickets_rel)
      allow(tickets_rel).to receive(:visible).and_return(tickets_rel)
      allow(tickets_rel).to receive(:includes).and_return(tickets_rel)
      allow(tickets_rel).to receive(:non_onboarding).and_return(tickets_rel)
      allow(tickets_rel).to receive(:order).and_return(tickets_rel)
      allow(tickets_rel).to receive(:limit).and_return([])
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: 'ok'))
    end

    it 'dispatches show_my_closed_tickets to the resolved_and_closed_tickets scope' do
      expect(tickets_rel).to receive(:send).with(:resolved_and_closed_tickets).and_return(tickets_rel)
      described_class.new(params: static_action_params(scope: 'DM', action: 'show_my_closed_tickets')).call
    end

    it 'dispatches show_my_pending_tickets to the unresolved scope' do
      expect(tickets_rel).to receive(:send).with(:unresolved).and_return(tickets_rel)
      described_class.new(params: static_action_params(scope: 'DM', action: 'show_my_pending_tickets')).call
    end
  end

  # NOTE: the keyword-arg +approvals_list_from_service(status:)+ on +Payload+
  # (line 247) is covered in +group/check_dm_then_dm_spec.rb+. The +Approvals+
  # module's no-arg +approvals_list_from_service+ that +Dm+ actually includes
  # is covered in +approvals_spec.rb+.

  # Two row-formatter exits that the existing +Approvals+ block did not pin:
  #   * +approval_row_for_gchat+ stamps +approval_requested_by+ from
  #     +approval.try(:user)&.name&.strip+ when the approval exposes a +user+;
  #   * +gchat_approval_requested_for_name+ digs +approvable.requested_for_user&.name&.strip+
  #     ONLY when the approvable is a +Helpdesk::Ticket+ (other approvable types
  #     -- e.g. Itil::Change -- must short-circuit to nil).
  describe 'row-formatter helpers' do
    let(:dm) { described_class.new(params: static_action_params(scope: 'DM', action: 'show_my_approvals')) }

    describe '#approval_row_for_gchat (approval_requested_by extraction)' do
      it 'pulls the stripped name from approval.user' do
        approval = double('Approval',
                          created_at: Time.zone.parse('2024-01-20 14:00:00'),
                          user: double('U', name: '  Manager Mary  '),
                          approvable: nil)
        # +approval_row_for_gchat+ also calls +gchat_approval_public_url+ and
        # +gchat_approval_requested_for_name+ which probe +try(:public_url)+ /
        # +try(:approvable)+ and +is_a?+. Stub them to no-ops so the focus stays
        # on the +approval_requested_by+ extraction.
        allow(approval).to receive(:try).with(:public_url).and_return(nil)
        allow(approval).to receive(:try).with(:user).and_return(approval.user)
        allow(approval).to receive(:try).with(:approvable).and_return(nil)
        allow(approval).to receive(:respond_to?).with(:created_at).and_return(true)
        allow(approval).to receive(:respond_to?).with(:approvable).and_return(true)
        allow(approval).to receive(:is_a?).and_return(false)

        row = dm.send(
          :approval_row_for_gchat,
          approval_hash: { approval_id: 1, human_display_id: 'APR-1', subject: 'X', assigned_to: 'A' },
          approval: approval
        )
        expect(row[:approval_requested_by]).to eq('Manager Mary')
      end
    end

    describe '#gchat_approval_requested_for_name with a Helpdesk::Ticket approvable' do
      it 'returns the stripped requested_for_user name' do
        ticket = double('Helpdesk::Ticket', requested_for_user: double('U', name: '  Alice  '))
        allow(ticket).to receive(:is_a?).and_return(false)
        allow(ticket).to receive(:is_a?).with(Helpdesk::Ticket).and_return(true)
        approval = double('Approval', approvable: ticket)
        allow(approval).to receive(:try).with(:approvable).and_return(ticket)
        expect(dm.send(:gchat_approval_requested_for_name, approval)).to eq('Alice')
      end

      it 'returns nil when requested_for_user is missing' do
        ticket = double('Helpdesk::Ticket', requested_for_user: nil)
        allow(ticket).to receive(:is_a?).and_return(false)
        allow(ticket).to receive(:is_a?).with(Helpdesk::Ticket).and_return(true)
        approval = double('Approval', approvable: ticket)
        allow(approval).to receive(:try).with(:approvable).and_return(ticket)
        expect(dm.send(:gchat_approval_requested_for_name, approval)).to be_nil
      end
    end
  end

  describe '#build_dm_post_payload' do
    it 'returns the same dm_payload as message_payload without posting' do
      factory_double = instance_double(ServiceBot::Actions::MessagePayloadFactory,
                                       dm_payload: { realm: 'gchat', user_email: 'sample@freshservice.com' })
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory_double)

      dm = described_class.new(params: static_action_params(scope: 'DM', action: 'greeting_with_educate_user'))
      result = dm.build_dm_post_payload

      expect(result).to include(realm: 'gchat', user_email: 'sample@freshservice.com')
    end
  end

  describe '#template (private)' do
    it 'returns :gchat_simple_message when @_gchat_raise_a_ticket_for_empty is set' do
      dm = described_class.new(params: static_action_params(scope: 'DM', action: 'greeting_with_educate_user'))
      dm.instance_variable_set(:@_gchat_raise_a_ticket_for_empty, true)
      expect(dm.send(:template)).to eq(:gchat_simple_message)
    end

    it 'uses ACTION_TEMPLATE_MAP when @_gchat_raise_a_ticket_for_empty is not set' do
      dm = described_class.new(params: static_action_params(scope: 'DM', action: 'show_my_approvals'))
      expect(dm.send(:template)).not_to eq(:gchat_simple_message)
    end
  end

  describe '#gchat_context_switch_list_extras (private)' do
    context 'when scope is DM (not GROUP)' do
      it 'returns empty hash' do
        dm = described_class.new(params: static_action_params(scope: 'DM', action: 'show_my_approvals'))
        expect(dm.send(:gchat_context_switch_list_extras)).to eq({})
      end
    end

    context 'when scope is GROUP and context switch message is present' do
      it 'returns hash with context_switch_message and user_handle' do
        allow(ServiceBot::FreddyCallbackHandlers::Gchat::ContextSwitchMessageBuilder).to receive(:new).and_return(
          double('Builder', call: 'Continue in the channel')
        )
        dm = described_class.new(params: static_action_params(scope: 'GROUP', action: 'show_my_approvals'))
        result = dm.send(:gchat_context_switch_list_extras)
        expect(result[:context_switch_message]).to eq('Continue in the channel')
        expect(result[:user_handle]).to match(/@/)
      end
    end

    context 'when scope is GROUP but context switch message is blank' do
      it 'returns empty hash' do
        allow(ServiceBot::FreddyCallbackHandlers::Gchat::ContextSwitchMessageBuilder).to receive(:new).and_return(
          double('Builder', call: nil)
        )
        dm = described_class.new(params: static_action_params(scope: 'GROUP', action: 'show_my_approvals'))
        expect(dm.send(:gchat_context_switch_list_extras)).to eq({})
      end
    end
  end
end
