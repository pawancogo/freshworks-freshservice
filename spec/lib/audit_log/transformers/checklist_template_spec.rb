# frozen_string_literal: true

require 'spec_helper'

describe AuditLog::Transformers::ChecklistTemplate, type: :unit do
  let(:base_entry) do
    {
      content: {
        properties: {},
        changes: {}
      },
      action: 'create',
      actor: { name: 'Test Actor' }
    }
  end

  let(:transformer) { described_class.new(base_entry) }

  before do
    # Stub I18n translations to return formatted strings with interpolated values
    allow(I18n).to receive(:t).and_call_original
    allow(I18n).to receive(:t).with('audit_log.checklist_template.description.create', anything) do |_key, options|
      "Created the checklist template <strong>#{options[:name]}</strong>"
    end
    allow(I18n).to receive(:t).with('audit_log.checklist_template.description.delete', anything) do |_key, options|
      "Deleted the checklist template <strong>#{options[:name]}</strong>"
    end
    allow(I18n).to receive(:t).with('audit_log.checklist_template.description.update.generic_template', anything) do |_key, options|
      "Updated the checklist template <strong>#{options[:name]}</strong>"
    end
    allow(I18n).to receive(:t).with('audit_log.checklist_template.description.update.enabled', anything) do |_key, options|
      "Enabled the checklist template <strong>#{options[:name]}</strong>"
    end
    allow(I18n).to receive(:t).with('audit_log.checklist_template.description.update.disabled', anything) do |_key, options|
      "Disabled the checklist template <strong>#{options[:name]}</strong>"
    end
    allow(I18n).to receive(:t).with('audit_log.checklist_template.description.update.name', anything) do |_key, options|
      "Modified the name from <strong>#{options[:old_name]}</strong> to <strong>#{options[:new_name]}</strong>"
    end
    allow(I18n).to receive(:t).with('audit_log.checklist_template.description.update.description', anything) do |_key, options|
      "Modified the description from <strong>#{options[:old_value]}</strong> to <strong>#{options[:new_value]}</strong>"
    end
    allow(I18n).to receive(:t).with('audit_log.checklist_template.description.update.added_item', anything) do |_key, options|
      "Added the checklist item <strong>#{options[:item_name]}</strong>"
    end
    allow(I18n).to receive(:t).with('audit_log.checklist_template.description.update.removed_item', anything) do |_key, options|
      "Removed the checklist item <strong>#{options[:item_name]}</strong>"
    end
    allow(I18n).to receive(:t).with('audit_log.checklist_template.description.update.marked_mandatory', anything) do |_key, options|
      "Marked the checklist item <strong>#{options[:item_name]}</strong> as mandatory"
    end
    allow(I18n).to receive(:t).with('audit_log.checklist_template.description.update.removed_mandatory', anything) do |_key, options|
      "Removed mandatory requirement for <strong>#{options[:item_name]}</strong>"
    end
    allow(I18n).to receive(:t).with('audit_log.checklist_template.description.update.modified_item', anything) do |_key, options|
      "Modified the checklist item from <strong>#{options[:old_value]}</strong> to <strong>#{options[:new_value]}</strong>"
    end
  end

  describe '#initialize' do
    it 'initializes with entry and options' do
      expect(transformer).to be_a(AuditLog::Transformers::Base)
      expect(transformer.instance_variable_get(:@entry)).to eq(base_entry)
    end
  end

  describe '#transform_description' do
    it 'calls transform_checklist_template' do
      allow(transformer).to receive(:transform_checklist_template).and_return(['test'])
      expect(transformer.transform_description).to eq(['test'])
    end
  end

  describe '#transform_checklist_template' do
    context 'when action is create' do
      let(:entry) do
        {
          content: {
            properties: { name: 'Test Checklist' },
            changes: {}
          },
          action: 'create',
          actor: { name: 'Test Actor' }
        }
      end

      it 'calls handle_create' do
        transformer = described_class.new(entry)
        result = transformer.transform_description
        expect(result).to be_an(Array)
        expect(result.first).to include('Test Checklist')
      end

      it 'returns empty array when name is blank' do
        entry[:content][:properties][:name] = nil
        transformer = described_class.new(entry)
        result = transformer.transform_description
        expect(result).to eq([])
      end
    end

    context 'when action is destroy' do
      let(:entry) do
        {
          content: {
            properties: { name: 'Test Checklist' },
            changes: {}
          },
          action: 'destroy',
          actor: { name: 'Test Actor' }
        }
      end

      it 'calls handle_delete' do
        transformer = described_class.new(entry)
        result = transformer.transform_description
        expect(result).to be_an(Array)
        expect(result.first).to include('Test Checklist')
      end

      it 'returns empty string when name is blank' do
        entry[:content][:properties][:name] = nil
        transformer = described_class.new(entry)
        result = transformer.transform_description
        expect(result).to eq([''])
      end
    end

    context 'when action is update' do
      let(:entry) do
        {
          content: {
            properties: { name: 'Test Checklist' },
            changes: {}
          },
          action: 'update',
          actor: { name: 'Test Actor' }
        }
      end

      it 'calls handle_update' do
        transformer = described_class.new(entry)
        result = transformer.transform_description
        expect(result).to be_an(Array)
      end
    end

    context 'when action is unsupported' do
      let(:entry) do
        {
          content: {
            properties: { name: 'Test Checklist' },
            changes: {}
          },
          action: 'archive',
          actor: { name: 'Test Actor' }
        }
      end

      it 'returns an empty array' do
        transformer = described_class.new(entry)
        expect(transformer.transform_description).to eq([])
      end
    end
  end

  describe '#extract_properties' do
    it 'returns properties from entry' do
      entry = {
        content: {
          properties: { name: 'Test' },
          changes: {}
        }
      }
      transformer = described_class.new(entry)
      expect(transformer.send(:extract_properties)).to eq({ name: 'Test' })
    end

    it 'returns empty hash when properties are missing' do
      entry = { content: { changes: {} } }
      transformer = described_class.new(entry)
      expect(transformer.send(:extract_properties)).to eq({})
    end
  end

  describe '#extract_changes' do
    it 'returns changes from entry' do
      entry = {
        content: {
          properties: {},
          changes: { name: %w[Old New] }
        }
      }
      transformer = described_class.new(entry)
      expect(transformer.send(:extract_changes)).to eq({ name: %w[Old New] })
    end

    it 'returns empty hash when changes are missing' do
      entry = { content: { properties: {} } }
      transformer = described_class.new(entry)
      expect(transformer.send(:extract_changes)).to eq({})
    end
  end

  describe '#handle_create' do
    it 'returns creation message with name' do
      properties = { name: 'Test Checklist' }
      result = transformer.send(:handle_create, properties)
      expect(result).to be_an(Array)
      expect(result.first).to include('Test Checklist')
    end

    it 'returns empty array when name is blank' do
      properties = { name: nil }
      result = transformer.send(:handle_create, properties)
      expect(result).to eq([])
    end
  end

  describe '#handle_delete' do
    it 'returns deletion message with name' do
      properties = { name: 'Test Checklist' }
      result = transformer.send(:handle_delete, properties)
      expect(result).to include('Test Checklist')
    end

    it 'returns empty string when name is blank' do
      properties = { name: nil }
      result = transformer.send(:handle_delete, properties)
      expect(result).to eq('')
    end
  end

  describe '#handle_update' do
    let(:properties) { { name: 'Test Checklist' } }
    let(:changes) { {} }

    it 'returns generic template message when no specific changes' do
      result = transformer.send(:handle_update, changes, properties)
      expect(result).to eq([])
    end

    it 'returns empty array when checklist name is blank' do
      properties[:name] = nil
      result = transformer.send(:handle_update, changes, properties)
      expect(result).to eq([])
    end

    context 'with item changes' do
      let(:changes) do
        {
          items: {
            added: [{ id: '1', title: 'New Item' }],
            removed: [],
            updated: []
          }
        }
      end

      it 'includes item changes in result' do
        result = transformer.send(:handle_update, changes, properties)
        expect(result.length).to be > 1
      end
    end

    context 'with state changes' do
      let(:changes) do
        {
          state_name: %w[disabled enabled]
        }
      end

      it 'includes state changes in result' do
        result = transformer.send(:handle_update, changes, properties)
        expect(result.length).to be == 1
      end
    end

    context 'with attribute changes' do
      let(:changes) do
        {
          name: ['Old Name', 'New Name']
        }
      end

      it 'includes attribute changes in result' do
        result = transformer.send(:handle_update, changes, properties)
        expect(result.length).to be > 1
      end
    end
  end

  describe '#handle_items_changes' do
    it 'returns empty array when items key is missing' do
      changes = {}
      properties = {}
      result = transformer.send(:handle_items_changes, changes, properties)
      expect(result).to eq([])
    end

    it 'calls handle_checklist_items_changes when items key exists' do
      changes = { items: { added: [] } }
      properties = {}
      result = transformer.send(:handle_items_changes, changes, properties)
      expect(result).to be_an(Array)
    end
  end

  describe '#handle_state_changes' do
    let(:checklist_name) { 'Test Checklist' }

    it 'returns empty array when no state_name change' do
      changes = {}
      result = transformer.send(:handle_state_changes, changes, checklist_name)
      expect(result).to eq([])
    end

    it 'handles enabled state change' do
      changes = { state_name: %w[disabled enabled] }
      result = transformer.send(:handle_state_changes, changes, checklist_name)
      expect(result).not_to be_empty
    end

    it 'handles disabled state change' do
      changes = { state_name: %w[enabled disabled] }
      result = transformer.send(:handle_state_changes, changes, checklist_name)
      expect(result).not_to be_empty
    end

    it 'skips when old and new state are same' do
      changes = { state_name: %w[enabled enabled] }
      result = transformer.send(:handle_state_changes, changes, checklist_name)
      expect(result).to eq([])
    end

    it 'skips when new state is not enabled or disabled' do
      changes = { state_name: %w[enabled archived] }
      result = transformer.send(:handle_state_changes, changes, checklist_name)
      expect(result).to eq([])
    end
  end

  describe '#handle_attribute_changes' do
    let(:checklist_name) { 'Test Checklist' }

    it 'handles name change' do
      changes = { name: ['Old Name', 'New Name'] }
      result = transformer.send(:handle_attribute_changes, changes, checklist_name)
      expect(result).not_to be_empty
    end

    it 'handles description change' do
      changes = { description: ['Old Desc', 'New Desc'] }
      result = transformer.send(:handle_attribute_changes, changes, checklist_name)
      expect(result).not_to be_empty
    end

    it 'returns empty array when no name or description changes' do
      changes = { other_attr: %w[Old New] }
      result = transformer.send(:handle_attribute_changes, changes, checklist_name)
      expect(result).to eq([])
    end
  end

  describe '#handle_name_change' do
    it 'returns translation when names differ' do
      state_change = ['Old Name', 'New Name']
      result = transformer.send(:handle_name_change, state_change)
      expect(result).not_to be_nil
    end

    it 'returns nil when names are same' do
      state_change = ['Same Name', 'Same Name']
      result = transformer.send(:handle_name_change, state_change)
      expect(result).to be_nil
    end
  end

  describe '#handle_description_change' do
    it 'returns translation when descriptions differ' do
      state_change = ['Old Desc', 'New Desc']
      result = transformer.send(:handle_description_change, state_change)
      expect(result).not_to be_nil
    end

    it 'handles nil values' do
      state_change = [nil, 'New Desc']
      result = transformer.send(:handle_description_change, state_change)
      expect(result).not_to be_nil
    end

    it 'returns nil when descriptions are same' do
      state_change = ['Same Desc', 'Same Desc']
      result = transformer.send(:handle_description_change, state_change)
      expect(result).to be_nil
    end
  end

  describe '#handle_checklist_items_changes' do
    let(:properties) { { items: [] } }

    it 'returns empty array when items_changes is not a hash' do
      items_changes = []
      result = transformer.send(:handle_checklist_items_changes, items_changes, properties)
      expect(result).to eq([])
    end

    it 'handles added items' do
      items_changes = {
        added: [{ id: '1', title: 'New Item' }],
        removed: [],
        updated: []
      }
      result = transformer.send(:handle_checklist_items_changes, items_changes, properties)
      expect(result).not_to be_empty
    end

    it 'handles removed items' do
      items_changes = {
        added: [],
        removed: [{ id: '1', title: 'Removed Item' }],
        updated: []
      }
      result = transformer.send(:handle_checklist_items_changes, items_changes, properties)
      expect(result).not_to be_empty
    end

    it 'handles updated items' do
      items_changes = {
        added: [],
        removed: [],
        updated: [{ id: '1', mandatory: [false, true] }]
      }
      properties[:items] = [{ id: '1', title: 'Item 1' }]
      result = transformer.send(:handle_checklist_items_changes, items_changes, properties)
      expect(result).not_to be_empty
    end
  end

  describe '#handle_added_items_from_hash' do
    it 'returns empty array when added key is missing' do
      items_changes = {}
      result = transformer.send(:handle_added_items_from_hash, items_changes)
      expect(result).to eq([])
    end

    it 'returns empty array when added items are not an array' do
      items_changes = { added: { id: '1', title: 'Item 1' } }
      result = transformer.send(:handle_added_items_from_hash, items_changes)
      expect(result).to eq([])
    end

    it 'handles added items with titles' do
      items_changes = {
        added: [
          { id: '1', title: 'Item 1' },
          { id: '2', title: 'Item 2' }
        ]
      }
      result = transformer.send(:handle_added_items_from_hash, items_changes)
      expect(result.length).to eq(2)
    end

    it 'skips items without titles' do
      items_changes = {
        added: [
          { id: '1', title: nil },
          { id: '2', title: 'Item 2' }
        ]
      }
      result = transformer.send(:handle_added_items_from_hash, items_changes)
      # flat_map with next returns nil for skipped items, so we check compacted result
      expect(result.compact.length).to eq(1)
      expect(result).to include(nil)
    end

    it 'includes marked_mandatory message when added item has mandatory true' do
      items_changes = {
        added: [
          { id: '1', title: 'Mandatory Item', mandatory: true }
        ]
      }
      result = transformer.send(:handle_added_items_from_hash, items_changes)
      expect(result.compact.length).to eq(2)
      expect(result.first).to include('Mandatory Item')
      expect(result.last).to include('mandatory')
    end

    it 'does not include marked_mandatory message when mandatory is false' do
      items_changes = {
        added: [
          { id: '1', title: 'Regular Item', mandatory: false }
        ]
      }
      result = transformer.send(:handle_added_items_from_hash, items_changes)
      expect(result.compact.length).to eq(1)
      expect(result.first).to include('Regular Item')
    end

    it 'does not include marked_mandatory message when mandatory is absent' do
      items_changes = {
        added: [
          { id: '1', title: 'Regular Item' }
        ]
      }
      result = transformer.send(:handle_added_items_from_hash, items_changes)
      expect(result.compact.length).to eq(1)
      expect(result.first).to include('Regular Item')
    end
  end

  describe '#handle_removed_items_from_hash' do
    it 'returns empty array when removed key is missing' do
      items_changes = {}
      result = transformer.send(:handle_removed_items_from_hash, items_changes)
      expect(result).to eq([])
    end

    it 'returns empty array when removed items are not an array' do
      items_changes = { removed: { id: '1', title: 'Item 1' } }
      result = transformer.send(:handle_removed_items_from_hash, items_changes)
      expect(result).to eq([])
    end

    it 'handles removed items with titles' do
      items_changes = {
        removed: [
          { id: '1', title: 'Item 1' },
          { id: '2', title: 'Item 2' }
        ]
      }
      result = transformer.send(:handle_removed_items_from_hash, items_changes)
      expect(result.length).to eq(2)
    end

    it 'skips items without titles' do
      items_changes = {
        removed: [
          { id: '1', title: nil },
          { id: '2', title: 'Item 2' }
        ]
      }
      result = transformer.send(:handle_removed_items_from_hash, items_changes)
      # map with next returns nil for skipped items, so we check compacted result
      expect(result.compact.length).to eq(1)
      expect(result).to include(nil)
    end
  end

  describe '#handle_updated_items_from_hash' do
    let(:properties) { { items: [{ id: '1', title: 'Item 1' }] } }

    it 'returns empty array when updated key is missing' do
      items_changes = {}
      result = transformer.send(:handle_updated_items_from_hash, items_changes, properties)
      expect(result).to eq([])
    end

    it 'returns empty array when updated items are not an array' do
      items_changes = { updated: { id: '1', mandatory: [false, true] } }
      result = transformer.send(:handle_updated_items_from_hash, items_changes, properties)
      expect(result).to eq([])
    end

    it 'handles updated items with mandatory changes' do
      items_changes = {
        updated: [
          { id: '1', mandatory: [false, true] }
        ]
      }
      result = transformer.send(:handle_updated_items_from_hash, items_changes, properties)
      expect(result).not_to be_empty
    end

    it 'handles updated items with title changes' do
      items_changes = {
        updated: [
          { id: '1', title: ['Old Title', 'New Title'] }
        ]
      }
      result = transformer.send(:handle_updated_items_from_hash, items_changes, properties)
      expect(result).not_to be_empty
    end
  end

  describe '#process_updated_item_changes' do
    let(:properties) { { items: [{ id: '1', title: 'Item 1' }] } }

    it 'returns empty array when item_changes is not a hash' do
      item_changes = []
      result = transformer.send(:process_updated_item_changes, item_changes, properties)
      expect(result).to eq([])
    end

    it 'handles mandatory change from false to true' do
      item_changes = { id: '1', mandatory: [false, true] }
      result = transformer.send(:process_updated_item_changes, item_changes, properties)
      expect(result).not_to be_empty
    end

    it 'handles mandatory change from true to false' do
      item_changes = { id: '1', mandatory: [true, false] }
      result = transformer.send(:process_updated_item_changes, item_changes, properties)
      expect(result).not_to be_empty
    end

    it 'skips when mandatory values are same' do
      item_changes = { id: '1', mandatory: [true, true] }
      result = transformer.send(:process_updated_item_changes, item_changes, properties)
      expect(result).to eq([])
    end

    it 'handles title change' do
      item_changes = { id: '1', title: ['Old Title', 'New Title'] }
      result = transformer.send(:process_updated_item_changes, item_changes, properties)
      expect(result).not_to be_empty
    end

    it 'handles name change' do
      item_changes = { id: '1', name: ['Old Name', 'New Name'] }
      result = transformer.send(:process_updated_item_changes, item_changes, properties)
      expect(result).not_to be_empty
    end
  end

  describe '#handle_mandatory_change' do
    let(:properties) { { items: [{ id: '1', title: 'Item 1' }] } }

    it 'returns empty array when mandatory key is missing' do
      item_changes = { id: '1' }
      result = transformer.send(:handle_mandatory_change, item_changes, properties)
      expect(result).to eq([])
    end

    it 'returns empty array when mandatory values are same' do
      item_changes = { id: '1', mandatory: [true, true] }
      result = transformer.send(:handle_mandatory_change, item_changes, properties)
      expect(result).to eq([])
    end

    it 'returns empty array when item name is blank' do
      properties[:items] = [{ id: '2', title: 'Item 2' }]
      item_changes = { id: '1', mandatory: [false, true] }
      result = transformer.send(:handle_mandatory_change, item_changes, properties)
      expect(result).to eq([])
    end

    it 'handles mandatory change to true' do
      item_changes = { id: '1', mandatory: [false, true] }
      result = transformer.send(:handle_mandatory_change, item_changes, properties)
      expect(result).not_to be_empty
    end

    it 'handles mandatory change to false' do
      item_changes = { id: '1', mandatory: [true, false] }
      result = transformer.send(:handle_mandatory_change, item_changes, properties)
      expect(result).not_to be_empty
    end
  end

  describe '#handle_title_or_name_change' do
    it 'calls handle_title_change when title key exists' do
      item_changes = { title: %w[Old New] }
      result = transformer.send(:handle_title_or_name_change, item_changes)
      expect(result).not_to be_empty
    end

    it 'calls handle_name_change_for_item when name key exists' do
      item_changes = { name: %w[Old New] }
      result = transformer.send(:handle_title_or_name_change, item_changes)
      expect(result).not_to be_empty
    end

    it 'returns empty array when neither title nor name key exists' do
      item_changes = { other: %w[Old New] }
      result = transformer.send(:handle_title_or_name_change, item_changes)
      expect(result).to eq([])
    end
  end

  describe '#handle_title_change' do
    it 'returns translation when titles differ' do
      title_change = ['Old Title', 'New Title']
      result = transformer.send(:handle_title_change, title_change)
      expect(result).not_to be_empty
    end

    it 'returns empty array when titles are same' do
      title_change = ['Same Title', 'Same Title']
      result = transformer.send(:handle_title_change, title_change)
      expect(result).to eq([])
    end

    it 'returns empty array when old title is blank' do
      title_change = [nil, 'New Title']
      result = transformer.send(:handle_title_change, title_change)
      expect(result).to eq([])
    end

    it 'returns empty array when new title is blank' do
      title_change = ['Old Title', nil]
      result = transformer.send(:handle_title_change, title_change)
      expect(result).to eq([])
    end
  end

  describe '#handle_name_change_for_item' do
    it 'returns translation when names differ' do
      name_change = ['Old Name', 'New Name']
      result = transformer.send(:handle_name_change_for_item, name_change)
      expect(result).not_to be_empty
    end

    it 'returns empty array when names are same' do
      name_change = ['Same Name', 'Same Name']
      result = transformer.send(:handle_name_change_for_item, name_change)
      expect(result).to eq([])
    end

    it 'returns empty array when old name is blank' do
      name_change = [nil, 'New Name']
      result = transformer.send(:handle_name_change_for_item, name_change)
      expect(result).to eq([])
    end

    it 'returns empty array when new name is blank' do
      name_change = ['Old Name', nil]
      result = transformer.send(:handle_name_change_for_item, name_change)
      expect(result).to eq([])
    end
  end

  describe '#extract_item_name_from_properties' do
    let(:properties) do
      {
        items: [
          { id: '1', title: 'Item 1' },
          { id: '2', title: 'Item 2' }
        ]
      }
    end

    it 'returns title when item is found' do
      result = transformer.send(:extract_item_name_from_properties, '1', properties)
      expect(result).to eq('Item 1')
    end

    it 'returns nil when item_id is blank' do
      result = transformer.send(:extract_item_name_from_properties, nil, properties)
      expect(result).to be_nil
    end

    it 'returns nil when properties is not a hash' do
      result = transformer.send(:extract_item_name_from_properties, '1', [])
      expect(result).to be_nil
    end

    it 'returns nil when items is not an array' do
      properties[:items] = {}
      result = transformer.send(:extract_item_name_from_properties, '1', properties)
      expect(result).to be_nil
    end

    it 'returns nil when item is not found' do
      result = transformer.send(:extract_item_name_from_properties, '999', properties)
      expect(result).to be_nil
    end

    it 'returns nil when item is not found' do
      properties[:items] = [{ id: '999', title: 'Other Item' }]
      result = transformer.send(:extract_item_name_from_properties, '1', properties)
      expect(result).to be_nil
    end

    it 'handles items array with non-hash elements' do
      # Items array may contain non-hash elements, transformer should skip them
      properties[:items] = ['not a hash', { id: '1', title: 'Item 1' }, 123]
      result = transformer.send(:extract_item_name_from_properties, '1', properties)
      expect(result).to eq('Item 1')
    end
  end

  describe '#item_id' do
    it 'returns id from item hash' do
      item = { id: '123' }
      result = transformer.send(:item_id, item)
      expect(result).to eq('123')
    end

    it 'returns nil when item is not a hash' do
      result = transformer.send(:item_id, [])
      expect(result).to be_nil
    end
  end

  describe '#item_name_from_item' do
    it 'returns title from item hash' do
      item = { title: 'Test Item' }
      result = transformer.send(:item_name_from_item, item)
      expect(result).to eq('Test Item')
    end

    it 'returns nil when item is not a hash' do
      result = transformer.send(:item_name_from_item, [])
      expect(result).to be_nil
    end
  end
end
