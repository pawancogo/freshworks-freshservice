# frozen_string_literal: true
require 'spec_helper'
require 'helpers/payloads/construct_payload_helper'

RSpec.describe ::Karafka::Approval::ApprovalUpdateService do
  include ::Payloads::ConstructPayloadHelper
  include ::Ticket::TicketsTestHelper

  before do
    allow_any_instance_of(ServiceBot::Slack::WorkspacesService).to receive(:workspaces).and_return([])
  end

  def create_approval(ticket_id, member_id)
    parameters = { approvable_id: ticket_id, member_id: member_id, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], approvable_type: 'Helpdesk::Ticket' }
    FactoryBot.create(:itil_approvals, parameters)
  end

  describe '#call' do
    it 'should enqueue notifications for approval_update' do
      payload = approval_created['data']['payload']
      service_obj = described_class.new(
        event: 'approval_update',
        model: payload.dig('model_properties'),
        model_changes: payload.dig('changes', 'model_changes'),
        associations: payload.dig('associations'),
        action_epoch: Time.now.to_f
      )
      allow(service_obj).to receive(:trigger_mail_notifications).and_call_original
      allow(service_obj).to receive(:notify_channels).and_call_original
      service_obj.call
      expect(service_obj).to have_received(:trigger_mail_notifications)
      expect(service_obj).to have_received(:notify_channels)
    end
  end

  context 'approvals reverse sync' do
    before(:each) do
      allow_any_instance_of(Account).to receive(:itsm_approval_reversesync?).and_return(true)
    end

    it 'reverse sync approvals to itildesk' do
      payload = approval_updated['data']['payload']
      ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
      approval = create_approval(ticket.id, payload.dig('model_properties', 'member_id'))
      payload['associations']['approvable']['id'] = ticket.id
      payload['model_properties']['id'] = approval.id
      service_obj = described_class.new(
        event: 'approval_update',
        model: payload['model_properties'],
        model_changes: payload.dig('changes', 'model_changes'),
        associations: payload['associations'],
        action_epoch: Time.now.to_f
      )
      service_obj.call
      approval.reload
      expect(approval.approval_status).to eq(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
    end

    it 'should not update entry if it is a stale event' do
      payload = approval_updated['data']['payload']
      ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
      approval = create_approval(ticket.id, payload.dig('model_properties', 'member_id'))
      payload['associations']['approvable']['id'] = ticket.id
      payload['model_properties']['id'] = approval.id
      action_epoch_key = Karafka::Approval::ApprovalCommonServices::ACTION_EPOCH_REDIS_KEY % { account_id: Account.current.id, approval_id: payload.dig('model_properties', 'id') }
      BaseRedis.set_key_and_expiry(action_epoch_key, (Time.zone.now + 2.minutes).to_f, 5.minutes)
      service_obj = described_class.new(
        event: 'approval_update',
        model: payload['model_properties'],
        model_changes: payload.dig('changes', 'model_changes'),
        associations: payload['associations'],
        action_epoch: Time.now.to_f
      )
      service_obj.call
      approval.reload
      expect(approval.approval_status).not_to eq(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
      expect(approval.approval_status).to eq(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])
    end
  end
end
