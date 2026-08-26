# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Portal::Handlers::ApprovalsListHandler, type: :unit do
  include ActiveSupport::Testing::TimeHelpers

  subject(:handler) { described_class.new(params, template_params) }

  let(:params) do
    {
      responses: [{ message_id: 'resp-123', conversation_id: 'conv-42' }],
      message_id: 'msg-789',
      fallback_search_required: true
    }
  end

  let(:template_params) do
    {
      approvals: [
        create_approval_mock(id: 'app-1', title: 'Approval 1', status: 'pending'),
        create_approval_mock(id: 'app-2', title: 'Approval 2', status: 'pending')
      ]
    }
  end

  before do
    allow(I18n).to receive(:t).with('integrations.portal_template.all_approvals').and_return('View All Approvals')
    allow(I18n).to receive(:t).with('integrations.portal_template.approval_approve').and_return('Approve')
    allow(I18n).to receive(:t).with('integrations.portal_template.approval_reject').and_return('Reject')
    allow(ServiceBot::Portal::Builders::ApproveAction).to receive(:new).and_call_original
    allow(ServiceBot::Portal::Builders::RejectAction).to receive(:new).and_call_original
    allow(Account).to receive(:current).and_return(double(approvals_writes_to_service?: false, host: 'example.com'))
    allow(User).to receive(:current).and_return(nil) # Default to no current user
  end

  def create_approval_mock(id:, title:, status:)
    approvable = double(
      subject: "#{title} Subject",
      class: double(name: 'ApprovalType'),
      display_id: "DISP-#{id}",
      human_display_id: "HUMAN-#{id}"
    )
    double(
      id: id,
      approvable: approvable,
      delegatee_id: nil,
      public_url: "http://example.com/#{id}",
      auth_url: "http://auth.com/#{id}",
      approval_status_hash: status,
      created_at: Time.current
    )
  end

  describe '#initialize' do
    it 'initializes with params and template_params' do
      expect(handler.instance_variable_get(:@params)).to eq(params)
      expect(handler.instance_variable_get(:@template_params)).to eq(template_params)
      expect(handler.instance_variable_get(:@mime_type_override)).to be_nil
    end

    it 'accepts mime_type override' do
      handler_with_override = described_class.new(params, template_params, mime_type: 'text/html')
      expect(handler_with_override.instance_variable_get(:@mime_type_override)).to eq('text/html')
    end
  end

  describe '#content_type' do
    it 'returns "approvals"' do
      expect(handler.send(:content_type)).to eq('approvals')
    end
  end

  describe '#items' do
    let(:approve_action) { { id: 'approve_app-1', type: 'button', text: 'Approve', data: { item_id: 'app-1' } } }
    let(:reject_action) { { id: 'reject_app-1', type: 'button', text: 'Reject', data: { item_id: 'app-1' } } }

    before do
      allow(ServiceBot::Portal::Builders::ApproveAction).to receive(:new).with(params: params, item: kind_of(Hash)).and_return(double(build: approve_action))
      allow(ServiceBot::Portal::Builders::RejectAction).to receive(:new).with(params: params, item: kind_of(Hash)).and_return(double(build: reject_action))
    end

    it 'returns an array of items with actions' do
      items = handler.send(:items)
      expect(items).to be_an(Array)
      expect(items.size).to eq(2)

      first_item = items.first
      expect(first_item).to include(:id, :title, :approval_status)
      expect(first_item[:actions]).to be_an(Array)
      expect(first_item[:actions].size).to eq(2)
      expect(first_item[:actions]).to include(approve_action, reject_action)
    end

    it 'duplicates items to avoid modifying the original data' do
      original_items = template_params[:approvals]
      items = handler.send(:items)
      expect(items.object_id).not_to eq(original_items.object_id)
      expect(items.first.object_id).not_to eq(original_items.first.object_id)
    end
  end

  describe '#items_payload' do
    it 'renders approvals as hash using ApprovalBlueprint' do
      expect(::Itil::ApprovalBlueprint).to receive(:render_as_hash).with(template_params[:approvals], view: :va_portal_approval_card).and_call_original
      result = handler.send(:items_payload)
      expect(result).to be_an(Array)
      expect(result.size).to eq(2)
      expect(result.first).to include(:id, :title, :type, :display_id, :human_display_id, :approval_url, :approval_status, :created_on)
    end

    it 'handles empty approvals array' do
      allow(::Itil::ApprovalBlueprint).to receive(:render_as_hash).with([], view: :va_portal_approval_card).and_call_original
      handler = described_class.new(params, { approvals: [] })
      expect(handler.send(:items_payload)).to eq([])
    end

    context 'with different approval_url conditions' do
      let(:approval) { create_approval_mock(id: 'app-1', title: 'Approval 1', status: 'pending') }

      it 'uses auth_url when ApprovalModuleMapping and no day pass restriction' do
        allow(approval.approvable).to receive(:is_a?).with(ApprovalModuleMapping).and_return(true)
        allow(User).to receive(:current).and_return(double(check_pass_granted_or_available: true))
        allow(::Itil::ApprovalBlueprint).to receive(:render_as_hash).with([approval], view: :va_portal_approval_card).and_call_original
        result = ::Itil::ApprovalBlueprint.render_as_hash([approval], view: :va_portal_approval_card)
        expect(result.first[:approval_url]).to eq('http://auth.com/app-1')
      end

      it 'uses public_url when approvals_writes_to_service? is true' do
        allow(Account).to receive(:current).and_return(double(approvals_writes_to_service?: true, host: 'example.com'))
        allow(::Itil::ApprovalBlueprint).to receive(:render_as_hash).with([approval], view: :va_portal_approval_card).and_call_original
        result = ::Itil::ApprovalBlueprint.render_as_hash([approval], view: :va_portal_approval_card)
        expect(result.first[:approval_url]).to eq('http://example.com/app-1')
      end

      it 'uses delegatee public_url when delegatee_id matches current user' do
        allow(approval).to receive(:delegatee_id).and_return(123)
        allow(User).to receive(:current).and_return(double(id: 123))
        allow(Account).to receive(:current).and_return(double(approvals_writes_to_service?: false, host: 'example.com'))
        allow(::Itil::ApprovalBlueprint).to receive(:render_as_hash).with([approval], view: :va_portal_approval_card).and_call_original
        result = ::Itil::ApprovalBlueprint.render_as_hash([approval], view: :va_portal_approval_card)
        expect(result.first[:approval_url]).to eq('http://example.com/app-1')
      end
    end
  end

  describe '#build_actions_for_item' do
    let(:item_data) { { id: 'app-1', title: 'Approval 1', status: 'pending' } }
    let(:approve_action) { { id: 'approve_app-1', type: 'button', text: 'Approve', data: { item_id: 'app-1' } } }
    let(:reject_action) { { id: 'reject_app-1', type: 'button', text: 'Reject', data: { item_id: 'app-1' } } }

    before do
      allow(ServiceBot::Portal::Builders::ApproveAction).to receive(:new).with(params: params, item: item_data).and_return(double(build: approve_action))
      allow(ServiceBot::Portal::Builders::RejectAction).to receive(:new).with(params: params, item: item_data).and_return(double(build: reject_action))
    end

    it 'builds an array of approve and reject actions' do
      actions = handler.send(:build_actions_for_item, item_data)
      expect(actions).to be_an(Array)
      expect(actions.size).to eq(2)
      expect(actions).to include(approve_action, reject_action)
    end
  end

  describe '#action_array' do
    it 'returns an array with a single base action' do
      actions = handler.send(:action_array)
      expect(actions).to be_an(Array)
      expect(actions.size).to eq(1)

      base_action = actions.first
      expect(base_action).to eq({
        id: 'FS_SERVICE_BOT_SUPPORT_PORTAL_ALL_APPROVALS',
        type: 'button',
        text: 'View All Approvals',
        data: {}
      })
    end
  end

  describe '#build_base_action' do
    it 'builds a base action with translated text' do
      action = handler.send(:build_base_action)
      expect(action).to eq({
        id: 'FS_SERVICE_BOT_SUPPORT_PORTAL_ALL_APPROVALS',
        type: 'button',
        text: 'View All Approvals',
        data: {}
      })
    end
  end

  describe '#build_payload' do
    let(:approve_action) { { id: 'approve_app-1', type: 'button', text: 'Approve', data: { item_id: 'app-1' } } }
    let(:reject_action) { { id: 'reject_app-1', type: 'button', text: 'Reject', data: { item_id: 'app-1' } } }
    let(:items) do
      [
        {
          id: 'app-1',
          title: 'Approval 1 Subject',
          type: 'ApprovalType',
          display_id: 'DISP-app-1',
          human_display_id: 'HUMAN-app-1',
          approval_url: 'http://example.com/app-1',
          approval_status: 'pending',
          created_on: Time.current,
          actions: [
            {
              id: 'FS_SERVICE_BOT_SUPPORT_PORTAL_APPROVAL_APPROVE',
              text: 'Approve',
              type: 'button',
              data: { conversation_id: nil, parent_identifier: 'app-1', id: 'app-1', title: 'Approval 1 Subject' }
            },
            {
              id: 'FS_SERVICE_BOT_SUPPORT_PORTAL_APPROVAL_REJECT',
              text: 'Reject',
              type: 'button',
              data: { conversation_id: nil, parent_identifier: 'app-1', id: 'app-1', title: 'Approval 1 Subject' }
            }
          ]
        },
        {
          id: 'app-2',
          title: 'Approval 2 Subject',
          type: 'ApprovalType',
          display_id: 'DISP-app-2',
          human_display_id: 'HUMAN-app-2',
          approval_url: 'http://example.com/app-2',
          approval_status: 'pending',
          created_on: Time.current,
          actions: [
            {
              id: 'FS_SERVICE_BOT_SUPPORT_PORTAL_APPROVAL_APPROVE',
              text: 'Approve',
              type: 'button',
              data: { conversation_id: nil, parent_identifier: 'app-2', id: 'app-2', title: 'Approval 2 Subject' }
            },
            {
              id: 'FS_SERVICE_BOT_SUPPORT_PORTAL_APPROVAL_REJECT',
              text: 'Reject',
              type: 'button',
              data: { conversation_id: nil, parent_identifier: 'app-2', id: 'app-2', title: 'Approval 2 Subject' }
            }
          ]
        }
      ]
    end

    it 'builds a payload with approvals content' do
      travel_to Time.zone.parse('2026-04-24 20:40:59 +0530') do
        payload = handler.build_payload
        expected_content = {
          summary_text: nil,
          type: 'approvals',
          items: items
        }.to_json
        expect(payload).to include(
          mime_type: 'text/md',
          message_id: 'resp-123',
          content: expected_content,
          metadata: {
            trace_id: 'msg-789',
            conversation_id: 'conv-42',
            sources: [],
            fallback_search: true,
            feedback: { enabled: false },
            actions: [{ id: 'FS_SERVICE_BOT_SUPPORT_PORTAL_ALL_APPROVALS', type: 'button', text: 'View All Approvals', data: {} }]
          }
        )
      end
    end
  end
end
