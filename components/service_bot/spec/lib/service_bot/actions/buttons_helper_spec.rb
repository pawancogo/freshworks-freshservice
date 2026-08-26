# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Actions::ButtonsHelper, type: :unit do
  include TicketHelper
  include Itil::ApprovalHelper
  include Itil::ChangeHelper
  include RolesHelper

  before_all do
    @requester = add_new_user(@account, { active: true })
    manage_user_role = create_role(name: Faker::Name.name, privilege_list: %w(manage_tickets reply_ticket view_admin create_changes edit_changes))
    @agent = add_test_agent(@account, role: manage_user_role.id)
    @account.main_portal_from_cache.make_current
  end

  let(:ticket) { create_ticket(ticket_type: 'Service Request', requester_id: @requester.id, responder_id: @agent.id) }
  let(:approval) { create_service_request_approval(approvable: ticket, member_id: @agent.id) }

  describe '#construct_buttons_list' do
    before { @agent.make_current }

    it 'returns buttons for the given list by calling each _button method' do
      helper = described_class.new(params: { ticket: ticket })
      result = helper.construct_buttons_list(%w[report_incident search_solutions])
      expect(result.size).to eq(2)
      expect(result.map { |b| b[:action_id] }).to contain_exactly(
        'FS_SERVICE_BOT_GCHAT_STATIC_ACTION_REPORT_INCIDENT',
        'FS_SERVICE_BOT_GCHAT_STATIC_ACTION_SEARCH_SOLUTIONS'
      )
    end

    it 'excludes nil buttons from the result' do
      helper = described_class.new(params: { ticket: nil })
      result = helper.construct_buttons_list(%w[survey_response report_incident])
      expect(result.size).to eq(1)
      expect(result.first[:action_id]).to eq('FS_SERVICE_BOT_GCHAT_STATIC_ACTION_REPORT_INCIDENT')
    end
  end

  describe '#report_incident_button' do
    it 'returns the gchat report incident button hash' do
      helper = described_class.new(params: {})
      result = helper.send(:report_incident_button)
      expect(result).to eq({
        action_id: 'FS_SERVICE_BOT_GCHAT_STATIC_ACTION_REPORT_INCIDENT',
        title: 'report_incident',
        value: { action: 'report_incident' }
      })
    end
  end

  describe '#search_solutions_button' do
    it 'returns the gchat search solutions button hash' do
      helper = described_class.new(params: {})
      result = helper.send(:search_solutions_button)
      expect(result).to eq({
        action_id: 'FS_SERVICE_BOT_GCHAT_STATIC_ACTION_SEARCH_SOLUTIONS',
        title: 'search_solutions',
        value: { action: 'search_solutions' }
      })
    end
  end

  describe '#survey_response_button' do
    context 'when ticket is present' do
      it 'returns the gchat survey response button with payload_value' do
        helper = described_class.new(params: { ticket: ticket })
        result = helper.send(:survey_response_button)
        expect(result[:action_id]).to eq('FS_SERVICE_BOT_GCHAT_SURVEY_RESPONSE')
        expect(result[:title]).to eq('survey_response')
        expect(result[:value][:ticket_id]).to eq(ticket.display_id)
      end
    end

    context 'when ticket is nil' do
      it 'returns nil' do
        helper = described_class.new(params: { ticket: nil })
        expect(helper.send(:survey_response_button)).to be_nil
      end
    end
  end

  describe '#conversation_reply_button' do
    before { @agent.make_current }

    context 'when user has reply access' do
      it 'returns the reply button' do
        helper = described_class.new(params: { ticket: ticket })
        allow(helper).to receive(:reply_access?).and_return(true)
        result = helper.send(:conversation_reply_button)
        expect(result[:action_id]).to eq('FS_SERVICE_BOT_OPEN_REPLY_MODAL_IN_DM')
        expect(result[:title]).to eq('conversation_reply')
      end
    end

    context 'when user has private note access but not reply access' do
      it 'returns the reply button' do
        helper = described_class.new(params: { ticket: ticket })
        allow(helper).to receive(:reply_access?).and_return(false)
        allow(helper).to receive(:private_note_access?).and_return(true)
        result = helper.send(:conversation_reply_button)
        expect(result[:action_id]).to eq('FS_SERVICE_BOT_OPEN_REPLY_MODAL_IN_DM')
      end
    end

    context 'when user has no reply or private note access' do
      it 'returns nil' do
        helper = described_class.new(params: { ticket: ticket })
        allow(helper).to receive(:reply_access?).and_return(false)
        allow(helper).to receive(:private_note_access?).and_return(false)
        expect(helper.send(:conversation_reply_button)).to be_nil
      end
    end
  end

  describe '#approve_button' do
    before { @agent.make_current }

    context 'when approval is in requested state' do
      it 'returns approve button with primary style' do
        helper = described_class.new(params: { ticket: ticket, approval: approval })
        result = helper.send(:approve_button)
        expect(result[:action_id]).to eq('FS_SERVICE_BOT_SLACK_OPEN_APPROVE_MODAL_IN_DM')
        expect(result[:style]).to eq('primary')
      end
    end

    context 'when approval is already completed' do
      let(:completed_approval) { create_service_request_approval(approvable: ticket, member_id: @agent.id, status: 2) }

      it 'returns nil' do
        helper = described_class.new(params: { ticket: ticket, approval: completed_approval })
        expect(helper.send(:approve_button)).to be_nil
      end
    end
  end

  describe '#reject_button' do
    before { @agent.make_current }

    context 'when approval is in requested state' do
      it 'returns reject button with danger style' do
        helper = described_class.new(params: { ticket: ticket, approval: approval })
        result = helper.send(:reject_button)
        expect(result[:action_id]).to eq('FS_SERVICE_BOT_SLACK_OPEN_REJECT_MODAL_IN_DM')
        expect(result[:style]).to eq('danger')
      end
    end

    context 'when approval is already completed' do
      let(:completed_approval) { create_service_request_approval(approvable: ticket, member_id: @agent.id, status: 2) }

      it 'returns nil' do
        helper = described_class.new(params: { ticket: ticket, approval: completed_approval })
        expect(helper.send(:reject_button)).to be_nil
      end
    end
  end

  describe '#ticket_approval_status_button' do
    before { @agent.make_current }

    context 'when agent and approval status is present and not cancelled' do
      it 'returns the approval status button' do
        allow(ticket).to receive(:approval_status).and_return(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        helper = described_class.new(params: { ticket: ticket })
        result = helper.send(:ticket_approval_status_button)
        expect(result[:action_id]).to eq('FS_SERVICE_BOT_SLACK_OPEN_APPROVAL_STATUS_MODAL_IN_DM')
      end
    end

    context 'when approval status is not_requested' do
      it 'returns nil' do
        allow(ticket).to receive(:approval_status).and_return(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:not_requested])
        helper = described_class.new(params: { ticket: ticket })
        expect(helper.send(:ticket_approval_status_button)).to be_nil
      end
    end
  end

  describe '#update_properties_button' do
    before { @agent.make_current }

    context 'when user has edit_ticket_properties privilege' do
      it 'returns the update properties button' do
        helper = described_class.new(params: { ticket: ticket })
        allow(User.current).to receive(:privilege?).and_call_original
        allow(User.current).to receive(:privilege?).with(:edit_ticket_properties).and_return(true)
        result = helper.send(:update_properties_button)
        expect(result[:action_id]).to eq('FS_SERVICE_BOT_SLACK_OPEN_UPDATE_TICKET_MODAL_IN_DM')
      end
    end

    context 'when user lacks edit_ticket_properties privilege' do
      it 'returns nil' do
        helper = described_class.new(params: { ticket: ticket })
        allow(User.current).to receive(:privilege?).and_call_original
        allow(User.current).to receive(:privilege?).with(:edit_ticket_properties).and_return(false)
        expect(helper.send(:update_properties_button)).to be_nil
      end
    end
  end

  describe '#conversation_change_reply_button' do
    before { @agent.make_current }

    context 'when agent has change access' do
      let(:change) { create_change(requester_id: @requester.id) }

      it 'returns the change reply button' do
        helper = described_class.new(params: { ticket: change })
        allow(helper).to receive(:agent_change_access?).with(change).and_return(true)
        result = helper.send(:conversation_change_reply_button)
        expect(result[:action_id]).to eq('FS_SERVICE_BOT_SLACK_OPEN_CHANGE_REPLY_MODAL_IN_DM')
      end
    end

    context 'when user is the change requester' do
      let(:change) { create_change(requester_id: @requester.id) }

      it 'returns the change reply button' do
        @requester.make_current
        helper = described_class.new(params: { ticket: change })
        result = helper.send(:conversation_change_reply_button)
        expect(result[:action_id]).to eq('FS_SERVICE_BOT_SLACK_OPEN_CHANGE_REPLY_MODAL_IN_DM')
      end
    end

    context 'when user has no change access' do
      let(:change) { create_change(requester_id: @requester.id) }

      it 'returns nil' do
        helper = described_class.new(params: { ticket: change })
        allow(helper).to receive(:agent_change_access?).with(change).and_return(false)
        allow(helper).to receive(:requester_change_access?).with(change).and_return(false)
        expect(helper.send(:conversation_change_reply_button)).to be_nil
      end
    end
  end

  describe '#payload_value' do
    before { @agent.make_current }

    context 'with ticket only' do
      it 'returns hash with ticket_id' do
        helper = described_class.new(params: { ticket: ticket })
        result = helper.send(:payload_value)
        expect(result[:ticket_id]).to eq(ticket.display_id)
        expect(result).not_to have_key(:approval_id)
        expect(result).not_to have_key(:is_home_tab)
        expect(result).not_to have_key(:page)
      end
    end

    context 'with ticket and approval' do
      it 'includes approval_id and approvable_type' do
        helper = described_class.new(params: { ticket: ticket, approval: approval })
        result = helper.send(:payload_value)
        expect(result[:ticket_id]).to eq(ticket.display_id)
        expect(result[:approval_id]).to eq(approval.id)
        expect(result[:approvable_type]).to eq('Helpdesk::Ticket')
      end
    end

    context 'with is_home_tab and page' do
      it 'includes is_home_tab and page' do
        helper = described_class.new(params: { ticket: ticket, is_home_tab: true, page: 2 })
        result = helper.send(:payload_value)
        expect(result[:is_home_tab]).to be true
        expect(result[:page]).to eq(2)
      end
    end
  end

  describe '#other_details_button' do
    before { @agent.make_current }

    context 'when approval has custom fields or attachments' do
      it 'returns the other details button' do
        helper = described_class.new(params: { ticket: ticket, approval: approval })
        allow(helper).to receive(:show_other_details?).and_return(true)
        result = helper.send(:other_details_button)
        expect(result[:action_id]).to eq('FS_SERVICE_BOT_SLACK_APPROVAL_OPEN_OTHER_DETAILS_MODAL')
      end
    end

    context 'when approval has no custom fields or attachments' do
      it 'returns nil' do
        helper = described_class.new(params: { ticket: ticket, approval: approval })
        allow(helper).to receive(:show_other_details?).and_return(false)
        expect(helper.send(:other_details_button)).to be_nil
      end
    end
  end

  describe '#requested_items_button' do
    before { @agent.make_current }

    context 'when ticket is a service request with requested items' do
      it 'returns the requested items button' do
        helper = described_class.new(params: { ticket: ticket })
        allow(helper).to receive(:show_requested_items?).and_return(true)
        result = helper.send(:requested_items_button)
        expect(result[:action_id]).to eq('FS_SERVICE_BOT_SLACK_OPEN_REQUESTED_ITEMS_MODAL')
        expect(result[:title]).to eq('sr_requested_items')
      end
    end

    context 'when ticket has no requested items' do
      it 'returns nil' do
        helper = described_class.new(params: { ticket: ticket })
        allow(helper).to receive(:show_requested_items?).and_return(false)
        expect(helper.send(:requested_items_button)).to be_nil
      end
    end
  end

  describe '#approval_requested_items_button' do
    before { @agent.make_current }

    context 'when ticket has requested catalog items' do
      it 'returns the button with item count' do
        helper = described_class.new(params: { ticket: ticket })
        allow(helper).to receive(:show_requested_items?).and_return(true)
        allow(ticket).to receive_message_chain(:requested_catalog_items, :size).and_return(3)
        result = helper.send(:approval_requested_items_button)
        expect(result[:action_id]).to eq('FS_SERVICE_BOT_SLACK_OPEN_REQUESTED_ITEMS_MODAL')
        expect(result[:title]).to eq('sr_requested_items_with_count')
        expect(result[:count]).to eq(3)
      end
    end

    context 'when ticket has no requested items' do
      it 'returns nil' do
        helper = described_class.new(params: { ticket: ticket })
        allow(helper).to receive(:show_requested_items?).and_return(false)
        expect(helper.send(:approval_requested_items_button)).to be_nil
      end
    end
  end
end
