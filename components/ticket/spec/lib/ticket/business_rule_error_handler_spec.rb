# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Ticket::BusinessRuleErrorHandler, type: :unit do
  include TicketHelper
  include ::Ticket::TicketsTestHelper

  describe 'Validate not_included error' do

    before_all do
      @ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
      @ticket_delegator = Ticket::TicketDelegator.new(@ticket, {})
    end

    after(:each) do
      @ticket_delegator.errors.clear
    end

    it 'should not preserve not_included error if custom dropdown field doesnt exist in request' do
      allow_any_instance_of(Account).to receive(:er_wf_dec_2025_bug_fixes?).and_return(true)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:custom_field).and_return({})

      @ticket_delegator.errors.add(:custom_dropdown, 'not_included', list: 'A,B,C')

      br_error_handler = described_class.new(@ticket_delegator, @ticket)
      br_error_handler.delete_error_if_allowed(:custom_dropdown)
      expect(@ticket_delegator.errors.size).to eq(0)
    end

    it 'should not preserve not_included error if custom dropdown field is null' do
      allow_any_instance_of(Account).to receive(:er_wf_dec_2025_bug_fixes?).and_return(true)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:custom_field).and_return({'custom_dropdown' => nil})

      @ticket_delegator.errors.add(:custom_dropdown, 'not_included', list: 'A,B,C')

      br_error_handler = described_class.new(@ticket_delegator, @ticket)
      br_error_handler.delete_error_if_allowed(:custom_dropdown)
      expect(@ticket_delegator.errors.size).to eq(0)
    end

    it 'should not preserve if error_type is different' do
      allow_any_instance_of(Account).to receive(:er_wf_dec_2025_bug_fixes?).and_return(true)

      @ticket_delegator.errors.add(:custom_dropdown, 'required')

      br_error_handler = described_class.new(@ticket_delegator, @ticket)
      br_error_handler.delete_error_if_allowed(:custom_dropdown)
      expect(@ticket_delegator.errors.size).to eq(0)
    end

    it 'should not preserve if flag is not enabled' do
      @ticket_delegator.errors.add(:custom_dropdown, 'not_included', list: 'A,B,C')

      br_error_handler = described_class.new(@ticket_delegator, @ticket)
      br_error_handler.delete_error_if_allowed(:custom_dropdown)
      expect(@ticket_delegator.errors.size).to eq(0)
    end

    it 'should preserve not_included error when invalid choice is present' do
      allow_any_instance_of(Account).to receive(:er_wf_dec_2025_bug_fixes?).and_return(true)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:custom_field).and_return({'custom_dropdown' => 'D'})

      @ticket_delegator.errors.add(:custom_dropdown, :not_included, list: 'A,B,C')

      br_error_handler = described_class.new(@ticket_delegator, @ticket)
      br_error_handler.delete_error_if_allowed(:custom_dropdown)
      expect(@ticket_delegator.errors.size).to eq(1)
    end
  end
end
