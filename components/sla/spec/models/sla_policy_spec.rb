# frozen_string_literal: true
require Rails.root.join('spec/spec_helper')
RSpec.describe Helpdesk::SlaPolicy, type: :model do

  describe 'default sla policies' do

    it 'should return default sla policy - ticket' do
      ticket_default = @account.sla_policies.ticket_default
      expect(ticket_default.name).to eq('Default SLA Policy')
      expect(ticket_default.parent_entity).to eq('ticket')
    end
    
    it 'should return default sla policy - change' do
      change_default = @account.sla_policies.change_default
      expect(change_default.name).to eq('Default SLA Policy - Changes')
      expect(change_default.parent_entity).to eq('change')
    end
  end
end
