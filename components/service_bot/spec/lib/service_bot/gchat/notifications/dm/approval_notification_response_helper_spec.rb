# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Gchat::Notifications::Dm::ApprovalNotificationResponseHelper, type: :unit do
  include TicketHelper
  include Itil::ApprovalHelper
  include Itil::ChangeHelper

  let(:requester) { add_new_user(@account, { active: true }) }
  let(:agent) { @agent }
  let(:ticket) { create_ticket(ticket_type: 'Service Request', requester_id: requester.id, responder_id: agent.id) }
  let(:sr_approval) { create_service_request_approval(approvable: ticket, member_id: agent.id) }
  let(:params) { { object_id: sr_approval.id, options: { approver_id: agent.id } } }
  let(:notifier) { ServiceBot::Gchat::Notifications::Dm::ApprovalNotification.new(params: params) }

  before do
    @account.make_current
    agent.make_current
    allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(false)
    allow_any_instance_of(Itil::Approval).to receive(:public_url).and_return('https://example.com/approval')
    allow_any_instance_of(Itil::Approval).to receive(:generate_jwt_token).and_return('jwt-token')
    allow_any_instance_of(ServiceBot::Actions::ButtonsHelper).to receive(:construct_buttons_list).and_return([])
  end

  describe '#user_handles' do
    context 'when channel_user_info returns a handle for the approval requester' do
      before do
        allow_any_instance_of(ServiceBot::Gchat::UserInfo).to receive(:call).and_return({ user_handle: '<users/abc>' })
      end

      it 'sets approval_requested_by_email_handler to the channel handle' do
        result = notifier.send(:user_handles)
        expect(result[:approval_requested_by_email_handler]).to eq('<users/abc>')
      end
    end

    context 'when channel_user_info returns nil for the approval requester' do
      before do
        allow_any_instance_of(ServiceBot::Gchat::UserInfo).to receive(:call).and_return({})
      end

      it 'falls back to approval_info[:approval_requested_by]' do
        result = notifier.send(:user_handles)
        expect(result[:approval_requested_by_email_handler]).to eq(notifier.send(:approval_info)[:approval_requested_by])
      end
    end

    context 'when approvable is a Helpdesk::Ticket' do
      before do
        allow_any_instance_of(ServiceBot::Gchat::UserInfo).to receive(:call).and_return({ user_handle: '<users/xyz>' })
      end

      it 'sets requested_for_handler via requested_handle_for_ticket' do
        result = notifier.send(:user_handles)
        expect(result[:requested_for_handler]).to eq('<users/xyz>')
      end
    end

    context 'when approvable is an Itil::Change' do
      let(:change) { create_change(requester_id: requester.id) }
      let(:change_approval) { create_approval(approvable: change, member_id: agent.id) }
      let(:params) { { object_id: change_approval.id, options: { approver_id: agent.id } } }

      before do
        allow_any_instance_of(ServiceBot::Gchat::UserInfo).to receive(:call).and_return({ user_handle: '<users/chg>' })
      end

      it 'sets requested_for_handler via requested_handle_for_change' do
        result = notifier.send(:user_handles)
        expect(result[:requested_for_handler]).to eq('<users/chg>')
      end
    end
  end

  describe '#channel_user_info' do
    it 'delegates to ServiceBot::Gchat::UserInfo and returns user_handle' do
      user_info_instance = instance_double(ServiceBot::Gchat::UserInfo, call: { user_handle: '<users/999>' })
      expect(ServiceBot::Gchat::UserInfo).to receive(:new).with(params: { user_email: 'test@example.com' }).and_return(user_info_instance)

      result = notifier.send(:channel_user_info, email: 'test@example.com')
      expect(result).to eq('<users/999>')
    end

    it 'returns nil when UserInfo returns an empty hash' do
      user_info_instance = instance_double(ServiceBot::Gchat::UserInfo, call: {})
      allow(ServiceBot::Gchat::UserInfo).to receive(:new).and_return(user_info_instance)

      result = notifier.send(:channel_user_info, email: 'unknown@example.com')
      expect(result).to be_nil
    end
  end

  describe '#ticket_planned_dates' do
    context 'when approvable is a Helpdesk::Ticket' do
      it 'returns nil' do
        expect(notifier.send(:ticket_planned_dates)).to be_nil
      end
    end

    context 'when approvable is an Itil::Change with planned dates' do
      let(:planned_start) { DateTime.now.utc }
      let(:planned_end) { DateTime.now.utc + 2.days }
      let(:change) { create_change(requester_id: requester.id, planned_start_date: planned_start, planned_end_date: planned_end) }
      let(:change_approval) { create_approval(approvable: change, member_id: agent.id) }
      let(:params) { { object_id: change_approval.id, options: { approver_id: agent.id } } }

      before do
        allow_any_instance_of(ServiceBot::Gchat::UserInfo).to receive(:call).and_return({})
        allow(notifier).to receive(:approval_info).and_return({
          start: planned_start,
          end: planned_end,
          custom_fields: [],
          attachments: []
        })
      end

      it 'returns planned_start_date and planned_end_date formatted' do
        result = notifier.send(:ticket_planned_dates)
        expect(result).to have_key(:planned_start_date)
        expect(result).to have_key(:planned_end_date)
        expect(result[:planned_start_date]).to be_a(String)
        expect(result[:planned_end_date]).to be_a(String)
      end
    end

    context 'when approvable is an Itil::Change without planned dates' do
      let(:change) { create_change(requester_id: requester.id) }
      let(:change_approval) { create_approval(approvable: change, member_id: agent.id) }
      let(:params) { { object_id: change_approval.id, options: { approver_id: agent.id } } }

      before do
        allow_any_instance_of(ServiceBot::Gchat::UserInfo).to receive(:call).and_return({})
        allow(notifier).to receive(:approval_info).and_return({
          start: nil,
          end: nil,
          custom_fields: [],
          attachments: []
        })
      end

      it 'returns nil for each date when blueprint values are nil' do
        result = notifier.send(:ticket_planned_dates)
        expect(result[:planned_start_date]).to be_nil
        expect(result[:planned_end_date]).to be_nil
      end
    end
  end

  describe '#format_datetime' do
    it 'returns nil when date is nil' do
      expect(notifier.send(:format_datetime, nil)).to be_nil
    end

    it 'returns formatted date and time string when date is present' do
      date = DateTime.new(2026, 4, 8, 14, 30, 0)
      result = notifier.send(:format_datetime, date)
      expect(result).to include('Wed, 08 Apr')
      expect(result).to include('14:30')
    end
  end

  describe '#format_date' do
    context 'when date is in the current year' do
      it 'formats without year' do
        date = DateTime.new(Date.current.year, 6, 15, 10, 0, 0)
        result = notifier.send(:format_date, date)
        expect(result).to match(/\A\w{3}, 15 Jun\z/)
      end
    end

    context 'when date is in a different year' do
      it 'formats with year' do
        date = DateTime.new(Date.current.year + 2, 6, 15, 10, 0, 0)
        result = notifier.send(:format_date, date)
        expect(result).to match(/\A\w{3}, 15 Jun, \d{2}\z/)
      end
    end
  end

  describe '#format_time' do
    it 'returns HH:MM formatted time' do
      date = DateTime.new(2026, 4, 8, 9, 5, 0)
      result = notifier.send(:format_time, date)
      expect(result).to eq('09:05')
    end
  end

  describe '#approval_info' do
    before do
      allow_any_instance_of(ServiceBot::Gchat::UserInfo).to receive(:call).and_return({})
      sr_approval # force factory creation before expectations
    end

    it 'delegates to Itil::ApprovalBlueprint with channel_detail view' do
      expect(Itil::ApprovalBlueprint).to receive(:render_as_hash).with(anything, view: :channel_detail).and_call_original
      notifier.send(:approval_info)
    end

    it 'memoizes the result' do
      expect(Itil::ApprovalBlueprint).to receive(:render_as_hash).with(anything, view: :channel_detail).once.and_call_original
      notifier.send(:approval_info)
      notifier.send(:approval_info)
    end
  end

  describe '#approval_public_url' do
    before do
      allow_any_instance_of(ServiceBot::Gchat::UserInfo).to receive(:call).and_return({})
    end

    context 'when approvals_writes_to_service? is true' do
      before { allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true) }

      it 'calls public_url without arguments' do
        allow(notifier).to receive(:approval).and_return(sr_approval)
        expect(sr_approval).to receive(:public_url).with(no_args).and_return('https://service.example.com/approval')
        expect(notifier.send(:approval_public_url)).to eq('https://service.example.com/approval')
      end
    end

    context 'when approvals_writes_to_service? is false' do
      it 'calls public_url with delegatee comparison' do
        approval_obj = notifier.send(:approval)
        is_delegatee = approval_obj.delegatee_id == User.current.id
        expect(approval_obj).to receive(:public_url).with(is_delegatee).and_return('https://db.example.com/approval')
        expect(notifier.send(:approval_public_url)).to eq('https://db.example.com/approval')
      end
    end
  end

  describe '#requested_handle_for_ticket' do
    context 'when channel_user_info returns a handle' do
      before do
        allow_any_instance_of(ServiceBot::Gchat::UserInfo).to receive(:call).and_return({ user_handle: '<users/requester1>' })
      end

      it 'returns the channel user handle' do
        expect(notifier.send(:requested_handle_for_ticket)).to eq('<users/requester1>')
      end
    end

    context 'when channel_user_info returns nil' do
      before do
        allow_any_instance_of(ServiceBot::Gchat::UserInfo).to receive(:call).and_return({})
      end

      it 'falls back to approval_info[:requested_for]' do
        fallback = notifier.send(:approval_info)[:requested_for]
        expect(notifier.send(:requested_handle_for_ticket)).to eq(fallback)
      end
    end
  end

  describe '#requested_handle_for_change' do
    let(:change) { create_change(requester_id: requester.id) }
    let(:change_approval) { create_approval(approvable: change, member_id: agent.id) }
    let(:params) { { object_id: change_approval.id, options: { approver_id: agent.id } } }

    context 'when channel_user_info returns a handle' do
      before do
        allow_any_instance_of(ServiceBot::Gchat::UserInfo).to receive(:call).and_return({ user_handle: '<users/chg_req>' })
      end

      it 'returns the channel user handle' do
        expect(notifier.send(:requested_handle_for_change)).to eq('<users/chg_req>')
      end
    end

    context 'when channel_user_info returns nil' do
      before do
        allow_any_instance_of(ServiceBot::Gchat::UserInfo).to receive(:call).and_return({})
        allow(notifier).to receive(:approval_info).and_return({
          requester: 'Change Requester Name',
          custom_fields: [],
          attachments: []
        })
      end

      it 'falls back to approval_info[:requester]' do
        expect(notifier.send(:requested_handle_for_change)).to eq('Change Requester Name')
      end
    end
  end

  describe '#template' do
    before do
      allow_any_instance_of(ServiceBot::Gchat::UserInfo).to receive(:call).and_return({})
    end

    context 'when approvable is a Helpdesk::Ticket' do
      it 'returns :gchat_sr_approval' do
        expect(notifier.send(:template)).to eq(:gchat_sr_approval)
      end
    end

    context 'when approvable is an Itil::Change' do
      let(:change) { create_change(requester_id: requester.id) }
      let(:change_approval) { create_approval(approvable: change, member_id: agent.id) }
      let(:params) { { object_id: change_approval.id, options: { approver_id: agent.id } } }

      it 'returns :gchat_change_approval' do
        expect(notifier.send(:template)).to eq(:gchat_change_approval)
      end
    end
  end

  describe '#custom_fields' do
    before do
      allow_any_instance_of(ServiceBot::Gchat::UserInfo).to receive(:call).and_return({})
    end

    it 'returns custom_fields from approval_info' do
      expect(notifier.send(:custom_fields)).to eq(notifier.send(:approval_info)[:custom_fields])
    end
  end

  describe '#attachments' do
    before do
      allow_any_instance_of(ServiceBot::Gchat::UserInfo).to receive(:call).and_return({})
    end

    it 'returns attachments from approval_info' do
      expect(notifier.send(:attachments)).to eq(notifier.send(:approval_info)[:attachments])
    end
  end

  describe '#show_view_all_button?' do
    it 'returns false when custom_fields count is within limit and no attachments' do
      allow(notifier).to receive(:custom_fields).and_return(Array.new(5, {}))
      allow(notifier).to receive(:attachments).and_return([])
      expect(notifier.send(:show_view_all_button?)).to be false
    end

    it 'returns true when custom_fields exceed MAX_OTHER_DETAILS' do
      allow(notifier).to receive(:custom_fields).and_return(Array.new(ServiceBot::MAX_OTHER_DETAILS + 1, {}))
      allow(notifier).to receive(:attachments).and_return([])
      expect(notifier.send(:show_view_all_button?)).to be true
    end

    it 'returns true when attachments are present regardless of custom_fields count' do
      allow(notifier).to receive(:custom_fields).and_return([])
      allow(notifier).to receive(:attachments).and_return([{ name: 'doc.pdf' }])
      expect(notifier.send(:show_view_all_button?)).to be true
    end
  end

  describe '#show_custom_fields_section?' do
    it 'returns false when both custom_fields and attachments are empty' do
      allow(notifier).to receive(:custom_fields).and_return([])
      allow(notifier).to receive(:attachments).and_return([])
      expect(notifier.send(:show_custom_fields_section?)).to be false
    end

    it 'returns true when custom_fields are present' do
      allow(notifier).to receive(:custom_fields).and_return([{ key: 'val' }])
      allow(notifier).to receive(:attachments).and_return([])
      expect(notifier.send(:show_custom_fields_section?)).to be true
    end

    it 'returns true when attachments are present' do
      allow(notifier).to receive(:custom_fields).and_return([])
      allow(notifier).to receive(:attachments).and_return([{ name: 'file.txt' }])
      expect(notifier.send(:show_custom_fields_section?)).to be true
    end
  end
end
