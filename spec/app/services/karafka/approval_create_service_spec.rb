# frozen_string_literal: true
require 'spec_helper'
require 'helpers/payloads/construct_payload_helper'

RSpec.describe ::Karafka::Approval::ApprovalCreateService do
  include ::Payloads::ConstructPayloadHelper
  include ::Ticket::TicketsTestHelper

  before do
    allow_any_instance_of(ServiceBot::Slack::WorkspacesService).to receive(:workspaces).and_return([])
  end

  describe '#initialize' do
    it 'initializes with message and sets account_id' do
      allow(::Approval::Record::Base).to receive(:call).and_return(double('Approval', approvable_type: 'UnexpectedType'))
      allow(described_class).to receive(:transform_approval_model).and_return({})
      expect_any_instance_of(described_class).not_to receive(:trigger_mail_notifications)
      described_class.new(event: 'approval_create', model: { 'approval_status' => { 'id' => 0 }, 'approvable_id' => 1234 },
                          model_changes: {}, associations: { 'approvable' => { 'id' => 1234 } }, action_epoch: Time.now.to_f).call
    end
  end

  describe '#call' do
    it 'should enqueue notifications for approval_create' do
      payload = approval_created['data']['payload']
      ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
      payload['associations']['approvable']['id'] = ticket.id
      service_obj = described_class.new(
        event: 'approval_create',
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
      payload = approval_created['data']['payload']
      ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
      payload['associations']['approvable']['id'] = ticket.id
      service_obj = described_class.new(
        event: 'approval_create',
        model: payload['model_properties'],
        model_changes: payload.dig('changes', 'model_changes'),
        associations: payload['associations'],
        action_epoch: Time.now.to_f
      )
      service_obj.call
      approval_obj = Account.current.approvals.by_service_id_or_id(id: payload.dig('model_properties', 'id'))
      expect(approval_obj).to be_present
    end

    it 'should not create entry if it is a stale event' do
      payload = approval_created['data']['payload']
      ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
      payload['associations']['approvable']['id'] = ticket.id
      action_epoch_key = Karafka::Approval::ApprovalCommonServices::ACTION_EPOCH_REDIS_KEY % { account_id: Account.current.id, approval_id: payload.dig('model_properties', 'id') }
      BaseRedis.set_key_and_expiry(action_epoch_key, (Time.zone.now + 2.minutes).to_f, 5.minutes)
      service_obj = described_class.new(
        event: 'approval_create',
        model: payload['model_properties'],
        model_changes: payload.dig('changes', 'model_changes'),
        associations: payload['associations'],
        action_epoch: Time.now.to_f
      )
      service_obj.call
      approval_obj = Account.current.approvals.by_service_id_or_id(id: payload.dig('model_properties', 'id'))
      expect(approval_obj).not_to be_present
    end
  end
end
