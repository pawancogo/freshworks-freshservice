# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ams::WorkflowActionTransformer do
  include TicketHelper
  include DateTimeFormatter

  let(:service_class) { Class.new { extend Ams::WorkflowActionTransformer } }
  let(:new_ticket) { create_ticket(source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:alerts]) }

  before do
    Account.first.make_current
    User.first.make_current
  end

  describe '#parse_alert_automator_system_changes' do
    it 'parses alert automator system changes' do
      ticket = new_ticket
      wf_changes = [
        { name: 'priority', values: ['1'] }
      ]

      result = service_class.parse_alert_automator_system_changes(ticket, wf_changes)

      expected_result = {
        priority: { id: "1", name: "Low" }
      }

      expect(result).to eq(expected_result)
    end
  end

  describe '#transform' do
    it 'transforms workflow changes correctly' do
      wf_changes = [
        { name: 'state', values: ['2'] },
        { name: 'priority', values: ['1'] },
        { name: 'add_note', dynamicBodyHtml: 'cpu', private: true, values: [] },
        { name: 'add_tag', values: ['volume'] },
        { name: 'department', values: ['1'] }
      ]

      result = service_class.send(:transform, wf_changes)

      expected_result = [
        { name: 'state', value: '2' },
        { name: 'priority', value: '1' },
        { name: 'add_note', value: [], private: true },
        { name: 'add_tag', value: 'volume' },
        { name: 'department', value: '1' },
      ]

      expect(result).to eq(expected_result)
    end

    it 'transforms workflow changes when name and values are nil' do
      wf_changes = [
        {},
      ]

      result = service_class.send(:transform, wf_changes)

      expected_result = []

      expect(result).to eq(expected_result)
    end
  end

  describe '#get_value' do
    it 'returns values when present' do
      wf_obj = { values: ['cpu'] }
      result = service_class.send(:get_value, wf_obj)
      expect(result).to eq('cpu')
    end

    it 'returns the array when field is array type' do
      wf_obj = { name: 'add_note', values: %w[2 3] }
      result = service_class.send(:get_value, wf_obj)
      expect(result).to eq(%w[2 3])
    end

    it 'returns nil when values are present' do
      wf_obj = { name: 'some_property' }
      result = service_class.send(:get_value, wf_obj)
      expect(result).to be_nil
    end
  end
end
