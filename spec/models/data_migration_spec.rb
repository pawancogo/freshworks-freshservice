# frozen_string_literal: true

require 'spec_helper'

RSpec.describe DataMigration, type: :model do
  before do
    @data_migration = create_data_migration
  end

  describe '#humanize_value' do
    it 'humanizes value correctly' do
      data = { 'condition' => 'status', 'value' => '1', 'operator' => 'is' }
      allow(@data_migration).to receive(:values_mappings).and_return({ '1' => 'Open' })

      expect(@data_migration.send(:humanize_value, data['condition'], data['value'], data['operator'], 'ticket')).to eq('Open')
    end

    it 'humanizes value correctly' do
      data = { 'condition' => 'status', 'value' => '1', 'operator' => 'is' }
      allow(@data_migration).to receive(:values_mappings).and_return(nil)

      expect(@data_migration.send(:humanize_value, data['condition'], data['value'], data['operator'], 'ticket')).to eq('1')
    end
  end

  describe '#values_mappings' do
    it 'returns correct mapping' do
      expect(@data_migration.send(:values_mappings, 'status', 'ticket')).to eq(Helpdesk::TicketStatus.status_names_from_cache(Account.current).to_h)
      expect(@data_migration.send(:values_mappings, 'status', 'task')).to eq(Export::Project::Constants::TASK_STATUS.to_h.invert)
      expect(@data_migration.send(:values_mappings, 'source', 'ticket')).to eq(Helpdesk::TicketSource.sources_key_by_name)
      expect(@data_migration.send(:values_mappings, 'priority', 'ticket')).to eq(TicketConstants.priority_list)
      expect(@data_migration.send(:values_mappings, 'impact', 'ticket')).to eq(TicketConstants.impact_list)
      expect(@data_migration.send(:values_mappings, 'urgency', 'ticket')).to eq(TicketConstants.urgency_list)
      expect(@data_migration.send(:values_mappings, 'taskable_type', 'ticket')).to eq(Task::FilterConstants.parent_mapping_key_by_id.merge('All Parent Types': 0).invert)
      expect(@data_migration.send(:values_mappings, :ticket_type, 'ticket')).to eq(account.ticket_types_from_cache.collect { |item| [item.id, item.value] }.to_h)
      expect(@data_migration.send(:values_mappings, :department, 'ticket')).to eq(account.departments.collect { |g| [g.id, g.name] }.to_h)
      expect(@data_migration.send(:values_mappings, :group, 'ticket')).to eq(account.groups_from_cache.collect { |g| [g.id, g.name] }.to_h)
      expect(@data_migration.send(:values_mappings, :agent, 'ticket')).to eq(account.agents_details_from_cache.collect { |g| [g.id, g.name] }.to_h)
      expect(@data_migration.send(:values_mappings, :invalid, 'invalid')).to eq(nil)
      expect(@data_migration.send(:values_mappings, :status, 'invalid')).to eq(nil)
    end
  end

  describe '#fetch_common_value_mappings' do
    it 'returns nil for invalid values' do
      expect(@data_migration.send(:fetch_common_value_mappings, :invalid)).to eq(nil)
    end
  end

  describe '#humanize_filter_mappings' do
    it 'returns humanize_filter_mappings for is operator' do
      expect(@data_migration.send(:humanize_filter_mappings, '', '1', 'is', { '1' => 'Open' })).to eq('Open')
      expect(@data_migration.send(:humanize_filter_mappings, '', '1', 'is', nil)).to eq('')
      expect(@data_migration.send(:humanize_filter_mappings, '', '1', 'is', { '2' => 'Open' })).to eq('1')
    end

    it 'returns humanize_filter_mappings for is_in operator' do
      expect(@data_migration.send(:humanize_filter_mappings, '', '1', 'is_in', { '1' => 'Open' })).to eq('Open')
      expect(@data_migration.send(:humanize_filter_mappings, '', '1', 'is_in', nil)).to eq('')
      expect(@data_migration.send(:humanize_filter_mappings, '', '1,2', 'is_in', { '2' => 'Open' })).to eq('1, Open')
    end
  end

  describe '#fetch_module_field_label' do
    it 'returns fetch_module_field_label for ticket' do
      workspace = Workspace.primary_workspace
      expect(@data_migration.send(:fetch_module_field_label, 'ticket', workspace, 'ticket_type')).to eq('Type')
      expect(@data_migration.send(:fetch_module_field_label, 'ticket', nil, 'ticket_type')).to eq(nil)
      expect(@data_migration.send(:fetch_module_field_label, 'ticket', workspace, 'dummy')).to eq(nil)
    end

    it 'returns fetch_module_field_label for task' do
      workspace = Workspace.primary_workspace
      expect(@data_migration.send(:fetch_module_field_label, 'task', workspace, 'status')).to eq('Status')
      expect(@data_migration.send(:fetch_module_field_label, 'task', workspace, 'dummy')).to eq(nil)
    end
  end

  describe '#filter_hash' do
    it 'returns filter_hash' do
      allow(@data_migration).to receive(:config).and_return({ 'filter_hash' => {} })
      expect(@data_migration.send(:filter_hash)).to eq({})
      allow(@data_migration).to receive(:config).and_return({})
      expect(@data_migration.send(:filter_hash)).to eq(nil)
    end
  end

  describe 'config_data=' do
    it 'assigns value to config_data' do
      @data_migration.config_data = {}
      expect(@data_migration[:data]).to eq('{}')
      @data_migration.config_data = nil
      expect(@data_migration[:data]).to eq('{}')
    end
  end

  describe 'humanize_filters' do
    it 'returns humanize filters' do
      filter_hash = [
        { 'condition' => 'requester_id', 'value' => '1', 'operator' => 'is', 'ff_name' => 'default' }
      ]
      allow(filter_hash).to receive(:deep_dup).and_return(filter_hash)
      allow(filter_hash).to receive(:reject!).and_return(filter_hash)
      allow(@data_migration).to receive(:filter_hash).and_return(filter_hash)
      allow(@data_migration).to receive(:values_mappings).and_return({ '1' => 'Open' })
      allow(@data_migration).to receive(:migration_type).and_return(1001)

      expect(@data_migration.humanize_filters).to eq([
        { 'condition' => nil, 'value' => 'Support', 'operator' => 'is', 'ff_name' => 'default' }
      ])
    end

    it 'returns humanize filters' do
      filter_hash = [
        { 'condition' => 'responder_id', 'value' => '1', 'operator' => 'is', 'ff_name' => 'responder_id' }
      ]
      allow(filter_hash).to receive(:deep_dup).and_return(filter_hash)
      allow(filter_hash).to receive(:reject!).and_return(filter_hash)
      allow(@data_migration).to receive(:filter_hash).and_return(filter_hash)
      allow(@data_migration).to receive(:values_mappings).and_return({ '1' => 'Open' })
      allow(@data_migration).to receive(:migration_type).and_return(1001)

      expect(@data_migration.humanize_filters).to eq([
        { 'condition' => nil, 'value' => 'Open', 'operator' => 'is', 'ff_name' => 'responder_id' }
      ])
    end

    it 'returns humanize filters' do
      filter_hash = [
        { 'condition' => 'created_at', 'value' => '1', 'operator' => 'is', 'ff_name' => 'default' }
      ]
      allow(filter_hash).to receive(:deep_dup).and_return(filter_hash)
      allow(filter_hash).to receive(:reject!).and_return(filter_hash)
      allow(@data_migration).to receive(:filter_hash).and_return(filter_hash)
      allow(@data_migration).to receive(:values_mappings).and_return({ '1' => 'Open' })
      allow(@data_migration).to receive(:migration_type).and_return(1001)

      expect(@data_migration.humanize_filters).to eq([
        { 'condition' => 'Created', 'value' => '1', 'operator' => 'is', 'ff_name' => 'default' }
      ])
    end

    it 'returns humanize filters' do
      filter_hash = [
        { 'condition' => 'dummy', 'value' => '1', 'operator' => 'is', 'ff_name' => 'default' }
      ]
      allow(filter_hash).to receive(:deep_dup).and_return(filter_hash)
      allow(filter_hash).to receive(:reject!).and_return(filter_hash)
      allow(@data_migration).to receive(:filter_hash).and_return(filter_hash)
      allow(@data_migration).to receive(:values_mappings).and_return({ '1' => 'Open' })
      allow(@data_migration).to receive(:migration_type).and_return(1001)

      expect(@data_migration.humanize_filters).to eq([
        { 'condition' => nil, 'value' => 'Open', 'operator' => 'is', 'ff_name' => 'default' }
      ])
    end
  end

  def create_data_migration
    DataMigration.new
  end
end
