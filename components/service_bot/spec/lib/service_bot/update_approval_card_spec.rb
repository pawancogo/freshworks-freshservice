# frozen_string_literal: true

require 'spec_helper'
require_relative './update_approval_card_helper'
RSpec.describe ServiceBot::UpdateApprovalCard do
  include TicketHelper
  include UpdateApprovalCardHelper
  include Itil::ApprovalHelper
  include Catalog::ItemHelper

  before do
    @agent.make_current
  end
  context 'Update approval card' do
    it 'post message to channel for approval ' do
      requester = add_new_user(@account, { active: true })
      responder = add_agent(@account, {role_ids: [Role.find_by(name: 'IT Agent').id], active: true})
      icon_url = 'https://assets1.freshpo.com/assets/cdn-ignored/sprites/service-catalog/services-default-acf61fdd9817cb731e8c2c5c7ebe6927e51be5f1a2b1f8a0182adabd98a28a60.png'
      allow_any_instance_of(Catalog::Item).to receive(:icon_url).and_return(icon_url)
      allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
      allow_any_instance_of(VirtualAgent::App::Msteams).to receive(:channel_id).and_return(1234)
      allow_any_instance_of(Itil::Approval).to receive(:public_url).and_return("https://localhost.freshgenie.com/public/approvals/token?value=dummy")
      ticket = create_ticket(ticket_type: 'Service Request', requester_id: requester.id, responder_id: responder.id  )
      requested_approval = create_service_request_approval(approvable: ticket, member_id: @agent.id)
      category = create_service_category
      item = create_service_item( category.id, name: "Design Software Kit")
      create_catalog_requested_item(ticket.id, item.id, 1)
      update_approval_card = ServiceBot::UpdateApprovalCard.new(approval: requested_approval, reply_to_id: 1234)
      payload = update_approval_card.send(:approval_card_payload)
      expect_any_instance_of(ServiceBot::Actions::V1::PostMessage).to receive(:call).once
      update_approval_card.call
      approval_values = payload.dig(:override, :MS_TEAMS, :values)
      expect(approval_values).to eq(expected_values(ticket, requester, requested_approval, icon_url))
    end
  end

  context 'approval type is peer responded' do
    it 'approval status should be peer responded ' do
      requester = add_new_user(@account, { active: true })
      responder = add_agent(@account, {role_ids: [Role.find_by(name: 'IT Agent').id], active: true})
      allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
      allow_any_instance_of(VirtualAgent::App::Msteams).to receive(:channel_id).and_return(1234)
      ticket = create_ticket(ticket_type: 'Service Request', requester_id: requester.id, responder_id: responder.id  )
      requested_approval = create_service_request_approval(approvable: ticket, member_id: @agent.id , status:5)
      category = create_service_category
      item = create_service_item( category.id, name: "Design Software Kit")
      create_catalog_requested_item(ticket.id, item.id, 1)
      update_approval_card = ServiceBot::UpdateApprovalCard.new(approval: requested_approval, reply_to_id: 1234)
      payload = update_approval_card.send(:approval_card_payload)
      expect_any_instance_of(ServiceBot::Actions::V1::PostMessage).to receive(:call).once
      update_approval_card.call
      approval_values = payload.dig(:override, :MS_TEAMS, :values)
      expect(approval_values[:approval][:approval_status]).to eq(:peer_responded)
    end
  end

  def proxy_obj
    Faraday::Response.new(status: 200, body: {})
  end
end
