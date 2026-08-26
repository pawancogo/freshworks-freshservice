# frozen_string_literal: true

require 'spec_helper'
require_relative '../payload_helper'

# CheckDmThenDm is the GChat group-scope handler for ticket-list / approval-list static actions.
# Posting the full list in a public channel would leak ticket data, so we:
#   1. Post a "Check your DM for details" simple message in the channel.
#   2. Post the actual list (ticket / approval) in the user's DM (delegated to +Payload#message+ —
#      same factory the DM handler uses).
RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Group::CheckDmThenDm, type: :controller do
  include GchatStaticActionsPayloadHelper

  let(:channel_post_double) { instance_double(ServiceBot::Actions::PostMessage, call: 'channel_ok') }
  let(:dm_post_double) { instance_double(ServiceBot::Actions::PostMessage, call: 'dm_ok') }
  let(:channel_payload) { { realm: 'gchat', body: { 'GCHAT' => 'channel-card' } } }
  let(:dm_payload) { { realm: 'gchat', user_email: 'sample@freshservice.com', body: { 'GCHAT' => 'dm-card' } } }

  before do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current

    # Stub User.current's tickets / approvals chain so the +message+ delegate (Payload#message ->
    # show_my_tickets_params) does not hit the DB.
    user = instance_double(User, name: 'Requester', email: 'sample@freshservice.com', id: @agent.id)
    allow(user).to receive(:first_name).with(strip: true).and_return('Requester')
    tickets_rel = instance_double('UserTicketsRelation')
    %i[exclude_archived_ws visible includes non_onboarding send order].each do |m|
      allow(tickets_rel).to receive(m).and_return(tickets_rel)
    end
    allow(tickets_rel).to receive(:limit).and_return([])
    allow(user).to receive(:tickets).and_return(tickets_rel)
    allow(User).to receive(:current).and_return(user)

    allow(ServiceBot::Gchat::RaiseTicketPortalUrl).to receive(:build).and_return('https://example.com/raise')
  end

  describe '#call' do
    it 'posts the check-dm message in the channel, then the ticket-list in DM' do
      params = static_action_params(scope: 'GROUP', action: 'show_my_tickets')

      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: hash_including(:body)).and_return(channel_post_double).ordered
      expect(channel_post_double).to receive(:call).ordered
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: hash_including(:body)).and_return(dm_post_double).ordered
      expect(dm_post_double).to receive(:call).ordered

      described_class.new(params: params).call
    end

    it 'builds the channel "check DM" payload with the gchat_simple_message template and the integration copy' do
      params = static_action_params(scope: 'GROUP', action: 'show_my_tickets')
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(channel_post_double, dm_post_double)
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_call_original

      described_class.new(params: params).call

      # First factory call is the channel "check DM" notice.
      expect(ServiceBot::Actions::MessagePayloadFactory).to have_received(:new).with(
        context: params[:channel_context],
        template: :gchat_simple_message,
        template_params: { message: I18n.t('integrations.service_bot.gchat.post_dm_message') }
      )
    end
  end

  describe '#post_check_dm_in_channel (private)' do
    it 'invokes PostMessage with the channel payload' do
      params = static_action_params(scope: 'GROUP', action: 'show_my_tickets')
      handler = described_class.new(params: params)
      allow(handler).to receive(:check_dm_channel_payload).and_return(channel_payload)

      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: channel_payload).and_return(channel_post_double)
      expect(channel_post_double).to receive(:call)
      handler.send(:post_check_dm_in_channel)
    end
  end

  describe '#post_action_response_in_dm (private)' do
    it 'reuses Payload#message and posts its dm_payload' do
      params = static_action_params(scope: 'GROUP', action: 'show_my_tickets')
      handler = described_class.new(params: params)
      message_double = instance_double(ServiceBot::Actions::MessagePayloadFactory, dm_payload: dm_payload)
      allow(handler).to receive(:message).and_return(message_double)

      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: dm_payload).and_return(dm_post_double)
      expect(dm_post_double).to receive(:call)
      handler.send(:post_action_response_in_dm)
    end
  end

  # +Payload+ defines +approvals_list_from_service(status:)+ and
  # +approvals_list_from_db(scope:)+ -- the keyword-arg variants used by the
  # GROUP path. The DM handler includes the no-arg +Approvals+ module instead,
  # so these methods are only reachable through +CheckDmThenDm+ and have to be
  # pinned here. +Payload#approval_list_data+ flag-dispatches between the two
  # backends based on +Account.current.approvals_writes_to_service?+ (matches
  # Slack/Teams behaviour).
  describe 'Payload approval-list methods' do
    let(:handler) { described_class.new(params: static_action_params(scope: 'GROUP', action: 'show_my_approvals')) }

    describe '#approvals_list_from_service (private)' do
      it 'reads from ServiceHandler.pending_approvals_with_meta with REQUESTER_LIST_SIZE per_page' do
        sh = instance_double(ServiceBot::Approval::ServiceHandler, pending_approvals_with_meta: { approvals: [] })
        expect(ServiceBot::Approval::ServiceHandler).to receive(:new).with(
          options: { per_page: ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Payload::REQUESTER_LIST_SIZE }
        ).and_return(sh)
        expect(handler.send(:approvals_list_from_service, status: :pending)).to eq([])
      end
    end

    describe '#approvals_list_from_db (private)' do
      it 'queries Account.current.approvals.newest.itil_approvals(user_id) with the requested scope and limit' do
        rel = double('ApprovalsRelation')
        expect(Account.current).to receive(:approvals).and_return(rel)
        expect(rel).to receive(:newest).and_return(rel)
        expect(rel).to receive(:itil_approvals).with(@agent.id).and_return(rel)
        expect(rel).to receive(:includes).with(approvable: :responder).and_return(rel)
        expect(rel).to receive(:send).with(:requested_approvals).and_return(rel)
        expect(rel).to receive(:limit).with(
          ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Payload::REQUESTER_LIST_SIZE
        ).and_return([])

        expect(handler.send(:approvals_list_from_db, scope: :requested_approvals)).to eq([])
      end
    end
  end
end
