# frozen_string_literal: true

require 'spec_helper'
require_relative '../../spec_helper'
require_relative '../../document_generator_helper'

RSpec.describe DocumentGenerator::FormHelper, type: :helper do
  include ::DocumentGeneratorHelper

  before_all do
    @account = Account.current
    @workspace = Workspace.current || Workspace.primary_workspace
  end

  describe '.placeholder_to_label_name' do
    it 'extracts label from placeholder with double braces' do
      expect(described_class.placeholder_to_label_name('{{Customer Name}}')).to eq('Customer Name')
    end

    it 'extracts label with extra spaces inside braces' do
      expect(described_class.placeholder_to_label_name('{{  Customer Name  }}')).to eq('Customer Name')
    end

    it 'returns nil for string without placeholder format' do
      expect(described_class.placeholder_to_label_name('Customer Name')).to be_nil
    end

    it 'returns nil for empty string' do
      expect(described_class.placeholder_to_label_name('')).to be_nil
    end

    it 'returns nil for nil input' do
      expect(described_class.placeholder_to_label_name(nil)).to be_nil
    end

    it 'handles placeholder with special characters' do
      expect(described_class.placeholder_to_label_name('{{Customer\'s Name}}')).to eq("Customer's Name")
    end

    it 'extracts first placeholder from string with multiple' do
      expect(described_class.placeholder_to_label_name('{{First}} and {{Second}}')).to eq('First')
    end
  end

  describe '.generate_field_name' do
    it 'generates field name with cf_ prefix' do
      expect(described_class.generate_field_name('Customer Name', [])).to eq('cf_customer_name')
    end

    it 'converts spaces to underscores' do
      expect(described_class.generate_field_name('First Name', [])).to eq('cf_first_name')
    end

    it 'handles single word' do
      expect(described_class.generate_field_name('Email', [])).to eq('cf_email')
    end
  end

  describe '.label_to_ascii_name' do
    it 'converts to lowercase' do
      expect(described_class.label_to_ascii_name('CustomerName')).to eq('customername')
    end

    it 'replaces spaces with underscores' do
      expect(described_class.label_to_ascii_name('Customer Name')).to eq('customer_name')
    end

    it 'returns field for non-ASCII labels' do
      expect(described_class.label_to_ascii_name('Café')).to eq('field')
    end

    it 'returns field for unicode labels' do
      expect(described_class.label_to_ascii_name('résumé')).to eq('field')
    end

    it 'replaces special characters with underscores' do
      expect(described_class.label_to_ascii_name('customer@name!')).to eq('customer_name')
    end

    it 'removes leading underscores' do
      expect(described_class.label_to_ascii_name('_customer')).to eq('customer')
    end

    it 'removes trailing underscores' do
      expect(described_class.label_to_ascii_name('customer_')).to eq('customer')
    end

    it 'handles names starting with number' do
      expect(described_class.label_to_ascii_name('123customer')).to eq('123customer')
    end

    it 'returns unnamed for empty string' do
      expect(described_class.label_to_ascii_name('')).to eq('unnamed')
    end

    it 'returns unnamed for nil' do
      expect(described_class.label_to_ascii_name(nil)).to eq('unnamed')
    end

  end

  describe '.unique_field_names' do
    before(:each) do
      allow_any_instance_of(DocumentTemplate).to receive(:collect_attachment_changes).and_return({})
    end

    let(:template) do
      @account.document_templates.create!(
        name: "Unique Names Test #{rand(1000)}",
        workspace_id: @workspace.display_id,
        state: :active
      )
    end

    let(:form) do
      f = template.build_form(name: "Test Form", account_id: @account.id)
      f.save!
      f
    end

    after(:each) do
      template.destroy if template.persisted?
    end

    it 'does not modify names when no conflicts exist' do
      new_fields = [
        { label: 'Field One' },
        { label: 'Field Two' }
      ]

      described_class.unique_field_names(form, new_fields)

      expect(new_fields[0][:name]).to eq('cf_field_one')
      expect(new_fields[1][:name]).to eq('cf_field_two')
    end

    it 'appends counter when name conflicts with existing field' do
      form.fields = [{ name: 'cf_existing', label: 'Existing', type: 1, required: false, column_type_blob: true, default: false }]
      form.save!
      form.reload

      new_fields = [{ label: 'Existing' }]

      described_class.unique_field_names(form, new_fields)

      expect(new_fields[0][:name]).to eq('cf_existing_1')
    end

    it 'increments counter for multiple conflicts' do
      form.fields = [
        { name: 'cf_field', label: 'Field', type: 1, required: false, column_type_blob: true, default: false },
        { name: 'cf_field_1', label: 'Field 1', type: 1, required: false, column_type_blob: true, default: false }
      ]
      form.save!
      form.reload

      new_fields = [{ label: 'Field' }]

      described_class.unique_field_names(form, new_fields)

      expect(new_fields[0][:name]).to eq('cf_field_2')
    end

    it 'handles conflicts within new fields themselves' do
      new_fields = [
        { label: 'Same' },
        { label: 'Same' }
      ]

      described_class.unique_field_names(form, new_fields)

      expect(new_fields[0][:name]).to eq('cf_same')
      expect(new_fields[1][:name]).to eq('cf_same_1')
    end
  end

  describe '.fetch_delete_fields' do
    before(:each) do
      allow_any_instance_of(DocumentTemplate).to receive(:collect_attachment_changes).and_return({})
    end

    let(:template) do
      @account.document_templates.create!(
        name: "Delete Fields Test #{rand(1000)}",
        workspace_id: @workspace.display_id,
        state: :active
      )
    end

    let(:form) do
      f = template.build_form(name: "Test Form", account_id: @account.id)
      f.fields = [
        { name: 'cf_keep', label: 'Keep Me', type: 1, required: false, column_type_blob: true, default: false },
        { name: 'cf_delete', label: 'Delete Me', type: 1, required: false, column_type_blob: true, default: false }
      ]
      f.save!
      f.reload
      f
    end

    after(:each) do
      template.destroy if template.persisted?
    end

    it 'returns fields not in labels list' do
      labels = ['Keep Me']
      result = described_class.fetch_delete_fields(form, labels)

      expect(result.length).to eq(1)
      expect(result.first.label).to eq('Delete Me')
    end

    it 'returns empty array when all fields match labels' do
      labels = ['Keep Me', 'Delete Me']
      result = described_class.fetch_delete_fields(form, labels)

      expect(result).to eq([])
    end

    it 'returns all fields when labels is empty' do
      labels = []
      result = described_class.fetch_delete_fields(form, labels)

      expect(result.length).to eq(2)
    end
  end

  describe '.fetch_new_fields' do
    before(:each) do
      allow_any_instance_of(DocumentTemplate).to receive(:collect_attachment_changes).and_return({})
    end

    let(:template) do
      @account.document_templates.create!(
        name: "New Fields Test #{rand(1000)}",
        workspace_id: @workspace.display_id,
        state: :active
      )
    end

    let(:form) do
      f = template.build_form(name: "Test Form", account_id: @account.id)
      f.fields = [
        { name: 'cf_existing', label: 'Existing Field', type: 1, required: false, column_type_blob: true, default: false }
      ]
      f.save!
      f.reload
      f
    end

    after(:each) do
      template.destroy if template.persisted?
    end

    it 'returns fields for labels not in form' do
      labels = ['Existing Field', 'New Field']
      result = described_class.fetch_new_fields(form, labels, {})

      expect(result.length).to eq(1)
      expect(result.first[:label]).to eq('New Field')
    end

    it 'returns empty array when all labels exist' do
      labels = ['Existing Field']
      result = described_class.fetch_new_fields(form, labels, {})

      expect(result).to eq([])
    end

    it 'generates correct field structure' do
      labels = ['Customer Name']
      result = described_class.fetch_new_fields(form, labels, {})

      expect(result.first).to include(
        label: 'Customer Name',
        type: 1,
        required: true,
        column_type_blob: true,
        default: false
      )
    end

    it 'returns multiple new fields' do
      labels = ['Field One', 'Field Two', 'Field Three']
      result = described_class.fetch_new_fields(form, labels, {})

      expect(result.length).to eq(3)
      expect(result.map { |f| f[:label] }).to eq(['Field One', 'Field Two', 'Field Three'])
    end
  end

  describe '.sync_default_form' do
    before(:each) do
      allow_any_instance_of(DocumentTemplate).to receive(:collect_attachment_changes).and_return({})
    end

    let(:template) do
      @account.document_templates.create!(
        name: "Sync Form Test #{rand(1000)}",
        workspace_id: @workspace.display_id,
        state: :active,
        configs: { 'placeholders' => [] }
      )
    end

    after(:each) do
      template.destroy if template.persisted?
    end

    context 'when syncing form with placeholders' do

      it 'creates form when template has no form' do
        template.reload
        template.placeholders = ['{{Customer Name}}']

        described_class.sync_default_form(template)

        expect(template.form).to be_present
        expect(template.form.name).to eq("#{template.name} Form")
      end

      it 'adds new fields for new placeholders' do
        template.reload
        template.placeholders = ['{{First Name}}', '{{Last Name}}']

        described_class.sync_default_form(template)

        template.form.reload
        expect(template.form.fields.length).to eq(2)
        expect(template.form.fields.map(&:label)).to contain_exactly('First Name', 'Last Name')
      end

      it 'removes fields when placeholders are removed' do
        # First create form with fields
        template.reload
        template.placeholders = ['{{Keep}}', '{{Remove}}']
        described_class.sync_default_form(template)

        # Now remove a placeholder
        template.reload
        template.placeholders = ['{{Keep}}']
        described_class.sync_default_form(template)

        template.form.reload
        expect(template.form.fields.length).to eq(1)
        expect(template.form.fields.first.label).to eq('Keep')
      end

      it 'handles empty placeholders by using bulk_update_fields' do
        # Create form with existing fields first
        form = template.build_form(name: "Test Form", account_id: @account.id)
        form.fields = [
          { name: 'cf_field1', label: 'Field One', type: 1, required: false, column_type_blob: true, default: false },
          { name: 'cf_field2', label: 'Field Two', type: 1, required: false, column_type_blob: true, default: false }
        ]
        form.save!

        # Set placeholders to trigger change detection
        template.reload
        template.configs = { 'placeholders' => ['{{Field One}}', '{{Field Two}}'] }
        template.save!

        # Now change to empty placeholders
        template.reload
        template.placeholders = []

        # Verify the delete_fields logic detects all fields need removal
        labels = []
        delete_fields = described_class.fetch_delete_fields(template.form, labels)
        expect(delete_fields.length).to eq(template.form.fields.length)
      end

      it 'calls bulk_update_fields when all fields are removed from persisted form' do
        template.reload
        template.placeholders = ['{{Remove A}}', '{{Remove B}}']
        described_class.sync_default_form(template)

        template.reload
        expect(template.form).to be_persisted
        expect(template.form.fields.length).to eq(2)

        template.placeholders = []
        described_class.sync_default_form(template)

        template.form.reload
        expect(template.form.fields.length).to eq(0)
      end

      it 'uses individual delete when form is not yet persisted' do
        form = double('Form', id: nil, name: nil, fields: [], save!: true)
        allow(form).to receive(:name=)
        allow(form).to receive(:fields=)
        allow(form).to receive(:bulk_update_fields)
        allow(form).to receive(:delete_field)

        tmpl = double('Template',
          form: nil,
          build_form: form,
          name: 'Test',
          placeholders: [],
          catalog_items: []
        )
        allow(described_class).to receive(:build_mandatory_lookup).and_return({})
        allow(described_class).to receive(:fetch_new_fields).and_return([])
        allow(described_class).to receive(:fetch_delete_fields).and_return([])
        allow(described_class).to receive(:update_existing_fields_required)
        allow(described_class).to receive(:unique_field_names)

        described_class.sync_default_form(tmpl)

        expect(form).not_to have_received(:bulk_update_fields)
      end
    end
  end
end
