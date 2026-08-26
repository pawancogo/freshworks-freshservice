# frozen_string_literal: true
require 'spec_helper'
require 'helpers/payloads/construct_payload_helper'

RSpec.describe ::Karafka::Approval::ApprovalDestroyService do
  include ::Payloads::ConstructPayloadHelper
  include ::Ticket::TicketsTestHelper

  def create_approval(ticket_id, member_id)
    parameters = { approvable_id: ticket_id, member_id: member_id, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], approvable_type: 'Helpdesk::Ticket' }
    FactoryBot.create(:itil_approvals, parameters)
  end

  describe '#call' do
    it 'should call destroy service' do
      payload = approval_updated['data']['payload']
      service_obj = described_class.new(
        event: 'approval_destroy',
        model: payload.dig('model_properties'),
        model_changes: payload.dig('changes', 'model_changes'),
        associations: payload.dig('associations'),
        action_epoch: Time.now.to_f
      )
      service_obj.call
    end
  end

  context 'approvals reverse sync' do
    before(:each) do
      allow_any_instance_of(Account).to receive(:itsm_approval_reversesync?).and_return(true)
    end

    it 'destroy approval during reverse sync' do
      payload = approval_updated['data']['payload']
      ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
      approval = create_approval(ticket.id, payload.dig('model_properties', 'member_id'))
      payload['associations']['approvable']['id'] = ticket.id
      payload['model_properties']['id'] = approval.id
      service_obj = described_class.new(
        event: 'approval_destroy',
        model: payload['model_properties'],
        model_changes: payload.dig('changes', 'model_changes'),
        associations: payload['associations'],
        action_epoch: Time.now.to_f
      )
      service_obj.call
      expect(Account.current.approvals.by_service_id_or_id(id: payload.dig('model_properties', 'id'))).not_to be_present
    end

    it 'should not destroy if approval is not present' do
      payload = approval_updated['data']['payload']
      service_obj = described_class.new(
        event: 'approval_destroy',
        model: payload['model_properties'],
        model_changes: payload.dig('changes', 'model_changes'),
        associations: payload['associations'],
        action_epoch: Time.now.to_f
      )
      service_obj.call
      expect(Account.current.approvals.by_service_id_or_id(id: payload.dig('model_properties', 'id'))).not_to be_present
    end
  end
end
