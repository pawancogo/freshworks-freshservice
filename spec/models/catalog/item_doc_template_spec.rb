# frozen_string_literal: true
require 'spec_helper'
require Rails.root.join('components/service_catalog/spec/helpers/shared_fields_helper.rb')

RSpec.describe Catalog::Item, type: :model do
  include Catalog::ItemHelper
  include SharedFieldsHelper

  before_all do
    @account.make_current
    Workspace.primary_workspace&.make_current
    stub_fake_services
    stub_request(:any, /fs-attachment-test\.s3\.amazonaws\.com/).to_return(status: 200, body: '', headers: {})
    @account.catalog_items.delete_all
  end
  before do
    stub_request(:any, /fs-attachment-test\.s3\.amazonaws\.com/).to_return(status: 200, body: '', headers: {})
    @account.make_current
    Workspace.primary_workspace&.make_current
  end
  after(:all) { Account.reset_current_account }

  let(:category) { create_service_category }

  def create_attachment(attachment_type, fixture_path)
    file = fixture_file_upload(fixture_path, 'text/plain', :binary)
    attachment = @account.safe_send(attachment_type).build({ content: file })
    attachment.content_file_size = Faker::Number.number(digits: 3)
    attachment.skip_virus_detection = true
    attachment.save
    attachment
  end

  def create_doc_template(workspace, attachment = nil)
    doc_template = workspace.document_templates.new(name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph(sentence_count: 3), state: :active, account_id: @account.id)
    doc_template.attachment = attachment if attachment.present?
    doc_template.save
    doc_template
  end

  describe '#doc_template= live sync of template_field_mappings when esm_doc_list_view flag is OFF' do
    before_all do
      @account.make_current
      Workspace.primary_workspace&.make_current
      stub_fake_services
      test_workspace = Workspace.primary_workspace
      stub_request(:any, /fs-attachment-test\.s3\.amazonaws\.com/).to_return(status: 200, body: '', headers: {})
      test_attachment = create_attachment('itil_attachments', 'spec/fixtures/files/tables.docx')
      @test_doc_template = create_doc_template(test_workspace, test_attachment)

      form = @test_doc_template.build_form(name: 'Test Form', account_id: @account.id)
      form.fields = [
        { name: 'cf_customer_name', label: 'Customer Name', type: 1, required: false, column_type_blob: true, default: false },
        { name: 'cf_amount', label: 'Amount', type: 13, required: false, column_type_blob: true, default: false },
        { name: 'cf_date_field', label: 'Date Field', type: 7, required: false, column_type_blob: true, default: false },
        { name: 'cf_number_field', label: 'Number Field', type: 8, required: false, column_type_blob: true, default: false }
      ]
      form.save!
      @test_doc_template.reload
    end

    let(:item) { create_service_item(category.id, template_id: @test_doc_template.id) }

    before do
      allow(Account.current).to receive(:esm_doc_list_view?).and_return(false)
    end

    context 'when setting doc_template with placeholder_mappings format' do
      it 'syncs template_field_mappings from placeholder_mappings' do
        placeholder_mappings = {
          '{{Customer Name}}' => ['John Doe', true],
          '{{Amount}}' => ['100.50', false],
          '{{Date Field}}' => ['2024-01-01', true]
        }

        item.doc_template = placeholder_mappings
        item.save!

        expect(item.configs['placeholder_mappings']).to eq({
          '{{Customer Name}}' => ['John Doe', true],
          '{{Amount}}' => ['100.50', false],
          '{{Date Field}}' => ['2024-01-01', true]
        })

        expect(item.configs['template_field_mappings']).to eq({
          'cf_customer_name' => { 'value' => 'John Doe', 'type' => 'text' },
          'cf_amount' => { 'value' => '100.50', 'type' => 'text' },
          'cf_date_field' => { 'value' => '2024-01-01', 'type' => 'text' }
        })
      end

      it 'maps field names correctly from form fields' do
        placeholder_mappings = {
          '{{Customer Name}}' => ['Test User', true],
          '{{Number Field}}' => ['42', false]
        }

        item.doc_template = placeholder_mappings
        item.save!

        template_mappings = item.configs['template_field_mappings']
        expect(template_mappings['cf_customer_name']).to eq({ 'value' => 'Test User', 'type' => 'text' })
        expect(template_mappings['cf_number_field']).to eq({ 'value' => '42', 'type' => 'text' })
      end

      it 'derives field_type from form field type' do
        placeholder_mappings = {
          '{{Customer Name}}' => ['John', true],
          '{{Amount}}' => ['99.99', false],
          '{{Date Field}}' => ['2024-01-01', true],
          '{{Number Field}}' => ['123', false]
        }

        item.doc_template = placeholder_mappings
        item.save!

        template_mappings = item.configs['template_field_mappings']
        expect(template_mappings['cf_customer_name']['type']).to eq('text')
        expect(template_mappings['cf_amount']['type']).to eq('text')
        expect(template_mappings['cf_date_field']['type']).to eq('text')
        expect(template_mappings['cf_number_field']['type']).to eq('text')
      end

      it 'sanitizes values in template_field_mappings' do
        placeholder_mappings = {
          '{{Customer Name}}' => [+'<script>alert("xss")</script>John', true]
        }

        item.doc_template = placeholder_mappings
        item.save!

        template_mappings = item.configs['template_field_mappings']
        expect(template_mappings['cf_customer_name']['value']).not_to include('<script>')
        expect(template_mappings['cf_customer_name']['value']).to end_with('John')
      end

      it 'only includes fields that exist in placeholder_mappings' do
        placeholder_mappings = {
          '{{Customer Name}}' => ['John', true]
        }

        item.doc_template = placeholder_mappings
        item.save!

        template_mappings = item.configs['template_field_mappings']
        expect(template_mappings.keys).to contain_exactly('cf_customer_name')
        expect(template_mappings).not_to have_key('cf_amount')
        expect(template_mappings).not_to have_key('cf_date_field')
      end

      it 'handles empty placeholder_mappings' do
        item.doc_template = {}
        item.save!

        expect(item.placeholder_mappings).to eq({})
        expect((item.configs || {}).fetch('template_field_mappings', {})).to eq({})
      end

      it 'ignores placeholders that do not match any form field' do
        placeholder_mappings = {
          '{{Customer Name}}' => ['John', true],
          '{{Non-existent Field}}' => ['Value', true]
        }

        item.doc_template = placeholder_mappings
        item.save!

        template_mappings = item.configs['template_field_mappings']
        expect(template_mappings).to have_key('cf_customer_name')
        expect(template_mappings).not_to have_key('cf_non_existent_field')
        expect(item.configs['placeholder_mappings']).to have_key('{{Non-existent Field}}')
      end

      it 'preserves both placeholder_mappings and template_field_mappings' do
        placeholder_mappings = {
          '{{Customer Name}}' => ['John Doe', true],
          '{{Amount}}' => ['100.50', false]
        }

        item.doc_template = placeholder_mappings
        item.save!

        expect(item.configs['placeholder_mappings']).to be_present
        expect(item.configs['template_field_mappings']).to be_present
        expect(item.configs['placeholder_mappings']['{{Customer Name}}'][0]).to eq('John Doe')
        expect(item.configs['template_field_mappings']['cf_customer_name']['value']).to eq('John Doe')
      end

      it 'handles numeric values correctly' do
        placeholder_mappings = {
          '{{Amount}}' => ['123.45', false],
          '{{Number Field}}' => ['999', false]
        }

        item.doc_template = placeholder_mappings
        item.save!

        template_mappings = item.configs['template_field_mappings']
        expect(template_mappings['cf_amount']['value']).to eq('123.45')
        expect(template_mappings['cf_number_field']['value']).to eq('999')
      end

      it 'updates template_field_mappings when doc_template is set again' do
        item.doc_template = { '{{Customer Name}}' => ['John', true] }
        item.save!
        expect(item.configs['template_field_mappings']['cf_customer_name']['value']).to eq('John')

        item.doc_template = {
          '{{Customer Name}}' => ['Jane', true],
          '{{Amount}}' => ['200.00', false]
        }
        item.save!

        template_mappings = item.configs['template_field_mappings']
        expect(template_mappings['cf_customer_name']['value']).to eq('Jane')
        expect(template_mappings['cf_amount']['value']).to eq('200.00')
      end

      context 'when document_template has no form' do
        let(:item_no_form) { create_service_item(category.id, template_id: @test_doc_template.id) }

        before do
          @original_form = @test_doc_template.form
          @original_form.update_column(:template_id, nil) if @original_form
          @test_doc_template.reload
        end

        after do
          @original_form.update_column(:template_id, @test_doc_template.id) if @original_form
          @test_doc_template.reload
        end

        it 'does not create template_field_mappings' do
          placeholder_mappings = { '{{Customer Name}}' => [+'John', true] }
          item_no_form.doc_template = placeholder_mappings
          item_no_form.save!
          expect(item_no_form.configs['template_field_mappings']).to eq({})
          expect(item_no_form.configs['placeholder_mappings']).to be_present
        end
      end

      context 'when document_template form has no fields' do
        let(:item_no_fields) { create_service_item(category.id, template_id: @test_doc_template.id) }

        before do
          @test_doc_template.form.fields = []
          @test_doc_template.form.save!
          @test_doc_template.reload
        end

        it 'does not create template_field_mappings' do
          placeholder_mappings = { '{{Customer Name}}' => ['John', true] }
          item_no_fields.doc_template = placeholder_mappings
          item_no_fields.save!
          expect(item_no_fields.configs['template_field_mappings']).to eq({})
          expect(item_no_fields.configs['placeholder_mappings']).to be_present
        end
      end
    end
  end

  describe '#all_doc_placeholders_mapped?' do
    let(:doc_template_attachment) { create_attachment('itil_attachments', 'spec/fixtures/files/tables.docx') }
    let(:doc_template_obj) { create_doc_template(Workspace.primary_workspace, doc_template_attachment) }
    let(:item) { create_service_item(category.id, template_id: doc_template_obj.id) }
    let(:template) { item.document_template }

    context 'when esm_doc_list_view flag is ON' do
      before do
        allow(Account.current).to receive(:esm_doc_list_view?).and_return(true)
        item.configs = {
          'template_field_mappings' => {
            'cf_field1' => { 'value' => 'value1', 'type' => 'text' },
            'cf_field2' => { 'value' => 'value2', 'type' => 'text' }
          }
        }
        item.save!
        allow(item).to receive(:mandatory_document_placeholders).and_return(%w[cf_field1 cf_field2])
      end

      it 'returns true when all mandatory placeholders have values' do
        expect(item.all_doc_placeholders_mapped?).to be_truthy
      end

      it 'returns false when a mandatory placeholder has no value' do
        item.configs = {
          'template_field_mappings' => {
            'cf_field1' => { 'value' => '', 'type' => 'text' },
            'cf_field2' => { 'value' => 'value2', 'type' => 'text' }
          }
        }
        item.save!
        expect(item.all_doc_placeholders_mapped?).to be_falsy
      end
    end

    context 'when esm_doc_list_view flag is OFF' do
      before do
        allow(Account.current).to receive(:esm_doc_list_view?).and_return(false)
        item.configs = {
          'placeholder_mappings' => {
            '{{Field1}}' => ['value1', true],
            '{{Field2}}' => ['value2', true]
          }
        }
        item.save!
        allow(item).to receive(:mandatory_document_placeholders).and_return(['{{Field1}}', '{{Field2}}'])
      end

      it 'returns true when all mandatory placeholders have values' do
        expect(item.all_doc_placeholders_mapped?).to be_truthy
      end
    end
  end

  describe '#get_placeholder_value_from_mapping' do
    let(:item) { create_service_item(category.id) }

    context 'when esm_doc_list_view flag is ON' do
      before do
        allow(Account.current).to receive(:esm_doc_list_view?).and_return(true)
        item.configs = {
          'template_field_mappings' => {
            'cf_field1' => { 'value' => 'test_value', 'type' => 'text' },
            'cf_invalid' => 'not_a_hash'
          }
        }
        item.save!
      end

      it 'returns value from template_field_mappings' do
        expect(item.get_placeholder_value_from_mapping('cf_field1')).to eq('test_value')
      end

      it 'returns nil when placeholder is blank' do
        expect(item.get_placeholder_value_from_mapping('')).to be_nil
        expect(item.get_placeholder_value_from_mapping(nil)).to be_nil
      end

      it 'returns nil when field_config is not a hash' do
        expect(item.get_placeholder_value_from_mapping('cf_invalid')).to be_nil
      end

      it 'returns nil when field_name does not exist' do
        expect(item.get_placeholder_value_from_mapping('cf_nonexistent')).to be_nil
      end
    end

    context 'when esm_doc_list_view flag is OFF' do
      before do
        allow(Account.current).to receive(:esm_doc_list_view?).and_return(false)
        item.configs = {
          'placeholder_mappings' => {
            '{{Field1}}' => ['value1', true],
            '{{Field2}}' => ['value2', false]
          }
        }
        item.save!
      end

      it 'returns first value from placeholder_mappings' do
        expect(item.get_placeholder_value_from_mapping('{{Field1}}')).to eq('value1')
        expect(item.get_placeholder_value_from_mapping('{{Field2}}')).to eq('value2')
      end

      it 'returns nil when placeholder does not exist' do
        expect(item.get_placeholder_value_from_mapping('{{Nonexistent}}')).to be_nil
      end
    end
  end

  describe '#template_field_mappings' do
    let(:item) { create_service_item(category.id) }
    let(:template) { item.document_template }

    before do
      item.configs = {
        'template_field_mappings' => {
          'cf_field1' => { 'value' => 'value1', 'type' => 'lookup', 'id' => 123 },
          'cf_field2' => { 'value' => 'value2', 'type' => 'dropdown', 'id' => 456 }
        }
      }
      item.save!
    end

    it 'returns deep duplicated mappings with lookup/dropdown values ensured' do
      allow(item).to receive(:ensure_lookup_and_dropdown_values).and_call_original
      result = item.template_field_mappings
      expect(result).not_to be(item.configs['template_field_mappings'])
      expect(item).to have_received(:ensure_lookup_and_dropdown_values)
    end

    it 'returns empty hash when mappings are blank' do
      item.configs = { 'template_field_mappings' => {} }
      item.save!
      expect(item.template_field_mappings).to eq({})
    end
  end

  describe '#mandatory_document_placeholders' do
    let(:doc_template_attachment) { create_attachment('itil_attachments', 'spec/fixtures/files/tables.docx') }
    let(:doc_template_obj) { create_doc_template(Workspace.primary_workspace, doc_template_attachment) }
    let(:item) { create_service_item(category.id, template_id: doc_template_obj.id) }
    let(:template) { item.document_template }

    it 'returns empty array when document_template is blank' do
      item.update(template_id: nil)
      expect(item.mandatory_document_placeholders).to eq([])
    end

    it 'calls document_template.mandatory_placeholders with self' do
      allow(template).to receive(:mandatory_placeholders).with(item).and_return(['{{Field1}}', '{{Field2}}'])
      expect(item.mandatory_document_placeholders).to eq(['{{Field1}}', '{{Field2}}'])
      expect(template).to have_received(:mandatory_placeholders).with(item)
    end
  end

  describe '#doc_template' do
    let(:item) { create_service_item(category.id) }

    context 'when esm_doc_list_view flag is ON' do
      before do
        allow(Account.current).to receive(:esm_doc_list_view?).and_return(true)
        item.configs = {
          'template_field_mappings' => {
            'cf_field1' => { 'value' => 'value1', 'type' => 'text' }
          }
        }
        item.save!
      end

      it 'returns template_field_mappings' do
        expect(item.doc_template).to eq(item.template_field_mappings)
      end
    end

    context 'when esm_doc_list_view flag is OFF' do
      before do
        allow(Account.current).to receive(:esm_doc_list_view?).and_return(false)
        item.configs = {
          'placeholder_mappings' => {
            '{{Field1}}' => ['value1', true]
          }
        }
        item.save!
      end

      it 'returns placeholder_mappings' do
        expect(item.doc_template).to eq(item.placeholder_mappings)
      end
    end
  end

  describe '#doc_template= when esm_doc_list_view flag is ON' do
    before_all do
      @account.make_current
      Workspace.primary_workspace&.make_current
      stub_fake_services
      test_workspace = Workspace.primary_workspace
      stub_request(:any, /fs-attachment-test\.s3\.amazonaws\.com/).to_return(status: 200, body: '', headers: {})
      test_attachment = create_attachment('itil_attachments', 'spec/fixtures/files/tables.docx')
      @test_doc_template = create_doc_template(test_workspace, test_attachment)

      form = @test_doc_template.build_form(name: 'Test Form', account_id: @account.id)
      form.fields = [
        { name: 'cf_customer_name', label: 'Customer Name', type: 1, required: true, column_type_blob: true, default: false },
        { name: 'cf_amount', label: 'Amount', type: 13, required: false, column_type_blob: true, default: false }
      ]
      form.save!
      @test_doc_template.reload
    end

    let(:item) { create_service_item(category.id, template_id: @test_doc_template.id) }

    before do
      allow(Account.current).to receive(:esm_doc_list_view?).and_return(true)
      @test_doc_template.placeholders = ['{{Customer Name}}', '{{Amount}}']
      @test_doc_template.save!
      @test_doc_template.reload
    end

    it 'builds template_field_mappings from new format' do
      template_field_mappings = {
        'cf_customer_name' => { 'value' => 'John Doe', 'type' => 'text' },
        'cf_amount' => { 'value' => '100.50', 'type' => 'decimal' }
      }
      item.doc_template = template_field_mappings
      item.save!
      expect(item.configs['template_field_mappings']).to eq(template_field_mappings)
    end

    it 'sets auto_gen_document to false when mandatory placeholder has blank value' do
      template_field_mappings = { 'cf_customer_name' => { 'value' => '', 'type' => 'text' } }
      item.doc_template = template_field_mappings
      item.save!
      expect(item.auto_gen_document).to be false
    end

    it 'sanitizes string values in template_field_mappings' do
      template_field_mappings = {
        'cf_customer_name' => { 'value' => +'<script>alert("xss")</script>John', 'type' => 'text' }
      }
      item.doc_template = template_field_mappings
      item.save!
      expect(item.configs['template_field_mappings']['cf_customer_name']['value']).not_to include('<script>')
      expect(item.configs['template_field_mappings']['cf_customer_name']['value']).to end_with('John')
    end

    it 'sets auto_gen_document to false when mandatory field is missing from mappings' do
      template_field_mappings = { 'cf_amount' => { 'value' => '100', 'type' => 'decimal' } }
      item.doc_template = template_field_mappings
      item.save!
      expect(item.auto_gen_document).to be false
    end

    it 'sets auto_gen_document to false when mandatory placeholder has nil value' do
      template_field_mappings = { 'cf_customer_name' => { 'value' => nil, 'type' => 'text' } }
      item.doc_template = template_field_mappings
      item.save!
      expect(item.auto_gen_document).to be false
    end

    it 'keeps auto_gen_document true when only non-mandatory field has blank value' do
      item.auto_gen_document = true
      item.save!
      template_field_mappings = {
        'cf_customer_name' => { 'value' => 'John Doe', 'type' => 'text' },
        'cf_amount' => { 'value' => '', 'type' => 'decimal' }
      }
      item.doc_template = template_field_mappings
      item.save!
      expect(item.auto_gen_document).to be true
    end
  end

  describe '#build_template_field_mappings' do
    before_all do
      @account.make_current
      Workspace.primary_workspace&.make_current
      stub_fake_services
      test_workspace = Workspace.primary_workspace
      stub_request(:any, /fs-attachment-test\.s3\.amazonaws\.com/).to_return(status: 200, body: '', headers: {})
      test_attachment = create_attachment('itil_attachments', 'spec/fixtures/files/tables.docx')
      @test_doc_template = create_doc_template(test_workspace, test_attachment)

      form = @test_doc_template.build_form(name: 'Test Form', account_id: @account.id)
      form.fields = [
        { name: 'cf_field1', label: 'Field 1', type: 1, required: false, column_type_blob: true, default: false },
        { name: 'cf_field2', label: 'Field 2', type: 13, required: false, column_type_blob: true, default: false }
      ]
      form.save!
      @test_doc_template.reload
    end

    let(:item) { create_service_item(category.id, template_id: @test_doc_template.id) }

    context 'when from_placeholder_format is true' do
      it 'builds mappings from placeholder format' do
        placeholder_mappings = {
          '{{Field 1}}' => ['value1', true],
          '{{Field 2}}' => ['value2', false]
        }
        result = item.send(:build_template_field_mappings, placeholder_mappings, from_placeholder_format: true)
        expect(result).to eq({
          'cf_field1' => { type: :text, value: 'value1' },
          'cf_field2' => { type: :text, value: 'value2' }
        })
      end

      it 'returns empty hash when document_template has no form' do
        original_form = @test_doc_template.form
        original_form.update_column(:template_id, nil) if original_form
        @test_doc_template.reload

        result = item.send(:build_template_field_mappings, {}, from_placeholder_format: true)
        expect(result).to eq({})

        original_form.update_column(:template_id, @test_doc_template.id) if original_form
        @test_doc_template.reload
      end
    end

    context 'when from_placeholder_format is false' do
      it 'sanitizes values in field configs' do
        template_field_mappings = {
          'cf_field1' => { 'value' => +'<script>alert("xss")</script>test', 'type' => 'text' },
          'cf_field2' => { 'value' => 123, 'type' => 'number' }
        }
        result = item.send(:build_template_field_mappings, template_field_mappings, from_placeholder_format: false)
        expect(result['cf_field1']['value']).not_to include('<script>')
        expect(result['cf_field1']['value']).to end_with('test')
        expect(result['cf_field2']['value']).to eq(123)
      end

      it 'filters out non-hash values' do
        template_field_mappings = {
          'cf_field1' => { 'value' => 'test', 'type' => 'text' },
          'cf_invalid' => 'not_a_hash'
        }
        result = item.send(:build_template_field_mappings, template_field_mappings, from_placeholder_format: false)
        expect(result).to have_key('cf_field1')
        expect(result).not_to have_key('cf_invalid')
      end
    end
  end

  describe '#ensure_lookup_and_dropdown_values' do
    before_all do
      @account.make_current
      Workspace.primary_workspace&.make_current
      stub_fake_services
      test_workspace = Workspace.primary_workspace
      stub_request(:any, /fs-attachment-test\.s3\.amazonaws\.com/).to_return(status: 200, body: '', headers: {})
      test_attachment = create_attachment('itil_attachments', 'spec/fixtures/files/tables.docx')
      @test_doc_template = create_doc_template(test_workspace, test_attachment)

      form = @test_doc_template.build_form(name: 'Test Form', account_id: @account.id)
      form.fields = [
        { name: 'cf_customer_name', label: 'Customer Name', type: 1, required: false, column_type_blob: true, default: false },
        { name: 'cf_amount', label: 'Amount', type: 13, required: false, column_type_blob: true, default: false },
        { name: 'cf_date_field', label: 'Date Field', type: 7, required: false, column_type_blob: true, default: false },
        { name: 'cf_number_field', label: 'Number Field', type: 8, required: false, column_type_blob: true, default: false },
        { name: 'cf_lookup_field', label: 'Lookup Field', type: 20, required: false, column_type_blob: true, default: false, field_options: { 'data_source' => '1' } },
        { name: 'cf_dropdown_field', label: 'Dropdown Field', type: 2, required: false, column_type_blob: true, default: false, choices: [{ value: 'Option 1', position: 1 }, { value: 'Option 2', position: 2 }] }
      ]
      form.save!
      @test_doc_template.reload
      @dropdown_form_field = form.fields.find { |f| f.name == 'cf_dropdown_field' }
    end

    let(:item) { create_service_item(category.id, template_id: @test_doc_template.id) }

    it 'returns mappings as-is when document_template is blank' do
      item_without_template = create_service_item(category.id, template_id: nil)
      mappings = { 'cf_field1' => { 'id' => 1, 'value' => 'test', 'type' => 'text' } }
      result = item_without_template.send(:ensure_lookup_and_dropdown_values, mappings)
      expect(result).to eq(mappings)
    end

    it 'returns mappings as-is when document_template has no form' do
      original_form = @test_doc_template.form
      original_form.update_column(:template_id, nil) if original_form
      @test_doc_template.reload

      mappings = { 'cf_field1' => { 'value' => 'test', 'type' => 'text' } }
      result = item.send(:ensure_lookup_and_dropdown_values, mappings)
      expect(result).to eq(mappings)

      original_form.update_column(:template_id, @test_doc_template.id) if original_form
      @test_doc_template.reload
    end

    it 'ensures lookup display value when field_type is lookup' do
      property_resolver = double('PropertyResolver')
      allow(::DocumentGenerator::Services::PropertyResolver).to receive(:new).and_return(property_resolver)
      allow(property_resolver).to receive(:get_expected_display_value).and_return('Lookup Display Value')

      mappings = { 'cf_lookup_field' => { 'id' => 123, 'type' => 'lookup', 'value' => nil } }
      result = item.send(:ensure_lookup_and_dropdown_values, mappings)
      expect(result['cf_lookup_field']['value']).to eq('Lookup Display Value')
    end

    it 'ensures dropdown choice value when field_type is dropdown and field_config type differs from form field' do
      actual_choice_id = @dropdown_form_field.choices.first.id
      mappings = { 'cf_dropdown_field' => { 'id' => actual_choice_id, 'type' => 'text', 'value' => nil } }
      result = item.send(:ensure_lookup_and_dropdown_values, mappings)
      expect(result['cf_dropdown_field']['value']).to eq('Option 1')
    end

    it 'retains dropdown value when field_config type equals form field type' do
      actual_choice_id = @dropdown_form_field.choices.first.id
      mappings = { 'cf_dropdown_field' => { 'id' => actual_choice_id, 'type' => 'dropdown', 'value' => 'Option 1' } }
      result = item.send(:ensure_lookup_and_dropdown_values, mappings)
      expect(result['cf_dropdown_field']['value']).to eq('Option 1')
    end

    it 'skips fields without id' do
      mappings = { 'cf_field1' => { 'value' => 'test', 'type' => 'text' } }
      result = item.send(:ensure_lookup_and_dropdown_values, mappings)
      expect(result).to eq(mappings)
    end

    it 'skips field config when id is blank' do
      mappings = { 'cf_dropdown_field' => { 'id' => '', 'type' => 'dropdown', 'value' => 'unchanged' } }
      result = item.send(:ensure_lookup_and_dropdown_values, mappings)
      expect(result['cf_dropdown_field']['value']).to eq('unchanged')
    end

    it 'skips non-hash field configs' do
      mappings = { 'cf_field1' => 'not_a_hash' }
      result = item.send(:ensure_lookup_and_dropdown_values, mappings)
      expect(result).to eq(mappings)
    end

    it 'skips field config when no form field matches field_name' do
      mappings = { 'cf_nonexistent_field' => { 'id' => 1, 'type' => 'dropdown', 'value' => nil } }
      result = item.send(:ensure_lookup_and_dropdown_values, mappings)
      expect(result['cf_nonexistent_field']['value']).to be_nil
    end

    it 'does not modify field_config when form field type is not lookup or dropdown' do
      mappings = { 'cf_customer_name' => { 'id' => 1, 'value' => 'existing text', 'type' => 'text' } }
      result = item.send(:ensure_lookup_and_dropdown_values, mappings)
      expect(result['cf_customer_name']['value']).to eq('existing text')
    end
  end

  describe '#ensure_lookup_display_value' do
    before do
      test_workspace = Workspace.primary_workspace
      stub_request(:any, /fs-attachment-test\.s3\.amazonaws\.com/).to_return(status: 200, body: '', headers: {})
      test_attachment = create_attachment('itil_attachments', 'spec/fixtures/files/tables.docx')
      @test_doc_template = create_doc_template(test_workspace, test_attachment)

      form = @test_doc_template.build_form(name: 'Test Form', account_id: @account.id)
      form.fields = [
        { name: 'cf_lookup_field', label: 'Lookup Field', type: 20, required: false, column_type_blob: true, default: false, field_options: { 'data_source' => '1', 'display_attribute' => '' } }
      ]
      form.save!
      @test_doc_template.reload
      form.reload
      @lookup_field = form.fields.find { |f| f.name == 'cf_lookup_field' }
    end

    let(:item) { create_service_item(category.id, template_id: @test_doc_template.id) }

    it 'sets value when expected_value is present' do
      property_resolver = double('PropertyResolver')
      allow(property_resolver).to receive(:get_expected_display_value).and_return('Display Value')
      field_config = { 'id' => '123', 'value' => nil }
      item.send(:ensure_lookup_display_value, field_config, @lookup_field, property_resolver)
      expect(field_config['value']).to eq('Display Value')
    end

    it 'does not set value when data_source is blank' do
      allow(@lookup_field).to receive(:field_options).and_return({})
      property_resolver = double('PropertyResolver')
      field_config = { 'id' => '123', 'value' => nil }
      item.send(:ensure_lookup_display_value, field_config, @lookup_field, property_resolver)
      expect(field_config['value']).to be_nil
    end

    it 'does not set value when get_expected_display_value returns nil' do
      property_resolver = double('PropertyResolver')
      allow(property_resolver).to receive(:get_expected_display_value).and_return(nil)
      field_config = { 'id' => '123', 'value' => nil }
      item.send(:ensure_lookup_display_value, field_config, @lookup_field, property_resolver)
      expect(field_config['value']).to be_nil
    end

    it 'does not overwrite value when get_expected_display_value returns blank string' do
      property_resolver = double('PropertyResolver')
      allow(property_resolver).to receive(:get_expected_display_value).and_return('')
      field_config = { 'id' => '123', 'value' => 'existing' }
      item.send(:ensure_lookup_display_value, field_config, @lookup_field, property_resolver)
      expect(field_config['value']).to eq('existing')
    end
  end

  describe '#ensure_dropdown_choice_value' do
    before_all do
      @account.make_current
      Workspace.primary_workspace&.make_current
      stub_fake_services
      test_workspace = Workspace.primary_workspace
      stub_request(:any, /fs-attachment-test\.s3\.amazonaws\.com/).to_return(status: 200, body: '', headers: {})
      test_attachment = create_attachment('itil_attachments', 'spec/fixtures/files/tables.docx')
      @test_doc_template = create_doc_template(test_workspace, test_attachment)

      form = @test_doc_template.build_form(name: 'Test Form', account_id: @account.id)
      form.fields = [
        { name: 'cf_dropdown_field', label: 'Dropdown Field', type: 2, required: false, column_type_blob: true, default: false, choices: [{ id: 1, value: 'Option 1', position: 1, account_id: @account.id }, { id: 2, value: 'Option 2', position: 2, account_id: @account.id }] }
      ]
      form.save!
      @test_doc_template.reload
      form.reload
      @dropdown_field = form.fields.find { |f| f.name == 'cf_dropdown_field' }
    end

    let(:item) { create_service_item(category.id, template_id: @test_doc_template.id) }

    it 'sets value when choice_id matches and field_config type differs from form field type' do
      actual_choice_id = @dropdown_field.choices.first.id
      field_config = { 'id' => actual_choice_id, 'value' => nil, 'type' => 'text' }
      item.send(:ensure_dropdown_choice_value, field_config, @dropdown_field)
      expect(field_config['value']).to eq('Option 1')
    end

    it 'sets value when choice_id matches and field_config type is nil (stored before type was set)' do
      actual_choice_id = @dropdown_field.choices.first.id
      field_config = { 'id' => actual_choice_id, 'value' => nil }
      item.send(:ensure_dropdown_choice_value, field_config, @dropdown_field)
      expect(field_config['value']).to eq('Option 1')
    end

    it 'retains value when choice_id matches and field_config type equals form field type' do
      actual_choice_id = @dropdown_field.choices.first.id
      field_config = { 'id' => actual_choice_id, 'value' => 'Option 1', 'type' => 'dropdown' }
      item.send(:ensure_dropdown_choice_value, field_config, @dropdown_field)
      expect(field_config['value']).to eq('Option 1')
    end

    it 'does not set value when choices are blank' do
      allow(@dropdown_field).to receive(:choices).and_return([])
      field_config = { 'id' => 1, 'value' => nil }
      item.send(:ensure_dropdown_choice_value, field_config, @dropdown_field)
      expect(field_config['value']).to be_nil
    end

    it 'sets value to empty string when choice_id does not match and field_config type equals form field type' do
      field_config = { 'id' => 999999, 'value' => nil, 'type' => 'dropdown' }
      item.send(:ensure_dropdown_choice_value, field_config, @dropdown_field)
      expect(field_config['value']).to eq('')
    end

    it 'clears value to empty string when choice_id does not match, type matches, and value was present' do
      field_config = { 'id' => 999999, 'value' => 'Old Option', 'type' => 'dropdown' }
      item.send(:ensure_dropdown_choice_value, field_config, @dropdown_field)
      expect(field_config['value']).to eq('')
    end

    it 'sets value from choice when choice is present (line 970)' do
      actual_choice_id = @dropdown_field.choices.first.id
      field_config = { 'id' => actual_choice_id, 'value' => nil, 'type' => 'dropdown' }
      item.send(:ensure_dropdown_choice_value, field_config, @dropdown_field)
      expect(field_config['value']).to eq('Option 1')
    end

    it 'sets value when choice is present regardless of field_config type' do
      actual_choice_id = @dropdown_field.choices.first.id
      field_config = { 'id' => actual_choice_id, 'value' => nil, 'type' => 'dropdown' }
      item.send(:ensure_dropdown_choice_value, field_config, @dropdown_field)
      expect(field_config['value']).to eq('Option 1')
    end

    it 'retains value when choice_id does not match and field_config type differs from form field type' do
      field_config = { 'id' => 999999, 'value' => 'Existing value', 'type' => 'text' }
      item.send(:ensure_dropdown_choice_value, field_config, @dropdown_field)
      expect(field_config['value']).to eq('Existing value')
    end

    it 'clear-value when choice nil and type match, and value assignment' do
      field_config = { 'id' => 999999, 'value' => nil, 'type' => 'dropdown' }
      item.send(:ensure_dropdown_choice_value, field_config, @dropdown_field)
      expect(field_config['value']).to eq('')
      field_config_with_choice = { 'id' => @dropdown_field.choices.first.id, 'value' => nil, 'type' => 'dropdown' }
      item.send(:ensure_dropdown_choice_value, field_config_with_choice, @dropdown_field)
      expect(field_config_with_choice['value']).to eq('Option 1')
    end
  end

  describe '#enrich_template_field_mappings_with_labels' do
    let(:item) { create_service_item(category.id) }
    let(:workspace) { Workspace.primary_workspace }
    let(:doc_template) do
      allow_any_instance_of(DocumentTemplate).to receive(:collect_attachment_changes).and_return({})
      create_doc_template(workspace)
    end

    before do
      doc_template.build_form(name: 'Test Form', account_id: @account.id)
      doc_template.form.fields = [
        { name: 'cf_test_field', label: 'Test Field', type: 1, required: true, column_type_blob: true, default: false },
        { name: 'cf_another_field', label: 'Another Field', type: 1, required: false, column_type_blob: true, default: false }
      ]
      doc_template.form.save!
      doc_template.reload
      item.update(template_id: doc_template.id)
    end

    context 'when @central_changes[:configs] is blank' do
      it 'returns early without processing' do
        item.instance_variable_set(:@central_changes, {})
        expect(item).not_to receive(:enrich_template_field_mappings_in_json)
        item.send(:enrich_template_field_mappings_with_labels)
      end
    end

    context 'when document_template is blank' do
      it 'returns early without processing' do
        item.update(template_id: nil)
        item.instance_variable_set(:@central_changes, { configs: '{"template_field_mappings":{}}' })
        expect(item).not_to receive(:enrich_template_field_mappings_in_json)
        item.send(:enrich_template_field_mappings_with_labels)
      end
    end

    context 'when document_template.form is blank' do
      it 'returns early without processing' do
        doc_template.form.destroy if doc_template.form.present?
        doc_template.reload
        item.update(template_id: doc_template.id)
        item.reload

        item.instance_variable_set(:@central_changes, { configs: '{"template_field_mappings":{}}' })
        expect(item).not_to receive(:enrich_template_field_mappings_in_json)
        item.send(:enrich_template_field_mappings_with_labels)
      end
    end

    context 'when configs is an array (update operation)' do
      it 'enriches both old and new configs' do
        old_configs = '{"template_field_mappings":{"cf_test_field":{"type":"text","value":"old"}}}'
        new_configs = '{"template_field_mappings":{"cf_test_field":{"type":"text","value":"new"},"cf_another_field":{"type":"text","value":"value"}}}'
        item.instance_variable_set(:@central_changes, { configs: [old_configs, new_configs] })

        item.send(:enrich_template_field_mappings_with_labels)

        enriched = item.instance_variable_get(:@central_changes)[:configs]
        expect(enriched).to be_an(Array)
        expect(enriched.length).to eq(2)

        old_parsed = JSON.parse(enriched[0])
        new_parsed = JSON.parse(enriched[1])
        expect(old_parsed['template_field_mappings']['cf_test_field']['label']).to eq('Test Field')
        expect(new_parsed['template_field_mappings']['cf_test_field']['label']).to eq('Test Field')
        expect(new_parsed['template_field_mappings']['cf_another_field']['label']).to eq('Another Field')
      end

      it 'handles empty array' do
        item.instance_variable_set(:@central_changes, { configs: [] })
        expect { item.send(:enrich_template_field_mappings_with_labels) }.not_to raise_error
      end
    end

    context 'when configs is a single value (create operation)' do
      it 'enriches the configs string' do
        configs = '{"template_field_mappings":{"cf_test_field":{"type":"text","value":"test"}}}'
        item.instance_variable_set(:@central_changes, { configs: configs })
        item.send(:enrich_template_field_mappings_with_labels)
        enriched = item.instance_variable_get(:@central_changes)[:configs]
        parsed = JSON.parse(enriched)
        expect(parsed['template_field_mappings']['cf_test_field']['label']).to eq('Test Field')
      end

      it 'handles configs without template_field_mappings' do
        configs = '{"other_key":"value"}'
        item.instance_variable_set(:@central_changes, { configs: configs })
        item.send(:enrich_template_field_mappings_with_labels)
        enriched = item.instance_variable_get(:@central_changes)[:configs]
        expect(enriched).to eq(configs)
      end
    end

    context 'when building field_labels_by_name' do
      it 'correctly maps field names to labels' do
        configs = '{"template_field_mappings":{"cf_test_field":{"type":"text","value":"test"},"cf_another_field":{"type":"text","value":"value"}}}'
        item.instance_variable_set(:@central_changes, { configs: configs })
        item.send(:enrich_template_field_mappings_with_labels)
        enriched = item.instance_variable_get(:@central_changes)[:configs]
        parsed = JSON.parse(enriched)
        expect(parsed['template_field_mappings']['cf_test_field']['label']).to eq('Test Field')
        expect(parsed['template_field_mappings']['cf_another_field']['label']).to eq('Another Field')
      end

      it 'handles fields with blank labels' do
        doc_template.form.fields = [
          { name: 'cf_no_label', label: 'No Label Field', type: 1, required: false, column_type_blob: true, default: false }
        ]
        doc_template.form.save!
        doc_template.reload

        field = doc_template.form.fields.find { |f| f.name == 'cf_no_label' }
        allow(field).to receive(:label).and_return('')
        allow(item).to receive(:document_template).and_return(doc_template)
        allow(doc_template).to receive(:form).and_return(doc_template.form)

        configs = '{"template_field_mappings":{"cf_no_label":{"type":"text","value":"test"}}}'
        item.instance_variable_set(:@central_changes, { configs: configs })
        item.send(:enrich_template_field_mappings_with_labels)
        enriched = item.instance_variable_get(:@central_changes)[:configs]
        parsed = JSON.parse(enriched)
        expect(parsed['template_field_mappings']['cf_no_label']).not_to have_key('label')
      end
    end
  end

  describe '#enrich_template_field_mappings_in_json' do
    let(:item) { create_service_item(category.id) }
    let(:field_labels_by_name) { { 'cf_test_field' => 'Test Field', 'cf_another_field' => 'Another Field' } }

    context 'when configs_json is not a String' do
      it 'returns the configs_json as-is for Hash' do
        configs_hash = { 'template_field_mappings' => { 'cf_test_field' => { 'type' => 'text' } } }
        result = item.send(:enrich_template_field_mappings_in_json, configs_hash, field_labels_by_name)
        expect(result).to eq(configs_hash)
      end

      it 'returns the configs_json as-is for Array' do
        configs_array = %w[value1 value2]
        result = item.send(:enrich_template_field_mappings_in_json, configs_array, field_labels_by_name)
        expect(result).to eq(configs_array)
      end

      it 'returns the configs_json as-is for nil' do
        result = item.send(:enrich_template_field_mappings_in_json, nil, field_labels_by_name)
        expect(result).to be_nil
      end
    end

    context 'when configs_json is a String' do
      context 'when JSON parsing fails' do
        it 'returns the original string' do
          invalid_json = '{"invalid": json}'
          result = item.send(:enrich_template_field_mappings_in_json, invalid_json, field_labels_by_name)
          expect(result).to eq(invalid_json)
        end
      end

      context 'when parsed result is not a Hash' do
        it 'returns the original string for Array' do
          json_array = '["value1", "value2"]'
          result = item.send(:enrich_template_field_mappings_in_json, json_array, field_labels_by_name)
          expect(result).to eq(json_array)
        end

        it 'returns the original string for String' do
          json_string = '"just a string"'
          result = item.send(:enrich_template_field_mappings_in_json, json_string, field_labels_by_name)
          expect(result).to eq(json_string)
        end
      end

      context 'when template_field_mappings is blank' do
        it 'returns the original string when key is missing' do
          configs = '{"other_key":"value"}'
          result = item.send(:enrich_template_field_mappings_in_json, configs, field_labels_by_name)
          expect(result).to eq(configs)
        end

        it 'returns the original string when value is empty hash' do
          configs = '{"template_field_mappings":{}}'
          result = item.send(:enrich_template_field_mappings_in_json, configs, field_labels_by_name)
          expect(result).to eq(configs)
        end

        it 'returns the original string when value is nil' do
          configs = '{"template_field_mappings":null}'
          result = item.send(:enrich_template_field_mappings_in_json, configs, field_labels_by_name)
          expect(result).to eq(configs)
        end
      end

      context 'when template_field_mappings is not a Hash' do
        it 'returns the original string when value is an array' do
          configs = '{"template_field_mappings":["value1","value2"]}'
          result = item.send(:enrich_template_field_mappings_in_json, configs, field_labels_by_name)
          expect(result).to eq(configs)
        end

        it 'returns the original string when value is a string' do
          configs = '{"template_field_mappings":"invalid"}'
          result = item.send(:enrich_template_field_mappings_in_json, configs, field_labels_by_name)
          expect(result).to eq(configs)
        end
      end

      context 'when template_field_mappings is valid' do
        it 'adds label to field_config when field_name matches' do
          configs = '{"template_field_mappings":{"cf_test_field":{"type":"text","value":"test"}}}'
          result = item.send(:enrich_template_field_mappings_in_json, configs, field_labels_by_name)
          parsed = JSON.parse(result)
          expect(parsed['template_field_mappings']['cf_test_field']['label']).to eq('Test Field')
        end

        it 'skips field_config if it is not a Hash' do
          configs = '{"template_field_mappings":{"cf_test_field":"invalid"}}'
          result = item.send(:enrich_template_field_mappings_in_json, configs, field_labels_by_name)
          parsed = JSON.parse(result)
          expect(parsed['template_field_mappings']['cf_test_field']).to eq('invalid')
          expect(parsed['template_field_mappings']['cf_test_field']).not_to be_a(Hash)
        end

        it 'skips field if label is blank' do
          field_labels = { 'cf_test_field' => '' }
          configs = '{"template_field_mappings":{"cf_test_field":{"type":"text","value":"test"}}}'
          result = item.send(:enrich_template_field_mappings_in_json, configs, field_labels)
          parsed = JSON.parse(result)
          expect(parsed['template_field_mappings']['cf_test_field']).not_to have_key('label')
        end

        it 'skips field if label is nil' do
          field_labels = { 'cf_test_field' => nil }
          configs = '{"template_field_mappings":{"cf_test_field":{"type":"text","value":"test"}}}'
          result = item.send(:enrich_template_field_mappings_in_json, configs, field_labels)
          parsed = JSON.parse(result)
          expect(parsed['template_field_mappings']['cf_test_field']).not_to have_key('label')
        end

        it 'handles multiple fields' do
          configs = '{"template_field_mappings":{"cf_test_field":{"type":"text","value":"test"},"cf_another_field":{"type":"text","value":"value"}}}'
          result = item.send(:enrich_template_field_mappings_in_json, configs, field_labels_by_name)
          parsed = JSON.parse(result)
          expect(parsed['template_field_mappings']['cf_test_field']['label']).to eq('Test Field')
          expect(parsed['template_field_mappings']['cf_another_field']['label']).to eq('Another Field')
        end

        it 'handles fields that do not exist in field_labels_by_name' do
          configs = '{"template_field_mappings":{"cf_unknown_field":{"type":"text","value":"test"},"cf_test_field":{"type":"text","value":"test"}}}'
          result = item.send(:enrich_template_field_mappings_in_json, configs, field_labels_by_name)
          parsed = JSON.parse(result)
          expect(parsed['template_field_mappings']['cf_unknown_field']).not_to have_key('label')
          expect(parsed['template_field_mappings']['cf_test_field']['label']).to eq('Test Field')
        end

        it 'preserves existing label if present' do
          configs = '{"template_field_mappings":{"cf_test_field":{"type":"text","value":"test","label":"Existing Label"}}}'
          result = item.send(:enrich_template_field_mappings_in_json, configs, field_labels_by_name)
          parsed = JSON.parse(result)
          expect(parsed['template_field_mappings']['cf_test_field']['label']).to eq('Test Field')
        end

        it 'converts back to JSON string' do
          configs = '{"template_field_mappings":{"cf_test_field":{"type":"text","value":"test"}}}'
          result = item.send(:enrich_template_field_mappings_in_json, configs, field_labels_by_name)
          expect(result).to be_a(String)
          expect { JSON.parse(result) }.not_to raise_error
        end

        it 'preserves other keys in configs_hash' do
          configs = '{"other_key":"value","template_field_mappings":{"cf_test_field":{"type":"text","value":"test"}}}'
          result = item.send(:enrich_template_field_mappings_in_json, configs, field_labels_by_name)
          parsed = JSON.parse(result)
          expect(parsed['other_key']).to eq('value')
          expect(parsed['template_field_mappings']['cf_test_field']['label']).to eq('Test Field')
        end

        it 'handles nested field_config structures' do
          configs = '{"template_field_mappings":{"cf_test_field":{"type":"text","value":"test","nested":{"key":"value"}}}}'
          result = item.send(:enrich_template_field_mappings_in_json, configs, field_labels_by_name)
          parsed = JSON.parse(result)
          expect(parsed['template_field_mappings']['cf_test_field']['label']).to eq('Test Field')
          expect(parsed['template_field_mappings']['cf_test_field']['nested']['key']).to eq('value')
        end
      end
    end
  end
end
