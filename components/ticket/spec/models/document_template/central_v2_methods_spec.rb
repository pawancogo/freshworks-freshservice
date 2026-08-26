# frozen_string_literal: true

require 'spec_helper'
require Rails.root.join('components/document_generator/spec/document_generator_helper.rb')

# Field type constants matching DocumentTemplateForm
FIELD_TYPES = { text: 1, dropdown: 2, checkbox: 5, paragraph: 6, date_time: 7, number: 8, decimal: 13, multi_select_dropdown: 18, lookup: 20 }.freeze

RSpec.describe DocumentTemplate::CentralV2Methods, type: :model do
  include WorkspaceHelper
  include ::DocumentGeneratorHelper

  def form_field(name, label, type, options = {})
    {
      name: name,
      label: label,
      type: FIELD_TYPES[type],
      column_type_blob: true,
      default: false,
      required: false
    }.merge(options)
  end

  before_all do
    @account.reload
    @agent.make_current
    @primary_ws = Workspace.primary_workspace
    @primary_ws.make_current

    # Create document template with a form
    @document_template = build_doc_template(
      attachment: true,
      name: "Central V2 Test Template #{Time.now.to_i}",
      workspace_id: @primary_ws.display_id
    )

    # Define choice IDs for dropdown fields
    @choice_1_id = SecureRandom.uuid
    @choice_2_id = SecureRandom.uuid
    @choice_3_id = SecureRandom.uuid
    @choice_4_id = SecureRandom.uuid

    # Build initial form with fields
    form = @document_template.build_form
    form.fields = [
      form_field('cf_text', 'Text Field', :text, { required: true }),
      form_field('cf_dropdown', 'Dropdown Field', :dropdown, {
        choices: [
          { id: @choice_1_id, value: 'Option 1', position: 1 },
          { id: @choice_2_id, value: 'Option 2', position: 2 }
        ]
      }),
      form_field('cf_lookup', 'Lookup Field', :lookup, {
        field_options: {
          data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:agents].to_s,
          display_attribute: 'name',
          link: '/lookup_choices'
        }
      })
    ]
    form.save!
    @document_template.save!
    @document_template.reload
  end

  before do
    @account.make_current
    @agent.make_current
    @primary_ws.make_current
    allow(Account.current).to receive(:esm_doc_list_view?).and_return(true)

    # Initialize instance variables
    @template = @document_template
    @template.instance_variable_set(:@central_changes, {})
    @template.instance_variable_set(:@form_fields_before, nil)
    @template.instance_variable_set(:@form_fields_after, nil)
  end

  describe '#serialize_form_fields' do
    context 'when form is present' do
      it 'returns serialized fields using blueprint' do
        result = @template.serialize_form_fields

        expect(result).to be_an(Array)
        expect(result.length).to eq(3)
        expect(result.first).to have_key(:label)
        expect(result.first).to have_key(:name)
        expect(result.first).to have_key(:type)
      end

      it 'includes choices for dropdown fields' do
        result = @template.serialize_form_fields
        dropdown_field = result.find { |f| f[:name] == 'cf_dropdown' }

        expect(dropdown_field).to have_key(:choices)
        expect(dropdown_field[:choices]).to be_an(Array)
        expect(dropdown_field[:choices].length).to eq(2)
      end

      it 'includes field_options for lookup fields' do
        result = @template.serialize_form_fields
        lookup_field = result.find { |f| f[:name] == 'cf_lookup' }

        expect(lookup_field).to have_key(:field_options)
        expect(lookup_field[:field_options]).to have_key(:data_source)
        expect(lookup_field[:field_options]).to have_key(:display_attribute)
      end
    end

    context 'when form is not present' do
      it 'returns empty array' do
        # Stub collect_attachment_changes on any instance to avoid nil attachment error during save
        allow_any_instance_of(DocumentTemplate).to receive(:collect_attachment_changes).and_return({})

        template_without_form = build_doc_template(
          name: "Template Without Form #{Time.now.to_i}",
          workspace_id: @primary_ws.display_id,
          attachment: false
        )

        result = template_without_form.serialize_form_fields

        expect(result).to eq([])
      end
    end
  end

  describe '#capture_form_fields_before' do
    it 'sets @form_fields_before with serialized fields' do
      @template.capture_form_fields_before

      expect(@template.instance_variable_get(:@form_fields_before)).to be_an(Array)
      expect(@template.instance_variable_get(:@form_fields_before).length).to eq(3)
    end
  end

  describe '#field_structure_changed?' do
    it 'returns true when field type changed' do
      result = @template.field_structure_changed?(true, false, :text, :dropdown)
      expect(result).to be true
    end

    it 'returns true when required changed' do
      result = @template.field_structure_changed?(false, true, :text, :text)
      expect(result).to be true
    end

    it 'returns true when before field type is dropdown' do
      result = @template.field_structure_changed?(false, false, :dropdown, :text)
      expect(result).to be true
    end

    it 'returns true when before field type is lookup' do
      result = @template.field_structure_changed?(false, false, :lookup, :text)
      expect(result).to be true
    end

    it 'returns true when after field type is dropdown' do
      result = @template.field_structure_changed?(false, false, :text, :dropdown)
      expect(result).to be true
    end

    it 'returns true when after field type is lookup' do
      result = @template.field_structure_changed?(false, false, :text, :lookup)
      expect(result).to be true
    end

    it 'returns false when no structural changes' do
      result = @template.field_structure_changed?(false, false, :text, :text)
      expect(result).to be false
    end
  end

  describe '#field_options_changed?' do
    it 'returns false when options are equal' do
      options = { data_source: '2', display_attribute: 'name' }
      result = @template.field_options_changed?(options, options)
      expect(result).to be false
    end

    it 'returns true when data_source is present in after' do
      before_options = {}
      after_options = { data_source: '2' }
      result = @template.field_options_changed?(before_options, after_options)
      expect(result).to be true
    end

    it 'returns true when display_attribute is present in after' do
      before_options = {}
      after_options = { display_attribute: 'name' }
      result = @template.field_options_changed?(before_options, after_options)
      expect(result).to be true
    end

    it 'returns false when neither data_source nor display_attribute present' do
      before_options = { other_key: 'value' }
      after_options = { other_key: 'different' }
      result = @template.field_options_changed?(before_options, after_options)
      expect(result).to be false
    end
  end

  describe '#find_changed_choices' do
    context 'when choices are added' do
      it 'returns added choices' do
        before_choices = []
        after_choices = [
          { id: @choice_1_id, value: 'New Option', position: 1 }
        ]

        result = @template.find_changed_choices(before_choices, after_choices)

        expect(result).to be_a(Hash)
        expect(result[:before]).to eq([{ id: @choice_1_id, value: nil }])
        expect(result[:after]).to eq(after_choices)
      end
    end

    context 'when choices are removed' do
      it 'returns removed choices' do
        before_choices = [
          { id: @choice_1_id, value: 'Option 1', position: 1 }
        ]
        after_choices = []

        result = @template.find_changed_choices(before_choices, after_choices)

        expect(result).to be_a(Hash)
        expect(result[:before]).to eq(before_choices)
        expect(result[:after]).to eq([{ id: @choice_1_id, value: nil }])
      end
    end

    context 'when choices are modified' do
      it 'returns modified choices' do
        before_choices = [
          { id: @choice_1_id, value: 'Old Value', position: 1 }
        ]
        after_choices = [
          { id: @choice_1_id, value: 'New Value', position: 1 }
        ]

        result = @template.find_changed_choices(before_choices, after_choices)

        expect(result).to be_a(Hash)
        expect(result[:before]).to eq(before_choices)
        expect(result[:after]).to eq(after_choices)
      end
    end

    context 'when choices are unchanged' do
      it 'returns nil' do
        choices = [
          { id: @choice_1_id, value: 'Option 1', position: 1 }
        ]

        result = @template.find_changed_choices(choices, choices)

        expect(result).to be_nil
      end
    end

    context 'when multiple changes occur' do
      it 'returns all changes' do
        before_choices = [
          { id: @choice_1_id, value: 'Option 1', position: 1 },
          { id: @choice_2_id, value: 'Option 2', position: 2 },
          { id: @choice_3_id, value: 'Option 3', position: 3 }
        ]
        after_choices = [
          { id: @choice_1_id, value: 'Modified Option 1', position: 1 },
          { id: @choice_4_id, value: 'New Option 4', position: 4 }
          # choice_2 and choice_3 removed
        ]

        result = @template.find_changed_choices(before_choices, after_choices)

        expect(result).to be_a(Hash)
        # Should include modified choice_1, removed choice_2 and choice_3, added choice_4
        expect(result[:before].length).to eq(4)
        expect(result[:after].length).to eq(4)
      end
    end
  end

  describe '#add_choice_changes' do
    it 'does not add changes for lookup fields' do
      before_changes = {}
      after_changes = {}
      before_choices = [{ id: @choice_1_id, value: 'Option 1' }]
      after_choices = [{ id: @choice_1_id, value: 'Option 2' }]

      @template.add_choice_changes(before_changes, after_changes, :lookup, before_choices, after_choices)

      expect(before_changes).not_to have_key(:choices)
      expect(after_changes).not_to have_key(:choices)
    end

    it 'does not add changes when choices are equal' do
      before_changes = {}
      after_changes = {}
      choices = [{ id: @choice_1_id, value: 'Option 1' }]

      @template.add_choice_changes(before_changes, after_changes, :dropdown, choices, choices)

      expect(before_changes).not_to have_key(:choices)
      expect(after_changes).not_to have_key(:choices)
    end

    it 'adds changes when choices are different' do
      before_changes = {}
      after_changes = {}
      before_choices = [{ id: @choice_1_id, value: 'Option 1' }]
      after_choices = [{ id: @choice_1_id, value: 'Modified Option 1' }]

      @template.add_choice_changes(before_changes, after_changes, :dropdown, before_choices, after_choices)

      expect(before_changes).to have_key(:choices)
      expect(after_changes).to have_key(:choices)
    end

    it 'handles nil choices' do
      before_changes = {}
      after_changes = {}
      after_choices = [{ id: @choice_1_id, value: 'New Option' }]

      @template.add_choice_changes(before_changes, after_changes, :dropdown, nil, after_choices)

      expect(before_changes).to have_key(:choices)
      expect(after_changes).to have_key(:choices)
    end
  end

  describe '#add_field_options_changes' do
    it 'adds changes when field_options changed' do
      before_changes = {}
      after_changes = {}
      before_field_options = { data_source: '2' }
      after_field_options = { data_source: '3' }

      @template.add_field_options_changes(before_changes, after_changes, before_field_options, after_field_options)

      expect(before_changes).to have_key(:field_options)
      expect(after_changes).to have_key(:field_options)
    end

    it 'removes display_attribute for location data source in before' do
      before_changes = {}
      after_changes = {}
      before_field_options = {
        data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:locations].to_s,
        display_attribute: 'name'
      }
      after_field_options = {
        data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:locations].to_s
      }

      @template.add_field_options_changes(before_changes, after_changes, before_field_options, after_field_options)

      expect(before_changes[:field_options]).not_to have_key(:display_attribute)
    end

    it 'removes display_attribute for location data source in after' do
      before_changes = {}
      after_changes = {}
      before_field_options = {
        data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:locations].to_s
      }
      after_field_options = {
        data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:locations].to_s,
        display_attribute: 'name'
      }

      @template.add_field_options_changes(before_changes, after_changes, before_field_options, after_field_options)

      expect(after_changes[:field_options]).not_to have_key(:display_attribute)
    end

    it 'does not mutate original hashes' do
      before_changes = {}
      after_changes = {}
      original_before = { data_source: '2', display_attribute: 'name' }
      original_after = { data_source: '3', display_attribute: 'name' }

      @template.add_field_options_changes(before_changes, after_changes, original_before, original_after)

      expect(original_before).to eq({ data_source: '2', display_attribute: 'name' })
      expect(original_after).to eq({ data_source: '3', display_attribute: 'name' })
    end

    it 'handles nil field_options' do
      before_changes = {}
      after_changes = {}
      after_field_options = { data_source: '2' }

      @template.add_field_options_changes(before_changes, after_changes, nil, after_field_options)

      expect(before_changes[:field_options]).to eq({})
      expect(after_changes[:field_options]).to have_key(:data_source)
    end
  end

  describe '#collect_field_diff_changes' do
    context 'when field type changes' do
      it 'includes type in changes' do
        labels = ['Text Field']
        before_fields = {
          'Text Field' => { label: 'Text Field', type: :text, required: true }
        }
        after_fields = {
          'Text Field' => { label: 'Text Field', type: :dropdown, required: true }
        }

        result = @template.collect_field_diff_changes(labels, before_fields, after_fields)

        expect(result.length).to eq(1)
        expect(result.first[0][:type]).to eq(:text)
        expect(result.first[1][:type]).to eq(:dropdown)
      end
    end

    context 'when required changes' do
      it 'includes required in changes' do
        labels = ['Text Field']
        before_fields = {
          'Text Field' => { label: 'Text Field', type: :text, required: false }
        }
        after_fields = {
          'Text Field' => { label: 'Text Field', type: :text, required: true }
        }

        result = @template.collect_field_diff_changes(labels, before_fields, after_fields)

        expect(result.length).to eq(1)
        expect(result.first[0][:required]).to be false
        expect(result.first[1][:required]).to be true
      end
    end

    context 'when field is created (before_field is nil)' do
      it 'handles create operation' do
        labels = ['New Field']
        before_fields = {}
        after_fields = {
          'New Field' => { label: 'New Field', type: :dropdown, required: false }
        }

        result = @template.collect_field_diff_changes(labels, before_fields, after_fields)

        expect(result.length).to eq(1)
        expect(result.first[0][:label]).to eq('New Field')
        expect(result.first[1][:label]).to eq('New Field')
        expect(result.first[0][:type]).to be_nil
        expect(result.first[1][:type]).to eq(:dropdown)
      end
    end

    context 'when field structure does not change' do
      it 'skips the field' do
        labels = ['Text Field']
        before_fields = {
          'Text Field' => { label: 'Text Field', type: :text, required: true }
        }
        after_fields = {
          'Text Field' => { label: 'Text Field', type: :text, required: true }
        }

        result = @template.collect_field_diff_changes(labels, before_fields, after_fields)

        expect(result).to be_empty
      end
    end

    context 'when only label is present' do
      it 'does not include in changes' do
        labels = ['Text Field']
        before_fields = {
          'Text Field' => { label: 'Text Field', type: :text, required: true }
        }
        after_fields = {
          'Text Field' => { label: 'Text Field', type: :text, required: true }
        }

        result = @template.collect_field_diff_changes(labels, before_fields, after_fields)

        expect(result).to be_empty
      end
    end

    context 'when dropdown field changes' do
      it 'includes choice changes' do
        labels = ['Dropdown Field']
        before_fields = {
          'Dropdown Field' => {
            label: 'Dropdown Field',
            type: :dropdown,
            choices: [{ id: @choice_1_id, value: 'Option 1' }]
          }
        }
        after_fields = {
          'Dropdown Field' => {
            label: 'Dropdown Field',
            type: :dropdown,
            choices: [{ id: @choice_1_id, value: 'Modified Option 1' }]
          }
        }

        result = @template.collect_field_diff_changes(labels, before_fields, after_fields)

        expect(result.length).to eq(1)
        expect(result.first[0]).to have_key(:choices)
        expect(result.first[1]).to have_key(:choices)
      end
    end

    context 'when lookup field changes' do
      it 'includes field_options changes' do
        labels = ['Lookup Field']
        before_fields = {
          'Lookup Field' => {
            label: 'Lookup Field',
            type: :lookup,
            field_options: { data_source: '2' }
          }
        }
        after_fields = {
          'Lookup Field' => {
            label: 'Lookup Field',
            type: :lookup,
            field_options: { data_source: '3', display_attribute: 'name' }
          }
        }

        result = @template.collect_field_diff_changes(labels, before_fields, after_fields)

        expect(result.length).to eq(1)
        expect(result.first[0]).to have_key(:field_options)
        expect(result.first[1]).to have_key(:field_options)
      end
    end
  end

  describe '#collect_form_field_changes' do
    context 'when form_fields_after is not present' do
      it 'returns empty hash' do
        @template.instance_variable_set(:@form_fields_after, nil)

        result = @template.collect_form_field_changes

        expect(result).to eq({})
      end
    end

    context 'when form_fields_after is empty' do
      it 'returns empty hash' do
        @template.instance_variable_set(:@form_fields_after, [])

        result = @template.collect_form_field_changes

        expect(result).to eq({})
      end
    end

    context 'when form_fields_after has changes' do
      it 'returns changes with fields key' do
        before_fields = [
          { label: 'Text Field', type: :text, required: true }
        ]
        after_fields = [
          { label: 'Text Field', type: :dropdown, required: true }
        ]

        @template.instance_variable_set(:@form_fields_before, before_fields)
        @template.instance_variable_set(:@form_fields_after, after_fields)

        result = @template.collect_form_field_changes

        expect(result).to have_key(:fields)
        expect(result[:fields]).to be_an(Array)
      end
    end

    context 'when no actual changes detected' do
      it 'returns empty hash' do
        fields = [
          { label: 'Text Field', type: :text, required: true }
        ]

        @template.instance_variable_set(:@form_fields_before, fields)
        @template.instance_variable_set(:@form_fields_after, fields)

        result = @template.collect_form_field_changes

        expect(result).to eq({})
      end
    end

    context 'when form_fields_before is nil (create operation)' do
      it 'processes all fields in form_fields_after' do
        after_fields = [
          { label: 'New Field 1', type: :text, required: false },
          { label: 'New Field 2', type: :dropdown, required: false }
        ]

        @template.instance_variable_set(:@form_fields_before, nil)
        @template.instance_variable_set(:@form_fields_after, after_fields)

        result = @template.collect_form_field_changes

        # Should process both fields since they are dropdown/lookup types
        expect(result).to have_key(:fields)
      end
    end

    context 'when form_fields_before is present (update operation)' do
      it 'processes only common fields' do
        before_fields = [
          { label: 'Field 1', type: :text, required: true },
          { label: 'Field 2', type: :text, required: true }
        ]
        after_fields = [
          { label: 'Field 1', type: :dropdown, required: true },
          { label: 'Field 3', type: :text, required: false }
        ]

        @template.instance_variable_set(:@form_fields_before, before_fields)
        @template.instance_variable_set(:@form_fields_after, after_fields)

        result = @template.collect_form_field_changes

        # Should only process Field 1 (common to both)
        expect(result).to have_key(:fields)
        expect(result[:fields].length).to eq(1)
      end
    end
  end

  describe '#merge_form_fields_changes' do
    it 'sets @form_fields_after from serialized fields' do
      @template.instance_variable_set(:@central_changes, {})
      @template.instance_variable_set(:@form_fields_after, nil)

      @template.merge_form_fields_changes

      expect(@template.instance_variable_get(:@form_fields_after)).to be_an(Array)
    end

    it 'merges field changes into @central_changes when changes present' do
      before_fields = [
        { label: 'Text Field', type: :text, required: true }
      ]
      after_fields = [
        { label: 'Text Field', type: :dropdown, required: true }
      ]

      @template.instance_variable_set(:@central_changes, { name: %w[Old New] })
      @template.instance_variable_set(:@form_fields_before, before_fields)

      # Stub serialize_form_fields to return our test data
      allow(@template).to receive(:serialize_form_fields).and_return(after_fields)

      @template.merge_form_fields_changes

      expect(@template.instance_variable_get(:@central_changes)).to have_key(:form)
    end

    it 'does not merge when no field changes' do
      @template.instance_variable_set(:@central_changes, { name: %w[Old New] })
      fields = [
        { label: 'Text Field', type: :text, required: true }
      ]
      @template.instance_variable_set(:@form_fields_before, fields)
      @template.instance_variable_set(:@form_fields_after, fields)

      @template.merge_form_fields_changes

      expect(@template.instance_variable_get(:@central_changes)).not_to have_key(:form)
    end

    it 'always sets @form_fields_after from serialize_form_fields' do
      existing_after = [{ label: 'Existing Field', type: :text }]
      @template.instance_variable_set(:@form_fields_after, existing_after)
      @template.instance_variable_set(:@central_changes, {})

      serialized_fields = [{ label: 'Serialized Field', type: :text }]
      allow(@template).to receive(:serialize_form_fields).and_return(serialized_fields)

      @template.merge_form_fields_changes

      # Should always call serialize_form_fields and set @form_fields_after
      expect(@template.instance_variable_get(:@form_fields_after)).to eq(serialized_fields)
      expect(@template).to have_received(:serialize_form_fields)
    end
  end
end
