# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Approvals, type: :unit do
  let(:dummy_class) do
    Class.new do
      include ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Approvals

      def base_template_params
        { base: true }
      end

      def gchat_context_switch_list_extras
        { context_switch: false }
      end
    end
  end

  let(:instance) { dummy_class.new }

  let(:user) do
    double('User', name: 'Test Agent', email: 'agent@test.com', id: 42).tap do |u|
      allow(u).to receive(:first_name).with(strip: true).and_return('Test')
    end
  end

  let(:approval) do
    double('Approval',
      id: 10,
      created_at: Time.zone.parse('2026-01-15 10:30:00'),
      user: double(name: '  Requester Name  '),
      delegatee_id: nil,
      approvable: ticket,
      public_url: 'https://example.com/approvals/10').tap do |a|
      allow(a).to receive(:is_a?).with(anything).and_return(false)
      allow(a).to receive(:is_a?).with(Itil::Approval).and_return(true)
      allow(a).to receive(:try).with(:approvable).and_return(ticket)
      allow(a).to receive(:try).with(:user).and_return(double(name: '  Requester Name  '))
      # +gchat_approval_public_url+ takes the +else+ branch for this double
      # (+is_a?(Approval::Record::Base)+ returns false here) and reaches
      # +approval.try(:public_url)+. Stubbing it explicitly because the
      # other +try+ stubs above pin specific args, so an unmatched
      # +try(:public_url)+ would raise +received with unexpected arguments+.
      allow(a).to receive(:try).with(:public_url).and_return('https://example.com/approvals/10')
      allow(a).to receive(:respond_to?).with(:created_at).and_return(true)
      allow(a).to receive(:respond_to?).with(:approvable).and_return(true)
    end
  end

  let(:ticket) do
    double('Helpdesk::Ticket',
      display_id: 'SR-001',
      subject: 'Laptop Request',
      responder: double(name: 'Agent One'),
      requested_for_user: double(name: '  John Doe  ')).tap do |t|
      allow(t).to receive(:is_a?).with(Helpdesk::Ticket).and_return(true)
      allow(t).to receive(:respond_to?).with(:responder).and_return(true)
      allow(t).to receive(:respond_to?).with(:empty?).and_return(false)
      allow(t).to receive(:respond_to?).with(:approvable).and_return(false)
    end
  end

  before do
    allow(User).to receive(:current).and_return(user)
    allow(Account).to receive(:current).and_return(double(approvals_writes_to_service?: false))
  end

  describe 'constants' do
    it 'defines REQUESTER_LIST_SIZE as 6' do
      expect(described_class::REQUESTER_LIST_SIZE).to eq(6)
    end

    it 'defines TICKET_CREATED_AT_FORMAT' do
      expect(described_class::TICKET_CREATED_AT_FORMAT).to eq('%a, %d %b, %Y at %I:%M %p')
    end
  end

  describe '#show_my_approvals_params' do
    context 'when approvals are present' do
      before do
        handler = double(pending_approvals_with_meta: { approvals: [approval] })
        allow(ServiceBot::Approval::ServiceHandler).to receive(:new).and_return(handler)
        allow(Itil::ApprovalBlueprint).to receive(:render_as_hash).and_return({
          approvals: [{
            approval_id: 10,
            human_display_id: 'SR-001',
            subject: 'Laptop Request'
          }]
        })
      end

      it 'returns formatted approval list with message' do
        result = instance.show_my_approvals_params
        expect(result[:approvals]).to be_an(Array)
        expect(result[:approvals_count]).to eq(1)
        expect(result[:message]).to include('Test')
      end
    end

    context 'when approvals are blank' do
      before do
        handler = double(pending_approvals_with_meta: { approvals: [] })
        allow(ServiceBot::Approval::ServiceHandler).to receive(:new).and_return(handler)
      end

      it 'returns empty approval list params' do
        result = instance.show_my_approvals_params
        expect(result[:approvals]).to eq([])
        expect(result[:approvals_count]).to eq(0)
      end
    end
  end

  describe '#approvals_to_gchat_rows' do
    it 'maps approval hashes and approvals into gchat row hashes' do
      hash = { approval_id: 10, human_display_id: 'SR-001', subject: 'Laptop Request' }
      result = instance.send(:approvals_to_gchat_rows, approval_hashes: [hash], approvals: [approval])
      expect(result).to be_an(Array)
      expect(result.length).to eq(1)
      expect(result.first[:approval_id]).to eq(10)
      expect(result.first[:subject]).to eq('Laptop Request')
    end

    it 'converts to_ary-capable collections via to_ary' do
      hash = { approval_id: 10, human_display_id: 'SR-001', subject: 'Laptop Request' }
      wrapped = [approval]
      expect(wrapped).to respond_to(:to_ary)
      result = instance.send(:approvals_to_gchat_rows, approval_hashes: [hash], approvals: wrapped)
      expect(result.length).to eq(1)
    end

    it 'uses approvals directly when it does not respond to to_ary' do
      hash = { approval_id: 10, human_display_id: 'SR-001', subject: 'Laptop Request' }
      enum = Enumerator.new { |y| y << approval }
      result = instance.send(:approvals_to_gchat_rows, approval_hashes: [hash], approvals: enum)
      expect(result.length).to eq(1)
    end
  end

  describe '#approval_list_empty_params' do
    it 'returns empty approvals with static message' do
      result = instance.approval_list_empty_params
      expect(result[:approvals]).to eq([])
      expect(result[:approvals_count]).to eq(0)
      expect(result[:message]).to be_present
    end
  end

  describe '#format_approval_created_at' do
    it 'formats Time object using TICKET_CREATED_AT_FORMAT' do
      time = Time.zone.parse('2026-03-15 14:30:00')
      result = instance.send(:format_approval_created_at, time)
      expect(result).to match(/Sun, 15 Mar, 2026 at/)
    end

    it 'parses and formats string time' do
      result = instance.send(:format_approval_created_at, '2026-03-15 14:30:00')
      expect(result).to be_present
    end

    it 'returns nil when created_at is nil' do
      expect(instance.send(:format_approval_created_at, nil)).to be_nil
    end

    it 'returns nil when string parse yields nil' do
      allow(Time.zone).to receive(:parse).and_return(nil)
      expect(instance.send(:format_approval_created_at, 'invalid')).to be_nil
    end
  end

  describe '#gchat_approval_requested_for_name' do
    context 'when approvable is a Helpdesk::Ticket' do
      it 'returns the requested_for_user name stripped' do
        result = instance.send(:gchat_approval_requested_for_name, approval)
        expect(result).to eq('John Doe')
      end
    end

    context 'when requested_for_user is nil' do
      it 'returns nil via safe navigation' do
        nil_rfu_ticket = double('Helpdesk::Ticket', requested_for_user: nil)
        allow(nil_rfu_ticket).to receive(:is_a?).with(Helpdesk::Ticket).and_return(true)
        nil_rfu_approval = double('Approval')
        allow(nil_rfu_approval).to receive(:try).with(:approvable).and_return(nil_rfu_ticket)
        expect(instance.send(:gchat_approval_requested_for_name, nil_rfu_approval)).to be_nil
      end
    end

    context 'when approvable is not a Helpdesk::Ticket' do
      it 'returns nil' do
        non_ticket_approval = double('Approval')
        allow(non_ticket_approval).to receive(:try).with(:approvable).and_return(double('Change'))
        allow(non_ticket_approval.try(:approvable)).to receive(:is_a?).with(Helpdesk::Ticket).and_return(false)
        expect(instance.send(:gchat_approval_requested_for_name, non_ticket_approval)).to be_nil
      end
    end
  end

  describe '#assigned_to_for_approval' do
    it 'returns assigned_to from hash when present' do
      result = instance.send(:assigned_to_for_approval,
        approval_hash: { assigned_to: 'Agent X' },
        approval: approval)
      expect(result).to eq('Agent X')
    end

    it 'falls back to approvable responder name' do
      result = instance.send(:assigned_to_for_approval,
        approval_hash: {},
        approval: approval)
      expect(result).to eq('Agent One')
    end

    it 'returns nil when approval has no approvable' do
      bare = double('Approval')
      allow(bare).to receive(:respond_to?).with(:approvable).and_return(true)
      allow(bare).to receive(:approvable).and_return(nil)
      result = instance.send(:assigned_to_for_approval, approval_hash: {}, approval: bare)
      expect(result).to be_nil
    end

    it 'returns nil when responder is nil' do
      nil_responder_ticket = double('Helpdesk::Ticket', responder: nil)
      allow(nil_responder_ticket).to receive(:respond_to?).with(:responder).and_return(true)
      allow(nil_responder_ticket).to receive(:present?).and_return(true)
      nil_resp_approval = double('Approval')
      allow(nil_resp_approval).to receive(:respond_to?).with(:approvable).and_return(true)
      allow(nil_resp_approval).to receive(:approvable).and_return(nil_responder_ticket)
      result = instance.send(:assigned_to_for_approval, approval_hash: {}, approval: nil_resp_approval)
      expect(result).to be_nil
    end

    it 'returns nil when approvable does not respond to responder' do
      no_responder_ticket = double('Approvable')
      allow(no_responder_ticket).to receive(:respond_to?).with(:responder).and_return(false)
      allow(no_responder_ticket).to receive(:present?).and_return(true)
      no_resp_approval = double('Approval')
      allow(no_resp_approval).to receive(:respond_to?).with(:approvable).and_return(true)
      allow(no_resp_approval).to receive(:approvable).and_return(no_responder_ticket)
      result = instance.send(:assigned_to_for_approval, approval_hash: {}, approval: no_resp_approval)
      expect(result).to be_nil
    end

    it 'returns nil when approval does not respond to approvable' do
      bare = double('Approval')
      allow(bare).to receive(:respond_to?).with(:approvable).and_return(false)
      result = instance.send(:assigned_to_for_approval, approval_hash: {}, approval: bare)
      expect(result).to be_nil
    end
  end

  # GChat is service-only for approvals, so the +Approval::Record::Base+ branch
  # is the production happy path. The +.try+ fallback is defensive for unknown
  # shapes (test fixtures, future approval product changes).
  describe '#gchat_approval_public_url' do
    context 'when approval is an Approval::Record::Base (service shape)' do
      it 'returns public_url directly' do
        record_approval = double('Approval::Record::Base', public_url: 'https://example.com/record/1')
        allow(record_approval).to receive(:is_a?).with(::Approval::Record::Base).and_return(true)
        expect(instance.send(:gchat_approval_public_url, record_approval)).to eq('https://example.com/record/1')
      end
    end

    context 'when approval is an unknown shape' do
      it 'falls back to try(:public_url)' do
        other_approval = double('OtherApproval')
        allow(other_approval).to receive(:is_a?).with(::Approval::Record::Base).and_return(false)
        allow(other_approval).to receive(:try).with(:public_url).and_return('https://example.com/other/1')
        expect(instance.send(:gchat_approval_public_url, other_approval)).to eq('https://example.com/other/1')
      end
    end
  end

  describe '#approvals_list_from_service' do
    it 'calls ServiceHandler with per_page of REQUESTER_LIST_SIZE' do
      handler = double(pending_approvals_with_meta: { approvals: [] })
      expect(ServiceBot::Approval::ServiceHandler).to receive(:new).with(
        options: { per_page: 6 }
      ).and_return(handler)
      instance.send(:approvals_list_from_service)
    end
  end
end
