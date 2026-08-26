# frozen_string_literal: true
require_relative '../../../spec_helper'
require Rails.root.join('components/service_catalog/spec/helpers/shared_fields_helper.rb')
RSpec.describe InstanceManagement::Modules::ServiceCatalogSharedFieldConfiguration, type: :helper, instance_management: true do
  include SharedFieldsHelper
  include Catalog::ItemHelper
  include ContactFieldsHelper
  include Itil::BoLegoHelper

  before_all do
    Account.current&.workspaces&.includes(:service_catalog_reference_form).find_by(primary: true).make_current
  end

  it_should_behave_like :ConfigurationActions, { module_name: 'ServiceCatalogSharedFieldConfiguration', _partial_status: false, _dependencies: true, global: false, ws_preload: [:service_catalog_reference_form] }

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
    allow(InstanceManagement::InstanceModulesConfiguration).to receive(:fetch_configuration).with(:instance_configurations, :CONFIGURATIONS).and_return(InstanceManagement::Constants.const_get(:CONFIGURATIONS))
  end

  it 'should update the model successfully' do
    form = Workspace.current.service_catalog_reference_form
    shared_field = form.create_field(type: 1010, label: Faker::Name.name, required: false, field_options: construct_create_field_params(field_type: :custom_decimal)[:field_options])
    export_hash = Catalog::ItemFormFieldBlueprint.render_as_hash(shared_field, view: :config_export)
    module_handler = described_class.new
    module_handler.safe_send(:import, shared_field, shared_field.api_name, export_hash)
  end

  it 'should update the model successfully for nested field' do
    form = Workspace.current.service_catalog_reference_form
    form.fields = [nested_field_three_level]
    form.save!
    shared_field = form.fields.last
    export_hash = Catalog::ItemFormFieldBlueprint.render_as_hash(shared_field, view: :config_export)
    module_handler = described_class.new
    module_handler.safe_send(:import, shared_field, shared_field.api_name, export_hash)
  end

  it 'should update the model successfully for lookup field' do
    form = Workspace.current.service_catalog_reference_form
    lookup_fields = build_lookup_field_data_hash_condition
    lookup_fields.each { |lf| lf.delete(:id) }
    form.fields = lookup_fields
    form.save!
    form.fields.each do |shared_field|
      export_hash = Catalog::ItemFormFieldBlueprint.render_as_hash(shared_field, view: :config_export)
      module_handler = described_class.new
      module_handler.safe_send(:import, shared_field, shared_field.api_name, export_hash)
    end
  end

  it 'should update the model successfully for custom object lookup field' do
    form = Workspace.current.service_catalog_reference_form
    business_object, _local_entity = create_test_bo
    bo_lf = build_bo_lookup_field(form, :bo, { bo_id: business_object.id, with_conditions: true })
    bo_lf.first.delete(:id)
    form.fields = bo_lf
    form.save!
    form.fields.each do |shared_field|
      export_hash = Catalog::ItemFormFieldBlueprint.render_as_hash(shared_field, view: :config_export)
      module_handler = described_class.new
      module_handler.safe_send(:import, shared_field, shared_field.api_name, export_hash)
    end
  ensure
    form.fields.each { |f| form.delete_field(f.id) }
  end

  it 'should update the model successfully for lookup field with condition' do
    form = Workspace.current.service_catalog_reference_form
    lf_condition_field = create_valid_lookup_field_with_conditions(department_condition: Account.current.departments.sample.id)
    lf_condition_field.delete(:id)
    form.fields = [lf_condition_field]
    form.save!
    form.fields.each do |shared_field|
      export_hash = Catalog::ItemFormFieldBlueprint.render_as_hash(shared_field, view: :config_export)
      module_handler = described_class.new
      module_handler.safe_send(:import, shared_field, shared_field.api_name, export_hash)
    end
  end

  it 'should update the model successfully for lookup field with condition hash' do
    form = Workspace.current.service_catalog_reference_form
    lf_condition_field = create_valid_lookup_field_with_conditions_hash(department_condition: Account.current.departments.sample.id)
    lf_condition_field.delete(:id)
    form.fields = [lf_condition_field]
    form.save!
    form.fields.each do |shared_field|
      export_hash = Catalog::ItemFormFieldBlueprint.render_as_hash(shared_field, view: :config_export)
      module_handler = described_class.new
      module_handler.safe_send(:import, shared_field, shared_field.api_name, export_hash)
    end
  end

  it 'should update the model successfully for lookup field with invalid condition hash' do
    form = Workspace.current.service_catalog_reference_form
    lf = create_valid_lookup_field_with_conditions_hash(department_condition: Account.current.departments.sample.id)
    parsed_conditions = JSON.parse(lf[:field_options][:conditions])
    parsed_conditions.each do |_category, conds|
      conds[0]['name'] = 'invalid_condition'
    end
    lf[:field_options][:conditions] = parsed_conditions.to_json
    lf.delete(:id)
    form.fields = [lf]
    form.save!
    form.fields.each do |shared_field|
      export_hash = Catalog::ItemFormFieldBlueprint.render_as_hash(shared_field, view: :config_export)
      module_handler = described_class.new
      module_handler.safe_send(:import, shared_field, shared_field.api_name, export_hash)
    end
  end

  context 'resolve_co_filter' do
    it 'should remove resolver_meta, name_module_type and name_api_name' do
      allow(Itil::BusinessObject::ImLegoFieldsHelper).to(receive(:resolve_filter_value)).and_return(nil)
      module_handler = described_class.new
      rules = [{ 'name_module_type' => 'LegoFieldConfiguration',
                 'name_api_name' => 'cf_name',
                 'resolver_meta' => { 'value' => 'cf_name' },
                 'field_type' => 'custom_text',
                 'name' => 'cf_name',
                 'value' => 'prakash'
               },
               { 'name_module_type' => 'LegoFieldConfiguration',
                 'name_api_name' => 'cf_sample',
                 'resolver_meta' => { 'value' => 'cf_sample' },
                 'field_type' => 'custom_text',
                 'name' => 'cf_sample',
                 'value' => 'freshworks'
               }
      ]
      module_handler.safe_send(:resolve_co_filter, rules)
      rules.each do |rule|
        expect(rule['name_module_type']).to be_nil
        expect(rule['name_api_name']).to be_nil
        expect(rule['resolver_meta']).to be_nil
        expect(rule.keys - %w[field_type name value]).to be_empty
      end
    end
  end

  describe '#resolve_co_filter' do
    it 'should resolve_co_filter - when field is present' do
      field = create_contact_field(cf_params(type: "checkbox", field_type: "custom_checkbox", label: Faker::Name.name, editable_in_signup: "true"))
      rules = [{ 'parent_value' => 'current_user', 'value' => field.api_name}]
      module_handler = described_class.new
      response = module_handler.safe_send(:resolve_co_filter, rules)
      expect(response.first['value']).to eq(field.name)
    ensure
      field&.destroy!
    end

    it 'should resolve_co_filter - when field is deleted' do
      field = create_contact_field(cf_params(type: "checkbox", field_type: "custom_checkbox", label: Faker::Name.name, editable_in_signup: "true"))
      rules = [{ 'parent_value' => 'current_user', 'value' => field.api_name}]
      field.destroy!
      module_handler = described_class.new
      response = module_handler.safe_send(:resolve_co_filter, rules)
      expect(response.first['value']).to eq(nil)
    ensure
      field&.destroy!
    end
  end

  describe '#construct_hyperlink' do
    it 'returns the correct edit URL for a shared field' do
      shared_field = FactoryBot.build(:cmdb_config_item, workspace: Workspace.current)
      expected_url = "/b/ws/#{shared_field.workspace_id}/admin/service-catalog/shared-fields"
      config = described_class.new
      expect(config.send(:construct_hyperlink, shared_field)).to eq(expected_url)
    end
  end

  describe '#fallback_url' do
    it 'returns the correct shared fields index URL for a workspace' do
      workspace_id = 123
      expected_url = "/b/ws/#{workspace_id}/admin/service-catalog/shared-fields"
      config = described_class.new
      expect(config.send(:fallback_url, workspace_id)).to eq(expected_url)
    end
  end

  describe '#validate_update_field' do
    it 'should raise error when label is not unique' do
      form = Workspace.current.service_catalog_reference_form
      shared_field = form.create_field(type: 1010, label: Faker::Name.name, required: false, field_options: construct_create_field_params(field_type: :custom_decimal)[:field_options])
      label = Faker::Name.name
      form.create_field(type: 1010, label: label, required: false, field_options: construct_create_field_params(field_type: :custom_decimal)[:field_options])
      config = described_class.new
      expect { config.send(:validate_update_field, shared_field, { label: label, type: 1010 }) }.to raise_error(InstanceManagement::Exceptions::ImportValidationException, I18n.t('instance_management.config_validations.service_catalog_shared_field.label_not_unique'))
    end

    it 'should raise error when label is not unique for a content field' do
      form = Workspace.current.service_catalog_reference_form
      shared_field = form.create_field(type: 1024, label: Faker::Lorem.characters(number: 1000), required: false, field_options: construct_create_field_params(field_type: :custom_static_rich_text)[:field_options])
      label = Faker::Name.name
      form.create_field(type: 1024, label: Faker::Lorem.characters(number: 1000), required: false, field_options: construct_create_field_params(field_type: :custom_static_rich_text, content_name: label)[:field_options])
      config = described_class.new
      expect { config.send(:validate_update_field, shared_field, { label: Faker::Lorem.characters(number: 1000), type: 1024, field_options: { content_name: label } }) }.to raise_error(InstanceManagement::Exceptions::ImportValidationException, I18n.t('instance_management.config_validations.service_catalog_shared_field.label_not_unique'))
    end

    it 'should raise error when field type is not matching' do
      form = Workspace.current.service_catalog_reference_form
      shared_field = form.create_field(type: 1010, label: Faker::Name.name, required: false, field_options: construct_create_field_params(field_type: :custom_decimal)[:field_options])
      config = described_class.new
      expect { config.send(:validate_update_field, shared_field, { type: 1011 }) }.to raise_error(InstanceManagement::Exceptions::ImportValidationException, I18n.t('instance_management.config_validations.service_catalog_shared_field.field_type_differ'))
    end

    it 'should not raise any error when there is no issue' do
      form = Workspace.current.service_catalog_reference_form
      shared_field = form.create_field(type: 1010, label: Faker::Name.name, required: false, field_options: construct_create_field_params(field_type: :custom_decimal)[:field_options])
      config = described_class.new
      expect { config.send(:validate_update_field, shared_field, { placeholder: 'test', type: 1010 }) }.not_to raise_error
    end
  end

  describe '#validate_field_limit' do
    it 'should raise error when field limit is reached' do
      fake_field = double('Field', deleted: false)
      allow_any_instance_of(ServiceCatalog::ReferenceForm).to receive(:fields).and_return(Array.new(100, fake_field))
      config = described_class.new
      expect { config.send(:validate_field_limit) }.to raise_error(InstanceManagement::Exceptions::ImportValidationException, I18n.t('instance_management.config_validations.service_catalog_shared_field.field_limit_reached'))
    end

    it 'should not raise error when field limit is not reached' do
      fake_field = double('Field', deleted: false)
      allow_any_instance_of(ServiceCatalog::ReferenceForm).to receive(:fields).and_return(Array.new(90, fake_field))
      config = described_class.new
      expect { config.send(:validate_field_limit) }.not_to raise_error
    end
  end

  context 'RTE and Attachment Shared Fields' do
    before_all do
      @source_workspace ||= @source_account.workspaces.includes(:service_catalog_reference_form).primary_workspace
      @target_workspace ||= @target_account.workspaces.includes(:service_catalog_reference_form).primary_workspace
      @source_workspace.make_current
    end

    it 'should export and import RTE shared field' do
      form = Workspace.current.service_catalog_reference_form
      rte_shared_field = form.create_field(
        type: 1028,
        label: Faker::Name.name,
        required: false,
        field_options: construct_create_field_params(field_type: :custom_rich_text)[:field_options].merge(
          'prepopulation_value' => '<p>Default content for {{requester.name}}</p>'
        )
      )

      export_hash = Catalog::ItemFormFieldBlueprint.render_as_hash(rte_shared_field, view: :config_export)
      expect(export_hash[:type]).to eq(1028)
      expect(export_hash[:label]).to be_present

      module_handler = described_class.new
      module_handler.safe_send(:import, rte_shared_field, rte_shared_field.api_name, export_hash)
    ensure
      form.delete_field(rte_shared_field.id) if rte_shared_field
    end

    it 'should export and import Attachment shared field' do
      form = Workspace.current.service_catalog_reference_form
      attachment_shared_field = form.create_field(
        type: 1014,
        label: Faker::Name.name,
        required: true,
        field_options: construct_create_field_params(field_type: :custom_attachment)[:field_options].merge(
          'max_attachment_limit' => 10,
          'allowed_file_types' => %w[.pdf .jpg .png]
        )
      )

      export_hash = Catalog::ItemFormFieldBlueprint.render_as_hash(attachment_shared_field, view: :config_export)
      expect(export_hash[:type]).to eq(1014)
      expect(export_hash[:field_options][:max_attachment_limit]).to eq(10)
      expect(export_hash[:field_options][:allowed_file_types]).to include('.pdf', '.jpg', '.png')
      expect(export_hash[:required]).to eq(true)

      module_handler = described_class.new
      module_handler.safe_send(:import, attachment_shared_field, attachment_shared_field.api_name, export_hash)
    ensure
      form.delete_field(attachment_shared_field.id) if attachment_shared_field
    end

    it 'should export and import multiple RTE and Attachment shared fields' do
      form = Workspace.current.service_catalog_reference_form

      rte_field1 = form.create_field(
        type: 1028,
        label: "RTE 1 #{Faker::Name.name}",
        required: false,
        field_options: construct_create_field_params(field_type: :custom_rich_text)[:field_options].merge(
          'prepopulation_value' => 'Content 1'
        )
      )

      rte_field2 = form.create_field(
        type: 1028,
        label: "RTE 2 #{Faker::Name.name}",
        required: false,
        field_options: construct_create_field_params(field_type: :custom_rich_text)[:field_options].merge(
          'prepopulation_value' => 'Content 2'
        )
      )

      attachment_field = form.create_field(
        type: 1014,
        label: "Attachment #{Faker::Name.name}",
        required: false,
        field_options: construct_create_field_params(field_type: :custom_attachment)[:field_options].merge(
          'max_attachment_limit' => 5
        )
      )

      [rte_field1, rte_field2, attachment_field].each do |field|
        export_hash = Catalog::ItemFormFieldBlueprint.render_as_hash(field, view: :config_export)
        module_handler = described_class.new
        module_handler.safe_send(:import, field, field.api_name, export_hash)
      end
    ensure
      [rte_field1, rte_field2, attachment_field].each { |f| form.delete_field(f.id) if f }
    end

    it 'should handle RTE shared field with long label' do
      form = Workspace.current.service_catalog_reference_form
      long_label = "RTE Field with Long Label #{Faker::Lorem.sentence(word_count: 10)}"

      rte_shared_field = form.create_field(
        type: 1028,
        label: long_label,
        required: false,
        field_options: construct_create_field_params(field_type: :custom_rich_text)[:field_options]
      )

      export_hash = Catalog::ItemFormFieldBlueprint.render_as_hash(rte_shared_field, view: :config_export)
      expect(export_hash[:type]).to eq(1028)
      expect(export_hash[:label]).to eq(long_label)

      module_handler = described_class.new
      module_handler.safe_send(:import, rte_shared_field, rte_shared_field.api_name, export_hash)
    ensure
      form.delete_field(rte_shared_field.id) if rte_shared_field
    end

    it 'should handle Attachment shared field with various file type restrictions' do
      form = Workspace.current.service_catalog_reference_form

      attachment_shared_field = form.create_field(
        type: 1014,
        label: Faker::Name.name,
        required: false,
        field_options: construct_create_field_params(field_type: :custom_attachment)[:field_options].merge(
          'max_attachment_limit' => '20',
          'allowed_file_types' => %w[.pdf .doc .docx .xls .xlsx .jpg .png .gif]
        )
      )

      export_hash = Catalog::ItemFormFieldBlueprint.render_as_hash(attachment_shared_field, view: :config_export)
      expect(export_hash[:field_options][:allowed_file_types].count).to eq(8)

      module_handler = described_class.new
      module_handler.safe_send(:import, attachment_shared_field, attachment_shared_field.api_name, export_hash)
    ensure
      form.delete_field(attachment_shared_field.id) if attachment_shared_field
    end

    it 'should validate unique labels for RTE and Attachment shared fields' do
      form = Workspace.current.service_catalog_reference_form
      shared_label = "Unique Label #{Faker::Name.name}"

      rte_field = form.create_field(
        type: 1028,
        label: shared_label,
        required: false,
        field_options: construct_create_field_params(field_type: :custom_rich_text)[:field_options]
      )

      config = described_class.new
      # Should raise error when trying to create another field with same label
      expect do
        config.send(:validate_update_field, rte_field, { label: shared_label, type: 1014 })
      end.to raise_error(InstanceManagement::Exceptions::ImportValidationException)
    ensure
      form.delete_field(rte_field.id) if rte_field
    end

    it 'should handle RTE shared field with required flag' do
      form = Workspace.current.service_catalog_reference_form

      rte_required = form.create_field(
        type: 1028,
        label: "Required RTE #{Faker::Name.name}",
        required: true,
        field_options: construct_create_field_params(field_type: :custom_rich_text)[:field_options]
      )

      export_hash = Catalog::ItemFormFieldBlueprint.render_as_hash(rte_required, view: :config_export)
      expect(export_hash[:type]).to eq(1028)
      expect(export_hash[:required]).to eq(true)

      module_handler = described_class.new
      module_handler.safe_send(:import, rte_required, rte_required.api_name, export_hash)
    ensure
      form.delete_field(rte_required.id) if rte_required
    end
  end

  private

  def successful_import_model
    new_model_data_from_source
  end

  def new_model_data_from_source
    previous_account = Account.current
    @source_account.make_current
    shared_field = @source_workspace.service_catalog_reference_form.create_field(type: 1010, label: Faker::Name.name, required: false, field_options: construct_create_field_params(field_type: :custom_decimal)[:field_options])
    @target_account.make_current
    @target_workspace = Account.current.workspaces.includes(:service_catalog_reference_form).first.make_current
    previous_account.make_current
    previous_account.id.eql?(@target_account.id) ? @target_workspace.make_current : @source_workspace.make_current
    shared_field
  end

  def expected_keys
    %i(custom editable required visible placeholder label type column_name field_options choices derived reference deleted name fields)
  end
end
