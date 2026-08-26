# frozen_string_literal: true

require 'spec_helper'

RSpec.describe WorkspaceFormFieldBlueprint, type: :serializer do
  let(:mock_choice) do
      double('Choice',
           id: 1,
           type: nil,
           internal_name: nil,
           value: 'Active',
           position: 1,
           custom: false,
           dependent_ids: {},
           choice_options: {},
           field_id: '',
           deleted: false)
    end

  let(:mock_choice_without_deleted) do
    double('Choice',
           id: 1,
           type: nil,
           internal_name: nil,
           value: 'Active',
           position: 1,
           custom: false,
           dependent_ids: {},
           choice_options: {},
           field_id: '')
  end

  let(:mock_deep_nested_field) do
    double('DeepNestedField',
           id: 2,
           name: 'deep_nested_field',
           label: 'deep Nested Field',
           placeholder: 'Enter deep nested value',
           default: '',
           position: 2,
           editable: true,
           deleted: false,
           required: true,
           visible: true,
           custom: false,
           dom_type: 'nested',
           type: 'nested',
           field_options: {},
           parent_id: 1,
           regex: nil,
           hint: nil,
           column_name: nil,
           column_type_blob: nil,
           choices: [],
           fields: [],
           custom?: false)
  end

  let(:mock_nested_field) do
    double('NestedField',
           id: 2,
           name: 'nested_field',
           label: 'Nested Field',
           placeholder: 'Enter nested value',
           default: '',
           position: 2,
           editable: true,
           deleted: false,
           required: true,
           visible: true,
           custom: false,
           dom_type: 'nested',
           type: 'nested',
           field_options: {},
           parent_id: 1,
           regex: nil,
           hint: nil,
           column_name: nil,
           column_type_blob: nil,
           choices: [mock_choice],
           fields: [mock_deep_nested_field],
           custom?: false,
           created_at: nil,
           updated_at: nil)
  end

  let(:mock_field) do
    double('Field',
           id: 1,
           name: 'test_field',
           label: 'Test Field',
           placeholder: 'Enter value',
           default: '',
           position: 1,
           editable: true,
           deleted: false,
           required: true,
           visible: true,
           custom: false,
           dom_type: 'section',
           type: 'text',
           field_options: {},
           parent_id: nil,
           regex: nil,
           hint: nil,
           column_name: nil,
           column_type_blob: nil,
           fields: [mock_nested_field],
           choices: [],
           custom?: false)
  end

  let(:mock_field_with_no_choice) do
    double('Field',
           id: 1,
           name: 'test_field',
           label: 'Test Field',
           placeholder: 'Enter value',
           default: '',
           position: 1,
           editable: true,
           deleted: false,
           required: true,
           visible: true,
           custom: false,
           dom_type: 'section',
           type: 'text',
           field_options: {},
           parent_id: nil,
           regex: nil,
           hint: nil,
           column_name: nil,
           column_type_blob: nil,
           fields: [mock_nested_field],
           choices: nil,
           custom?: false,
           created_at: nil,
           updated_at: nil)
  end

  describe 'view :private_api' do
    it 'serializes top-level fields correctly' do
      serialized_data = described_class.render_as_hash(mock_field, view: :private_api)

      expect(serialized_data[:id]).to eq(mock_field.id)
      expect(serialized_data[:name]).to eq(mock_field.name)
      expect(serialized_data[:default]).to eq(mock_field.default)
      expect(serialized_data[:position]).to eq(mock_field.position)
      expect(serialized_data[:deleted]).to eq(mock_field.deleted)
      expect(serialized_data[:required]).to eq(mock_field.required)
      expect(serialized_data[:visible]).to eq(mock_field.visible)
      expect(serialized_data[:custom]).to eq(mock_field.custom)
      expect(serialized_data[:label]).to eq(mock_field.label)
      expect(serialized_data[:placeholder]).to eq(mock_field.placeholder)
      expect(serialized_data[:dom_type]).to eq(mock_field.dom_type)
      expect(serialized_data[:type]).to eq(mock_field.type)
    end

    it 'handles empty or missing translations gracefully' do
      empty_field = mock_field.clone
      allow(empty_field).to receive(:label).and_return('')
      allow(empty_field).to receive(:placeholder).and_return('')

      serialized_data = described_class.render_as_hash(empty_field, view: :private_api)

      expect(serialized_data[:label]).to eq('')
      expect(serialized_data[:placeholder]).to eq('')
    end

    it 'handles custom fields gracefully' do
      custom_field = mock_field.clone
      allow(custom_field).to receive(:custom?).and_return(true)
      allow(custom_field).to receive(:custom).and_return(true)

      serialized_data = described_class.render_as_hash(custom_field, view: :private_api)

      expect(serialized_data[:custom]).to be true
    end

    it 'serializes deeply nested structures' do
      serialized_data = described_class.render_as_hash(mock_field, view: :private_api)

      nested_field = serialized_data[:fields].first
      expect(nested_field[:id]).to eq(mock_nested_field.id)
      expect(nested_field[:fields]).to be_an(Array)
      expect(nested_field[:fields].first[:id]).to eq(mock_deep_nested_field.id)
    end

    it 'filters out deleted nested fields' do
      allow(mock_nested_field).to receive(:deleted).and_return(true)
      serialized_data = described_class.render_as_hash(mock_field, view: :private_api)

      expect(serialized_data[:fields]).to be_empty
    end

    it 'filters out deleted choices' do
      field_with_choices = mock_nested_field.clone
      deleted_choice = mock_choice.clone
      allow(deleted_choice).to receive(:deleted).and_return(true)
      allow(field_with_choices).to receive(:choices).and_return([deleted_choice])

      serialized_data = described_class.render_as_hash(field_with_choices, view: :private_api)

      expect(serialized_data[:choices]).to be_empty
    end

    it 'filters out deleted choices 2 private_api' do
      field_with_choices = mock_nested_field.clone
      deleted_choice = mock_choice.clone
      allow(deleted_choice).to receive(:deleted).and_return(true)
      allow(field_with_choices).to receive(:choices).and_return([deleted_choice])
      serialized_data = described_class.render_as_hash(field_with_choices, view: :private_api)

      expect(serialized_data[:choices]).to be_empty
    end

    it 'filters out deleted choices 2 public_api' do
      field_with_choices = mock_nested_field.clone
      deleted_choice = mock_choice.clone
      allow(deleted_choice).to receive(:deleted).and_return(true)
      allow(field_with_choices).to receive(:choices).and_return([deleted_choice])

      serialized_data = described_class.render_as_hash(field_with_choices, view: :public_api)

      expect(serialized_data[:choices]).to be_empty
    end

    it 'filters out invalid choices private_api' do
      field_with_choices = mock_nested_field.clone
      allow(field_with_choices).to receive(:choices).and_return([mock_choice_without_deleted])
      serialized_data = described_class.render_as_hash(field_with_choices, view: :private_api)

      expect(serialized_data[:choices]).not_to be_empty
    end

    it 'filters out invalid choices public_api' do
      field_with_choices = mock_nested_field.clone
      allow(field_with_choices).to receive(:choices).and_return([mock_choice_without_deleted])

      serialized_data = described_class.render_as_hash(field_with_choices, view: :public_api)

      expect(serialized_data[:choices]).not_to be_empty
    end

    it 'filters out nil choices 3 private_api' do
      field_with_choices = mock_field_with_no_choice.clone
      serialized_data = described_class.render_as_hash(field_with_choices, view: :private_api)

      expect(serialized_data[:choices]).to be_empty
    end

    it 'filters out nil choices 3 public_api' do
      field_with_choices = mock_field_with_no_choice.clone
      serialized_data = described_class.render_as_hash(field_with_choices, view: :public_api)

      expect(serialized_data[:choices]).to be_empty
    end

    it 'handles nil choices gracefully' do
      field_without_choices = mock_field.clone
      allow(field_without_choices).to receive(:choices).and_return(nil)

      serialized_data = described_class.render_as_hash(field_without_choices, view: :private_api)

      expect(serialized_data[:choices]).to be_empty
    end

    it 'includes all specified fields in the serialization' do
      serialized_data = described_class.render_as_hash(mock_field, view: :private_api)

      expected_fields = [:id, :name, :label, :placeholder, :default, :position,
                         :editable, :deleted, :required, :visible, :custom,
                         :dom_type, :type, :field_options, :parent_id, :regex,
                         :hint, :column_name, :column_type_blob]

      expect(serialized_data.keys).to include(*expected_fields)
    end
  end
end
