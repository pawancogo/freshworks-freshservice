# frozen_string_literal: true
require 'spec_helper'
require_relative './open_other_details_modal_payload_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Slack::Approval::OpenOtherDetailsModal do
  include OpenOtherDetailsModalPayloadHelper

  describe '#call' do
    context 'when number of custom fields is less than MAX_SLACK_MODAL_OTHER_DETAILS' do
      it 'returns other details modal without message to see all items' do
        @agent.make_current
        allow_any_instance_of(Itil::Approval).to receive(:public_url).and_return("https://localhost.freshgenie.com/public/approvals/token?value=dummy")
        current_approval = create_helpdesk_ticket_approval
        expect(ServiceBot::ExperienceHandler::Slack::Approval::OpenOtherDetailsModal.new(params: payload(approval_id: current_approval.id)).call).to eq(expected_payload(params: { response_type: :expected_response, approval: current_approval }))
      end
    end

    context 'when number of custom fields is more than MAX_SLACK_MODAL_OTHER_DETAILS' do
      it 'returns paginated response with Next button' do
        @agent.make_current
        current_approval = create_helpdesk_ticket_approval
        allow_any_instance_of(Itil::Approval).to receive(:public_url).and_return("https://localhost.freshgenie.com/public/approvals/token?value=dummy")
        stub_const("ServiceBot::MAX_SLACK_MODAL_OTHER_DETAILS", 2)
        expect(ServiceBot::ExperienceHandler::Slack::Approval::OpenOtherDetailsModal.new(params: payload(approval_id: current_approval.id)).call).to eq(expected_payload(params: { response_type: :expected_response_with_pagination, approval: current_approval }))
      end
    end

    context 'when only attachments are present' do
      it 'returns attachments in the other details modal' do
        @agent.make_current
        current_approval = create_helpdesk_ticket_approval_with_attachments
        allow_any_instance_of(Itil::Approval).to receive(:public_url).and_return("https://localhost.freshgenie.com/public/approvals/token?value=dummy")
        allow_any_instance_of(Helpdesk::Attachment).to receive(:expiring_url).and_return("https://sample.com/image.gif")
        allow_any_instance_of(Helpdesk::Attachment).to receive(:name).and_return("https://sample.com/image.gif")
        expect(ServiceBot::ExperienceHandler::Slack::Approval::OpenOtherDetailsModal.new(params: payload(approval_id: current_approval.id)).call).to eq(expected_payload(params: { response_type: :expected_response_with_attachments, approval: current_approval }))
      end
    end

    context 'when both attachments and custom fields are present' do
      it 'returns attachments followed by custom fields in the other details modal' do
        @agent.make_current
        current_approval = create_helpdesk_ticket_approval_with_attachments_and_custom_fields
        allow_any_instance_of(Itil::Approval).to receive(:public_url).and_return("https://localhost.freshgenie.com/public/approvals/token?value=dummy")
        allow_any_instance_of(Helpdesk::Attachment).to receive(:expiring_url).and_return("https://sample.com/image.gif")
        allow_any_instance_of(Helpdesk::Attachment).to receive(:name).and_return("https://sample.com/image.gif")
        expect(ServiceBot::ExperienceHandler::Slack::Approval::OpenOtherDetailsModal.new(params: payload(approval_id: current_approval.id)).call).to eq(expected_payload(params: { response_type: :expected_response_with_attachments_and_custom_fields, approval: current_approval }))
      end
    end
  end
end
