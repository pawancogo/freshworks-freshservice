# frozen_string_literal: true
require 'spec_helper'
require 'support/itil/catalog_item_helper'
load 'support/audit_log/user_helper.rb'
require Rails.root.join('components/document_generator/spec/document_generator_helper.rb')

describe AuditLog::Transformers::ServiceCatalog do
  include Catalog::ItemHelper
  include DocumentGeneratorHelper
  let(:klass) { AuditLog::Transformers::ServiceCatalog }
  let(:dummy_requester) { get_dummy_requester }

  describe '#ServiceCatalog create case' do
    it 'Create service item' do
      first_location = Cmdb::Location.first
      input_file_path = Rails.root.join('spec/audit_log/service_catalog/input/create.json')
      output_file_path = Rails.root.join('spec/audit_log/service_catalog/output/create.json')
      hypertrail_response = read_json_file(input_file_path)
      hypertrail_response[:data][:content][:changes][:configs][1].gsub!('#{first_location_id}', first_location.id.to_s)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end

    it 'Create service item: mixed conditions' do
      input_file_path = Rails.root.join('spec/audit_log/service_catalog/input/create_mix.json')
      output_file_path = Rails.root.join('spec/audit_log/service_catalog/output/create_mix.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end

    it 'Create service item: without conditions' do
      input_file_path = Rails.root.join('spec/audit_log/service_catalog/input/create_without_conditions.json')
      output_file_path = Rails.root.join('spec/audit_log/service_catalog/output/create_without_conditions.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end

    it 'Create with custom field additions and no conditions in config' do
      allow_any_instance_of(Account).to(receive(:msp_enabled?).and_return(true))
      input_file_path = Rails.root.join('spec/audit_log/service_catalog/input/create_with_custom_fields_and_no_conditions.json')
      output_file_path = Rails.root.join('spec/audit_log/service_catalog/output/create_with_custom_fields_and_no_conditions.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end

    it 'Create with template id' do
      @attachment = create_attachment('itil_attachments', 'spec/fixtures/files/tables.docx')
      @doc = create_doc_template(Workspace.primary_workspace, @attachment)
      input_file_path = Rails.root.join('spec/audit_log/service_catalog/input/create_with_config_template_id_first_nil.json')
      Rails.root.join('spec/audit_log/service_catalog/output/create_with_config_template_id_first_nil.json')
      hypertrail_response = read_json_file(input_file_path)
      hypertrail_response[:data][:content][:changes][:template_id][1] = @doc.id
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expect(transformed).to be_present
      hypertrail_response[:data][:content][:changes].delete(:template_id)
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expect(transformed).to be_present
    end

    it 'Create service category' do
      input_file_path = Rails.root.join('spec/audit_log/service_catalog/input/category_create.json')
      output_file_path = Rails.root.join('spec/audit_log/service_catalog/output/category_create.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end

    it 'Create service category with hierarchy enabled' do
      allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(true)
      input_file_path = Rails.root.join('spec/audit_log/service_catalog/input/category_create.json')
      output_file_path = Rails.root.join('spec/audit_log/service_catalog/output/category_create.json')
      hypertrail_response = read_json_file(input_file_path)
      hypertrail_response[:data][:content][:changes][:parent_names] = ['Prev category', 'New category']
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expect(transformed).to be_present
      hypertrail_response[:data][:content][:changes].delete(:parent_names)
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end
  end

  describe '#ServiceCatalog update case' do
    it 'Update service item' do
      dummy_workspace = create_workspace
      dummy_category = create_service_category(name: 'Dummy Category', workspace_id: dummy_workspace.id)
      input_file_path = Rails.root.join('spec/audit_log/service_catalog/input/update.json')
      output_file_path = Rails.root.join('spec/audit_log/service_catalog/output/update.json')
      hypertrail_response = read_json_file(input_file_path)
      hypertrail_response[:data][:content][:changes][:category_id][0] = nil
      hypertrail_response[:data][:content][:changes][:category_id][1] = dummy_category.id
      hypertrail_response[:data][:content][:properties][:workspace_display_id] = dummy_workspace.display_id
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end

    it 'Update service item with template id and config with esm template edit' do
      dummy_workspace = create_workspace
      create_service_category(**{name: 'Dummy Category', workspace_id: dummy_workspace.id})
      input_file_path = Rails.root.join('spec/audit_log/service_catalog/input/update.json')
      Rails.root.join('spec/audit_log/service_catalog/output/update.json')
      hypertrail_response = read_json_file(input_file_path)
      attachment = create_attachment('itil_attachments', 'spec/fixtures/files/tables.docx')
      doc = create_doc_template(Workspace.primary_workspace, attachment)
      hypertrail_response[:data][:content][:changes][:configs][0] = { 'placeholder_mappings': {'{{Todays Date}}': ['Test', true]} , 'auto_gen_document': false}.to_json
      hypertrail_response[:data][:content][:changes][:configs][1] = { 'placeholder_mappings': {'{{Todays Date}}': ['Updated', true]} , 'auto_gen_document': nil}.to_json
      hypertrail_response[:data][:content][:changes][:template_id] = [1, doc.id]
      hypertrail_response[:data][:content][:changes][:item_type] = [nil, 102]
      hypertrail_response[:data][:content][:properties][:workspace_display_id] = dummy_workspace.display_id
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expect(transformed).to be_present
    end
    it 'call get_doc_template_name with invalid doc id' do
      input_file_path = Rails.root.join('spec/audit_log/service_catalog/input/update.json')
      Rails.root.join('spec/audit_log/service_catalog/output/update.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      klass.new(hypertrail_response[:data], {}).get_doc_template_name(999)
      transformed = class_obj.transform[:changes]
      expect(transformed).to be_present
    end

    it 'call get_doc_template_name with valid doc id' do
      build_doc_template({attachment: true})
      input_file_path = Rails.root.join('spec/audit_log/service_catalog/input/update.json')
      Rails.root.join('spec/audit_log/service_catalog/output/update.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      doc = @document
      klass.new(hypertrail_response[:data], {}).get_doc_template_name(doc.id)
      transformed = class_obj.transform[:changes]
      expect(transformed).to be_present
    end

    it 'Update service item with template id and config' do
      dummy_workspace = create_workspace
      create_service_category(**{name: 'Dummy Category', workspace_id: dummy_workspace.id})
      input_file_path = Rails.root.join('spec/audit_log/service_catalog/input/update.json')
      Rails.root.join('spec/audit_log/service_catalog/output/update.json')
      hypertrail_response = read_json_file(input_file_path)
      hypertrail_response[:data][:content][:changes][:configs][0] = {"auto_gen_document": false}.to_json
      hypertrail_response[:data][:content][:changes][:configs][1] = {"auto_gen_document": true}.to_json
      hypertrail_response[:data][:content][:changes][:template_id] = [1, nil]
      hypertrail_response[:data][:content][:changes][:item_type] = [nil, 102]
      hypertrail_response[:data][:content][:properties][:workspace_display_id] = dummy_workspace.display_id
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expect(transformed).to be_present
    end

    it 'Update service item with template id and config with auto_gen_document empty' do
      dummy_workspace = create_workspace
      create_service_category(**{name: 'Dummy Category', workspace_id: dummy_workspace.id})
      input_file_path = Rails.root.join('spec/audit_log/service_catalog/input/update.json')
      Rails.root.join('spec/audit_log/service_catalog/output/update.json')
      hypertrail_response = read_json_file(input_file_path)
      hypertrail_response[:data][:content][:changes][:configs][0] = { "doc_field_mapping": {} }.to_json
      hypertrail_response[:data][:content][:changes][:configs][1] = { "doc_field_mapping": {} }.to_json
      hypertrail_response[:data][:content][:changes][:item_type] = [nil, 1]
      hypertrail_response[:data][:content][:properties][:workspace_display_id] = dummy_workspace.display_id
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expect(transformed).to be_present
    end

    it 'Update service item with template id and config with template_id present' do
      dummy_workspace = create_workspace
      create_service_category(name: 'Dummy Category', workspace_id: dummy_workspace.id)
      input_file_path = Rails.root.join('spec/audit_log/service_catalog/input/update.json')
      Rails.root.join('spec/audit_log/service_catalog/output/update.json')
      hypertrail_response = read_json_file(input_file_path)
      hypertrail_response[:data][:content][:changes][:item_type] = [nil, 102]
      hypertrail_response[:data][:content][:changes][:template_id] = [1, 2]
      hypertrail_response[:data][:content][:properties][:workspace_display_id] = dummy_workspace.display_id
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expect(transformed).to be_present
    end

    it 'Update service item: configs => prev val nil' do
      input_file_path = Rails.root.join('spec/audit_log/service_catalog/input/update_with_config_first_nil.json')
      output_file_path = Rails.root.join('spec/audit_log/service_catalog/output/update_with_config_first_nil.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end

    it 'Update service item: configs => curr val nil' do
      input_file_path = Rails.root.join('spec/audit_log/service_catalog/input/update_with_config_second_nil.json')
      output_file_path = Rails.root.join('spec/audit_log/service_catalog/output/update_with_config_second_nil.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end

    it 'Update service item: configs => both nil' do
      input_file_path = Rails.root.join('spec/audit_log/service_catalog/input/update_with_config_both_nil.json')
      output_file_path = Rails.root.join('spec/audit_log/service_catalog/output/update_with_config_both_nil.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end

    it 'Update service item: configs => matching data' do
      input_file_path = Rails.root.join('spec/audit_log/service_catalog/input/update_with_config_matching_data.json')
      output_file_path = Rails.root.join('spec/audit_log/service_catalog/output/update_with_config_matching_data.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end

    it 'Update service item: custom field archived' do
      input_file_path = Rails.root.join('spec/audit_log/service_catalog/input/update.json')
      hypertrail_response = read_json_file(input_file_path)
      updated_fields = hypertrail_response[:data][:content][:changes][:custom_fields][:updated]
      updated_fields.first[:archived] = 'true'
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      archive_message = I18n.t('audit_log.jolt_common.description.custom_field_archive', name: 'test update')
      expect(transformed.flatten).to include(archive_message)
    end

    it 'Update service item: custom field unarchived' do
      input_file_path = Rails.root.join('spec/audit_log/service_catalog/input/update.json')
      hypertrail_response = read_json_file(input_file_path)
      updated_fields = hypertrail_response[:data][:content][:changes][:custom_fields][:updated]
      updated_fields.first[:archived] = 'false'
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      unarchive_message = I18n.t('audit_log.jolt_common.description.custom_field_unarchive', name: 'test update')
      expect(transformed.flatten).to include(unarchive_message)
    end

    it 'Update service item: custom field archived with boolean true' do
      input_file_path = Rails.root.join('spec/audit_log/service_catalog/input/update.json')
      hypertrail_response = read_json_file(input_file_path)
      updated_fields = hypertrail_response[:data][:content][:changes][:custom_fields][:updated]
      updated_fields.first[:archived] = true
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      archive_message = I18n.t('audit_log.jolt_common.description.custom_field_archive', name: 'test update')
      expect(transformed.flatten).to include(archive_message)
    end

    it 'Update service item: custom field archive and unarchive in same payload' do
      input_file_path = Rails.root.join('spec/audit_log/service_catalog/input/update.json')
      hypertrail_response = read_json_file(input_file_path)
      updated_fields = hypertrail_response[:data][:content][:changes][:custom_fields][:updated]
      updated_fields.first[:archived] = 'true'
      updated_fields.second['archived'] = 'false'
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expect(transformed.flatten).to include(
        I18n.t('audit_log.jolt_common.description.custom_field_archive', name: 'test update')
      )
      expect(transformed.flatten).to include(
        I18n.t('audit_log.jolt_common.description.custom_field_unarchive', name: 'test2')
      )
    end

    it 'Update service item: config conditions => first nil' do
      allow_any_instance_of(Account).to(receive(:msp_enabled?).and_return(true))
      input_file_path = Rails.root.join('spec/audit_log/service_catalog/input/update_with_config_conditions_first_nil.json')
      output_file_path = Rails.root.join('spec/audit_log/service_catalog/output/update_with_config_conditions_first_nil.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end

    it 'Update service item: config conditions => second nil' do
      input_file_path = Rails.root.join('spec/audit_log/service_catalog/input/update_with_config_conditions_second_nil.json')
      output_file_path = Rails.root.join('spec/audit_log/service_catalog/output/update_with_config_conditions_second_nil.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end

    it 'Update service item: Empty changes' do
      input_file_path = Rails.root.join('spec/audit_log/service_catalog/input/update_with_empty_changes.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform
      expected_output = nil
      expect(transformed).to eq(expected_output)
    end

    it 'Update service category' do
      input_file_path = Rails.root.join('spec/audit_log/service_catalog/input/category_update.json')
      output_file_path = Rails.root.join('spec/audit_log/service_catalog/output/category_update.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end

    it 'Update service root category to subcategory' do
      input_file_path = Rails.root.join('spec/audit_log/service_catalog/input/category_update.json')
      output_file_path = Rails.root.join('spec/audit_log/service_catalog/output/category_update.json')
      hypertrail_response = read_json_file(input_file_path)
      hypertrail_response[:data][:content][:changes][:parent_names] = [nil, 'New category']
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expect(transformed).to be_present
      hypertrail_response[:data][:content][:changes].delete(:parent_names)
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end

    it 'Update service root category to subcategory with hierarchy enabled' do
      allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(true)
      input_file_path = Rails.root.join('spec/audit_log/service_catalog/input/category_update.json')
      output_file_path = Rails.root.join('spec/audit_log/service_catalog/output/category_update.json')
      hypertrail_response = read_json_file(input_file_path)
      hypertrail_response[:data][:content][:changes][:parent_names] = [nil, 'New category']
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expect(transformed).to be_present
      hypertrail_response[:data][:content][:changes].delete(:parent_names)
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end

    it 'Update service subcategory to root category with hierarchy enabled' do
      allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(true)
      input_file_path = Rails.root.join('spec/audit_log/service_catalog/input/category_update.json')
      output_file_path = Rails.root.join('spec/audit_log/service_catalog/output/category_update.json')
      hypertrail_response = read_json_file(input_file_path)
      hypertrail_response[:data][:content][:changes][:parent_names] = ['Prev category', nil]
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expect(transformed).to be_present
      hypertrail_response[:data][:content][:changes].delete(:parent_names)
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end

    it 'Update service subcategory to subcategory with hierarchy enabled' do
      allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(true)
      input_file_path = Rails.root.join('spec/audit_log/service_catalog/input/category_update.json')
      output_file_path = Rails.root.join('spec/audit_log/service_catalog/output/category_update.json')
      hypertrail_response = read_json_file(input_file_path)
      hypertrail_response[:data][:content][:changes][:parent_names] = ['Prev category', 'New category']
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expect(transformed).to be_present
      hypertrail_response[:data][:content][:changes].delete(:parent_names)
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end

    it 'Update service category with hierarchy enabled' do
      allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(true)
      input_file_path = Rails.root.join('spec/audit_log/service_catalog/input/category_update.json')
      output_file_path = Rails.root.join('spec/audit_log/service_catalog/output/category_update.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end
  end

  describe '#ServiceCatalog delete case' do
    it 'Service Item soft delete' do
      input_file_path = Rails.root.join('spec/audit_log/service_catalog/input/item_soft_delete.json')
      output_file_path = Rails.root.join('spec/audit_log/service_catalog/output/item_soft_delete.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = construct_output(output_file_path)
      expect(transformed).to eq(expected_output)
    end
  end

  def create_attachment(attachment_type, fixture_path)
    file = fixture_file_upload(fixture_path, 'text/plain', :binary)
    attachment = @account.safe_send(attachment_type).build({content: file})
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

  def create_workspace(display_id = FactoryBot.generate(:workspace_helper_display_id), name = 'Dummy Workspace', primary = false, template_type = Workspace::TEMPLATE_TYPE[:hr])
    ::Account.current.workspaces.create(
      {
        name: name,
        state: 1,
        template_type: template_type,
        display_id: display_id,
        primary: primary
      })
  end

  describe '#process_doc_field_mapping_change' do
    let(:entry) do
      {
        content: {
          properties: { name: 'TestItem1' },
          changes: {},
          type: 'catalog_item'
        },
        account_id: '1',
        action: 'update'
      }
    end
    let(:transformer) { klass.new(entry, {}) }
    let(:humanized_changes) { [] }
    let(:old_configs) { {} }
    let(:new_configs) { {} }

    before do
      allow(I18n).to receive(:t).and_call_original
    end

    context 'when esm_doc_list_view? is true' do
      before do
        allow(Account.current).to receive(:esm_doc_list_view?).and_return(true)
      end

      it 'calls process_template_field_mappings_changes' do
        expect(transformer).to receive(:process_template_field_mappings_changes).with(humanized_changes, old_configs, new_configs)
        transformer.send(:process_doc_field_mapping_change, humanized_changes, old_configs, new_configs)
      end
    end

    context 'when esm_doc_list_view? is false' do
      before do
        allow(Account.current).to receive(:esm_doc_list_view?).and_return(false)
      end

      it 'calls process_placeholder_mappings_changes' do
        expect(transformer).to receive(:process_placeholder_mappings_changes).with(humanized_changes, old_configs, new_configs)
        transformer.send(:process_doc_field_mapping_change, humanized_changes, old_configs, new_configs)
      end
    end
  end

  describe '#process_template_field_mappings_changes' do
    let(:entry) do
      {
        content: {
          properties: { name: 'TestItem1' },
          changes: {},
          type: 'catalog_item'
        },
        account_id: '1',
        action: 'update'
      }
    end
    let(:transformer) { klass.new(entry, {}) }
    let(:humanized_changes) { [] }
    let(:old_configs) { {} }
    let(:new_configs) { {} }

    before do
      allow(I18n).to receive(:t).and_call_original
    end

    context 'when both old and new mappings are empty' do
      it 'returns early without adding any messages' do
        transformer.send(:process_template_field_mappings_changes, humanized_changes, old_configs, new_configs)
        expect(humanized_changes).to be_empty
      end
    end

    context 'when old mappings are empty but new has mappings' do
      let(:new_configs) do
        {
          'template_field_mappings' => {
            'cf_test' => { 'type' => 'text', 'value' => 'test value', 'label' => 'Test Field' }
          }
        }
      end

      it 'adds message for new field' do
        transformer.send(:process_template_field_mappings_changes, humanized_changes, old_configs, new_configs)
        expect(humanized_changes.length).to eq(1)
        expect(I18n).to have_received(:t).with(
          'js_translations.document_template.modified_doc_placeholder_mapping',
          placeholder: 'Test Field',
          previous_val: AuditLog::Transformers::TransformerConstants::NONE,
          new_val: 'test value'
        )
      end
    end

    context 'when new mappings are empty but old has mappings' do
      let(:old_configs) do
        {
          'template_field_mappings' => {
            'cf_test' => { 'type' => 'text', 'value' => 'old value', 'label' => 'Test Field' }
          }
        }
      end

      it 'adds message for removed field' do
        transformer.send(:process_template_field_mappings_changes, humanized_changes, old_configs, new_configs)
        expect(humanized_changes.length).to eq(1)
        expect(I18n).to have_received(:t).with(
          'js_translations.document_template.modified_doc_placeholder_mapping',
          placeholder: 'Test Field',
          previous_val: 'old value',
          new_val: AuditLog::Transformers::TransformerConstants::NONE
        )
      end
    end

    context 'when field value changes' do
      let(:old_configs) do
        {
          'template_field_mappings' => {
            'cf_test' => { 'type' => 'text', 'value' => 'old value', 'label' => 'Test Field' }
          }
        }
      end
      let(:new_configs) do
        {
          'template_field_mappings' => {
            'cf_test' => { 'type' => 'text', 'value' => 'new value', 'label' => 'Test Field' }
          }
        }
      end

      it 'adds message with changed values' do
        transformer.send(:process_template_field_mappings_changes, humanized_changes, old_configs, new_configs)
        expect(humanized_changes.length).to eq(1)
        expect(I18n).to have_received(:t).with(
          'js_translations.document_template.modified_doc_placeholder_mapping',
          placeholder: 'Test Field',
          previous_val: 'old value',
          new_val: 'new value'
        )
      end
    end

    context 'when field value does not change' do
      let(:old_configs) do
        {
          'template_field_mappings' => {
            'cf_test' => { 'type' => 'text', 'value' => 'same value', 'label' => 'Test Field' }
          }
        }
      end
      let(:new_configs) do
        {
          'template_field_mappings' => {
            'cf_test' => { 'type' => 'text', 'value' => 'same value', 'label' => 'Test Field' }
          }
        }
      end

      it 'does not add message' do
        transformer.send(:process_template_field_mappings_changes, humanized_changes, old_configs, new_configs)
        expect(humanized_changes).to be_empty
      end
    end

    context 'when multiple fields change' do
      let(:old_configs) do
        {
          'template_field_mappings' => {
            'cf_test1' => { 'type' => 'text', 'value' => 'old1', 'label' => 'Field 1' },
            'cf_test2' => { 'type' => 'text', 'value' => 'old2', 'label' => 'Field 2' },
            'cf_test3' => { 'type' => 'text', 'value' => 'same', 'label' => 'Field 3' }
          }
        }
      end
      let(:new_configs) do
        {
          'template_field_mappings' => {
            'cf_test1' => { 'type' => 'text', 'value' => 'new1', 'label' => 'Field 1' },
            'cf_test2' => { 'type' => 'text', 'value' => 'old2', 'label' => 'Field 2' },
            'cf_test3' => { 'type' => 'text', 'value' => 'same', 'label' => 'Field 3' },
            'cf_test4' => { 'type' => 'text', 'value' => 'new4', 'label' => 'Field 4' }
          }
        }
      end

      it 'adds messages only for changed fields' do
        transformer.send(:process_template_field_mappings_changes, humanized_changes, old_configs, new_configs)
        expect(humanized_changes.length).to eq(2)
        expect(I18n).to have_received(:t).with(
          'js_translations.document_template.modified_doc_placeholder_mapping',
          placeholder: 'Field 1',
          previous_val: 'old1',
          new_val: 'new1'
        )
        expect(I18n).to have_received(:t).with(
          'js_translations.document_template.modified_doc_placeholder_mapping',
          placeholder: 'Field 4',
          previous_val: AuditLog::Transformers::TransformerConstants::NONE,
          new_val: 'new4'
        )
      end
    end

    context 'when field has label only in new config' do
      let(:old_configs) do
        {
          'template_field_mappings' => {
            'cf_test' => { 'type' => 'text', 'value' => 'old value' }
          }
        }
      end
      let(:new_configs) do
        {
          'template_field_mappings' => {
            'cf_test' => { 'type' => 'text', 'value' => 'new value', 'label' => 'New Label' }
          }
        }
      end

      it 'uses label from new config' do
        transformer.send(:process_template_field_mappings_changes, humanized_changes, old_configs, new_configs)
        expect(I18n).to have_received(:t).with(
          'js_translations.document_template.modified_doc_placeholder_mapping',
          placeholder: 'New Label',
          previous_val: 'old value',
          new_val: 'new value'
        )
      end
    end

    context 'when field has label only in old config' do
      let(:old_configs) do
        {
          'template_field_mappings' => {
            'cf_test' => { 'type' => 'text', 'value' => 'old value', 'label' => 'Old Label' }
          }
        }
      end
      let(:new_configs) do
        {
          'template_field_mappings' => {
            'cf_test' => { 'type' => 'text', 'value' => 'new value' }
          }
        }
      end

      it 'uses label from old config' do
        transformer.send(:process_template_field_mappings_changes, humanized_changes, old_configs, new_configs)
        expect(I18n).to have_received(:t).with(
          'js_translations.document_template.modified_doc_placeholder_mapping',
          placeholder: 'Old Label',
          previous_val: 'old value',
          new_val: 'new value'
        )
      end
    end

    context 'when field has no label in either config' do
      let(:old_configs) do
        {
          'template_field_mappings' => {
            'cf_test' => { 'type' => 'text', 'value' => 'old value' }
          }
        }
      end
      let(:new_configs) do
        {
          'template_field_mappings' => {
            'cf_test' => { 'type' => 'text', 'value' => 'new value' }
          }
        }
      end

      it 'uses nil as placeholder and still adds message' do
        transformer.send(:process_template_field_mappings_changes, humanized_changes, old_configs, new_configs)
        expect(humanized_changes.length).to eq(1)
        expect(I18n).to have_received(:t).with(
          'js_translations.document_template.modified_doc_placeholder_mapping',
          placeholder: nil,
          previous_val: 'old value',
          new_val: 'new value'
        )
      end
    end

    context 'when field value is nil in old config' do
      let(:old_configs) do
        {
          'template_field_mappings' => {
            'cf_test' => { 'type' => 'text', 'value' => nil, 'label' => 'Test Field' }
          }
        }
      end
      let(:new_configs) do
        {
          'template_field_mappings' => {
            'cf_test' => { 'type' => 'text', 'value' => 'new value', 'label' => 'Test Field' }
          }
        }
      end

      it 'uses NONE for nil old value' do
        transformer.send(:process_template_field_mappings_changes, humanized_changes, old_configs, new_configs)
        expect(I18n).to have_received(:t).with(
          'js_translations.document_template.modified_doc_placeholder_mapping',
          placeholder: 'Test Field',
          previous_val: AuditLog::Transformers::TransformerConstants::NONE,
          new_val: 'new value'
        )
      end
    end

    context 'when field value is nil in new config' do
      let(:old_configs) do
        {
          'template_field_mappings' => {
            'cf_test' => { 'type' => 'text', 'value' => 'old value', 'label' => 'Test Field' }
          }
        }
      end
      let(:new_configs) do
        {
          'template_field_mappings' => {
            'cf_test' => { 'type' => 'text', 'value' => nil, 'label' => 'Test Field' }
          }
        }
      end

      it 'uses NONE for nil new value' do
        transformer.send(:process_template_field_mappings_changes, humanized_changes, old_configs, new_configs)
        expect(I18n).to have_received(:t).with(
          'js_translations.document_template.modified_doc_placeholder_mapping',
          placeholder: 'Test Field',
          previous_val: 'old value',
          new_val: AuditLog::Transformers::TransformerConstants::NONE
        )
      end
    end

    context 'when field config is not a hash' do
      let(:old_configs) do
        {
          'template_field_mappings' => {
            'cf_test' => 'invalid'
          }
        }
      end
      let(:new_configs) do
        {
          'template_field_mappings' => {
            'cf_test' => { 'type' => 'text', 'value' => 'new value', 'label' => 'Test Field' }
          }
        }
      end

      it 'raises error when trying to call dig on non-hash' do
        expect { transformer.send(:process_template_field_mappings_changes, humanized_changes, old_configs, new_configs) }.to raise_error(NoMethodError, /undefined method 'dig'/)
      end
    end

    context 'when field exists in both but both are nil' do
      let(:old_configs) do
        {
          'template_field_mappings' => {
            'cf_test' => nil
          }
        }
      end
      let(:new_configs) do
        {
          'template_field_mappings' => {
            'cf_test' => nil
          }
        }
      end

      it 'skips the field' do
        transformer.send(:process_template_field_mappings_changes, humanized_changes, old_configs, new_configs)
        expect(humanized_changes).to be_empty
      end
    end

    context 'when template_field_mappings is not a hash' do
      let(:old_configs) { { 'template_field_mappings' => 'invalid' } }
      let(:new_configs) { { 'template_field_mappings' => 'invalid' } }

      it 'raises error when trying to call keys on non-hash' do
        expect { transformer.send(:process_template_field_mappings_changes, humanized_changes, old_configs, new_configs) }.to raise_error(NoMethodError, /undefined method 'keys'/)
      end
    end
  end

  describe '#process_placeholder_mappings_changes' do
    let(:entry) do
      {
        content: {
          properties: { name: 'TestItem1' },
          changes: {},
          type: 'catalog_item'
        },
        account_id: '1',
        action: 'update'
      }
    end
    let(:transformer) { klass.new(entry, {}) }
    let(:humanized_changes) { [] }
    let(:old_configs) { {} }
    let(:new_configs) { {} }

    before do
      allow(I18n).to receive(:t).and_call_original
    end

    context 'when both mappings are empty' do
      it 'does not add message' do
        transformer.send(:process_placeholder_mappings_changes, humanized_changes, old_configs, new_configs)
        expect(humanized_changes).to be_empty
      end
    end

    context 'when old mapping is empty hash' do
      let(:old_configs) { { 'placeholder_mappings' => {} } }
      let(:new_configs) { { 'placeholder_mappings' => { '{{name}}' => ['value', true] } } }

      it 'sets old to NONE and adds message' do
        transformer.send(:process_placeholder_mappings_changes, humanized_changes, old_configs, new_configs)
        expect(humanized_changes.length).to eq(1)
        expect(I18n).to have_received(:t).with(
          'js_translations.document_template.mapped_doc_placeholder',
          previous_val: AuditLog::Transformers::TransformerConstants::NONE,
          new_val: { '{{name}}' => ['value', true] }
        )
      end
    end

    context 'when new mapping is empty hash' do
      let(:old_configs) { { 'placeholder_mappings' => { '{{name}}' => ['value', true] } } }
      let(:new_configs) { { 'placeholder_mappings' => {} } }

      it 'sets new to NONE and adds message' do
        transformer.send(:process_placeholder_mappings_changes, humanized_changes, old_configs, new_configs)
        expect(humanized_changes.length).to eq(1)
        expect(I18n).to have_received(:t).with(
          'js_translations.document_template.mapped_doc_placeholder',
          previous_val: { '{{name}}' => ['value', true] },
          new_val: AuditLog::Transformers::TransformerConstants::NONE
        )
      end
    end

    context 'when mappings are different' do
      let(:old_configs) { { 'placeholder_mappings' => { '{{name}}' => ['old', true] } } }
      let(:new_configs) { { 'placeholder_mappings' => { '{{name}}' => ['new', true] } } }

      it 'adds message with both values' do
        transformer.send(:process_placeholder_mappings_changes, humanized_changes, old_configs, new_configs)
        expect(humanized_changes.length).to eq(1)
        expect(I18n).to have_received(:t).with(
          'js_translations.document_template.mapped_doc_placeholder',
          previous_val: { '{{name}}' => ['old', true] },
          new_val: { '{{name}}' => ['new', true] }
        )
      end
    end

    context 'when mappings are the same' do
      let(:mapping) { { '{{name}}' => ['value', true] } }
      let(:old_configs) { { 'placeholder_mappings' => mapping } }
      let(:new_configs) { { 'placeholder_mappings' => mapping.dup } }

      it 'does not add message' do
        transformer.send(:process_placeholder_mappings_changes, humanized_changes, old_configs, new_configs)
        expect(humanized_changes).to be_empty
      end
    end

    context 'when placeholder_mappings key is missing' do
      it 'uses NONE as default' do
        transformer.send(:process_placeholder_mappings_changes, humanized_changes, old_configs, new_configs)
        expect(humanized_changes).to be_empty
      end
    end
  end
end
