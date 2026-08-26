# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::ExperienceHandler::Gchat::Approval::ApprovalModalOpen, type: :unit do
  before { @account.make_current }

  let(:approval_id) { 62_995 }
  let(:message_approval_ids) { [62_995] }
  let(:value_json) { { approval_id: approval_id, message_approval_ids: message_approval_ids }.to_json }

  let(:params) do
    {
      'action_block' => {
        'action_id' => 'FS_SERVICE_BOT_GCHAT_OPEN_APPROVE_MODAL_IN_DM',
        'payload' => {
          'actionMethodName' => 'FS_SERVICE_BOT_GCHAT_OPEN_APPROVE_MODAL_IN_DM',
          'action' => {
            'parameters' => [{ 'key' => 'value', 'value' => value_json }]
          }
        }
      }
    }.with_indifferent_access
  end

  subject(:handler) { described_class.new(params: params) }

  let(:requested_status) { Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested] }
  let(:approved_status) { Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved] }
  let(:peer_responded) { Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded] }

  def stub_approval(status:, id: approval_id, archived: false, nth_status: nil)
    approvable = double('Approvable')
    approval = instance_double(
      Itil::Approval,
      id: id,
      approval_status: status,
      approvable_type: archived ? TicketConstants::ARCHIVED_TICKET_MODEL : 'Helpdesk::Ticket',
      approvable: approvable,
      level_id: 1
    )
    if nth_status
      allow(approval).to receive(:get_nth_level_approval_status)
        .with(approvable, 1).and_return(nth_status)
    end
    allow(handler).to receive(:approval).and_return(approval)
    approval
  end

  # Handler returns the GChat-shaped envelope itself (channel wrapping lives in
  # the handler, not the controller). UPDATE_MESSAGE responses come back as a
  # +type: 'VIEW_UPDATE'+ with the inner actionResponse stripped; DIALOG
  # responses stay nested under +view+.
  describe '#call' do
    context 'when approval cannot be resolved' do
      it 'returns a VIEW_UPDATE envelope with no cards' do
        allow(handler).to receive(:approval).and_return(nil)
        expect(handler.call).to eq(type: 'VIEW_UPDATE', view: { cardsV2: [] })
      end
    end

    context 'when the approval is on an archived ticket' do
      it 'returns a not-allowed VIEW_UPDATE response' do
        allow(Account.current).to receive(:ticket_archival?).and_return(true)
        stub_approval(status: requested_status, archived: true)
        expect(handler.call).to eq(type: 'VIEW_UPDATE', view: { cardsV2: [] })
      end
    end

    context 'when the approval status is one of approved/rejected/cancelled' do
      it 'returns an invalid VIEW_UPDATE response for approved' do
        allow(Account.current).to receive(:ticket_archival?).and_return(false)
        stub_approval(status: approved_status)
        expect(handler.call).to eq(type: 'VIEW_UPDATE', view: { cardsV2: [] })
      end
    end

    context 'when the approval is in requested state' do
      before do
        allow(Account.current).to receive(:ticket_archival?).and_return(false)
        stub_approval(status: requested_status)
      end

      it 'returns a DIALOG envelope nested under +view+ with a Remark section' do
        result = handler.call
        expect(result).not_to have_key(:type)
        expect(result.dig(:view, :actionResponse, :type)).to eq('DIALOG')
        sections = result.dig(:view, :actionResponse, :dialogAction, :dialog, :body, :sections)
        expect(sections.size).to eq(1)
        expect(sections.first[:header]).to eq('Remark')
      end

      it 'renders a textInput widget using the remark_placeholder as label (no hintText)' do
        widgets = handler.call.dig(:view, :actionResponse, :dialogAction, :dialog, :body, :sections, 0, :widgets)
        text_input = widgets.find { |w| w[:textInput] }[:textInput]
        expect(text_input).to include(
          name: 'approval_remark',
          type: 'MULTIPLE_LINE',
          label: I18n.t('integrations.slack_template.remark_placeholder')
        )
        expect(text_input).not_to have_key(:hintText)
      end

      it 'renders cancel as BORDERLESS and approve as FILLED with blue color' do
        widgets = handler.call.dig(:view, :actionResponse, :dialogAction, :dialog, :body, :sections, 0, :widgets)
        buttons = widgets.find { |w| w[:buttonList] }.dig(:buttonList, :buttons)

        cancel, approve = buttons
        expect(cancel).to include(type: 'BORDERLESS')
        expect(cancel.dig(:onClick, :action, :function)).to eq('CANCEL_DIALOG')

        expect(approve).to include(type: 'FILLED')
        expect(approve[:color]).to eq(red: 0.2, green: 0.47, blue: 0.95)
        expect(approve.dig(:onClick, :action, :function)).to eq('FS_SERVICE_BOT_GCHAT_APPROVAL_APPROVE_IN_DM')
      end

      it 'serialises approval_id + message_approval_ids into the approve button parameters' do
        widgets = handler.call.dig(:view, :actionResponse, :dialogAction, :dialog, :body, :sections, 0, :widgets)
        approve = widgets.find { |w| w[:buttonList] }.dig(:buttonList, :buttons)[1]
        raw = approve.dig(:onClick, :action, :parameters).first[:value]
        expect(JSON.parse(raw)).to eq('approval_id' => approval_id, 'message_approval_ids' => message_approval_ids)
      end

      it 'falls back to [approval.id] when preserved_context has no message_approval_ids' do
        stubbed_approval = stub_approval(status: requested_status, id: 777)
        allow(handler).to receive(:preserved_context).and_return({})
        widgets = handler.call.dig(:view, :actionResponse, :dialogAction, :dialog, :body, :sections, 0, :widgets)
        approve = widgets.find { |w| w[:buttonList] }.dig(:buttonList, :buttons)[1]
        raw = approve.dig(:onClick, :action, :parameters).first[:value]
        expect(JSON.parse(raw)).to eq(
          'approval_id' => stubbed_approval.id,
          'message_approval_ids' => [stubbed_approval.id]
        )
      end
    end

    context 'when the approval has peer_responded status' do
      it 'uses the nth-level status for validity check' do
        allow(Account.current).to receive(:ticket_archival?).and_return(false)
        stub_approval(status: peer_responded, nth_status: approved_status)
        expect(handler.call[:type]).to eq('VIEW_UPDATE')
      end

      it 'opens the dialog when nth-level resolves back to requested' do
        allow(Account.current).to receive(:ticket_archival?).and_return(false)
        stub_approval(status: peer_responded, nth_status: requested_status)
        expect(handler.call.dig(:view, :actionResponse, :type)).to eq('DIALOG')
      end
    end
  end
end
