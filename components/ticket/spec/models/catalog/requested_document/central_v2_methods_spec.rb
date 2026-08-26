# frozen_string_literal: true

require 'spec_helper'
require Rails.root.join('components/document_generator/spec/document_generator_helper.rb')

# Field type constants
FIELD_TYPES = { text: 1, dropdown: 2, checkbox: 5, paragraph: 6, date_time: 7, number: 8, decimal: 13, multi_select_dropdown: 18, lookup: 20 }.freeze

RSpec.describe Catalog::RequestedDocument::CentralV2Methods, type: :model do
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

    # Create document template with a form and real fields
    @document_template = build_doc_template(
      attachment: true,
      name: "Central Test Template #{Time.now.to_i}",
      workspace_id: @primary_ws.display_id
    )

    # Define choice IDs for dropdown field
    @choice_red_id = 'c675cdd7-bcdd-424b-aed7-f17bdea564d9'
    @choice_blue_id = 'bab6b0dc-ee1e-481d-8ea8-b5439f8039c2'

    # Build form with real fields including dropdown with choices
    form = @document_template.build_form
    form.fields = [
      form_field('cf_first_name', 'First Name', :text),
      form_field('cf_color', 'Color', :dropdown, {
        choices: [
          { id: @choice_red_id, value: 'Red', position: 1 },
          { id: @choice_blue_id, value: 'Blue', position: 2 }
        ]
      }),
      form_field('cf_agent', 'Agent', :lookup, {
        field_options: { data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:agents].to_s, link: '/lookup_choices' }
      })
    ]
    form.save!
    @document_template.save!
    @document_template.reload

    # Store field references for tests
    @text_field = @document_template.form.fields.find { |f| f.name == 'cf_first_name' }
    @dropdown_field = @document_template.form.fields.find { |f| f.name == 'cf_color' }
    @lookup_field = @document_template.form.fields.find { |f| f.name == 'cf_agent' }

    @catalog_item = build_catalog_item(
      workspace_id: @primary_ws.display_id,
      template_id: @document_template.id
    )

    @requested_item = build_requested_item(
      workspace_id: @primary_ws.display_id,
      catalog_item_id: @catalog_item.id
    )

    @requested_document = build_requested_document(
      template_id: @document_template.id,
      user_id: @agent.id,
      requested_item_id: @requested_item.id,
      status: :generated,
      direct_attachment: true
    )
  end

  before do
    @account.make_current
    @agent.make_current
    @primary_ws.make_current

    # Enable all required features
    allow(Account.current).to receive(:esm_doc_list_view?).and_return(true)
    allow(Account.current).to receive(:esm_doc_list_view_m1?).and_return(true)
  end

  describe '#status_hash' do
    it 'returns hash with id and value' do
      result = @requested_document.status_hash

      expect(result).to be_a(Hash)
      expect(result[:id]).to eq(Catalog::RequestedDocument.statuses[@requested_document.status])
      expect(result[:value]).to eq(@requested_document.status)
    end
  end

  describe '#esign_app' do
    context 'without esign_app_id set' do
      it 'returns nil' do
        result = @requested_document.esign_app

        expect(result).to be(nil)
      end
    end

    context 'with esign_app_id set' do
      it 'returns the configured app id and name' do
        docusign_app_id = MarketplaceConfig::MKP_EXTENSION_IDS['docusign_esign']
        allow(@requested_document).to receive(:esign_app_id).and_return(docusign_app_id)
        allow(@requested_document).to receive(:esign_provider_name).and_return('docusign_esign')

        result = @requested_document.esign_app

        expect(result[:id]).to eq(docusign_app_id)
        expect(result[:name]).to eq('docusign_esign')
      end
    end
  end

  describe '#storage_meta_hash' do
    it 'returns storage metadata fields' do
      result = @requested_document.storage_meta_hash

      expect(result).to be_a(Hash)
      expect(result).to have_key(:storage_app_name)
      expect(result).to have_key(:storage_file_path)
      expect(result).to have_key(:storage_status)
      expect(result).to have_key(:storage_dynamic_folder_path)
    end

    context 'when no storage is configured' do
      it 'returns nil for storage_app_name' do
        result = @requested_document.storage_meta_hash
        expect(result[:storage_app_name]).to be_nil
      end

      it 'returns empty string for storage_file_path' do
        result = @requested_document.storage_meta_hash
        expect(result[:storage_file_path]).to eq('')
      end

      it 'returns nil for storage_status' do
        result = @requested_document.storage_meta_hash
        expect(result[:storage_status]).to be_nil
      end

      it 'returns nil for storage_dynamic_folder_path' do
        result = @requested_document.storage_meta_hash
        expect(result[:storage_dynamic_folder_path]).to be_nil
      end
    end

    context 'when storage is configured with sharepoint' do
      before do
        sharepoint_app_id = MarketplaceConfig::MKP_EXTENSION_IDS['sharepoint_document']
        @storage_doc = build_requested_document(
          template_id: @document_template.id,
          user_id: @agent.id,
          requested_item_id: @requested_item.id,
          status: :generated,
          storage_app_id: sharepoint_app_id,
          meta: { 'storage_meta' => { 'actual_storage_path' => '/sites/Engineering/request-123.docx' } },
          storage_status: :upload_success
        )
      end

      it 'returns sharepoint_document as storage_app_name' do
        expect(@storage_doc.storage_meta_hash[:storage_app_name]).to eq('sharepoint_document')
      end

      it 'returns the actual file path stored in meta' do
        expect(@storage_doc.storage_meta_hash[:storage_file_path]).to eq('/sites/Engineering/request-123.docx')
      end

      it 'returns upload_success as storage_status' do
        expect(@storage_doc.storage_meta_hash[:storage_status]).to eq('upload_success')
      end
    end

    context 'when storage upload fails' do
      before do
        @failed_doc = build_requested_document(
          template_id: @document_template.id,
          user_id: @agent.id,
          requested_item_id: @requested_item.id,
          status: :generated,
          storage_status: :upload_failed
        )
      end

      it 'returns upload_failed as storage_status' do
        expect(@failed_doc.storage_meta_hash[:storage_status]).to eq('upload_failed')
      end
    end

    context 'when dynamic folder path is configured on the template' do
      before do
        allow(Account.current).to receive(:esm_doc_list_view?).and_return(false)
        sharepoint_app_id = MarketplaceConfig::MKP_EXTENSION_IDS['sharepoint_document']
        storage_template = build_doc_template(
          name: "Dynamic Path Template #{Time.now.to_i}",
          workspace_id: @primary_ws.display_id,
          attachment: true,
          storage_app_id: sharepoint_app_id,
          storage_config: { 'storage_path' => 'Shared Documents/Engineering' }
        )
        @dynamic_path_doc = build_requested_document(
          template_id: storage_template.id,
          user_id: @agent.id,
          requested_item_id: @requested_item.id,
          status: :generated,
          storage_app_id: sharepoint_app_id
        )
      end

      it 'returns the resolved dynamic folder path' do
        expect(@dynamic_path_doc.storage_meta_hash[:storage_dynamic_folder_path]).to eq('Shared Documents/Engineering')
      end
    end
  end

  describe '#collect_model_changes' do
    before do
      allow(@requested_document).to receive(:push_to_central_v2)
    end

    describe '#transform_template_id_changes' do
      it 'transforms template_id to document_template_id' do
        @requested_document.instance_variable_set(:@central_changes, { template_id: [1, 2] })
        @requested_document.send(:transform_template_id_changes)

        changes = @requested_document.instance_variable_get(:@central_changes)
        expect(changes).not_to have_key(:template_id)
        expect(changes[:document_template_id]).to eq([1, 2])
      end
    end

    describe '#transform_version_id_changes' do
      it 'transforms version_id to version' do
        @requested_document.instance_variable_set(:@central_changes, { version_id: [1, 2] })
        @requested_document.send(:transform_version_id_changes)

        changes = @requested_document.instance_variable_get(:@central_changes)
        expect(changes).not_to have_key(:version_id)
        expect(changes[:version]).to eq([1, 2])
      end
    end

    describe '#append_status_id_changes' do
      it 'appends status_id when status changes' do
        @requested_document.instance_variable_set(:@central_changes, { status: %w[default completed] })
        @requested_document.send(:append_status_id_changes)

        changes = @requested_document.instance_variable_get(:@central_changes)
        expect(changes[:status_id]).to eq([
          Catalog::RequestedDocument.statuses['default'],
          Catalog::RequestedDocument.statuses['completed']
        ])
      end
    end

    describe '#append_storage_app_name_changes' do
      it 'appends storage_app_name when storage_app_id changes' do
        storage_app_id = MarketplaceConfig::MKP_EXTENSION_IDS['sharepoint_document']
        @requested_document.instance_variable_set(:@central_changes, { storage_app_id: [nil, storage_app_id] })
        @requested_document.send(:append_storage_app_name_changes)

        changes = @requested_document.instance_variable_get(:@central_changes)
        expect(changes[:storage_app_name]).to eq([nil, 'sharepoint_document'])
      end
    end
  end

  describe '#extract_custom_field_changes' do
    it 'extracts text field changes correctly' do
      text_column = @text_field.column_name

      flexifield_double = instance_double('RequestedDocumentValue')
      allow(flexifield_double).to receive(:previous_changes).and_return({
        'cf_str' => [{ text_column => 'Old Value' }, { text_column => 'New Value' }]
      })
      allow(@requested_document).to receive(:flexifield).and_return(flexifield_double)

      changes = @requested_document.send(:extract_custom_field_changes)

      expect(changes.length).to eq(1)
      expect(changes.first).to include(
        id: @text_field.id,
        column: text_column,
        label: 'First Name',
        name: 'cf_first_name',
        type: 'text',
        value: ['Old Value', 'New Value']
      )
    end

    it 'extracts dropdown field changes with formatted choices' do
      dropdown_column = @dropdown_field.column_name

      flexifield_double = instance_double('RequestedDocumentValue')
      allow(flexifield_double).to receive(:previous_changes).and_return({
        'cf_dropdown' => [{ dropdown_column => @choice_red_id }, { dropdown_column => @choice_blue_id }]
      })
      allow(@requested_document).to receive(:flexifield).and_return(flexifield_double)

      changes = @requested_document.send(:extract_custom_field_changes)

      expect(changes.first[:type]).to eq('dropdown')
      expect(changes.first[:value]).to eq([
        { id: @choice_red_id, label: 'Red' },
        { id: @choice_blue_id, label: 'Blue' }
      ])
    end

    it 'returns empty array when no changes present' do
      flexifield_double = instance_double('RequestedDocumentValue')
      allow(flexifield_double).to receive(:previous_changes).and_return({})
      allow(@requested_document).to receive(:flexifield).and_return(flexifield_double)

      changes = @requested_document.send(:extract_custom_field_changes)
      expect(changes).to eq([])
    end
  end

  describe '#format_dropdown_change' do
    it 'returns formatted hash for valid choice_id' do
      result = @requested_document.send(:format_dropdown_change, @dropdown_field, @choice_red_id)
      expect(result).to eq({ id: @choice_red_id, label: 'Red' })
    end

    it 'returns nil for blank choice_id' do
      result = @requested_document.send(:format_dropdown_change, @dropdown_field, nil)
      expect(result).to be_nil
    end

    it 'returns nil for non-existent choice_id' do
      result = @requested_document.send(:format_dropdown_change, @dropdown_field, 'non-existent')
      expect(result).to be_nil
    end
  end

  describe '#format_lookup_change' do
    it 'returns nil for blank lookup_id' do
      result = @requested_document.send(:format_lookup_change, @lookup_field, nil)
      expect(result).to be_nil
    end

    it 'returns resolved lookup value for valid lookup_id' do
      allow(@requested_document).to receive(:get_source_values).and_return({ 'cf_agent' => { id: @agent.id, label: @agent.name } })

      result = @requested_document.send(:format_lookup_change, @lookup_field, @agent.id)
      expect(result).to eq({ id: @agent.id, label: @agent.name })
    end
  end

  describe '#custom_fields_hash' do
    it 'returns array of custom field hashes' do
      @requested_document.custom_field = { 'cf_first_name' => 'John Doe' }

      result = @requested_document.custom_fields_hash

      expect(result).to be_an(Array)
      text_field_result = result.find { |f| f[:name] == 'cf_first_name' }
      expect(text_field_result).to include(
        id: @text_field.id,
        name: 'cf_first_name',
        label: 'First Name',
        column: @text_field.column_name,
        type: 'text',
        value: 'John Doe'
      )
    end

    it 'includes data_source for lookup fields' do
      @requested_document.custom_field = { 'cf_agent' => @agent.id }
      allow(@requested_document).to receive(:get_source_values).and_return({ 'cf_agent' => { id: @agent.id, label: @agent.name } })

      result = @requested_document.custom_fields_hash
      lookup_field_result = result.find { |f| f[:name] == 'cf_agent' }
      expect(lookup_field_result[:data_source]).to eq(LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:agents].to_s)
    end

    context 'with lookup field value set' do
      before do
        @lookup_doc = build_requested_document(
          template_id: @document_template.id,
          user_id: @agent.id,
          requested_item_id: @requested_item.id,
          status: :generated
        )
        @lookup_doc.custom_field = { 'cf_agent' => @agent.id }
        @lookup_doc.save!
      end

      it 'returns the resolved agent as the lookup field value' do
        result = @lookup_doc.custom_fields_hash
        lookup_field_result = result.find { |f| f[:name] == 'cf_agent' }
        expect(lookup_field_result[:value]).to include(id: @agent.id)
        expect(lookup_field_result[:value][:value]).to include(@agent.name)
      end
    end

    context 'with lookup field value not set' do
      before do
        @empty_lookup_doc = build_requested_document(
          template_id: @document_template.id,
          user_id: @agent.id,
          requested_item_id: @requested_item.id,
          status: :generated
        )
      end

      it 'returns nil for the lookup field value' do
        result = @empty_lookup_doc.custom_fields_hash
        lookup_field_result = result.find { |f| f[:name] == 'cf_agent' }
        expect(lookup_field_result[:value]).to be_nil
      end
    end

    context 'with dropdown field value set' do
      before do
        @dropdown_doc = build_requested_document(
          template_id: @document_template.id,
          user_id: @agent.id,
          requested_item_id: @requested_item.id,
          status: :generated
        )
        @dropdown_doc.custom_field = { 'cf_color' => @choice_red_id }
        @dropdown_doc.save!
      end

      it 'returns the selected choice as the dropdown field value' do
        result = @dropdown_doc.custom_fields_hash
        dropdown_field_result = result.find { |f| f[:name] == 'cf_color' }
        expect(dropdown_field_result[:value]).to eq({ id: @choice_red_id, value: 'Red' })
      end

      it 'reflects a changed selection when value is updated' do
        @dropdown_doc.custom_field = { 'cf_color' => @choice_blue_id }
        @dropdown_doc.save!

        result = @dropdown_doc.custom_fields_hash
        dropdown_field_result = result.find { |f| f[:name] == 'cf_color' }
        expect(dropdown_field_result[:value]).to eq({ id: @choice_blue_id, value: 'Blue' })
      end
    end

    context 'with dropdown field value not set' do
      before do
        @empty_dropdown_doc = build_requested_document(
          template_id: @document_template.id,
          user_id: @agent.id,
          requested_item_id: @requested_item.id,
          status: :generated
        )
      end

      it 'returns nil for the dropdown field value' do
        result = @empty_dropdown_doc.custom_fields_hash
        dropdown_field_result = result.find { |f| f[:name] == 'cf_color' }
        expect(dropdown_field_result[:value]).to be_nil
      end
    end
  end

  describe '#extract_custom_field_changes with all field types' do
    before_all do
      @account.reload
      @agent.make_current
      @primary_ws.make_current

      # Create a second agent for lookup field change
      @second_agent = add_test_agent(@account)

      # Define choice IDs for dropdown and multi-select fields
      @all_fields_choice_yes_id = SecureRandom.uuid
      @all_fields_choice_no_id = SecureRandom.uuid
      @all_fields_multi_choice_1_id = SecureRandom.uuid
      @all_fields_multi_choice_2_id = SecureRandom.uuid
      @all_fields_multi_choice_3_id = SecureRandom.uuid

      # Create document template with all field types
      @all_fields_template = build_doc_template(
        attachment: true,
        name: "All Fields Template #{Time.now.to_i}",
        workspace_id: @primary_ws.display_id
      )

      form = @all_fields_template.build_form
      form.fields = [
        form_field('cf_text_field', 'Text Field', :text),
        form_field('cf_paragraph_field', 'Paragraph Field', :paragraph),
        form_field('cf_checkbox_field', 'Checkbox Field', :checkbox),
        form_field('cf_number_field', 'Number Field', :number),
        form_field('cf_decimal_field', 'Decimal Field', :decimal),
        form_field('cf_datetime_field', 'DateTime Field', :date_time),
        form_field('cf_dropdown_field', 'Dropdown Field', :dropdown, {
          choices: [
            { id: @all_fields_choice_yes_id, value: 'Yes', position: 1 },
            { id: @all_fields_choice_no_id, value: 'No', position: 2 }
          ]
        }),
        form_field('cf_multiselect_field', 'MultiSelect Field', :multi_select_dropdown, {
          choices: [
            { id: @all_fields_multi_choice_1_id, value: 'Option A', position: 1 },
            { id: @all_fields_multi_choice_2_id, value: 'Option B', position: 2 },
            { id: @all_fields_multi_choice_3_id, value: 'Option C', position: 3 }
          ]
        }),
        form_field('cf_lookup_field', 'Lookup Field', :lookup, {
          field_options: { data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:agents].to_s, link: '/lookup_choices' }
        })
      ]
      form.save!
      @all_fields_template.save!
      @all_fields_template.reload

      # Store field references
      @all_text_field = @all_fields_template.form.fields.find { |f| f.name == 'cf_text_field' }
      @all_paragraph_field = @all_fields_template.form.fields.find { |f| f.name == 'cf_paragraph_field' }
      @all_checkbox_field = @all_fields_template.form.fields.find { |f| f.name == 'cf_checkbox_field' }
      @all_number_field = @all_fields_template.form.fields.find { |f| f.name == 'cf_number_field' }
      @all_decimal_field = @all_fields_template.form.fields.find { |f| f.name == 'cf_decimal_field' }
      @all_datetime_field = @all_fields_template.form.fields.find { |f| f.name == 'cf_datetime_field' }
      @all_dropdown_field = @all_fields_template.form.fields.find { |f| f.name == 'cf_dropdown_field' }
      @all_multiselect_field = @all_fields_template.form.fields.find { |f| f.name == 'cf_multiselect_field' }
      @all_lookup_field = @all_fields_template.form.fields.find { |f| f.name == 'cf_lookup_field' }

      @all_fields_catalog_item = build_catalog_item(
        workspace_id: @primary_ws.display_id,
        template_id: @all_fields_template.id
      )

      @all_fields_requested_item = build_requested_item(
        workspace_id: @primary_ws.display_id,
        catalog_item_id: @all_fields_catalog_item.id
      )

      @all_fields_requested_document = build_requested_document(
        template_id: @all_fields_template.id,
        user_id: @agent.id,
        requested_item_id: @all_fields_requested_item.id,
        status: :generated,
        direct_attachment: true
      )
    end

    it 'extracts changes for all field types at once' do
      # Define old and new values for each field type using field names
      old_datetime = Time.zone.parse('2025-01-01 10:00:00')
      new_datetime = Time.zone.parse('2025-06-15 15:30:00')

      old_values = {
        'cf_text_field' => 'Old Text',
        'cf_paragraph_field' => 'Old paragraph content',
        'cf_checkbox_field' => false,
        'cf_number_field' => 100,
        'cf_decimal_field' => BigDecimal('10.50'),
        'cf_datetime_field' => old_datetime,
        'cf_dropdown_field' => @all_fields_choice_yes_id,
        'cf_multiselect_field' => [@all_fields_multi_choice_1_id],
        'cf_lookup_field' => @agent.id
      }

      new_values = {
        'cf_text_field' => 'New Text',
        'cf_paragraph_field' => 'New paragraph content with more details',
        'cf_checkbox_field' => true,
        'cf_number_field' => 250,
        'cf_decimal_field' => BigDecimal('99.99'),
        'cf_datetime_field' => new_datetime,
        'cf_dropdown_field' => @all_fields_choice_no_id,
        'cf_multiselect_field' => [@all_fields_multi_choice_2_id, @all_fields_multi_choice_3_id],
        'cf_lookup_field' => @second_agent.id
      }

      # Set initial values and save
      @all_fields_requested_document.custom_field = old_values
      @all_fields_requested_document.save!

      # Update to new values and save to capture changes
      @all_fields_requested_document.custom_field = new_values
      @all_fields_requested_document.save!

      changes = @all_fields_requested_document.send(:extract_custom_field_changes)

      expect(changes.length).to eq(9)

      # Verify text field change
      text_change = changes.find { |c| c[:name] == 'cf_text_field' }
      expect(text_change).to include(
        id: @all_text_field.id,
        type: 'text',
        label: 'Text Field',
        value: ['Old Text', 'New Text']
      )

      # Verify paragraph field change
      paragraph_change = changes.find { |c| c[:name] == 'cf_paragraph_field' }
      expect(paragraph_change).to include(
        id: @all_paragraph_field.id,
        type: 'paragraph',
        label: 'Paragraph Field',
        value: ['Old paragraph content', 'New paragraph content with more details']
      )

      # Verify checkbox field change
      checkbox_change = changes.find { |c| c[:name] == 'cf_checkbox_field' }
      expect(checkbox_change).to include(
        id: @all_checkbox_field.id,
        type: 'checkbox',
        label: 'Checkbox Field',
        value: [false, true]
      )

      # Verify number field change
      number_change = changes.find { |c| c[:name] == 'cf_number_field' }
      expect(number_change).to include(
        id: @all_number_field.id,
        type: 'number',
        label: 'Number Field',
        value: [100, 250]
      )

      # Verify decimal field change (stored as strings in DB)
      decimal_change = changes.find { |c| c[:name] == 'cf_decimal_field' }
      expect(decimal_change).to include(
        id: @all_decimal_field.id,
        type: 'decimal',
        label: 'Decimal Field',
        value: ['10.5', '99.99']
      )

      # Verify datetime field change
      datetime_change = changes.find { |c| c[:name] == 'cf_datetime_field' }
      expect(datetime_change).to include(
        id: @all_datetime_field.id,
        type: 'date_time',
        label: 'DateTime Field',
        value: [old_datetime, new_datetime]
      )

      # Verify dropdown field change (formatted as {id, label})
      dropdown_change = changes.find { |c| c[:name] == 'cf_dropdown_field' }
      expect(dropdown_change).to include(
        id: @all_dropdown_field.id,
        type: 'dropdown',
        label: 'Dropdown Field'
      )
      expect(dropdown_change[:value]).to eq([
        { id: @all_fields_choice_yes_id, label: 'Yes' },
        { id: @all_fields_choice_no_id, label: 'No' }
      ])

      # Verify multi-select field change (stored as serialized strings in DB)
      multiselect_change = changes.find { |c| c[:name] == 'cf_multiselect_field' }
      expect(multiselect_change).to include(
        id: @all_multiselect_field.id,
        type: 'multi_select_dropdown',
        label: 'MultiSelect Field'
      )
      expect(multiselect_change[:value][0]).to include(@all_fields_multi_choice_1_id)
      expect(multiselect_change[:value][1]).to include(@all_fields_multi_choice_2_id, @all_fields_multi_choice_3_id)

      # Verify lookup field change (formatted with resolved values)
      lookup_change = changes.find { |c| c[:name] == 'cf_lookup_field' }
      expect(lookup_change).to include(
        id: @all_lookup_field.id,
        type: 'big_number',
        label: 'Lookup Field'
      )
      expect(lookup_change[:data_source]).to eq(LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:agents].to_s)
      expect(lookup_change[:value][0][:id]).to eq(@agent.id)
      expect(lookup_change[:value][0][:value]).to include(@agent.name)
      expect(lookup_change[:value][1][:id]).to eq(@second_agent.id)
      expect(lookup_change[:value][1][:value]).to include(@second_agent.name)
    end
  end
end
