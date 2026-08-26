# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Freddy::Tfs::PredictionParser, type: :unit do
  let(:cmdb_requests) { double(exists?: false) }

  let(:ticket) do
    instance_double(
      Helpdesk::Ticket,
      cmdb_requests: cmdb_requests
    )
  end

  let(:account) do
    instance_double(
      Account,
      features_included?: false,
      priority_matrix: nil,
      nested_ticket_fields: nested_ticket_fields
    )
  end

  let(:nested_ticket_fields) { double(find_by: nil) }

  let(:predictions) { [] }

  subject(:parsed_fields) do
    described_class.new(ticket: ticket, predictions: predictions, account: account).call
  end

  before do
    allow(Account).to receive(:current).and_return(account)

    allow(Config).to receive(:ml_tfs_config).and_return(
      {
        fields: %w[
          priority
          urgency
          impact
          category
          sub_category
          item_category
          group_id
        ]
      }
    )

    allow(TicketConstants).to receive(:PRIORITY_KEYS_BY_NAME).and_return(
      {
        'low' => '1',
        'medium' => '2',
        'high' => '3',
        'urgent' => '4'
      }
    )

    allow(TicketConstants).to receive(:IMPACT_KEYS_BY_NAME).and_return(
      {
        'low' => '1',
        'medium' => '2',
        'high' => '3'
      }
    )

    allow(TicketConstants).to receive(:URGENCY_KEYS_BY_NAME).and_return(
      {
        'low' => '1',
        'medium' => '2',
        'high' => '3'
      }
    )
  end

  describe '#call' do
    context 'when predictions include priority, urgency, and impact' do
      let(:predictions) do
        [
          { 'name' => 'priority', 'value' => 'High' },
          { 'name' => 'urgency', 'value' => 'High' },
          { 'name' => 'impact', 'value' => 'High' }
        ]
      end

      it 'formats priority fields correctly' do
        expect(parsed_fields).to eq(
          'priority' => '3',
          'urgency' => '3',
          'impact' => '3'
        )
      end
    end

    context 'when prediction is for group' do
      let(:predictions) { [{ 'name' => 'group', 'value' => '12345' }] }

      it 'maps group to group_id' do
        expect(parsed_fields).to eq(
          'group_id' => '12345'
        )
      end
    end

    context 'when predictions include category fields' do
      let(:predictions) do
        [
          { 'name' => 'category', 'value' => 'Hardware' },
          { 'name' => 'sub_category', 'value' => 'Computer' },
          { 'name' => 'item_category', 'value' => 'Laptop' }
        ]
      end

      it 'returns category fields as-is' do
        expect(parsed_fields).to eq(
          'category' => 'Hardware',
          'sub_category' => 'Computer',
          'item_category' => 'Laptop'
        )
      end
    end

    context 'when some prediction values are blank' do
      let(:predictions) do
        [
          { 'name' => 'priority', 'value' => nil },
          { 'name' => 'urgency', 'value' => '' },
          { 'name' => 'category', 'value' => 'Hardware' }
        ]
      end

      it 'skips blank prediction values' do
        expect(parsed_fields).to eq(
          'category' => 'Hardware'
        )
      end
    end

    context 'when priority value is invalid' do
      let(:predictions) { [{ 'name' => 'priority', 'value' => 'Invalid' }] }

      it 'skips invalid priority values' do
        expect(parsed_fields).to eq({})
      end
    end

    context 'when urgency value is invalid' do
      let(:predictions) { [{ 'name' => 'urgency', 'value' => 'Invalid' }] }

      it 'skips invalid urgency values' do
        expect(parsed_fields).to eq({})
      end
    end

    context 'when priority matrix feature is on but matrix is disabled' do
      let(:predictions) { [{ 'name' => 'priority', 'value' => 'High' }] }

      before do
        priority_matrix = instance_double('PriorityMatrix', enabled?: false)

        allow(account).to receive(:features_included?)
          .with(:priority_matrix)
          .and_return(true)

        allow(account).to receive(:priority_matrix).and_return(priority_matrix)
      end

      it 'includes priority' do
        expect(parsed_fields).to eq('priority' => '3')
      end
    end

    context 'when auto_ticket_impact_switch is enabled but no cmdb request exists' do
      let(:predictions) { [{ 'name' => 'impact', 'value' => 'High' }] }

      before do
        allow(account).to receive(:features_included?)
          .with(:auto_ticket_impact_switch)
          .and_return(true)

        allow(cmdb_requests).to receive(:exists?).and_return(false)
      end

      it 'includes impact' do
        expect(parsed_fields).to eq('impact' => '3')
      end
    end

    context 'when auto_ticket_impact_switch is enabled and cmdb request exists' do
      let(:predictions) { [{ 'name' => 'impact', 'value' => 'High' }] }

      before do
        allow(account).to receive(:features_included?)
          .with(:auto_ticket_impact_switch)
          .and_return(true)

        allow(cmdb_requests).to receive(:exists?).and_return(true)
      end

      it 'skips impact' do
        expect(parsed_fields).to eq({})
      end
    end

    context 'when priority matrix is enabled' do
      let(:predictions) { [{ 'name' => 'priority', 'value' => 'High' }] }

      before do
        priority_matrix = instance_double('PriorityMatrix', enabled?: true)

        allow(account).to receive(:features_included?)
          .with(:priority_matrix)
          .and_return(true)

        allow(account).to receive(:priority_matrix).and_return(priority_matrix)
      end

      it 'skips priority' do
        expect(parsed_fields).to eq({})
      end
    end

    context 'when predictions include fields not in ml_tfs_config' do
      let(:predictions) do
        [
          { 'name' => 'priority', 'value' => 'High' },
          { 'name' => 'urgency', 'value' => 'High' }
        ]
      end

      it 'returns all valid parsed fields regardless of config' do
        expect(parsed_fields).to eq(
          'priority' => '3',
          'urgency' => '3'
        )
      end
    end

    context 'when formatted value is nil for a mapped field' do
      let(:predictions) { [{ 'name' => 'priority', 'value' => 'UnknownLabel' }] }

      it 'skips the field' do
        expect(parsed_fields).to eq({})
      end
    end

    context 'when formatted value is blank after validation passes' do
      let(:predictions) { [{ 'name' => 'priority', 'value' => 'High' }] }

      it 'skips the field' do
        parser = described_class.new(ticket: ticket, predictions: predictions, account: account)
        allow(parser).to receive(:valid_value?).with('priority', 'High').and_return(true)
        allow(parser).to receive(:formatted_value).with('priority', 'High').and_return(nil)

        expect(parser.call).to eq({})

      end
    end

    context 'when impact is valid and auto_ticket_impact_switch is disabled' do
      let(:predictions) { [{ 'name' => 'impact', 'value' => 'High' }] }

      it 'includes impact' do
        expect(parsed_fields).to eq('impact' => '3')
      end
    end

    it 'returns empty hash when predictions are blank' do
      expect(parsed_fields).to eq({})
    end
  end

  describe '#valid_priority?' do
    subject(:parser) { described_class.new(ticket: ticket, predictions: [], account: account) }

    it 'returns false when the priority label is unknown' do
      expect(parser.send(:valid_priority?, 'not-a-priority')).to be(false)
    end

    it 'returns true when priority is valid and priority_matrix feature is not included' do
      allow(account).to receive(:features_included?).with(:priority_matrix).and_return(false)

      expect(parser.send(:valid_priority?, 'high')).to be(true)
    end

    it 'returns true when priority_matrix feature is included but matrix record is nil' do
      allow(account).to receive(:features_included?).with(:priority_matrix).and_return(true)
      allow(account).to receive(:priority_matrix).and_return(nil)

      expect(parser.send(:valid_priority?, 'high')).to be(true)
    end

    it 'returns true when priority_matrix feature is included but matrix is disabled' do
      priority_matrix = instance_double('PriorityMatrix', enabled?: false)

      allow(account).to receive(:features_included?).with(:priority_matrix).and_return(true)
      allow(account).to receive(:priority_matrix).and_return(priority_matrix)

      expect(parser.send(:valid_priority?, 'high')).to be(true)
    end

    it 'returns false when priority_matrix feature is included and matrix is enabled' do
      priority_matrix = instance_double('PriorityMatrix', enabled?: true)

      allow(account).to receive(:features_included?).with(:priority_matrix).and_return(true)
      allow(account).to receive(:priority_matrix).and_return(priority_matrix)

      expect(parser.send(:valid_priority?, 'high')).to be(false)
    end

    it 'evaluates the full condition through #call when matrix is enabled' do
      priority_matrix = instance_double('PriorityMatrix', enabled?: true)

      allow(account).to receive(:features_included?).with(:priority_matrix).and_return(true)
      allow(account).to receive(:priority_matrix).and_return(priority_matrix)

      predictions = [{ 'name' => 'priority', 'value' => 'High' }]
      result = described_class.new(ticket: ticket, predictions: predictions, account: account).call

      expect(result).to eq({})
    end

    it 'evaluates the full condition through #call when matrix is nil' do
      allow(account).to receive(:features_included?).with(:priority_matrix).and_return(true)
      allow(account).to receive(:priority_matrix).and_return(nil)

      predictions = [{ 'name' => 'priority', 'value' => 'High' }]
      result = described_class.new(ticket: ticket, predictions: predictions, account: account).call

      expect(result).to eq('priority' => '3')
    end
  end
end
