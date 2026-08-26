# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Ticket::TicketField::ApiChoices, type: :unit do

  describe '#default_department' do

    it 'returns department choices with id and value mapping' do
      field = Helpdesk::TicketField.find_by(account_id: Account.current.id, field_type: 'default_department')
      result = described_class.new(field, false, {}).default_department

      expect(result.first.keys).to contain_exactly(:id, :value)
      dept = Account.current.departments.first
      expect(result.first).to eq({ id: dept.id, value: dept.name })
    end

  end
end
