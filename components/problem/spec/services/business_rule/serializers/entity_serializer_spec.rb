# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Problem::Services::BusinessRule::Serializers::EntitySerializer, type: :service do
  let(:entity) { double('Itil::Problem', workspace: double) }
  let(:options) { { current_action: :update } }
  let(:serializer) { described_class.new(entity: entity, options: options) }

  before do
    allow(entity.workspace).to receive_message_chain(:all_problem_fields_from_cache).and_return([])
  end

  describe '#initialize' do
    it 'sets entity correctly' do
      expect(serializer.entity).to eq(entity)
    end

    it 'sets options correctly' do
      expect(serializer.instance_variable_get(:@options)).to eq(options)
    end

    it 'loads all_problem_fields' do
      expect(serializer.instance_variable_get(:@all_problem_fields)).to be_an(Array)
    end
  end

  describe '#get_custom_fields_as_hash' do
    it 'returns custom_field_values when entity has custom_field' do
      custom_values = { 'field1' => 'value1', 'field2' => 'value2' }
      allow(entity).to receive(:custom_field).and_return(true)
      allow(entity).to receive(:custom_field_values).and_return(custom_values)

      result = serializer.send(:get_custom_fields_as_hash)

      expect(result).to eq(custom_values)
      expect(entity).to have_received(:custom_field_values)
    end

    it 'handles nil entity via safe navigation operator' do
      workspace_double = double('Workspace')
      allow(workspace_double).to receive(:all_problem_fields_from_cache).and_return([])
      entity_nil_custom = double('Entity', workspace: workspace_double)
      allow(entity_nil_custom).to receive(:custom_field).and_return(nil)
      allow(entity_nil_custom).to receive(:custom_field_values).and_return(nil)
      serializer = described_class.new(entity: entity_nil_custom, options: options)

      result = serializer.send(:get_custom_fields_as_hash)

      expect(result).to eq({})
    end

    context 'with move_ws action' do
      let(:options) { { current_action: :move_ws } }

      it 'returns all custom field values without filtering' do
        custom_values = { 'ignored_field' => 'value1', 'global_field' => 'value2' }
        allow(entity).to receive(:custom_field).and_return(true)
        allow(entity).to receive(:custom_field_values).and_return(custom_values)

        result = serializer.send(:get_custom_fields_as_hash)

        expect(result).to eq(custom_values)
      end
    end
  end

  describe '#extract_field_value' do
    it 'handles custom_field_attributes field' do
      custom_values = { 'field1' => 'value1' }
      allow(entity).to receive(:custom_field).and_return(true)
      allow(entity).to receive(:custom_field_values).and_return(custom_values)

      result = {}
      serializer.send(:extract_field_value, :custom_field_attributes, result)

      expect(result['field1']).to eq('value1')
    end

    it 'handles custom_field_attributes with Hash values' do
      custom_values = { 'field1' => { nested: 'value1' } }
      allow(entity).to receive(:custom_field).and_return(true)
      allow(entity).to receive(:custom_field_values).and_return(custom_values)
      allow(serializer).to receive(:populate_nested_field_values)

      result = {}
      serializer.send(:extract_field_value, :custom_field_attributes, result)

      expect(result).to be_present
      expect(serializer).to have_received(:populate_nested_field_values)
    end

    it 'handles custom_field_attributes when values is an array (not a Hash)' do
      allow(entity).to receive(:custom_field).and_return(true)
      allow(entity).to receive(:custom_field_values).and_return([])
      allow(serializer).to receive(:populate_nested_field_values)

      result = {}
      serializer.send(:extract_field_value, :custom_field_attributes, result)

      expect(result).to be_empty
      expect(serializer).to have_received(:populate_nested_field_values).with([], result)
    end

    it 'handles custom_field_attributes when values is not a Hash' do
      allow(entity).to receive(:custom_field).and_return(false)
      allow(serializer).to receive(:populate_nested_field_values)

      result = {}
      serializer.send(:extract_field_value, :custom_field_attributes, result)

      expect(result).to be_empty
      expect(serializer).to have_received(:populate_nested_field_values).with({}, result)
    end

    it 'skips values.each block when values is not a Hash (e.g., String)' do
      allow(entity).to receive(:custom_field).and_return(true)
      allow(entity).to receive(:custom_field_values).and_return('not_a_hash')
      allow(serializer).to receive(:populate_nested_field_values)

      result = {}
      serializer.send(:extract_field_value, :custom_field_attributes, result)

      expect(result).to be_empty
      expect(serializer).to have_received(:populate_nested_field_values).with('not_a_hash', result)
    end

    it 'calls super for non-custom fields' do
      allow(entity).to receive(:status).and_return(1)

      result = {}
      serializer.send(:extract_field_value, :status, result)

      # The super call will handle this
      expect(result['status']).to eq(1)
    end
  end

  describe '#attachments' do
    it 'returns attachment_ids from entity' do
      allow(entity).to receive(:attachment_ids).and_return([1, 2, 3])

      result = serializer.send(:attachments)

      expect(result).to eq([1, 2, 3])
    end
  end

  describe '#get_custom_fields_as_hash' do
    it 'returns custom field values when entity has custom_field' do
      allow(entity).to receive(:custom_field).and_return(true)
      allow(entity).to receive(:custom_field_values).and_return({ 'custom1' => 'value1' })

      result = serializer.send(:get_custom_fields_as_hash)

      expect(result).to eq({ 'custom1' => 'value1' })
    end

    it 'returns empty hash when entity does not have custom_field' do
      allow(entity).to receive(:custom_field).and_return(false)

      result = serializer.send(:get_custom_fields_as_hash)

      expect(result).to eq({})
    end

  end

  describe '#populate_nested_field_values' do
    it 'populates nested field values' do
      field = double('Field', field_type: 'nested_field', name: 'nested_field1')
      allow(entity.workspace).to receive_message_chain(:all_problem_fields_from_cache).and_return([field])
      custom_values = { 'nested_field1' => 'value1' }

      result = {}
      serializer.send(:populate_nested_field_values, custom_values, result)

      expect(result['nested_field1']).to eq('value1')
    end

    it 'handles when entity workspace returns nil fields' do
      workspace_with_nil_fields = double('Workspace')
      allow(workspace_with_nil_fields).to receive(:all_problem_fields_from_cache).and_return(nil)
      entity_without_workspace = double('Entity', workspace: workspace_with_nil_fields)
      serializer_no_workspace = described_class.new(entity: entity_without_workspace, options: options)
      result = {}

      expect { serializer_no_workspace.send(:populate_nested_field_values, {}, result) }.not_to raise_error
      expect(result).to eq({})
    end

    it 'returns result early when entity does not respond to workspace' do
      workspace = double('Workspace', all_problem_fields_from_cache: [])
      entity_no_workspace = double('Entity', workspace: workspace)
      allow(entity_no_workspace).to receive(:respond_to?).with(:workspace).and_return(false)
      serializer_no_workspace = described_class.new(entity: entity_no_workspace, options: options)
      result = { existing: 'value' }

      returned = serializer_no_workspace.send(:populate_nested_field_values, {}, result)

      expect(returned).to eq(result)
      expect(result).to eq({ existing: 'value' })
    end

    it 'populates nested field values only for nested_field type' do
      nested_field = double('Field', field_type: 'nested_field', name: 'category')
      text_field = double('Field', field_type: 'custom_text', name: 'custom_text1')
      allow(entity.workspace).to receive_message_chain(:all_problem_fields_from_cache).and_return([nested_field, text_field])
      custom_values = { 'category' => 'cat1', 'custom_text1' => 'text1' }

      result = {}
      serializer.send(:populate_nested_field_values, custom_values, result)

      expect(result).to have_key('category')
    end
  end
end
