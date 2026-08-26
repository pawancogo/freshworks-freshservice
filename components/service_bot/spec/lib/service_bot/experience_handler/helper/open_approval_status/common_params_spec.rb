# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::ExperienceHandler::Helper::OpenApprovalStatus::CommonParams, type: :unit do
  include TicketHelper
  include Itil::ApprovalHelper
  include Itil::ChangeHelper

  let(:helper_class) do
    Class.new do
      include ServiceBot::ExperienceHandler::Helper::OpenApprovalStatus::CommonParams

      def initialize(params:)
        @params = params
      end
    end
  end

  before do
    @account.instance_variable_set(:@main_portal_cache, nil)
    (@account.main_portal_from_cache || @account.main_portal).make_current
    @agent.make_current
    @ticket = create_ticket(ticket_type: 'Service Request')
  end

  describe '#approvable_type' do
    context 'when approvable_type is not in params' do
      it 'falls back to current_approval.approvable_type' do
        approval = create_service_request_approval(approvable: @ticket, member_id: @agent.id)
        helper = helper_class.new(params: {
          ticket_display_id: @ticket.display_id,
          approval_id: approval.id
        })

        expect(helper.send(:approvable_type)).to eq(approval.approvable_type.demodulize.downcase)
      end

      it 'falls back for change approvals' do
        change = create_change({ requester_id: @agent.id, planned_start_date: nil, planned_end_date: nil })
        approval = create_approval(approvable: change, member_id: @agent.id)
        helper = helper_class.new(params: {
          ticket_display_id: change.display_id,
          approval_id: approval.id
        })

        expect(helper.send(:approvable_type)).to eq('change')
      end
    end

    context 'when approvable_type is in params' do
      it 'uses the param value instead of current_approval' do
        approval = create_service_request_approval(approvable: @ticket, member_id: @agent.id)
        helper = helper_class.new(params: {
          ticket_display_id: @ticket.display_id,
          approval_id: approval.id,
          approvable_type: 'Itil::Change'
        })

        expect(helper.send(:approvable_type)).to eq('change')
        expect(approval.approvable_type).to eq('Helpdesk::Ticket')
      end
    end
  end
end
