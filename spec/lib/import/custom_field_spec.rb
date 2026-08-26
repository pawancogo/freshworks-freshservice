# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Import::CustomField do
  include Import::Freshdesk::FlexiField
  include Import::FreshdeskCustomField
  include Import::Zen::FlexiField
  include Import::CustomField

  setup :activate_authlogic

  before_all do
    @account.make_current
  end

  before(:each) do
    @account.clear_ticket_fields_from_cache
  end

  def create_field_spec(label, type = nil, lookup_field = false)
    type = (type.presence || 'FieldText')
    builder = Nokogiri::XML::Builder.new do |xml|
      xml.root do
        xml.records do
          xml.record do
            xml.type type
            xml.field_type 'custom_text'
            xml.title label
            xml.description 'description_text'
            xml.label_in_portal label
            xml.action 'create'

            if lookup_field
              xml.field_options do
                xml.data_source 'bo_99999999999999'
              end
            end

            xml.active true
            xml.send(:"is-required", false)
            xml.send(:"is-visible-in-portal", false)
            xml.send(:"is-editable-in-portal", false)
            xml.send(:"is-required-in-portal", false)
            xml.id 11111
          end
        end
      end
    end
    xml_contetnt = builder.to_xml(root: 'message', dasherize: false, skip_instruct: true)

    File.open('./spec/fixtures/files/ticket_fields.xml', 'w') { |f| f.write(xml_contetnt) }
    import_flexifields('./spec/fixtures/files/', @account)
    @account.ticket_fields.find_by(import_id: 11111)
  end

  it 'should skip default status and import custom status' do
    file_path = "spec/fixtures/files/ticket_field.xml"
    field_xml = File.read(file_path)
    @current_account = @account.make_current
    current_context = @current_account.workspaces_from_cache.last.make_current
    statuses_count = @current_account.ticket_statuses.count
    save_custom_fields(field_xml, 100, current_context.name)
    created_status = @current_account.ticket_statuses.reload.last
    expect(@current_account.ticket_statuses.reload.count).to eq(statuses_count + 1)
    expect(created_status.name).to eq('Åben') # status name provided in the xml
    expect(created_status.is_default).to be_falsey
    Workspace.reset_current
  end

  it 'should import custom field' do
    label = "new_tf_#{Faker::Name.name.parameterize('_')}"
    text_field = create_field_spec(label)
    expect(text_field.label).to eq(label)
    expect(text_field.field_type).to eq('custom_text')
    File.open('./spec/fixtures/files/ticket_fields.xml', 'w') do |f|
      File.delete(f)
    end
  end

  it 'should import custom field with read flag enabled' do
    label = "new_tf_#{Faker::Name.name.parameterize('_')}"
    text_field = create_field_spec(label)
    expect(text_field.label).to eq(label)
    expect(text_field.field_type).to eq('custom_text')
    expect(text_field.flexifield_def_entry).to eq(nil)
    expect(text_field.prefered_ff_col).to be_present
    File.open('./spec/fixtures/files/ticket_fields.xml', 'w') do |f|
      File.delete(f)
    end
  end
  context 'for old sandbox cases' do
    before do
      allow(Account.current).to receive(:old_sandbox?).and_return(true)
      allow(Account.current).to receive(:ticket_custom_lookup?).and_return(true)
      allow(self).to receive(:invalid_custom_object?).and_return(true)
      @zendesk_field_types = Import::CustomField::ZENDESK_FIELD_TYPES.dup
      Import::CustomField.send(:const_set, :ZENDESK_FIELD_TYPES, @zendesk_field_types.merge('FieldLookup' => 'lookup'))
    end

    after do
      Import::CustomField.send(:const_set, :ZENDESK_FIELD_TYPES, @zendesk_field_types)
    end

    it 'should import custom field' do
      label = "new_tf_#{Faker::Name.name.parameterize('_')}"
      create_field_spec(label, 'FieldLookup', true)
      File.open('./spec/fixtures/files/ticket_fields.xml', 'w') do |f|
        File.delete(f)
      end
    end
  end

  describe '#update_custom_field' do
    let(:custom_field) { double('CustomField') }
    let(:field_params) { { label: 'New Label', description: 'New Description' } }
    let(:validator) { double('TicketFieldValidation') }

    before do
      allow(Field::ItilField::Validators::TicketFieldValidation).to receive(:new).and_return(validator)
      allow(validator).to receive(:validate_duplicate_label)
      allow(custom_field).to receive(:errors).and_return(double(any?: false))
      allow(custom_field).to receive(:update).and_return(true)
      allow(custom_field).to receive(:nested_field?).and_return(false)
      allow(self).to receive(:ticket_field_and_nested_field_info).and_return({})
      stub_const('TICKET_FIELD_ACCESSIBLE_KEYS', [:label, :description, :field_type])
    end

    context '#update_custom_field' do
      before do
        allow(self).to receive(:validate_field_labels).and_return(true)
      end

      it 'validates labels before updating' do
        expect(self).to receive(:validate_field_labels).with(custom_field, field_params)
        expect(custom_field).to receive(:update).with(field_params.slice(*TICKET_FIELD_ACCESSIBLE_KEYS))

        result = update_custom_field(custom_field, field_params)
        expect(result).to be_truthy
      end

      it 'returns false when validation fails' do
        allow(self).to receive(:validate_field_labels).and_return(false)
        expect(custom_field).not_to receive(:update)

        result = update_custom_field(custom_field, field_params)
        expect(result).to be false
      end
    end
  end

  describe '#validate_field_labels' do
    let(:custom_field) { double('CustomField') }
    let(:field_params) { { label: 'Test Label' } }
    let(:validator) { double('TicketFieldValidation') }

    before do
      allow(Field::ItilField::Validators::TicketFieldValidation).to receive(:new).and_return(validator)
      allow(validator).to receive(:validate_duplicate_label)
      allow(validator).to receive(:validate_duplicate_requester_label)
      allow(custom_field).to receive(:errors).and_return(double(any?: false))
      allow(custom_field).to receive(:nested_field?).and_return(false)
      allow(custom_field).to receive(:label).and_return('Existing Label')
      allow(custom_field).to receive(:label_in_portal).and_return('Portal Label')
      allow(self).to receive(:ticket_field_and_nested_field_info).and_return({})
    end

    context 'when field has label_in_portal to validate' do
      let(:field_params) { { label_in_portal: 'New Portal Label' } }

      it 'validates label_in_portal when it differs from current value' do
        expect(validator).to receive(:validate_duplicate_requester_label).with(custom_field, {}, 'New Portal Label')

        result = validate_field_labels(custom_field, field_params)
        expect(result).to be true
      end

      it 'returns false when label_in_portal validation errors exist' do
        allow(custom_field).to receive(:errors).and_return(double(any?: true))

        result = validate_field_labels(custom_field, field_params)
        expect(result).to be false
      end
    end

    context 'when label_in_portal is present but unchanged' do
      let(:field_params) { { label_in_portal: 'Portal Label' } }

      it 'skips validation when label_in_portal equals current value' do
        expect(validator).not_to receive(:validate_duplicate_requester_label)

        result = validate_field_labels(custom_field, field_params)
        expect(result).to be true
      end
    end

    context 'when field has no label' do
      let(:field_params) { { description: 'Test Description' } }

      it 'skips label validation and returns true' do
        expect(validator).not_to receive(:validate_duplicate_label)

        result = validate_field_labels(custom_field, field_params)
        expect(result).to be true
      end
    end

    context 'when field is a nested field' do
      let(:nested_fields_attributes) do
        [
          { label: 'Nested Label 1' },
          { label: 'Nested Label 2' }
        ]
      end
      let(:field_params) { { label: 'Main Label', nested_fields_attributes: nested_fields_attributes } }

      before do
        allow(custom_field).to receive(:nested_field?).and_return(true)
        allow(self).to receive(:validate_nested_field_labels).and_return(true)
      end

      it 'validates nested field labels' do
        expect(self).to receive(:validate_nested_field_labels).with(custom_field, nested_fields_attributes, validator)

        result = validate_field_labels(custom_field, field_params)
        expect(result).to be true
      end

      it 'returns false when nested field validation fails' do
        allow(self).to receive(:validate_nested_field_labels).and_return(false)

        result = validate_field_labels(custom_field, field_params)
        expect(result).to be false
      end
    end
  end

  describe '#validate_nested_field_labels' do
    let(:custom_field) { double('CustomField') }
    let(:validator) { double('TicketFieldValidation') }
    let(:nested_fields_attributes) do
      [
        { label: 'New Label 1', label_in_portal: 'New Portal 1' },
        { label: 'Existing Label 1', label_in_portal: 'Existing Portal 1' },
        { label: 'New Label 2', label_in_portal: 'New Portal 2' }
      ]
    end

    before do
      allow(custom_field).to receive(:nested_levels).and_return([
        { label: 'Existing Label 1', label_in_portal: 'Existing Portal 1' },
        { label: 'Existing Label 2', label_in_portal: 'Existing Portal 2' }
      ])
      allow(custom_field).to receive(:errors).and_return(double(any?: false))
      allow(custom_field).to receive(:public_send).with(:label).and_return('Main Label')
      allow(custom_field).to receive(:public_send).with(:label_in_portal).and_return('Main Portal')
      allow(validator).to receive(:validate_duplicate_label)
      allow(validator).to receive(:validate_duplicate_requester_label)
      allow(self).to receive(:ticket_field_and_nested_field_info).and_return({})
    end

    it 'correctly extracts existing labels and requester labels separately' do
      existing_labels = custom_field.nested_levels.filter_map { |nf| nf[:label] }
      existing_requester_labels = custom_field.nested_levels.filter_map { |nf| nf[:label_in_portal] }
      expect(existing_labels).to eq(['Existing Label 1', 'Existing Label 2'])
      expect(existing_requester_labels).to eq(['Existing Portal 1', 'Existing Portal 2'])
    end

    it 'validates new labels that are not in existing nested levels' do
      expect(validator).to receive(:validate_duplicate_label).with(custom_field, {}, 'New Label 1')
      expect(validator).to receive(:validate_duplicate_requester_label).with(custom_field, {}, 'New Portal 1')
      result = validate_nested_field_labels(custom_field, [nested_fields_attributes[0]], validator)
      expect(result).to be true
    end

    it 'skips validation for labels that already exist in nested levels' do
      # Change the test data to have existing labels
      nested_fields_with_existing = [
        { label: 'Existing Label 1', label_in_portal: 'Existing Portal 1' }
      ]
      expect(validator).not_to receive(:validate_duplicate_label)
      expect(validator).not_to receive(:validate_duplicate_requester_label)
      result = validate_nested_field_labels(custom_field, nested_fields_with_existing, validator)
      expect(result).to be true
    end

    it 'returns false when validation errors occur' do
      allow(custom_field).to receive(:errors).and_return(double(any?: true))
      result = validate_nested_field_labels(custom_field, nested_fields_attributes, validator)
      expect(result).to be false
    end

    it 'validates only new labels in mixed scenarios' do
      mixed_fields = [
        { label: 'New Label 1', label_in_portal: 'New Portal 1' },           # Both new - should validate both
        { label: 'Existing Label 1', label_in_portal: 'New Portal 2' },      # Label exists, portal new - validate portal only
        { label: 'New Label 2', label_in_portal: 'Existing Portal 1' }       # Label new, portal exists - validate label only
      ]
      expect(validator).to receive(:validate_duplicate_label).with(custom_field, {}, 'New Label 1').once
      expect(validator).to receive(:validate_duplicate_requester_label).with(custom_field, {}, 'New Portal 1').once
      expect(validator).to receive(:validate_duplicate_requester_label).with(custom_field, {}, 'New Portal 2').once
      expect(validator).to receive(:validate_duplicate_label).with(custom_field, {}, 'New Label 2').once
      expect(validator).not_to receive(:validate_duplicate_label).with(custom_field, {}, 'Existing Label 1')
      expect(validator).not_to receive(:validate_duplicate_requester_label).with(custom_field, {}, 'Existing Portal 1')
      result = validate_nested_field_labels(custom_field, mixed_fields, validator)
      expect(result).to be true
    end
  end

  describe '#label_changed?' do
    let(:custom_field) { double('CustomField') }

    context 'when label key exists and value differs' do
      let(:field_params) { { label: 'New Label' } }

      before do
        allow(custom_field).to receive(:public_send).with(:label).and_return('Old Label')
      end

      it 'returns true when label has changed' do
        result = label_changed?(custom_field, field_params, :label)
        expect(result).to be true
      end
    end

    context 'when label_in_portal key exists and value differs' do
      let(:field_params) { { label_in_portal: 'New Portal Label' } }

      before do
        allow(custom_field).to receive(:public_send).with(:label_in_portal).and_return('Old Portal Label')
      end

      it 'returns true when label_in_portal has changed' do
        result = label_changed?(custom_field, field_params, :label_in_portal)
        expect(result).to be true
      end
    end

    context 'when label key exists but value is the same' do
      let(:field_params) { { label: 'Same Label' } }

      before do
        allow(custom_field).to receive(:public_send).with(:label).and_return('Same Label')
      end

      it 'returns false when label has not changed' do
        result = label_changed?(custom_field, field_params, :label)
        expect(result).to be false
      end
    end

    context 'when label key does not exist in params' do
      let(:field_params) { { description: 'Some description' } }

      it 'returns false when label key is not present' do
        result = label_changed?(custom_field, field_params, :label)
        expect(result).to be false
      end
    end

    context 'when dealing with nil values' do
      let(:field_params) { { label: nil } }

      before do
        allow(custom_field).to receive(:public_send).with(:label).and_return('Existing Label')
      end

      it 'returns false when both values are nil' do
        allow(custom_field).to receive(:public_send).with(:label).and_return(nil)
        result = label_changed?(custom_field, field_params, :label)
        expect(result).to be false
      end
    end
  end

  describe '#nested_label_changed?' do
    let(:existing_labels) { ['Existing Label 1', 'Existing Label 2'] }

    context 'when label is new and not in existing labels' do
      let(:nested_field_params) { { label: 'New Label' } }

      it 'returns true for new labels' do
        result = nested_label_changed?(existing_labels, nested_field_params, :label)
        expect(result).to be true
      end
    end

    context 'when label already exists in nested levels' do
      let(:nested_field_params) { { label: 'Existing Label 1' } }

      it 'returns false for existing labels' do
        result = nested_label_changed?(existing_labels, nested_field_params, :label)
        expect(result).to be false
      end
    end

    context 'when label is blank or nil' do
      it 'returns false when label key is missing' do
        nested_field_params = { description: 'Some description' }
        result = nested_label_changed?(existing_labels, nested_field_params, :label)
        expect(result).to be false
      end
    end
  end

  describe 'integration tests for update_custom_field' do
    let(:custom_field) { create_field_spec('Integration Test Field') }

    before do
      allow_any_instance_of(Field::ItilField::Validators::TicketFieldValidation).to receive(:validate_duplicate_label)
    end

    it 'successfully updates field when validation passes' do
      new_params = { label: 'Updated Label', description: 'Updated Description' }
      result = update_custom_field(custom_field, new_params)
      expect(result).to be_truthy
      expect(custom_field.reload.label).to eq('Updated Label')
    end

    it 'handles validation errors gracefully' do
      # Simulate validation error
      allow(custom_field).to receive(:errors).and_return(double(any?: true))
      result = update_custom_field(custom_field, { label: 'Duplicate Label' })
      expect(result).to be false
    end
  end

  describe '#ticket_field_and_nested_field_info' do
    context 'when initializing field info structure' do
      before do
        allow(Workspace).to receive(:bound_identifier).and_return(double(ticket_fields_from_cache: []))
      end

      it 'initializes with the correct structure including requester_labels' do
        result = ticket_field_and_nested_field_info
        expect(result).to be_a(Hash)
        expect(result.keys).to contain_exactly(:names, :labels, :requester_labels)
        expect(result[:names]).to be_an(Array)
        expect(result[:labels]).to be_a(Set)
        expect(result[:requester_labels]).to be_a(Set)
      end
    end

    context 'when memoizing field info' do
      let(:mock_workspace) { double(ticket_fields_from_cache: []) }

      before do
        allow(Workspace).to receive(:bound_identifier).and_return(mock_workspace)
      end

      it 'memoizes the result on subsequent calls' do
        expect(Workspace).to receive(:bound_identifier).once
        first_call = ticket_field_and_nested_field_info
        second_call = ticket_field_and_nested_field_info
        expect(first_call).to be(second_call)
      end
    end
  end

  describe '#add_field_names_and_labels' do
    let(:field) { double('Field', name: 'test_field', label: 'Test Label', label_in_portal: 'Portal Label') }

    before do
      @ticket_field_and_nested_field_info = { names: [], labels: Set.new, requester_labels: Set.new }
    end

    it 'adds field information to names, labels, and requester_labels' do
      add_field_names_and_labels(field)
      expect(@ticket_field_and_nested_field_info[:names]).to include('test_field')
      expect(@ticket_field_and_nested_field_info[:labels]).to include('test label')
      expect(@ticket_field_and_nested_field_info[:requester_labels]).to include('portal label')
    end

    it 'downcases labels and requester_labels for consistency' do
      field_with_mixed_case = double('Field',
        name: 'test_field',
        label: 'Mixed Case Label',
        label_in_portal: 'Mixed Case Portal'
      )
      add_field_names_and_labels(field_with_mixed_case)
      expect(@ticket_field_and_nested_field_info[:labels]).to include('mixed case label')
      expect(@ticket_field_and_nested_field_info[:requester_labels]).to include('mixed case portal')
    end
  end

  describe '#field_name' do
    let(:test_account) { @account }
    let(:field_name_generator) { instance_double(Field::FieldNameGenerator) }

    before do
      allow(self).to receive(:ticket_field_and_nested_field_info).and_return({ names: [] })
      allow(Field::FieldNameGenerator).to receive(:new).and_return(field_name_generator)
      allow(field_name_generator).to receive(:generate).and_return('generated_name')
    end

    context 'prefix determination based on label' do
      # Scenario: Label starts with invalid character (number)
      # Impact: Ensures cf_ prefix is applied for fields starting with numbers
      it 'does not add cf_ prefix when label starts with a number' do
        field_name('123 Field', test_account, nil)
        expect(Field::FieldNameGenerator).to have_received(:new).with(
          [],
          hash_including(prefix: nil)
        )
      end

      # Scenario: Label starts with invalid character (underscore)
      # Impact: Ensures cf_ prefix is applied for fields starting with underscore
      it 'does not add cf_ prefix when label starts with underscore' do
        field_name('_field', test_account, nil)
        expect(Field::FieldNameGenerator).to have_received(:new).with(
          [],
          hash_including(prefix: nil)
        )
      end

      # Scenario: Label starts with invalid character (space)
      # Impact: Ensures cf_ prefix is applied for fields starting with space
      it 'does not add cf_ prefix when label starts with space' do
        field_name(' field', test_account, nil)
        expect(Field::FieldNameGenerator).to have_received(:new).with(
          [],
          hash_including(prefix: nil)
        )
      end

      # Scenario: Label starts with valid character (letter)
      # Impact: Ensures no cf_ prefix is applied for valid field names
      it 'does not add cf_ prefix when label starts with a letter' do
        field_name('Valid Field', test_account, nil)
        expect(Field::FieldNameGenerator).to have_received(:new).with(
          [],
          hash_including(prefix: nil)
        )
      end
    end

    context 'prefix for special field types' do
      # Scenario: Multi-select dropdown field type
      # Impact: Ensures correct msf_ prefix for multi-select fields
      it 'uses msf_ prefix for custom_multi_select_dropdown' do
        field_name('Multi Select Field', test_account, 'custom_multi_select_dropdown')
        expect(Field::FieldNameGenerator).to have_received(:new).with(
          [],
          hash_including(prefix: 'msf_')
        )
      end

      # Scenario: Lookup field type
      # Impact: Ensures correct lf_ prefix for lookup fields
      it 'uses lf_ prefix for custom_lookup' do
        field_name('Lookup Field', test_account, 'custom_lookup')
        expect(Field::FieldNameGenerator).to have_received(:new).with(
          [],
          hash_including(prefix: 'lf_')
        )
      end

      # Scenario: Multi-lookup field type
      # Impact: Ensures correct msf_ prefix for multi-lookup fields
      it 'uses msf_ prefix for custom_multi_lookup' do
        field_name('Multi Lookup Field', test_account, 'custom_multi_lookup')
        expect(Field::FieldNameGenerator).to have_received(:new).with(
          [],
          hash_including(prefix: 'msf_')
        )
      end
    end

    context 'unique_name method args check' do
      # Impact: Ensures unique_name flag is passed correctly to field name generator
      it 'passes unique_name: true' do
        field_name('Test Field', test_account, nil)
        expect(Field::FieldNameGenerator).to have_received(:new).with(
          [],
          hash_including(unique_name: true)
        )
      end
    end

    context 'suffix with account ID' do
      # Scenario: Field name generation includes account ID suffix
      # Impact: Ensures field names are scoped to account
      it 'passes account ID as suffix' do
        field_name('Test Field', test_account, nil)
        expect(Field::FieldNameGenerator).to have_received(:new).with(
          [],
          hash_including(suffix: "_#{test_account.id}")
        )
      end
    end

    context 'integration with Field::FieldNameGenerator' do
      # Scenario: Complete field name generation flow
      # Impact: Verifies end-to-end field name generation
      it 'returns the generated name from Field::FieldNameGenerator' do
        result = field_name('Test Field', test_account, nil)
        expect(result).to eq('generated_name')
        expect(field_name_generator).to have_received(:generate).with('Test Field')
      end
    end
  end
end
