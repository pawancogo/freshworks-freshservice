# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itil::ApprovalBlueprint, type: :blueprint do
  include TicketHelper
  include Itil::ApprovalHelper
  include Catalog::ItemHelper

  before do
    @account.make_current
    @agent.make_current
  end

  describe 'view :channel_detail' do
    before do
      allow_any_instance_of(ServiceBot::Slack::UserInfo).to receive(:call).and_return({})
    end

    def build_service_request_approval_for_channel_detail
      icon_url = 'https://assets.example.com/icon.png'
      allow_any_instance_of(Catalog::Item).to receive(:icon_url).and_return(icon_url)
      allow_any_instance_of(Itil::Approval).to receive(:public_url).and_return('https://example.com/public/approval')
      allow_any_instance_of(Itil::Approval).to receive(:generate_jwt_token).and_return('jwt-token')

      requester = add_new_user(@account, { active: true })
      ticket = create_ticket(ticket_type: 'Service Request', requester_id: requester.id, responder_id: @agent.id)
      approval = create_service_request_approval(approvable: ticket, member_id: @agent.id)
      category = create_service_category
      item = create_service_item(category.id, name: 'Design Software Kit')
      create_catalog_requested_item(ticket.id, item.id, 1)
      approval
    end

    it 'includes created_at as UTC and assigned_to as the member name (stripped)' do
      approval = build_service_request_approval_for_channel_detail
      allow(approval.member).to receive(:name).and_return('  Approver Name  ')

      data = described_class.render_as_hash(approval, view: :channel_detail)

      expect(data[:created_at]).to eq(approval.created_at.try(:utc))
      expect(data[:assigned_to]).to eq('Approver Name')
    end

    it 'renders assigned_to as nil when member is absent' do
      approval = build_service_request_approval_for_channel_detail
      allow(approval).to receive(:member).and_return(nil)

      data = described_class.render_as_hash(approval, view: :channel_detail)

      expect(data[:assigned_to]).to be_nil
    end

    it 'renders created_at as nil when created_at is nil' do
      approval = build_service_request_approval_for_channel_detail
      allow(approval).to receive(:created_at).and_return(nil)

      data = described_class.render_as_hash(approval, view: :channel_detail)

      expect(data[:created_at]).to be_nil
    end

    it 'renders created_at as nil when object does not respond_to :created_at' do
      approval = build_service_request_approval_for_channel_detail
      allow(approval).to receive(:respond_to?).and_call_original
      allow(approval).to receive(:respond_to?).with(:created_at).and_return(false)

      data = described_class.render_as_hash(approval, view: :channel_detail)

      expect(data[:created_at]).to be_nil
    end

    it 'renders assigned_to as nil when object does not respond_to :member' do
      approval = build_service_request_approval_for_channel_detail
      allow(approval).to receive(:respond_to?).and_call_original
      allow(approval).to receive(:respond_to?).with(:member).and_return(false)

      data = described_class.render_as_hash(approval, view: :channel_detail)

      expect(data[:assigned_to]).to be_nil
    end
  end
end
