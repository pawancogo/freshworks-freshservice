# frozen_string_literal: true

require 'rails_helper'
require_relative '../payload_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Group::ContextSwitch, type: :controller do
  include GchatStaticActionsPayloadHelper

  before do
    allow(ServiceBot::Actions::GchatGroups).to receive(:new).and_return(instance_double(ServiceBot::Actions::GchatGroups, call: []))
    allow(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(instance_double(ServiceBot::Freddy::ConvSummary, call: nil))
    allow(ServiceBot::Gchat::RaiseTicketPortalUrl).to receive(:build).and_return('https://example.com/raise')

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
    it 'posts channel notice then DM payload from StaticActions::Dm' do
      params = static_action_params(action: 'show_my_tickets', scope: 'GROUP')
      channel_payload = { realm: 'gchat', channel: true }
      dm_payload = { realm: 'gchat', dm: true }

      factory = instance_double(ServiceBot::Actions::MessagePayloadFactory)
      allow(factory).to receive(:channel_payload).and_return(channel_payload)
      allow(factory).to receive(:dm_payload).and_return(dm_payload)
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)

      post_msg = instance_double(ServiceBot::Actions::PostMessage, call: :posted)
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(post_msg)

      described_class.new(params: params).call

      expect(ServiceBot::Actions::PostMessage).to have_received(:new).with(payload: channel_payload).ordered
      expect(ServiceBot::Actions::PostMessage).to have_received(:new).with(payload: dm_payload).ordered
      expect(post_msg).to have_received(:call).twice
    end
  end
end
