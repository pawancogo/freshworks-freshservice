# frozen_string_literal: true

require 'spec_helper'
require_relative './approval_helpdesk_ticket_helper.rb'
require_relative './other_details_response_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Msteams::Approval::OpenOtherDetailsModal do
  include ApprovalHelpdeskTicketHelper
  include OtherDetailsResponseHelper

  before do
    # Freshconnect proxy sometimes returns `body` as a JSON String; UserInfo assumes a Hash.
    allow_any_instance_of(ServiceBot::Actions::ChannelUser).to receive(:call).and_return({})
  end

  describe '#call' do
    context 'when number of custom fields is less than MAX_MSTEAMS_OTHER_DETAILS' do
      it 'returns other details modal' do
        @agent.make_current
        allow_any_instance_of(Itil::Approval).to receive(:public_url).and_return("https://localhost.freshgenie.com/public/approvals/token?value=dummy")
        item = create_service_item_with_all_customfields
        approval = create_approval_helpdesk_ticket_with_custom_fields(item)
        expect(ServiceBot::ExperienceHandler::Msteams::Approval::OpenOtherDetailsModal.new(params: payload(approval: approval)).call).to eq(expected_payload(params: {approval: approval, item: item, response_type: :expected_response_with_all_custom_fields}))
      end
    end

    context 'when number of custom fields is more than MAX_MSTEAMS_OTHER_DETAILS' do
      it 'returns paginated response with Next button' do
        @agent.make_current
        approval = create_approval_with_custom_fields
        allow_any_instance_of(Itil::Approval).to receive(:public_url).and_return("https://localhost.freshgenie.com/public/approvals/token?value=dummy")
        stub_const("ServiceBot::MAX_MSTEAMS_OTHER_DETAILS", 2)
        expect(ServiceBot::ExperienceHandler::Msteams::Approval::OpenOtherDetailsModal.new(params: payload(approval: approval)).call).to eq(expected_payload(params: { response_type: :expected_response_with_pagination, approval: approval }))
      end
    end

    context 'when only attachments are present' do
      it 'returns attachments in the other details modal' do
        @agent.make_current
        item = create_service_item_with_attachment
        approval = create_approval_helpdesk_ticket_with_attachments(item)
        allow_any_instance_of(Itil::Approval).to receive(:public_url).and_return("https://localhost.freshgenie.com/public/approvals/token?value=dummy")
        allow_any_instance_of(Helpdesk::Attachment).to receive(:expiring_url).and_return("https://sample.com/image.gif")
        allow_any_instance_of(Helpdesk::Attachment).to receive(:name).and_return("image.gif")
        expect(ServiceBot::ExperienceHandler::Msteams::Approval::OpenOtherDetailsModal.new(params: payload(approval: approval)).call).to eq(expected_payload(params: {approval: approval, response_type: :expected_response_with_attachments}))
      end
    end

    context 'when both attachments and custom fields are present' do
      it 'returns attachments followed by custom fields in the other details modal' do
        @agent.make_current
        approval = create_approval_helpdesk_ticket_with_attachments_and_custom_fields
        allow_any_instance_of(Itil::Approval).to receive(:public_url).and_return("https://localhost.freshgenie.com/public/approvals/token?value=dummy")
        allow_any_instance_of(Helpdesk::Attachment).to receive(:expiring_url).and_return("https://sample.com/image.gif")
        allow_any_instance_of(Helpdesk::Attachment).to receive(:name).and_return("https://sample.com/image.gif")
        expect(ServiceBot::ExperienceHandler::Msteams::Approval::OpenOtherDetailsModal.new(params: payload(approval: approval)).call).to eq(expected_payload(params: { response_type: :expected_response_with_attachments_and_custom_fields, approval: approval }))
      end
    end
  end
end
