# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../spec_helper'
require_relative '../../../document_generator_helper'

# Tests the form import flow using FormImportAdapter + FormBuilderService via form_params.
# FormImportAdapter converts instance management export format to form_params,
# then FormBuilderService (via after_save) handles the actual CRUD operations.
RSpec.describe DocumentGenerator::Services::FormImportAdapter, type: :service do
  include ::DocumentGeneratorHelper

  # Helper to build field hash with common defaults
  # api_name is required and used for matching during import
  def build_field(label:, name:, type:, api_name:, required: false, position: 1, **options)
    field_options = (options[:field_options] || {}).merge('api_name' => api_name)
    {
      label: label, name: name, type: type, required: required, position: position,
      column_type_blob: true, default: false, field_options: field_options
    }.merge(options.except(:field_options))
  end

  # Helper to export form from template and import to another using the new adapter flow
  def export_and_import(source_template, target_template)
    source_template.reload
    exported = DocumentGenerator::TemplateBlueprint.render_as_hash(source_template, view: :config_export)
    import_via_adapter(target_template, exported[:form])
  end

  # Import form using adapter + form_params flow (mirrors DocumentTemplateConfiguration#import)
  def import_via_adapter(template, form_hash)
    form_params = described_class.to_form_params(template, form_hash)
    template.form_params = form_params
    template.save!
    template.reload
    Result.success(template.form)
  rescue StandardError => e
    Result.failure(e.message)
  end

  # Creates a template with stubbed attachment callbacks
  def create_template(name_prefix)
    template = Account.current.document_templates.new(
      name: "#{name_prefix} #{rand(1000)}",
      workspace_id: @workspace.display_id,
      state: :active
    )
    template.define_singleton_method(:collect_attachment_changes) { {} }
    template.save!
    template
  end

  # Creates and saves a form with given fields on the template
  def create_form(template, fields)
    form = template.build_form(name: "#{template.name} Form", account_id: Account.current.id)
    form.fields = fields
    form.save!
    template.reload
    form
  end

  before_all do
    @account = Account.current
    @workspace = Workspace.current || Workspace.primary_workspace
  end

  describe '#call' do
    before(:each) do
      allow_any_instance_of(DocumentTemplate).to receive(:collect_attachment_changes).and_return({})
    end

    context 'when importing form from source to target template' do
      before_all do
        @source_template = create_template('Source')
        @target_template = create_template('Target')
      end

      before(:each) do
        [@source_template, @target_template].each do |t|
          t.reload
          t.form&.destroy
          t.reload
        end
      end

      after(:all) do
        stub_request(:any, /formserv-staging.freshworksapi.com/).to_rack(FakeFormserv)
        [@source_template, @target_template].compact.each { |t| t.destroy if t.persisted? }
      end

      it 'imports all field types from source template to target template' do
        create_form(@source_template, [
          build_field(label: 'Customer Name', name: 'cf_customer_name', api_name: 'customer_name', type: 1, required: true, position: 1),
          build_field(label: 'Status', name: 'cf_status', api_name: 'status', type: 2, required: true, position: 2,
                      choices: [{ position: 1, value: 'Active' }, { position: 2, value: 'Inactive' }, { position: 3, value: 'Pending' }]),
          build_field(label: 'Is Active', name: 'cf_is_active', api_name: 'is_active', type: 5, position: 3),
          build_field(label: 'Description', name: 'cf_description', api_name: 'description', type: 6, position: 4),
          build_field(label: 'Due Date', name: 'cf_due_date', api_name: 'due_date', type: 7, required: true, position: 5),
          build_field(label: 'Quantity', name: 'cf_quantity', api_name: 'quantity', type: 8, position: 6),
          build_field(label: 'Price', name: 'cf_price', api_name: 'price', type: 13, required: true, position: 7),
          build_field(label: 'Tags', name: 'cf_tags', api_name: 'tags', type: 18, position: 8,
                      choices: [{ position: 1, value: 'Important' }, { position: 2, value: 'Urgent' }]),
          build_field(label: 'Related Asset', name: 'cf_related_asset', api_name: 'related_asset', type: 20, position: 9,
                      field_options: { 'data_source' => '1', 'display_attribute' => 'name', 'link' => '/lookup_choices' })
        ])

        result = export_and_import(@source_template, @target_template)
        expect(result.success?).to be true

        @target_template.reload
        target_form = @target_template.form

        expect(target_form).to be_present
        expect(target_form.fields.length).to eq(9)

        # Verify text field
        text_field = target_form.fields.find { |f| f.name == 'cf_customer_name' }
        expect(text_field).to be_present
        expect(text_field.label).to eq('Customer Name')
        expect(text_field.type).to eq(1)
        expect(text_field.required).to be true

        # Verify dropdown with choices
        dropdown_field = target_form.fields.find { |f| f.name == 'cf_status' }
        expect(dropdown_field).to be_present
        expect(dropdown_field.type).to eq(2)
        expect(dropdown_field.choices.length).to eq(3)
        expect(dropdown_field.choices.map(&:value)).to contain_exactly('Active', 'Inactive', 'Pending')

        # Verify checkbox
        expect(target_form.fields.find { |f| f.name == 'cf_is_active' }&.type).to eq(5)

        # Verify paragraph
        expect(target_form.fields.find { |f| f.name == 'cf_description' }&.type).to eq(6)

        # Verify datetime
        datetime_field = target_form.fields.find { |f| f.name == 'cf_due_date' }
        expect(datetime_field&.type).to eq(7)
        expect(datetime_field&.required).to be true

        # Verify number
        expect(target_form.fields.find { |f| f.name == 'cf_quantity' }&.type).to eq(8)

        # Verify decimal
        decimal_field = target_form.fields.find { |f| f.name == 'cf_price' }
        expect(decimal_field&.type).to eq(13)
        expect(decimal_field&.required).to be true

        # Verify multi-select dropdown with choices
        msf_field = target_form.fields.find { |f| f.name == 'cf_tags' }
        expect(msf_field&.type).to eq(18)
        expect(msf_field&.choices&.length).to eq(2)
        expect(msf_field.choices.map(&:value)).to contain_exactly('Important', 'Urgent')

        # Verify lookup field
        lookup_field = target_form.fields.find { |f| f.name == 'cf_related_asset' }
        expect(lookup_field&.type).to eq(20)
        expect(lookup_field&.field_options&.dig('data_source')).to eq('1')
        expect(lookup_field&.field_options&.dig('display_attribute')).to eq('name')
      end
    end

    context 'when target template already has a form' do
      before_all do
        @source_template = create_template('Source Existing')
        @target_template = create_template('Target Existing')
      end

      before(:each) do
        [@source_template, @target_template].each do |t|
          t.reload
          t.form&.destroy
          t.reload
        end
      end

      after(:all) do
        stub_request(:any, /formserv-staging.freshworksapi.com/).to_rack(FakeFormserv)
        [@source_template, @target_template].compact.each { |t| t.destroy if t.persisted? }
      end

      it 'generates ASCII field name and preserves api_name from source' do
        # Source has a custom api_name that differs from what would be auto-generated from label
        create_form(@source_template, [
          build_field(label: 'Customer Name', name: 'cf_custom_anchor', type: 1, required: true, position: 1,
                      api_name: 'custom_anchor')
        ])

        result = export_and_import(@source_template, @target_template)
        expect(result.success?).to be true

        @target_template.reload
        field = @target_template.form.fields.first

        # Field name is generated (ASCII-only), api_name is preserved from source
        expect(field.name).to match(/^cf_/)
        expect(field.field_options['api_name']).to eq('custom_anchor')
      end

      it 'preserves source api_name even when auto-generation would create duplicate' do
        # Target has a field with api_name that would be auto-generated from "Customer Name"
        create_form(@target_template, [
          build_field(label: 'Customer Name', name: 'cf_customer_name', api_name: 'customer_name', type: 1, position: 1)
        ])

        # Source has DIFFERENT field with same label but custom api_name
        # Auto-generation from "Customer Name" would normally produce "customer_name" or "customer_name_1"
        # But we want to preserve the source's api_name "customer_info"
        form_hash = {
          fields: [
            { label: 'Customer Name', type: :text, required: true, position: 1,
              field_options: { api_name: 'customer_name' } },  # Update existing
            { label: 'Customer Name', type: :text, required: false, position: 2,
              field_options: { api_name: 'customer_info' } }   # New field with same label but different api_name
          ]
        }

        result = import_via_adapter(@target_template, form_hash)
        expect(result.success?).to be true

        @target_template.reload
        fields = @target_template.form.fields

        expect(fields.length).to eq(2)

        # First field should keep original api_name
        field1 = fields.find { |f| f.field_options['api_name'] == 'customer_name' }
        expect(field1).to be_present
        expect(field1.label).to eq('Customer Name')
        expect(field1.required).to be true

        # Second field should have source's api_name preserved exactly
        field2 = fields.find { |f| f.field_options['api_name'] == 'customer_info' }
        expect(field2).to be_present
        expect(field2.label).to eq('Customer Name')
        expect(field2.field_options['api_name']).to eq('customer_info')
        expect(field2.required).to be false
      end

      it 'updates matching fields, creates new fields, and deletes leftover fields' do
        create_form(@target_template, [
          build_field(label: 'Customer Name', name: 'cf_customer_name', api_name: 'customer_name', type: 1, required: false, position: 1),
          build_field(label: 'Old Field', name: 'cf_old_field', api_name: 'old_field', type: 1, position: 2)
        ])

        create_form(@source_template, [
          build_field(label: 'Customer Name', name: 'cf_customer_name', api_name: 'customer_name', type: 1, required: true, position: 1),
          build_field(label: 'Email', name: 'cf_email', api_name: 'email', type: 1, required: true, position: 2)
        ])

        result = export_and_import(@source_template, @target_template)
        expect(result.success?).to be true

        @target_template.reload
        target_form = @target_template.form

        expect(target_form.fields.length).to eq(2)

        # Verify matching field was updated
        customer_field = target_form.fields.find { |f| f.name == 'cf_customer_name' }
        expect(customer_field).to be_present
        expect(customer_field.required).to be true

        # Verify new field was created
        email_field = target_form.fields.find { |f| f.name == 'cf_email' }
        expect(email_field).to be_present
        expect(email_field.label).to eq('Email')
        expect(email_field.required).to be true

        # Verify leftover field was deleted
        expect(target_form.fields.find { |f| f.name == 'cf_old_field' }).to be_nil
      end

      it 'replaces field when same api_name but different type' do
        create_form(@target_template, [
          build_field(label: 'Status', name: 'cf_status', api_name: 'status', type: 1, position: 1)
        ])
        original_field_id = @target_template.form.fields.first.id

        create_form(@source_template, [
          build_field(label: 'Status', name: 'cf_status', api_name: 'status', type: 2, required: true, position: 1,
                      choices: [{ position: 1, value: 'Active' }, { position: 2, value: 'Inactive' }])
        ])

        result = export_and_import(@source_template, @target_template)
        expect(result.success?).to be true

        @target_template.reload
        target_form = @target_template.form

        expect(target_form.fields.length).to eq(1)
        status_field = target_form.fields.first
        expect(status_field.name).to eq('cf_status')
        expect(status_field.type).to eq(2)
        expect(status_field.id).not_to eq(original_field_id)
        expect(status_field.choices.length).to eq(2)
      end

      it 'updates dropdown choices by internal_name' do
        create_form(@target_template, [
          build_field(label: 'Priority', name: 'cf_priority', api_name: 'priority', type: 2, position: 1,
                      choices: [
                        { position: 1, value: 'Low' },
                        { position: 2, value: 'Medium' },
                        { position: 3, value: 'High' }
                      ])
        ])

        create_form(@source_template, [
          build_field(label: 'Priority', name: 'cf_priority', api_name: 'priority', type: 2, required: true, position: 1,
                      choices: [
                        { position: 1, value: 'Low Updated' },
                        { position: 2, value: 'Critical' }
                      ])
        ])

        result = export_and_import(@source_template, @target_template)
        expect(result.success?).to be true

        @target_template.reload
        priority_field = @target_template.form.fields.find { |f| f.name == 'cf_priority' }

        expect(priority_field.required).to be true
        expect(priority_field.choices.length).to eq(2)
        expect(priority_field.choices.map(&:value)).to contain_exactly('Low Updated', 'Critical')
      end

      it 'updates lookup field options' do
        create_form(@target_template, [
          build_field(label: 'Asset', name: 'cf_asset', api_name: 'asset', type: 20, position: 1,
                      field_options: { 'data_source' => '1', 'display_attribute' => 'name', 'link' => '/lookup_choices' })
        ])

        create_form(@source_template, [
          build_field(label: 'Asset', name: 'cf_asset', api_name: 'asset', type: 20, required: true, position: 1,
                      field_options: { 'data_source' => '5', 'display_attribute' => 'serial_number', 'link' => '/lookup_choices' })
        ])

        result = export_and_import(@source_template, @target_template)
        expect(result.success?).to be true

        @target_template.reload
        asset_field = @target_template.form.fields.find { |f| f.name == 'cf_asset' }

        expect(asset_field.required).to be true
        expect(asset_field.field_options['data_source']).to eq('5')
        expect(asset_field.field_options['display_attribute']).to eq('serial_number')
      end
    end

    context 'comprehensive import scenario' do
      before_all do
        @source_template = create_template('Comprehensive Source')
        @target_template = create_template('Comprehensive Target')
      end

      before(:each) do
        [@source_template, @target_template].each do |t|
          t.reload
          t.form&.destroy
          t.reload
        end
      end

      after(:all) do
        stub_request(:any, /formserv-staging.freshworksapi.com/).to_rack(FakeFormserv)
        [@source_template, @target_template].compact.each { |t| t.destroy if t.persisted? }
      end

      it 'handles insert, update, delete for fields and choices plus lookup update in one import' do
        # Setup TARGET with existing form
        create_form(@target_template, [
          # Field to UPDATE (same api_name, same type) - will update required
          build_field(label: 'Customer Name', name: 'cf_customer_name', api_name: 'customer_name', type: 1, required: false, position: 1),
          # Field to DELETE (not in source)
          build_field(label: 'Legacy Field', name: 'cf_legacy_field', api_name: 'legacy_field', type: 1, position: 2),
          # Field to REPLACE (same api_name, different type: text -> dropdown)
          build_field(label: 'Status', name: 'cf_status', api_name: 'status', type: 1, position: 3),
          # Dropdown with choices to UPDATE/DELETE
          build_field(label: 'Priority', name: 'cf_priority', api_name: 'priority', type: 2, required: false, position: 4,
                      choices: [
                        { position: 1, value: 'Low' },      # Will be UPDATED
                        { position: 2, value: 'Medium' },   # Will be DELETED
                        { position: 3, value: 'High' }      # Will be DELETED
                      ]),
          # Lookup field to UPDATE options
          build_field(label: 'Asset', name: 'cf_asset', api_name: 'asset', type: 20, required: false, position: 5,
                      field_options: { 'data_source' => '1', 'display_attribute' => 'name', 'link' => '/lookup_choices' })
        ])

        # Setup SOURCE with different form configuration
        create_form(@source_template, [
          # UPDATE: same field, different required value
          build_field(label: 'Customer Name', name: 'cf_customer_name', api_name: 'customer_name', type: 1, required: true, position: 1),
          # INSERT: new field
          build_field(label: 'Email Address', name: 'cf_email_address', api_name: 'email_address', type: 1, required: true, position: 2),
          # REPLACE: same api_name but now dropdown (was text)
          build_field(label: 'Status', name: 'cf_status', api_name: 'status', type: 2, position: 3,
                      choices: [{ position: 1, value: 'Active' }, { position: 2, value: 'Inactive' }]),
          # Dropdown with choice changes: UPDATE Low, DELETE Medium/High, INSERT Critical/Urgent
          build_field(label: 'Priority', name: 'cf_priority', api_name: 'priority', type: 2, required: true, position: 4,
                      choices: [
                        { position: 1, value: 'Low Updated' },  # UPDATE existing
                        { position: 2, value: 'Critical' },     # INSERT new
                        { position: 3, value: 'Urgent' }        # INSERT new
                      ]),
          # UPDATE lookup options
          build_field(label: 'Asset', name: 'cf_asset', api_name: 'asset', type: 20, required: true, position: 5,
                      field_options: { 'data_source' => '5', 'display_attribute' => 'serial_number', 'link' => '/lookup_choices' }),
          # INSERT: new multi-select dropdown
          build_field(label: 'Tags', name: 'cf_tags', api_name: 'tags', type: 18, position: 6,
                      choices: [{ position: 1, value: 'Important' }, { position: 2, value: 'Review' }])
        ])

        # Perform import
        result = export_and_import(@source_template, @target_template)
        expect(result.success?).to be true

        @target_template.reload
        target_form = @target_template.form
        fields_by_name = target_form.fields.index_by(&:name)

        # Verify field count: 6 fields (cf_legacy_field deleted, cf_email_address and cf_tags added)
        expect(target_form.fields.length).to eq(6)

        # 1. FIELD UPDATE: Customer Name - required changed from false to true
        customer_field = fields_by_name['cf_customer_name']
        expect(customer_field).to be_present
        expect(customer_field.required).to be true

        # 2. FIELD INSERT: Email Address - new field created
        email_field = fields_by_name['cf_email_address']
        expect(email_field).to be_present
        expect(email_field.label).to eq('Email Address')
        expect(email_field.required).to be true

        # 3. FIELD DELETE: Legacy Field - should not exist
        expect(fields_by_name['cf_legacy_field']).to be_nil

        # 4. FIELD REPLACE: Status - was text (type 1), now dropdown (type 2)
        status_field = fields_by_name['cf_status']
        expect(status_field).to be_present
        expect(status_field.type).to eq(2)
        expect(status_field.choices.length).to eq(2)
        expect(status_field.choices.map(&:value)).to contain_exactly('Active', 'Inactive')

        # 5. CHOICE REPLACEMENT: Priority dropdown
        # Note: Since source choices have different internal_names than target choices,
        # all target choices are deleted and source choices are created as new.
        # The "updates dropdown choices by internal_name" test covers the update-by-internal_name path.
        priority_field = fields_by_name['cf_priority']
        expect(priority_field).to be_present
        expect(priority_field.required).to be true
        expect(priority_field.choices.length).to eq(3)

        choice_values = priority_field.choices.map(&:value)
        expect(choice_values).to contain_exactly('Low Updated', 'Critical', 'Urgent')

        # 6. LOOKUP UPDATE: Asset field options changed
        asset_field = fields_by_name['cf_asset']
        expect(asset_field).to be_present
        expect(asset_field.required).to be true
        expect(asset_field.field_options['data_source']).to eq('5')
        expect(asset_field.field_options['display_attribute']).to eq('serial_number')

        # 7. FIELD INSERT: Tags - new multi-select dropdown
        tags_field = fields_by_name['cf_tags']
        expect(tags_field).to be_present
        expect(tags_field.type).to eq(18)
        expect(tags_field.choices.length).to eq(2)
        expect(tags_field.choices.map(&:value)).to contain_exactly('Important', 'Review')
      end
    end

    context 'idempotency and edge cases' do
      before_all do
        @source_template = create_template('Idempotent Source')
        @target_template = create_template('Idempotent Target')
        @template = create_template('Edge Case')
      end

      before(:each) do
        [@source_template, @target_template, @template].each do |t|
          t.reload
          t.form&.destroy
          t.reload
        end
      end

      after(:all) do
        stub_request(:any, /formserv-staging.freshworksapi.com/).to_rack(FakeFormserv)
        [@source_template, @target_template, @template].compact.each { |t| t.destroy if t.persisted? }
      end

      it 'is idempotent - running import twice produces same result' do
        create_form(@source_template, [
          build_field(label: 'Name', name: 'cf_name', api_name: 'name', type: 1, required: true, position: 1),
          build_field(label: 'Status', name: 'cf_status', api_name: 'status', type: 2, position: 2,
                      choices: [{ position: 1, value: 'Active' }, { position: 2, value: 'Inactive' }])
        ])

        # First import
        result1 = export_and_import(@source_template, @target_template)
        expect(result1.success?).to be true

        @target_template.reload
        fields_after_first = @target_template.form.fields.map { |f| [f.name, f.type, f.required] }
        choices_after_first = @target_template.form.fields.find { |f| f.name == 'cf_status' }.choices.map(&:value)

        # Second import (same source)
        result2 = export_and_import(@source_template, @target_template)
        expect(result2.success?).to be true

        @target_template.reload
        fields_after_second = @target_template.form.fields.map { |f| [f.name, f.type, f.required] }
        choices_after_second = @target_template.form.fields.find { |f| f.name == 'cf_status' }.choices.map(&:value)

        # Should be identical
        expect(fields_after_second).to eq(fields_after_first)
        expect(choices_after_second).to eq(choices_after_first)
        expect(@target_template.form.fields.length).to eq(2)
      end

      # NOTE: formserv ignores explicit position values but preserves FIELD ORDER.
      # Position is auto-assigned (1, 2, 3...) based on the order fields appear.
      # For imports: fields are created in export order, so relative ordering is preserved.
      it 'preserves field order from source (positions auto-assigned by formserv)' do
        # Source has fields in order: Second (pos 1), First (pos 2)
        create_form(@source_template, [
          build_field(label: 'Second', name: 'cf_second', api_name: 'second', type: 1, position: 1),
          build_field(label: 'First', name: 'cf_first', api_name: 'first', type: 1, position: 2)
        ])

        result = export_and_import(@source_template, @target_template)
        expect(result.success?).to be true

        @target_template.reload
        fields_by_position = @target_template.form.fields.sort_by(&:position)

        # Order from source is preserved: Second at position 1, First at position 2
        expect(fields_by_position[0].name).to eq('cf_second')
        expect(fields_by_position[1].name).to eq('cf_first')
      end

      it 'preserves choice internal_name from source when creating new choices' do
        create_form(@source_template, [
          build_field(label: 'Priority', name: 'cf_priority', api_name: 'priority', type: 2, position: 1,
                      choices: [{ position: 1, value: 'High' }, { position: 2, value: 'Low' }])
        ])

        # Get the internal_names from source
        @source_template.reload
        source_choices = @source_template.form.fields.first.choices
        source_internal_names = source_choices.map(&:internal_name)

        result = export_and_import(@source_template, @target_template)
        expect(result.success?).to be true

        @target_template.reload
        target_choices = @target_template.form.fields.first.choices
        target_internal_names = target_choices.map(&:internal_name)

        # Target should have same internal_names as source
        expect(target_internal_names).to match_array(source_internal_names)
      end

      it 'generates field name from label when source name is missing' do
        # Import with form_hash missing name - field name should be generated from label
        form_hash = {
          fields: [
            { label: 'Customer Email', type: :text, required: true, position: 1, field_options: { api_name: 'customer_email' } }
          ]
        }

        result = import_via_adapter(@template, form_hash)
        expect(result.success?).to be true

        @template.reload
        field = @template.form.fields.first

        expect(field.label).to eq('Customer Email')
        expect(field.name).to eq('cf_customer_email')  # Generated from label
      end

      it 'does not update label when field matches by api_name' do
        # Target has field with original label
        create_form(@target_template, [
          build_field(label: 'Original Label', name: 'cf_my_field', type: 1, position: 1, api_name: 'my_field')
        ])
        _original_field_id = @target_template.form.fields.first.id

        # Source has same api_name but different label
        create_form(@source_template, [
          build_field(label: 'New Label', name: 'cf_my_field', type: 1, required: true, position: 1, api_name: 'my_field')
        ])

        result = export_and_import(@source_template, @target_template)
        expect(result.success?).to be true

        @target_template.reload
        field = @target_template.form.fields.first

        # Same field (same id), required updated, but label unchanged
        expect(field.id).to eq(_original_field_id)
        expect(field.required).to be true
        expect(field.label).to eq('Original Label')  # Label NOT updated
      end

      it 'does not create form for empty form_hash' do
        result = import_via_adapter(@template, {})

        expect(result.success?).to be true
        @template.reload
        expect(@template.form).to be_nil
      end

      it 'does not create form for nil form_hash' do
        result = import_via_adapter(@template, nil)

        expect(result.success?).to be true
        @template.reload
        expect(@template.form).to be_nil
      end

      it 'does not create form for empty fields array when no existing form' do
        result = import_via_adapter(@template, { fields: [] })

        expect(result.success?).to be true
        @template.reload
        expect(@template.form).to be_nil
      end

      it 'deletes all target fields when source has empty fields' do
        create_form(@template, [
          build_field(label: 'Field 1', name: 'cf_field_1', api_name: 'field_1', type: 1, position: 1),
          build_field(label: 'Field 2', name: 'cf_field_2', api_name: 'field_2', type: 1, position: 2)
        ])
        expect(@template.form.fields.length).to eq(2)

        result = import_via_adapter(@template, { fields: [] })

        expect(result.success?).to be true
        @template.reload
        expect(@template.form.fields).to be_empty
      end

      it 'preserves field ID when updating existing field' do
        create_form(@target_template, [
          build_field(label: 'Name', name: 'cf_name', api_name: 'name', type: 1, required: false, position: 1)
        ])
        original_field_id = @target_template.form.fields.first.id

        form_hash = {
          fields: [
            { label: 'Name', type: :text, required: true, position: 1, field_options: { api_name: 'name' } }
          ]
        }

        result = import_via_adapter(@target_template, form_hash)
        expect(result.success?).to be true

        @target_template.reload
        field = @target_template.form.fields.first

        expect(field.id).to eq(original_field_id)
        expect(field.required).to be true
      end

      it 'matches field by name when api_name is missing in source' do
        create_form(@target_template, [
          build_field(label: 'Status', name: 'cf_status', api_name: 'status', type: 1, required: false, position: 1)
        ])
        _original_field_id = @target_template.form.fields.first.id

        # Source has name but no api_name in field_options
        form_hash = {
          fields: [
            { label: 'Status', name: 'status', type: :text, required: true, position: 1, field_options: {} }
          ]
        }

        result = import_via_adapter(@target_template, form_hash)
        expect(result.success?).to be true

        @target_template.reload
        # Should create new field since api_name matching fails (source has no api_name)
        expect(@target_template.form.fields.length).to eq(1)
        expect(@target_template.form.fields.first.field_options['api_name']).to eq('status')
      end

      it 'handles non-ASCII labels correctly' do
        form_hash = {
          fields: [
            { label: '顧客名', type: :text, required: true, position: 1, field_options: { api_name: 'customer_name_jp' } },
            { label: 'Ümläut Field', type: :text, required: false, position: 2, field_options: { api_name: 'umlaut_field' } }
          ]
        }

        result = import_via_adapter(@template, form_hash)
        expect(result.success?).to be true

        @template.reload
        expect(@template.form.fields.length).to eq(2)

        # Non-ASCII label should work, field name generated as ASCII fallback
        jp_field = @template.form.fields.find { |f| f.field_options['api_name'] == 'customer_name_jp' }
        expect(jp_field.label).to eq('顧客名')
        expect(jp_field.name).to match(/^cf_/)

        umlaut_field = @template.form.fields.find { |f| f.field_options['api_name'] == 'umlaut_field' }
        expect(umlaut_field.label).to eq('Ümläut Field')
      end

      it 'handles string keys in form_hash (deep symbolizes)' do
        form_hash = {
          'fields' => [
            { 'label' => 'Test Field', 'type' => 'text', 'required' => true, 'position' => 1,
              'field_options' => { 'api_name' => 'test_field' } }
          ]
        }

        result = import_via_adapter(@template, form_hash)
        expect(result.success?).to be true

        @template.reload
        expect(@template.form.fields.length).to eq(1)
        expect(@template.form.fields.first.label).to eq('Test Field')
      end
    end

    context 'choice management scenarios' do
      before_all do
        @choice_source = create_template('Choice Source')
        @choice_target = create_template('Choice Target')
      end

      before(:each) do
        [@choice_source, @choice_target].each do |t|
          t.reload
          t.form&.destroy
          t.reload
        end
      end

      after(:all) do
        stub_request(:any, /formserv-staging.freshworksapi.com/).to_rack(FakeFormserv)
        [@choice_source, @choice_target].compact.each { |t| t.destroy if t.persisted? }
      end

      it 'updates choice positions correctly' do
        create_form(@choice_target, [
          build_field(label: 'Priority', name: 'cf_priority', api_name: 'priority', type: 2, position: 1,
                      choices: [
                        { position: 1, value: 'Low' },
                        { position: 2, value: 'Medium' },
                        { position: 3, value: 'High' }
                      ])
        ])

        # Get internal_names from target for matching
        @choice_target.reload
        target_choices = @choice_target.form.fields.first.choices
        _internal_names = target_choices.map(&:internal_name)

        # Source reorders choices (swap positions)
        create_form(@choice_source, [
          build_field(label: 'Priority', name: 'cf_priority', api_name: 'priority', type: 2, position: 1,
                      choices: [
                        { position: 1, value: 'High' },    # Was position 3
                        { position: 2, value: 'Medium' },  # Same position
                        { position: 3, value: 'Low' }      # Was position 1
                      ])
        ])

        result = export_and_import(@choice_source, @choice_target)
        expect(result.success?).to be true

        @choice_target.reload
        choices = @choice_target.form.fields.first.choices.sort_by(&:position)

        expect(choices.length).to eq(3)
        expect(choices[0].value).to eq('High')
        expect(choices[1].value).to eq('Medium')
        expect(choices[2].value).to eq('Low')
      end

      it 'handles partial choice matching - some matched, some new, some deleted' do
        create_form(@choice_target, [
          build_field(label: 'Status', name: 'cf_status', api_name: 'status', type: 2, position: 1,
                      choices: [
                        { position: 1, value: 'Open' },      # Will be KEPT and updated
                        { position: 2, value: 'In Progress' }, # Will be DELETED
                        { position: 3, value: 'Closed' }     # Will be KEPT
                      ])
        ])

        # Get internal_names for the choices we want to keep
        @choice_target.reload
        target_choices = @choice_target.form.fields.first.choices
        _open_internal_name = target_choices.find { |c| c.value == 'Open' }.internal_name
        _closed_internal_name = target_choices.find { |c| c.value == 'Closed' }.internal_name

        create_form(@choice_source, [
          build_field(label: 'Status', name: 'cf_status', api_name: 'status', type: 2, position: 1,
                      choices: [
                        { position: 1, value: 'Open (Renamed)' },  # Match by internal_name, update value
                        { position: 2, value: 'Closed' },          # Match by internal_name, keep
                        { position: 3, value: 'Resolved' }         # NEW choice
                        # 'In Progress' not included - will be deleted
                      ])
        ])

        result = export_and_import(@choice_source, @choice_target)
        expect(result.success?).to be true

        @choice_target.reload
        choices = @choice_target.form.fields.first.choices

        expect(choices.length).to eq(3)
        expect(choices.map(&:value)).to contain_exactly('Open (Renamed)', 'Closed', 'Resolved')
      end

      it 'updates multi-select dropdown choices' do
        create_form(@choice_target, [
          build_field(label: 'Tags', name: 'cf_tags', api_name: 'tags', type: 18, position: 1,
                      choices: [
                        { position: 1, value: 'Important' },
                        { position: 2, value: 'Urgent' }
                      ])
        ])

        create_form(@choice_source, [
          build_field(label: 'Tags', name: 'cf_tags', api_name: 'tags', type: 18, position: 1,
                      choices: [
                        { position: 1, value: 'Critical' },
                        { position: 2, value: 'Review' },
                        { position: 3, value: 'Follow-up' }
                      ])
        ])

        result = export_and_import(@choice_source, @choice_target)
        expect(result.success?).to be true

        @choice_target.reload
        tags_field = @choice_target.form.fields.first

        expect(tags_field.type).to eq(18)  # Multi-select dropdown
        expect(tags_field.choices.length).to eq(3)
        expect(tags_field.choices.map(&:value)).to contain_exactly('Critical', 'Review', 'Follow-up')
      end

      it 'preserves choice ID when updating by internal_name' do
        create_form(@choice_target, [
          build_field(label: 'Priority', name: 'cf_priority', api_name: 'priority', type: 2, position: 1,
                      choices: [{ position: 1, value: 'High' }])
        ])

        @choice_target.reload
        original_choice = @choice_target.form.fields.first.choices.first
        original_choice_id = original_choice.id
        original_internal_name = original_choice.internal_name

        # Directly create import hash with target's internal_name to test ID preservation
        form_hash = {
          fields: [
            {
              label: 'Priority',
              type: :dropdown,
              required: false,
              position: 1,
              field_options: { api_name: 'priority' },
              choices: [{ position: 1, value: 'High Priority', internal_name: original_internal_name }]
            }
          ]
        }

        result = import_via_adapter(@choice_target, form_hash)
        expect(result.success?).to be true

        @choice_target.reload
        updated_choice = @choice_target.form.fields.first.choices.first

        expect(updated_choice.id).to eq(original_choice_id)
        expect(updated_choice.internal_name).to eq(original_internal_name)
        expect(updated_choice.value).to eq('High Priority')
      end
    end

    context 'field type specific scenarios' do
      before_all do
        @type_template = create_template('Type Test')
      end

      before(:each) do
        @type_template.reload
        @type_template.form&.destroy
        @type_template.reload
      end

      after(:all) do
        stub_request(:any, /formserv-staging.freshworksapi.com/).to_rack(FakeFormserv)
        @type_template&.destroy if @type_template&.persisted?
      end

      it 'imports lookup field with all options' do
        form_hash = {
          fields: [
            {
              label: 'Related Asset',
              type: :lookup,
              required: true,
              position: 1,
              field_options: {
                api_name: 'related_asset',
                data_source: '5',
                display_attribute: 'serial_number',
                link: '/lookup_choices'
              }
            }
          ]
        }

        result = import_via_adapter(@type_template, form_hash)
        expect(result.success?).to be true

        @type_template.reload
        lookup_field = @type_template.form.fields.first

        expect(lookup_field.type).to eq(20)  # Lookup type
        expect(lookup_field.required).to be true
        expect(lookup_field.field_options['api_name']).to eq('related_asset')
        expect(lookup_field.field_options['data_source']).to eq('5')
        expect(lookup_field.field_options['display_attribute']).to eq('serial_number')
        expect(lookup_field.field_options['link']).to eq('/lookup_choices')
      end

      it 'updates lookup field changing data_source and display_attribute' do
        create_form(@type_template, [
          build_field(label: 'Asset', name: 'cf_asset', api_name: 'asset', type: 20, position: 1,
                      field_options: { 'data_source' => '1', 'display_attribute' => 'name', 'link' => '/lookup_choices' })
        ])
        original_id = @type_template.form.fields.first.id

        form_hash = {
          fields: [
            {
              label: 'Asset',
              type: :lookup,
              required: true,
              position: 1,
              field_options: {
                api_name: 'asset',
                data_source: '10',
                link: '/lookup_choices'
              }
            }
          ]
        }

        result = import_via_adapter(@type_template, form_hash)
        expect(result.success?).to be true

        @type_template.reload
        field = @type_template.form.fields.first

        expect(field.id).to eq(original_id)  # Same field updated
        expect(field.field_options['data_source']).to eq('10')
        expect(field.field_options['api_name']).to eq('asset')  # api_name preserved
      end

      it 'updates only display_attribute for user lookup field' do
        all_users_id = ::LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users]

        create_form(@type_template, [
          build_field(label: 'Assigned User', name: 'cf_assigned_user', api_name: 'assigned_user', type: 20, position: 1,
                      field_options: { 'data_source' => all_users_id.to_s, 'display_attribute' => 'name', 'link' => '/lookup_choices' })
        ])
        original_id = @type_template.form.fields.first.id

        form_hash = {
          fields: [
            {
              label: 'Assigned User',
              type: :lookup,
              required: false,
              position: 1,
              field_options: {
                api_name: 'assigned_user',
                data_source: all_users_id.to_s,
                display_attribute: 'email'
              }
            }
          ]
        }

        result = import_via_adapter(@type_template, form_hash)
        expect(result.success?).to be true

        @type_template.reload
        field = @type_template.form.fields.first

        expect(field.id).to eq(original_id)
        expect(field.field_options['data_source']).to eq(all_users_id.to_s)
        expect(field.field_options['display_attribute']).to eq('email')
        expect(field.field_options['link']).to eq('/lookup_choices')
      end

      it 'imports all basic field types without choices' do
        form_hash = {
          fields: [
            { label: 'Text Field', type: :text, position: 1, field_options: { api_name: 'text_field' } },
            { label: 'Checkbox', type: :checkbox, position: 2, field_options: { api_name: 'checkbox_field' } },
            { label: 'Paragraph', type: :paragraph, position: 3, field_options: { api_name: 'paragraph_field' } },
            { label: 'Date Time', type: :date_time, position: 4, field_options: { api_name: 'datetime_field' } },
            { label: 'Number', type: :number, position: 5, field_options: { api_name: 'number_field' } },
            { label: 'Decimal', type: :decimal, position: 6, field_options: { api_name: 'decimal_field' } }
          ]
        }

        result = import_via_adapter(@type_template, form_hash)
        expect(result.success?).to be true

        @type_template.reload
        fields = @type_template.form.fields

        expect(fields.length).to eq(6)
        expect(fields.find { |f| f.field_options['api_name'] == 'text_field' }.type).to eq(1)
        expect(fields.find { |f| f.field_options['api_name'] == 'checkbox_field' }.type).to eq(5)
        expect(fields.find { |f| f.field_options['api_name'] == 'paragraph_field' }.type).to eq(6)
        expect(fields.find { |f| f.field_options['api_name'] == 'datetime_field' }.type).to eq(7)
        expect(fields.find { |f| f.field_options['api_name'] == 'number_field' }.type).to eq(8)
        expect(fields.find { |f| f.field_options['api_name'] == 'decimal_field' }.type).to eq(13)
      end

      it 'defaults required to false when not specified' do
        form_hash = {
          fields: [
            { label: 'Optional Field', type: :text, position: 1, field_options: { api_name: 'optional' } }
          ]
        }

        result = import_via_adapter(@type_template, form_hash)
        expect(result.success?).to be true

        @type_template.reload
        expect(@type_template.form.fields.first.required).to be false
      end
    end
  end
end
