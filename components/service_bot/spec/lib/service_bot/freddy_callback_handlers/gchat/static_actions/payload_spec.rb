# frozen_string_literal: true

require 'spec_helper'

# Pin the +Payload+ module that powers the GChat group-scope handler
# (+Group::CheckDmThenDm+). The dummy class below mirrors the shape of the
# host -- exposes +@params+ and provides +base_template_params+ /
# +gchat_context_switch_list_extras+ -- so we can exercise the module's
# public surface (template_params dispatch, ticket / approval list builders)
# directly without spinning up the full controller stack.
RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Payload, type: :unit do
  let(:dummy_class) do
    Class.new do
      include ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Payload

      attr_accessor :params

      def initialize(params)
        @params = params
      end
    end
  end

  let(:base_params) do
    {
      message_id: 'trace-abc',
      conversation_id: 'conv-xyz',
      query_text: 'show my tickets',
      channel_context: {
        channel_unique_id: 'spaces/AAAAxxx',
        user_email: 'sample@freshservice.com'
      },
      responses: [
        {
          intent_meta: { action: 'show_my_tickets' }
        }
      ]
    }.with_indifferent_access
  end

  let(:user) do
    u = double('User', name: 'Test Agent', email: 'agent@test.com', id: 42)
    allow(u).to receive(:first_name).with(strip: true).and_return('Test')
    u
  end

  # +Account.current.features_included?(:custom_translations)+ is hit by every
  # +I18n.t+ call (see +CustomTranslate.enabled?+ from the i18n initializer),
  # so the Account double has to answer that probe even when the spec itself
  # doesn't care about translation features.
  let(:account) do
    double('Account', id: 1, approvals_writes_to_service?: false).tap do |a|
      allow(a).to receive(:features_included?).and_return(false)
    end
  end

  before do
    allow(User).to receive(:current).and_return(user)
    allow(Account).to receive(:current).and_return(account)
    allow(ServiceBot::Gchat::RaiseTicketPortalUrl).to receive(:build).and_return('https://example.com/raise')
  end

  def instance_for(action, overrides = {})
    params = base_params.deep_dup
    params[:responses][0][:intent_meta][:action] = action
    params.deep_merge!(overrides) if overrides.any?
    dummy_class.new(params)
  end

  describe 'constants' do
    it 'sets REQUESTER_LIST_SIZE to 6 (matches teams / slack list cap)' do
      expect(described_class::REQUESTER_LIST_SIZE).to eq(6)
    end

    it 'sets a default action template to cant_find_anything_template_gchat' do
      expect(described_class::TEMPLATE_MAP['__missing_action__']).to eq(:cant_find_anything_template_gchat)
    end
  end

  describe '#post_message' do
    it 'delegates to the streaming mixin via post_or_update_message with the message payload' do
      instance = instance_for('show_my_tickets')
      payload = double('payload')
      allow(instance).to receive(:message_payload).and_return(payload)
      expect(instance).to receive(:post_or_update_message).with(payload)

      instance.post_message
    end
  end

  describe '#message' do
    it 'builds a MessagePayloadFactory with the channel context, template, and params' do
      instance = instance_for('show_my_tickets')
      allow(instance).to receive(:tickets_for_gchat).and_return([])
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(:factory)

      result = instance.message

      expect(result).to eq(:factory)
      expect(ServiceBot::Actions::MessagePayloadFactory).to have_received(:new).with(
        context: hash_including(:channel_unique_id),
        template: :gchat_ticket_list,
        template_params: kind_of(Hash)
      )
    end

    # Guards line 34 -- only +report_incident+ should write the freddy
    # conversation summary (used by agents to triage the resulting ticket).
    it 'invokes ConvSummary only for the report_incident action' do
      conv = instance_double(ServiceBot::Freddy::ConvSummary, call: nil)
      allow(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(conv)
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(:factory)

      instance_for('report_incident').message
      expect(conv).to have_received(:call)
    end

    it 'does not invoke ConvSummary for non report_incident actions' do
      allow(ServiceBot::Freddy::ConvSummary).to receive(:new)
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(:factory)
      instance = instance_for('show_my_tickets')
      allow(instance).to receive(:tickets_for_gchat).and_return([])

      instance.message
      expect(ServiceBot::Freddy::ConvSummary).not_to have_received(:new)
    end
  end

  describe '#template' do
    it 'returns :gchat_simple_message when @_gchat_raise_a_ticket_for_empty is set (line 43)' do
      instance = instance_for('show_my_tickets')
      instance.instance_variable_set(:@_gchat_raise_a_ticket_for_empty, true)
      expect(instance.template).to eq(:gchat_simple_message)
    end

    it 'looks up the action in TEMPLATE_MAP otherwise' do
      expect(instance_for('show_my_approvals').template).to eq(:gchat_approval_list)
    end

    it 'returns the default template for unknown actions' do
      expect(instance_for('unknown_action').template).to eq(:cant_find_anything_template_gchat)
    end
  end

  describe '#template_params dispatch' do
    # Pins lines 53-57: the branchy dispatch that decides which params
    # to merge based on the +action+. Each branch goes to a different
    # backend (tickets-rel for ticket actions, ServiceHandler for the
    # approval action), so a typo in any +eql?+ silently swaps backends.
    it 'merges show_my_tickets_params for show_my_tickets / filter_my_tickets / show_specific_ticket' do
      %w[show_my_tickets filter_my_tickets show_specific_ticket].each do |action|
        instance = instance_for(action)
        expect(instance).to receive(:show_my_tickets_params).and_return(branch: action)
        expect(instance.template_params).to include(branch: action)
      end
    end

    it 'merges show_my_closed_tickets_params for show_my_closed_tickets' do
      instance = instance_for('show_my_closed_tickets')
      expect(instance).to receive(:show_my_closed_tickets_params).and_return(branch: 'closed')
      expect(instance.template_params).to include(branch: 'closed')
    end

    it 'merges show_my_pending_tickets_params for show_my_pending_tickets' do
      instance = instance_for('show_my_pending_tickets')
      expect(instance).to receive(:show_my_pending_tickets_params).and_return(branch: 'pending')
      expect(instance.template_params).to include(branch: 'pending')
    end

    it 'merges show_my_approvals_params for show_my_approvals' do
      instance = instance_for('show_my_approvals')
      expect(instance).to receive(:show_my_approvals_params).and_return(branch: 'approvals')
      expect(instance.template_params).to include(branch: 'approvals')
    end

    # Lines 57-66: report_incident has its own raise-a-ticket params
    # (different copy + +is_helpful: true+ deep link).
    it 'merges raise-ticket portal url with is_helpful: true for report_incident' do
      instance = instance_for('report_incident')
      expect(ServiceBot::Gchat::RaiseTicketPortalUrl).to receive(:build).at_least(:twice).with(hash_including(:is_helpful)).and_return('https://example.com/raise')
      params = instance.template_params
      expect(params[:message]).to be_present
      expect(params[:raise_ticket_portal_url]).to eq('https://example.com/raise')
    end

    # Line 67: fallback when no branch matches.
    it 'falls back to answer_bot.templates.raise_a_ticket_message for any other action' do
      instance = instance_for('something_unhandled')
      expect(instance.template_params[:message]).to eq(I18n.t('answer_bot.templates.raise_a_ticket_message'))
    end
  end

  describe '#base_template_params' do
    it 'includes user_name, trace_id, query_text, channel_unique_id, feedback_controls and raise-ticket url' do
      params = instance_for('show_my_tickets').base_template_params

      expect(params).to include(
        :user_name,
        :trace_id,
        :query_text,
        :conversation_id,
        :channel_unique_id,
        :feedback_controls,
        :raise_ticket_portal_url
      )
      expect(params[:user_name]).to eq('Test Agent')
      expect(params[:trace_id]).to eq('trace-abc')
    end

    it 'truncates query_text to 500 chars' do
      params = base_params.deep_dup
      params[:query_text] = 'x' * 1_000
      expect(dummy_class.new(params).base_template_params[:query_text].length).to eq(501)
    end
  end

  describe '#feedback_controls' do
    it 'returns an empty hash by default (overridable per host class)' do
      expect(instance_for('show_my_tickets').feedback_controls).to eq({})
    end
  end

  describe '#show_tickets / message helpers' do
    let(:instance) { instance_for('show_my_tickets') }

    it 'returns empty_tickets_template_params when the tickets list is blank (lines 106, 111-114)' do
      allow(instance).to receive(:tickets_for_gchat).and_return([])

      result = instance.send(:show_tickets, scope: :unresolved, status: :open)

      expect(result[:message]).to eq(I18n.t('integrations.service_bot.gchat.static_empty_results'))
      expect(instance.instance_variable_get(:@_gchat_raise_a_ticket_for_empty)).to be true
    end

    it 'returns tickets_list_params when there are tickets (lines 117-120, 124-129)' do
      allow(instance).to receive(:tickets_for_gchat).and_return([{ id: 'INC-1' }, { id: 'INC-2' }])

      result = instance.send(:show_tickets, scope: :unresolved, status: :open)
      expect(result[:tickets].size).to eq(2)
      expect(result[:tickets_count]).to eq(2)
      expect(result[:message]).to include('2')
    end

    it 'tickets_list_message_text uses closed copy for :resolved (line 117-118)' do
      msg = instance.send(:tickets_list_message_text, status: :resolved, count: 3)
      expect(msg).to eq(I18n.t('integrations.service_bot.gchat.show_my_closed_tickets_message', count: 3))
    end

    it 'tickets_list_message_text uses open copy for any other status (line 119-120)' do
      msg = instance.send(:tickets_list_message_text, status: :open, count: 5)
      expect(msg).to eq(I18n.t('integrations.service_bot.gchat.show_my_open_tickets_message', count: 5))
    end
  end

  describe '#tickets_for_gchat' do
    let(:ticket) do
      double('Ticket',
             human_display_id: 'INC-10',
             subject: 'Printer issue',
             ticket_status: double('Status', name: 'Open'),
             status_name: 'Open',
             responder: double('Agent', name: 'John'),
             created_at: Time.zone.parse('2024-01-15 10:00:00'))
    end

    let(:tickets_rel) do
      rel = instance_double('TicketRelation')
      %i[exclude_archived_ws visible includes non_onboarding send order].each do |m|
        allow(rel).to receive(m).and_return(rel)
      end
      allow(rel).to receive(:limit).and_return([ticket])
      rel
    end

    before do
      allow(user).to receive(:tickets).and_return(tickets_rel)
      allow(ServiceBot::Helpers::Ticket::UrlHelper).to receive(:support_ticket_url).and_return('https://example.com/t/1')
    end

    # Pin lines 141-148: the row hash that gets handed to the gchat
    # ticket-list template. Each key directly drives a widget on the card.
    it 'maps each ticket to a row hash with id/subject/status/assigned_to/created_at/url' do
      rows = instance_for('show_my_tickets').send(:tickets_for_gchat, :unresolved)

      expect(rows.first).to include(
        id: 'INC-10',
        subject: 'Printer issue',
        status: 'Open',
        assigned_to: 'John',
        ticket_url: 'https://example.com/t/1'
      )
      expect(rows.first[:created_at]).to be_present
    end

    it 'falls back to status_name when ticket_status is nil (line 143)' do
      ticket_no_status = double('Ticket',
                                human_display_id: 'INC-20',
                                subject: 'X',
                                ticket_status: nil,
                                status_name: 'Resolved',
                                responder: nil,
                                created_at: Time.zone.parse('2024-02-01 09:00:00'))
      allow(tickets_rel).to receive(:limit).and_return([ticket_no_status])

      rows = instance_for('show_my_tickets').send(:tickets_for_gchat, :unresolved)
      expect(rows.first[:status]).to eq('Resolved')
      expect(rows.first[:assigned_to]).to eq('None')
    end
  end

  # The +template_params+ dispatch tests above stub +show_my_*_params+ to pin
  # the dispatch table; they don't actually exercise the wrappers themselves.
  # These tests pin the wrappers so a typo in the hard-coded scope/status
  # (e.g. swapping +:resolved_and_closed_tickets+ -> +:closed_tickets+, which
  # is a different scope on +AccountApprovals+) gets caught early instead of
  # silently rendering the wrong list to the user.
  describe 'show_my_* params delegations (lines 97, 101, 152)' do
    it 'show_my_closed_tickets_params delegates to show_tickets with resolved_and_closed_tickets / :resolved (line 97)' do
      instance = instance_for('show_my_closed_tickets')
      expect(instance).to receive(:show_tickets).with(scope: :resolved_and_closed_tickets, status: :resolved).and_return(:closed)
      expect(instance.send(:show_my_closed_tickets_params)).to eq(:closed)
    end

    it 'show_my_pending_tickets_params delegates to show_tickets with unresolved / :pending (line 101)' do
      instance = instance_for('show_my_pending_tickets')
      expect(instance).to receive(:show_tickets).with(scope: :unresolved, status: :pending).and_return(:pending)
      expect(instance.send(:show_my_pending_tickets_params)).to eq(:pending)
    end

    it 'show_my_approvals_params delegates to approval_list_data with requested_approvals / :pending (line 152)' do
      instance = instance_for('show_my_approvals')
      expect(instance).to receive(:approval_list_data).with(scope: :requested_approvals, status: :pending).and_return(:approvals)
      expect(instance.send(:show_my_approvals_params)).to eq(:approvals)
    end
  end

  describe '#approval_list_data' do
    let(:approval_double) do
      a = double('Itil::Approval',
                 created_at: Time.zone.parse('2024-01-20 14:00:00'),
                 user: double('User', name: '  Requester  '),
                 approvable: nil,
                 delegatee_id: nil,
                 id: 100)
      allow(a).to receive(:is_a?).and_return(false)
      allow(a).to receive(:is_a?).with(Itil::Approval).and_return(true)
      allow(a).to receive(:try).with(:user).and_return(a.user)
      allow(a).to receive(:try).with(:approvable).and_return(nil)
      allow(a).to receive(:public_url).and_return('https://example.com/approvals/1')
      allow(a).to receive(:public_url).with(anything).and_return('https://example.com/approvals/1')
      allow(a).to receive(:respond_to?).with(:created_at).and_return(true)
      allow(a).to receive(:respond_to?).with(:approvable).and_return(true)
      allow(a).to receive(:respond_to?).with(:to_ary).and_return(false)
      a
    end

    let(:approval_hash) do
      {
        approval_id: 100,
        human_display_id: 'APR-100',
        subject: 'Laptop approval',
        assigned_to: 'Manager'
      }
    end

    # Blank-list short-circuit produces the empty-list template -- pinned because
    # this is the +nothing-to-show+ UX path that flips the card from a list to
    # the +"You have no pending approvals"+ message.
    it 'returns the empty params when the approvals list is blank (DB branch)' do
      instance = instance_for('show_my_approvals')
      allow(account).to receive(:approvals_writes_to_service?).and_return(false)
      allow(instance).to receive(:approvals_list_from_db).with(scope: :requested_approvals).and_return([])

      result = instance.send(:approval_list_data, scope: :requested_approvals, status: :pending)

      expect(result[:approvals]).to eq([])
      expect(result[:approvals_count]).to eq(0)
      expect(result[:message]).to eq(I18n.t('integrations.service_bot.gchat.static_empty_approvals'))
    end

    # Happy path with the +approvals_writes_to_service?+ flag ON: approvals come
    # back from the central microservice as +Approval::Record::Base+ objects and
    # we render the list into +base_template_params+.
    it 'reads from the service when the flag is on and merges the list into the template params' do
      allow(account).to receive(:approvals_writes_to_service?).and_return(true)
      handler = instance_double(ServiceBot::Approval::ServiceHandler,
                                pending_approvals_with_meta: { approvals: [approval_double] })
      allow(ServiceBot::Approval::ServiceHandler).to receive(:new).and_return(handler)
      allow(Itil::ApprovalBlueprint).to receive(:render_as_hash).and_return(approvals: [approval_hash])

      result = instance_for('show_my_approvals').send(:approval_list_data, scope: :requested_approvals, status: :pending)

      expect(result[:approvals_count]).to eq(1)
      expect(result[:approvals].first[:approval_id]).to eq(100)
      expect(result[:message]).to include('Test')
    end

    # Flag-OFF branch: approvals are read from the local DB scope and the same
    # blueprint is rendered. Pins that the +approvals_list_from_db+ path is
    # exercised when the account has not migrated to the central service yet.
    it 'reads from the DB when the flag is off and merges the list into the template params' do
      instance = instance_for('show_my_approvals')
      allow(account).to receive(:approvals_writes_to_service?).and_return(false)
      allow(instance).to receive(:approvals_list_from_db).with(scope: :requested_approvals).and_return([approval_double])
      allow(Itil::ApprovalBlueprint).to receive(:render_as_hash).and_return(approvals: [approval_hash])

      result = instance.send(:approval_list_data, scope: :requested_approvals, status: :pending)

      expect(result[:approvals_count]).to eq(1)
      expect(result[:approvals].first[:approval_id]).to eq(100)
    end
  end

  describe '#approval_list_empty_params (lines 173)' do
    it 'returns the static empty-approvals message with empty list' do
      params = instance_for('show_my_approvals').approval_list_empty_params
      expect(params[:approvals]).to eq([])
      expect(params[:approvals_count]).to eq(0)
      expect(params[:message]).to eq(I18n.t('integrations.service_bot.gchat.static_empty_approvals'))
    end
  end

  describe '#format_approvals_to_gchat_rows / #approval_blueprint_hashes (lines 180-181, 186)' do
    it 'renders the channel_list view of the blueprint and zips the result with the approvals' do
      approvals = [double('Itil::Approval', length: 1)]
      hash = { approval_id: 7, human_display_id: 'A-7', subject: 'X' }
      expect(Itil::ApprovalBlueprint).to receive(:render_as_hash).with(
        approvals,
        view: :channel_list,
        root: :approvals,
        meta: { approvals_count: 1 }
      ).and_return(approvals: [hash])

      instance = instance_for('show_my_approvals')
      allow(instance).to receive(:approval_row_for_gchat).and_return(approval_id: 7)

      rows = instance.send(:format_approvals_to_gchat_rows, approvals)
      expect(rows).to eq([{ approval_id: 7 }])
    end
  end

  describe '#approvals_to_gchat_rows (lines 195-197)' do
    let(:instance) { instance_for('show_my_approvals') }

    it 'unwraps to_ary-capable collections to keep the zip ordered' do
      approval = double('Approval')
      allow(instance).to receive(:approval_row_for_gchat).and_return(:row)

      rows = instance.send(:approvals_to_gchat_rows,
                           approval_hashes: [{ approval_id: 1 }],
                           approvals: [approval])

      expect(rows).to eq([:row])
    end

    it 'uses approvals directly when they do not respond_to(:to_ary) (line 195 else branch)' do
      enum = Enumerator.new { |y| y << double('A') }
      allow(instance).to receive(:approval_row_for_gchat).and_return(:row)

      rows = instance.send(:approvals_to_gchat_rows,
                           approval_hashes: [{ approval_id: 1 }],
                           approvals: enum)

      expect(rows).to eq([:row])
    end
  end

  describe '#approval_row_for_gchat (lines 202-206, 212)' do
    let(:instance) { instance_for('show_my_approvals') }

    it 'fills the row with created_at + user + assigned_to derived from the approval / hash' do
      approval = double('Approval',
                        created_at: Time.zone.parse('2024-01-20 14:00:00'),
                        user: double('U', name: '  Requester  '),
                        approvable: nil,
                        delegatee_id: nil)
      allow(approval).to receive(:respond_to?).with(:created_at).and_return(true)
      allow(approval).to receive(:try).with(:user).and_return(approval.user)
      allow(approval).to receive(:try).with(:approvable).and_return(nil)
      # Default account stub has +approvals_writes_to_service? = false+, so the
      # public_url helper hits the +Itil::Approval+-style call:
      # +approval.public_url(approval.delegatee_id == User.current.id)+
      allow(approval).to receive(:public_url).with(false).and_return('https://example.com/x')

      row = instance.send(
        :approval_row_for_gchat,
        approval_hash: { approval_id: 1, human_display_id: 'APR-1', subject: 'X', assigned_to: 'Manager' },
        approval: approval
      )

      expect(row[:approval_id]).to eq(1)
      expect(row[:created_at]).to be_present
      expect(row[:approval_requested_by]).to eq('Requester')
      expect(row[:assigned_to]).to eq('Manager')
      expect(row[:ticket_url]).to eq('https://example.com/x')
    end

    it 'sets created_at_val to nil when the approval does not respond_to(:created_at) (line 202)' do
      approval = double('Approval', user: nil, approvable: nil, delegatee_id: nil)
      allow(approval).to receive(:respond_to?).with(:created_at).and_return(false)
      allow(approval).to receive(:try).with(:user).and_return(nil)
      allow(approval).to receive(:try).with(:approvable).and_return(nil)
      allow(approval).to receive(:public_url).with(false).and_return(nil)

      row = instance.send(
        :approval_row_for_gchat,
        approval_hash: { approval_id: 1, human_display_id: 'APR-1', subject: 'X' },
        approval: approval
      )

      expect(row).not_to have_key(:created_at) # nil keys compacted away
    end
  end

  # Mirrors the Slack +public_url+ dispatch:
  #   * flag ON  -> service shape (+Approval::Record::Base#public_url+, no args)
  #   * flag OFF -> DB shape (+Itil::Approval#public_url(delegatee_boolean)+)
  describe '#gchat_approval_public_url (private)' do
    let(:instance) { instance_for('show_my_approvals') }

    it 'calls public_url() with no args when approvals_writes_to_service? is on' do
      allow(account).to receive(:approvals_writes_to_service?).and_return(true)
      record = double('Approval::Record::Base')
      expect(record).to receive(:public_url).with(no_args).and_return('https://example.com/svc/1')

      expect(instance.send(:gchat_approval_public_url, record)).to eq('https://example.com/svc/1')
    end

    it 'calls public_url(true) when the current user is the delegatee (flag off)' do
      allow(account).to receive(:approvals_writes_to_service?).and_return(false)
      itil = double('Itil::Approval', delegatee_id: user.id)
      expect(itil).to receive(:public_url).with(true).and_return('https://example.com/db/delegatee')

      expect(instance.send(:gchat_approval_public_url, itil)).to eq('https://example.com/db/delegatee')
    end

    it 'calls public_url(false) when the current user is not the delegatee (flag off)' do
      allow(account).to receive(:approvals_writes_to_service?).and_return(false)
      itil = double('Itil::Approval', delegatee_id: 999)
      expect(itil).to receive(:public_url).with(false).and_return('https://example.com/db/non-delegatee')

      expect(instance.send(:gchat_approval_public_url, itil)).to eq('https://example.com/db/non-delegatee')
    end
  end

  # Caller (+approval_row_for_gchat+) now resolves +approvable+ once and passes
  # it in directly to avoid re-fetching the association twice per row.
  describe '#gchat_approval_requested_for_name (lines 218-221)' do
    let(:instance) { instance_for('show_my_approvals') }

    it 'returns the stripped requested_for_user name for a Helpdesk::Ticket approvable' do
      ticket = double('Helpdesk::Ticket', requested_for_user: double('U', name: '  Alice  '))
      allow(ticket).to receive(:is_a?).with(Helpdesk::Ticket).and_return(true)

      expect(instance.send(:gchat_approval_requested_for_name, ticket)).to eq('Alice')
    end

    it 'returns nil when the approvable is not a Helpdesk::Ticket' do
      change = double('Itil::Change')
      allow(change).to receive(:is_a?).with(Helpdesk::Ticket).and_return(false)

      expect(instance.send(:gchat_approval_requested_for_name, change)).to be_nil
    end

    it 'returns nil when the approvable is nil' do
      expect(instance.send(:gchat_approval_requested_for_name, nil)).to be_nil
    end

    # Pin the +&.name&.strip+ chain. A Helpdesk::Ticket can have a nil
    # +requested_for_user+ when the requester has been deleted or the ticket
    # was created on behalf of a non-system requester; we must not
    # NoMethodError on +nil.name+ -- the row should just render without a
    # "Request for" line.
    it 'returns nil when the Helpdesk::Ticket has no requested_for_user (safe-nav)' do
      ticket = double('Helpdesk::Ticket', requested_for_user: nil)
      allow(ticket).to receive(:is_a?).with(Helpdesk::Ticket).and_return(true)

      expect(instance.send(:gchat_approval_requested_for_name, ticket)).to be_nil
    end

    it 'returns nil when the requested_for_user has a nil name (second &.)' do
      ticket = double('Helpdesk::Ticket', requested_for_user: double('U', name: nil))
      allow(ticket).to receive(:is_a?).with(Helpdesk::Ticket).and_return(true)

      expect(instance.send(:gchat_approval_requested_for_name, ticket)).to be_nil
    end
  end

  # Caller (+approval_row_for_gchat+) now resolves +approvable+ once and passes
  # it in directly to avoid re-fetching the association twice per row.
  describe '#assigned_to_for_approval (lines 224-228)' do
    let(:instance) { instance_for('show_my_approvals') }

    it 'returns the blueprint-supplied :assigned_to when present' do
      result = instance.send(:assigned_to_for_approval,
                             approval_hash: { assigned_to: 'Mary' },
                             approvable: double('Approvable'))
      expect(result).to eq('Mary')
    end

    it 'returns nil when the approvable is nil' do
      expect(instance.send(:assigned_to_for_approval, approval_hash: {}, approvable: nil)).to be_nil
    end

    it 'returns nil when the approvable does not respond to :responder' do
      approvable = double('Approvable')
      # +approvable.blank?+ probes +respond_to?(:empty?)+ first; default the
      # +respond_to?+ stub to +false+ so any unrelated probe is safe and only
      # narrow the +:responder+ answer we care about.
      allow(approvable).to receive(:respond_to?).and_return(false)
      allow(approvable).to receive(:respond_to?).with(:responder).and_return(false)
      allow(approvable).to receive(:blank?).and_return(false)
      expect(instance.send(:assigned_to_for_approval, approval_hash: {}, approvable: approvable)).to be_nil
    end

    it 'returns the responder name when present' do
      approvable = double('Approvable', responder: double('Agent', name: 'Aaron'))
      allow(approvable).to receive(:respond_to?).and_return(false)
      allow(approvable).to receive(:respond_to?).with(:responder).and_return(true)
      allow(approvable).to receive(:blank?).and_return(false)
      expect(instance.send(:assigned_to_for_approval, approval_hash: {}, approvable: approvable)).to eq('Aaron')
    end

    # Pin the +responder&.name+ safe-nav -- the agent record can be present
    # but unnamed (legacy data without a profile). Without the safe-nav we'd
    # NoMethodError on nil#name and the whole approval list would 500.
    it 'returns nil when the responder itself is nil (safe-nav)' do
      approvable = double('Approvable', responder: nil)
      allow(approvable).to receive(:respond_to?).and_return(false)
      allow(approvable).to receive(:respond_to?).with(:responder).and_return(true)
      allow(approvable).to receive(:blank?).and_return(false)
      expect(instance.send(:assigned_to_for_approval, approval_hash: {}, approvable: approvable)).to be_nil
    end
  end

  describe '#format_approval_created_at (lines 241-243)' do
    let(:instance) { instance_for('show_my_approvals') }

    it 'returns nil for nil created_at' do
      expect(instance.send(:format_approval_created_at, nil)).to be_nil
    end

    it 'parses string created_at via Time.zone.parse' do
      result = instance.send(:format_approval_created_at, '2024-01-20T14:00:00Z')
      expect(result).to be_a(String)
    end

    it 'formats Time-like objects via TICKET_CREATED_AT_FORMAT' do
      time = Time.zone.parse('2024-01-15 10:00:00')
      result = instance.send(:format_approval_created_at, time)
      expect(result).to be_a(String)
      expect(result).to include('Jan')
    end

    it 'returns nil when string parse yields nil' do
      allow(Time.zone).to receive(:parse).and_return(nil)
      expect(instance.send(:format_approval_created_at, 'invalid')).to be_nil
    end
  end

  describe '#approvals_list_from_service (line 238)' do
    it 'reads pending_approvals_with_meta with REQUESTER_LIST_SIZE per_page' do
      instance = instance_for('show_my_approvals')
      handler = instance_double(ServiceBot::Approval::ServiceHandler,
                                pending_approvals_with_meta: { approvals: [:a, :b] })
      expect(ServiceBot::Approval::ServiceHandler).to receive(:new).with(
        options: { per_page: described_class::REQUESTER_LIST_SIZE }
      ).and_return(handler)

      expect(instance.send(:approvals_list_from_service, status: :pending)).to eq([:a, :b])
    end
  end

  # DB-backed fallback used when +approvals_writes_to_service?+ is OFF. Pins
  # the chained scope shape so a typo in any of +newest+, +itil_approvals+,
  # +includes+, or +limit+ surfaces here instead of a silently-empty list at
  # runtime.
  describe '#approvals_list_from_db (line 242)' do
    it 'queries Account.current.approvals.newest.itil_approvals(user_id) with the requested scope and limit' do
      instance = instance_for('show_my_approvals')
      rel = double('ApprovalsRelation')
      expect(account).to receive(:approvals).and_return(rel)
      expect(rel).to receive(:newest).and_return(rel)
      expect(rel).to receive(:itil_approvals).with(user.id).and_return(rel)
      expect(rel).to receive(:includes).with(approvable: :responder).and_return(rel)
      expect(rel).to receive(:send).with(:requested_approvals).and_return(rel)
      expect(rel).to receive(:limit).with(described_class::REQUESTER_LIST_SIZE).and_return([:a, :b])

      expect(instance.send(:approvals_list_from_db, scope: :requested_approvals)).to eq([:a, :b])
    end
  end

  describe '#user_name / #trace_id / #conversation_id' do
    let(:instance) { instance_for('show_my_tickets') }

    it 'reads user name from User.current' do
      expect(instance.send(:user_name)).to eq('Test Agent')
    end

    it 'reads trace_id from params[:message_id]' do
      expect(instance.send(:trace_id)).to eq('trace-abc')
    end

    it 'reads conversation_id from params[:conversation_id]' do
      expect(instance.send(:conversation_id)).to eq('conv-xyz')
    end
  end

  describe '#conv_summary_from_freddy (line 267)' do
    it 'instantiates and calls ConvSummary with @params' do
      instance = instance_for('report_incident')
      conv = instance_double(ServiceBot::Freddy::ConvSummary, call: :ok)
      expect(ServiceBot::Freddy::ConvSummary).to receive(:new).with(params: instance.params).and_return(conv)
      expect(conv).to receive(:call)

      instance.send(:conv_summary_from_freddy)
    end
  end
end
