# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Helpdesk::Ticket, type: :model do
  include TicketHelper
  include GroupHelper

  before_all do
    @account.make_current
  end

  let_it_be(:group) { create_group(@account, { name: 'Support reports requester update' }) }
  let_it_be(:requester) { add_new_user(@account, skip_user_activation_email: true) }
  let_it_be(:agent) { add_test_agent(@account, { role: @account.roles.find_by(name: 'Admin')&.id }) }

  describe '#update_reports_hash' do
    let(:ticket) { create_ticket({ requester_id: requester.id, resolution: false }, group) }

    it 'not increments requester_update_count when the requester (customer) is the current user & model changes didnot contain anything' do
      allow(User).to receive(:current).and_return(requester)
      ticket.instance_variable_set(:@model_changes, {})

      ticket.send(:update_reports_hash)
      expect(ticket.schema_less_ticket.reports_hash['requester_update_count']).to eq(nil)
    end

    it 'does not increment requester_update_count when the current user is an agent' do
      allow(User).to receive(:current).and_return(agent)
      ticket.instance_variable_set(:@model_changes, {})

      ticket.send(:update_reports_hash)
      expect(ticket.schema_less_ticket.reports_hash['requester_update_count'].to_i).to eq(0)
    end
  end

  describe '#requester_update_count' do
    let(:ticket) { create_ticket({ requester_id: requester.id, resolution: false }, group) }

    it 'returns the integer stored in reports_hash' do
      slt = ticket.schema_less_ticket
      base = slt.reports_hash.is_a?(Hash) ? slt.reports_hash.dup : {}
      base['init_time'] ||= Time.now.utc.to_fs(:db)
      base['requester_update_count'] = 5
      slt.update!(reports_hash: base)

      expect(ticket.reload.requester_update_count).to eq(5)
    end
  end

  describe '#ticket_reports_hash' do
    let(:ticket) { create_ticket({ requester_id: requester.id, resolution: false }, group) }

    it 'defaults requester_update_count to nil when omitted from schema_less_ticket.reports_hash' do
      slt = ticket.schema_less_ticket
      base = slt.reports_hash.is_a?(Hash) ? slt.reports_hash.dup : {}
      base.delete('requester_update_count')
      base['init_time'] ||= Time.now.utc.to_fs(:db)
      slt.update!(reports_hash: base)

      expect(ticket.reload.send(:ticket_reports_hash)['requester_update_count']).to eq(nil)
    end
  end
end
