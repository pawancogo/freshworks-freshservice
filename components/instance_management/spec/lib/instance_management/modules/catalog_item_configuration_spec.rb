# frozen_string_literal: true
require_relative '../../../spec_helper'
require Rails.root.join('components/service_catalog/spec/helpers/shared_fields_helper.rb')

RSpec.describe InstanceManagement::Modules::CatalogItemConfiguration, type: :helper, instance_management: true do
  include Catalog::ItemHelper
  include Cmdb::CmdbTestHelper
  include ContactFieldsHelper
  include WorkspaceHelper
  include SharedFieldsHelper

  before_all do
    Workspace.primary_workspace.make_current
    @category = Workspace.current.catalog_categories.last || create_service_category(nil, **{account_id: Account.current.id, workspace_id: Workspace.current.display_id})
    create_service_item(@category.id, {workspace_id: Workspace.current.display_id})
  end

  it_should_behave_like :ConfigurationActions, {module_name: 'CatalogItemConfiguration', _partial_status: false, _dependencies: false, global: false}

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
    allow(InstanceManagement::InstanceModulesConfiguration).to receive(:fetch_configuration).with(:instance_configurations, :CONFIGURATIONS).and_return(InstanceManagement::Constants.const_get(:CONFIGURATIONS))
    S3Helper.enable_s3_stubs
    allow_any_instance_of(Helpdesk::Attachment).to receive(:content_remote_url=).and_return(nil)
  end

  it 'should test icon related cases' do
    allow_any_instance_of(Catalog::Item).to receive(:icon_attributes=).and_return(true)
    category = create_service_category(nil, account_id: @source_account.id)
    catalog_item = create_service_item_with_all_custom_fields(category.id)

    module_handler = described_class.new
    module_handler.safe_send(:build_icon_attributes, {
      icon: {
        content_content_type: 'image/png'
      }
    })
    module_handler.safe_send(:build_icon_attributes, {})

    module_handler.safe_send(:set_icon_attributes, catalog_item, {
       content_content_type: 'image/png'
    })
    module_handler.safe_send(:set_icon_attributes, catalog_item, {})

    expect(RequestStore.store[:force_icon_image].blank?).to eq(true)
  end

  it 'should export catalog item with group visibility and bundle item blank' do
    allow_any_instance_of(Catalog::AdditionalItem).to receive(:additional).and_return(nil)
    export_hash = Catalog::ItemBlueprint.render_as_hash(new_model_data_with_dependency, view: :config_export)
    expect(export_hash.blank?).to eq(false)
  end

  it 'should export catalog item with group visibility and bundle item present' do
    export_hash = Catalog::ItemBlueprint.render_as_hash(new_model_data_with_dependency, view: :config_export)
    expect(export_hash.blank?).to eq(false)
  end

  it 'should update the model successfully' do
    category = create_service_category(nil, account_id: @source_account.id)
    catalog_item = create_service_item_with_all_custom_fields(category.id)
    export_hash = Catalog::ItemBlueprint.render_as_hash(catalog_item, view: :config_export)

    module_handler = described_class.new
    module_handler.safe_send(:import, catalog_item, catalog_item.api_name, export_hash)
  end

  it 'should update the model successfully with shared fields' do
    category = create_service_category(nil, account_id: @source_account.id)
    catalog_item = create_service_item(category.id)
    shared_field = catalog_item.workspace.service_catalog_reference_form.create_field(type: 1010, label: Faker::Name.name, required: false, field_options: construct_create_field_params(field_type: :custom_decimal)[:field_options])
    allow_any_instance_of(Catalog::ItemFormField).to receive(:reference).and_return({ 'field_id' => shared_field.id, 'form_id' => catalog_item.workspace.service_catalog_reference_form.service_form_id, 'field_options' => shared_field.field_options })
    catalog_item.create_field(type: 1010, label: shared_field.label, required: false, field_options: shared_field.field_options, derived: true, reference: { field_id: shared_field.id, form_id: catalog_item.workspace.service_catalog_reference_form.service_form_id })
    allow_any_instance_of(Catalog::ItemFormField).to receive(:derived).and_return(true)
    export_hash = Catalog::ItemBlueprint.render_as_hash(catalog_item, view: :config_export).deep_symbolize_keys
    module_handler = described_class.new
    module_handler.safe_send(:import, catalog_item, catalog_item.api_name, export_hash)
  end

  it 'should update the model successfully with dropdown shared field' do
    category = create_service_category(nil, account_id: @source_account.id)
    catalog_item = create_service_item(category.id)
    shared_field = catalog_item.workspace.service_catalog_reference_form.create_field(type: 1003, label: Faker::Name.name, required: false, field_options: construct_create_field_params(field_type: :custom_dropdown)[:field_options], choices: [{ value: Faker::Name.name, position: 1 }, { value: Faker::Name.name, position: 2 }])
    allow_any_instance_of(Catalog::ItemFormField).to receive(:reference).and_return({ 'field_id' => shared_field.id, 'form_id' => catalog_item.workspace.service_catalog_reference_form.service_form_id, 'field_options' => shared_field.field_options })
    catalog_item.create_field(type: 1003, label: shared_field.label, required: false, field_options: shared_field.field_options, derived: true, reference: { field_id: shared_field.id, form_id: catalog_item.workspace.service_catalog_reference_form.service_form_id }, choices: [{ value: shared_field.choices.first.value, id: shared_field.choices.first.id, position: shared_field.choices.first.position }, { value: shared_field.choices.second.value, id: shared_field.choices.second.id, position: shared_field.choices.second.position }])
    allow_any_instance_of(Catalog::ItemFormField).to receive(:derived).and_return(true)
    export_hash = Catalog::ItemBlueprint.render_as_hash(catalog_item, view: :config_export).deep_symbolize_keys
    module_handler = described_class.new
    module_handler.safe_send(:import, catalog_item, catalog_item.api_name, export_hash)
  end

  describe '#import incoming_field_api_names' do
    let(:category) { create_service_category(nil, account_id: @source_account.id) }
    let(:catalog_item) { create_service_item_with_all_custom_fields(category.id) }
    let(:export_hash) { Catalog::ItemBlueprint.render_as_hash(catalog_item, view: :config_export).deep_symbolize_keys }

    it 'collects field im_api_names after build_fields and passes them to resolve_co_lookup when not an account clone' do
      module_handler = described_class.new
      module_handler.operation_context = InstanceManagement::ConfigSet.operation_contexts[:selective_sync]

      fetched_names = nil
      resolve_names = nil

      allow(module_handler).to receive(:fetch_field_api_names).and_wrap_original do |method, fields|
        fetched_names = method.call(fields)
        fetched_names
      end

      allow(module_handler).to receive(:resolve_co_lookup).and_wrap_original do |method, item, incoming_field_api_names|
        resolve_names = incoming_field_api_names
        method.call(item, incoming_field_api_names)
      end

      module_handler.safe_send(:import, catalog_item, catalog_item.api_name, export_hash)

      expect(fetched_names).to be_a(Array)
      expect(resolve_names).to eq(fetched_names)
      expect(export_hash).not_to have_key(:display_id)
    end

    it 'does not call fetch_field_api_names, passes an empty array to resolve_co_lookup, and keeps display_id on the import hash when account clone' do
      module_handler = described_class.new
      module_handler.operation_context = InstanceManagement::ConfigSet.operation_contexts[:clone_account]

      expect(module_handler).not_to receive(:fetch_field_api_names)

      resolve_names = nil
      allow(module_handler).to receive(:resolve_co_lookup).and_wrap_original do |method, item, incoming_field_api_names|
        resolve_names = incoming_field_api_names
        method.call(item, incoming_field_api_names)
      end

      display_id_before = export_hash[:display_id]
      expect(display_id_before).to be_present

      expect(catalog_item).to receive(:assign_attributes).with(hash_including(display_id: display_id_before)).and_call_original

      module_handler.safe_send(:import, catalog_item, catalog_item.api_name, export_hash)

      expect(resolve_names).to eq([])
    end
  end

  it 'should resolve requested for configuration' do
    cond_department = Account.current.departments.reorder('id').first
    cond_location = Account.current.cmdb_locations.reorder('id').first
    exp = {
      configs: {
        'requested_for' => {
          'conditions' => [
            {'name' => 'department_id', 'operator' => 'is', 'value' => cond_department.api_name, 'display_name' => cond_department.name},
            {'name' => 'location_id', 'operator' => 'is', 'value' => ::InstanceManagement::Utils.apply_not_transformed_mark(cond_location.id)},
          ].to_json,
          'data_source' => '5',
          'override_config' => false,
          'api_config' => {}
        }
      }
    }
    test_instance = InstanceManagement::Modules::CatalogItemConfiguration.new

    test_instance.safe_send(:resolve_config, exp)

    cond_str = exp.dig(:configs, 'requested_for', 'conditions')
    expect(cond_str).to be_truthy
    expect(cond_str.include?(cond_department.id.to_s)).to be_truthy
    expect(cond_str.include?(cond_location.id.to_s)).to be_truthy
    expect(cond_str.include?(::InstanceManagement::Utils::NOT_TRANSFORMED_MARK)).not_to be_truthy
  end

  it 'should transform requested for configuration' do
    sid = Faker::Number.number(digits: 5)
    cond_department = Account.current.departments.reorder('id').first
    configs = {
      'requested_for' => {
        'conditions' => [
          {'name' => 'department_id', 'operator' => 'is', 'value' => cond_department.id, 'display_name' => cond_department.name},
          {'name' => 'location_id', 'operator' => 'is', 'value' => sid},
        ].to_json,
        'data_source' => '5',
        'override_config' => false,
        'api_config' => {}
      }
    }
    ci = Account.current.catalog_items.reorder('id').first
    ci.configs = ci.configs.merge!(configs)
    ci.save(validate: false)

    test_instance = ::Catalog::ItemTransformer.new

    res = {}
    test_instance.safe_send(:transform_config, res, ci)
    cond_str = res.dig(:configs, 'requested_for', 'conditions')
    expect(cond_str).to be_truthy
    expect(cond_str.include?(cond_department.api_name)).to be_truthy
    expect(cond_str.include?(::InstanceManagement::Utils.apply_not_transformed_mark(sid))).to be_truthy

    ij = 'not-json-conditions'
    configs['requested_for']['conditions'] = ij
    expect do
      ::InstanceManagement::Utils.each_requested_for_condition(configs) { |_c, _m, _k| }
    end.not_to raise_error
    expect(configs['requested_for']['conditions']).to eq(ij)
  end

  context 'when workspace preview is enabled' do
    it 'updates model with appropriate visibility for draft workspace items' do
      workspace = create_workspaces(state:  Workspace::WORKSPACE_STATE[:draft], template_type: Workspace::TEMPLATE_TYPE[:global])
      workspace.id = workspace.display_id
      workspace.make_current
      category = create_service_category(nil, account_id: @source_account.id, workspace_id: workspace.id)
      catalog_item = create_service_item(category.id, {visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]})
      export_hash = Catalog::ItemBlueprint.render_as_hash(catalog_item, view: :config_export)
      module_handler = described_class.new
      module_handler.safe_send(:import, catalog_item, catalog_item.api_name, export_hash)
      expect(export_hash[:visibility]).to eq(Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
    end
  end

  context 'RTE, Attachment and Formula Fields' do
    before_all do
      @source_workspace ||= @source_account.workspaces.primary_workspace
      @target_workspace ||= @target_account.workspaces.primary_workspace
      @source_workspace.make_current
    end

    it 'should export and import catalog item with RTE field' do
      category = create_service_category(nil, account_id: @source_account.id, workspace_id: @source_workspace.display_id)
      catalog_item = create_service_item(category.id, {workspace_id: @source_workspace.display_id})

      catalog_item.fields = [
        get_field({
                    type: :custom_rich_text,
                    label: Faker::Name.name,
                    required: false,
                    prepopulation_value: '{{requester.email}}'
                  })
      ]
      catalog_item.save!

      export_hash = Catalog::ItemBlueprint.render_as_hash(catalog_item, view: :config_export)
      rte_field = export_hash[:fields].first
      expect(rte_field[:type]).to eq(1028)
      expect(rte_field[:field_options][:prepopulation_value]).to eq("{{requester.email}}")

      module_handler = described_class.new
      module_handler.safe_send(:import, catalog_item, catalog_item.api_name, export_hash)
    end

    it 'should export and import catalog item with Attachment field' do
      category = create_service_category(nil, account_id: @source_account.id, workspace_id: @source_workspace.display_id)
      catalog_item = create_service_item(category.id, {workspace_id: @source_workspace.display_id})

      catalog_item.fields = [
        get_field({
                    type: :custom_attachment,
                    label: Faker::Name.name,
                    required: false,
                    max_attachment_limit: 5,
                    allowed_file_types: %w[.pdf .doc .docx]
                  })
      ]
      catalog_item.save!

      export_hash = Catalog::ItemBlueprint.render_as_hash(catalog_item, view: :config_export)
      at_field = export_hash[:fields].first
      expect(at_field[:type]).to eq(1014)
      expect(at_field[:field_options][:max_attachment_limit]).to eq(5)
      expect(at_field[:field_options][:allowed_file_types]).to eq(%w[.pdf .doc .docx])

      module_handler = described_class.new
      module_handler.safe_send(:import, catalog_item, catalog_item.api_name, export_hash)
    end

    it 'should export and import catalog item with Formula field' do
      category = create_service_category(nil, account_id: @source_account.id, workspace_id: @source_workspace.display_id)
      catalog_item = create_service_item(category.id, {workspace_id: @source_workspace.display_id})

      catalog_item.fields = [
        get_field({
                    type: :custom_text,
                    label: Faker::Name.name,
                    required: false,
                    formula: true,
                    expression: "concat('Hello ', {{requester.name}})"
                  })
      ]
      catalog_item.save!

      export_hash = Catalog::ItemBlueprint.render_as_hash(catalog_item, view: :config_export)
      formula_field = export_hash[:fields].first
      expect(formula_field[:field_options][:formula]).to eq('true')
      expect(formula_field[:field_options][:expr]).to be_present

      module_handler = described_class.new
      module_handler.safe_send(:import, catalog_item, catalog_item.api_name, export_hash)
    end

    it 'should export and import catalog item with multiple RTE, Attachment and Formula fields' do
      category = create_service_category(nil, account_id: @source_account.id, workspace_id: @source_workspace.display_id)
      catalog_item = create_service_item(category.id, {workspace_id: @source_workspace.display_id})

      catalog_item.fields = [
        get_field({ type: :custom_rich_text, label: "RTE #{Faker::Name.name}", required: false,
                    prepopulation_value: '<p>Welcome {{requester.name}}</p>' }),
        get_field({ type: :custom_attachment, label: "Attachment #{Faker::Name.name}", required: true,
                    max_attachment_limit: 3, allowed_file_types: ['.pdf'] }),
        get_field({ type: :custom_text, label: "Formula #{Faker::Name.name}", required: false, formula: true,
                    expression: "concat({{requester.email}}, ' - ', {{requester.department}})" })
      ]
      catalog_item.save!

      export_hash = Catalog::ItemBlueprint.render_as_hash(catalog_item, view: :config_export)
      expect(export_hash[:fields].count).to eq(3)

      rte_exported = export_hash[:fields].find { |f| f[:type] == 1028 }
      expect(rte_exported).to be_present
      expect(rte_exported[:label]).to be_present

      attachment_exported = export_hash[:fields].find { |f| f[:type] == 1014 }
      expect(attachment_exported).to be_present
      expect(attachment_exported[:required]).to eq(true)
      expect(attachment_exported[:field_options][:max_attachment_limit]).to eq(3)

      formula_exported = export_hash[:fields].find { |f| f[:field_options][:formula] == 'true' }
      expect(formula_exported).to be_present
      expect(formula_exported[:field_options][:expr]).to be_present

      module_handler = described_class.new
      module_handler.safe_send(:import, catalog_item, catalog_item.api_name, export_hash)
    end

    it 'should handle RTE field with unique label validation' do
      category = create_service_category(nil, account_id: @source_account.id, workspace_id: @source_workspace.display_id)
      catalog_item = create_service_item(category.id, {workspace_id: @source_workspace.display_id})

      unique_label = "Unique RTE #{SecureRandom.hex(4)}"
      catalog_item.fields = [
        get_field({
                    type: :custom_rich_text,
                    label: unique_label,
                    required: false
                  })
      ]
      catalog_item.save!

      export_hash = Catalog::ItemBlueprint.render_as_hash(catalog_item, view: :config_export)
      rte_field = export_hash[:fields].first
      expect(rte_field[:type]).to eq(1028)
      expect(rte_field[:label]).to eq(unique_label)

      module_handler = described_class.new
      module_handler.safe_send(:import, catalog_item, catalog_item.api_name, export_hash)
    end

    it 'should validate field limits for RTE and Attachment fields during import' do
      # This test ensures the import process respects field limits
      category = create_service_category(nil, account_id: @source_account.id, workspace_id: @source_workspace.display_id)
      catalog_item = create_service_item(category.id, {workspace_id: @source_workspace.display_id})

      catalog_item.fields = [
        get_field({
                    type: :custom_rich_text,
                    label: Faker::Name.name,
                    required: false
                  })
      ]
      catalog_item.save!

      export_hash = Catalog::ItemBlueprint.render_as_hash(catalog_item, view: :config_export)

      module_handler = described_class.new
      # Should successfully import when under limit
      expect do
        module_handler.safe_send(:import, catalog_item, catalog_item.api_name, export_hash)
      end.not_to raise_error
    end
  end

  it 'should test verify_all_configurations method' do
    described_class.new.safe_send(:verify_all_configurations)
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
      module_handler.safe_send(:resolve_co_filter, rules, nil)
      rules.each do |rule|
        expect(rule['name_module_type']).to be_nil
        expect(rule['name_api_name']).to be_nil
        expect(rule['resolver_meta']).to be_nil
        expect(rule.keys - %w[field_type name value]).to be_empty
      end
    end
  end

  describe '#api name case' do
    let(:category) { create_service_category(nil, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, account_id: Account.current.id) }
    let(:service_item) { create_service_item_with_lookup_fields(category.id, {workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }) }
    context 'format_api_name' do

      it 'should return the format of api name for item form field' do
        expect(service_item.fields.first.safe_send(:field_im_api_name)).to_not(be_nil)
      end

      it 'should return the format of api name for item form field with account_id appended in the field name' do
        allow_any_instance_of(Catalog::ItemFormField).to(receive(:name).and_return("#{service_item.fields.first.name}_#{Account.current.id}"))
        expect(service_item.fields.first.safe_send(:field_im_api_name)).to_not(be_nil)
      end

      it 'should return the format of api name for item form field with account_id appended in the field name' do
        service_item_field_name = service_item.fields.first.name.sub(/_[^_]+\z/, '')
        allow_any_instance_of(Catalog::ItemFormField).to(receive(:name).and_return("#{service_item_field_name}"))
        expect(service_item.fields.first.safe_send(:field_im_api_name)).to_not(be_nil)
      end
    end
  end

  describe '#resolve_co_filter' do
    it 'should resolve_co_filter - when field is present' do
      field = create_contact_field(cf_params(type: "checkbox", field_type: "custom_checkbox", label: Faker::Name.name, editable_in_signup: "true"))
      rules = [{ 'parent_value' => 'current_user', 'value' => field.api_name}]
      module_handler = described_class.new
      response = module_handler.safe_send(:resolve_co_filter, rules, {})
      expect(response.first['value']).to eq(field.name)
    ensure
      field&.destroy!
    end

    it 'should resolve_co_filter - when field is deleted' do
      field = create_contact_field(cf_params(type: "checkbox", field_type: "custom_checkbox", label: Faker::Name.name, editable_in_signup: "true"))
      rules = [{ 'parent_value' => 'current_user', 'value' => field.api_name}]
      field.destroy!
      module_handler = described_class.new
      response = module_handler.safe_send(:resolve_co_filter, rules, {})
      expect(response.first['value']).to eq(nil)
    ensure
      field&.destroy!
    end
  end

  it 'should safely ignore bundled items from archived workspaces during resolution' do
    test_instance = InstanceManagement::Modules::CatalogItemConfiguration.new
    bundle_item_attributes = [[0, Faker::Lorem.characters(number: 20), Faker::Lorem.characters(number: 20)]]
    item = @account.catalog_items.first

    output = test_instance.safe_send(:build_additional_items, bundle_item_attributes, item)
    expect(output).to be_eql({})

    expect do
      test_instance.safe_send(:resolve, :CatalogItemConfiguration, Faker::Lorem.characters(number: 20),
        workspace_api_name: Faker::Lorem.characters(number: 20))
    end.to raise_error
  end

  describe '#construct_hyperlink' do
    it 'returns the correct edit URL for a catalog item' do
      catalog_item = FactoryBot.build(:cmdb_config_item, workspace: Workspace.current, display_id: Faker::Number.number(digits: 2))
      expected_url = "/ws/#{catalog_item.workspace_id}/catalog/items/#{catalog_item.display_id}/edit"
      config = described_class.new
      expect(config.send(:construct_hyperlink, catalog_item)).to eq(expected_url)
    end
  end

  describe '#fallback_url' do
    it 'returns the correct catalog items index URL for a workspace' do
      workspace_id = 123
      expected_url = "/ws/#{workspace_id}/catalog/items"
      config = described_class.new
      expect(config.send(:fallback_url, workspace_id)).to eq(expected_url)
    end
  end

  let(:config) { described_class.new }

  describe '#resolve_agent_group_visibilities' do
    let(:model_hash) do
      {
        agent_group_visibilities: {
          group_id: %w[agent_group_1 agent_group_2]
        }
      }
    end

    before do
      allow(config).to receive(:resolve).with(:AgentGroupConfiguration, 'agent_group_1').and_return(1)
      allow(config).to receive(:resolve).with(:AgentGroupConfiguration, 'agent_group_2').and_return(2)
      allow(config).to receive(:resolve_agent_group_visibilities).and_call_original
    end

    it 'resolves agent group api names to IDs' do
      config.send(:resolve_agent_group_visibilities, model_hash)
      expect(model_hash[:agent_group_visibilities][:group_id]).to eq([1, 2])
    end

    it 'handles empty group visibilities' do
      model_hash[:agent_group_visibilities][:group_id] = []
      config.send(:resolve_agent_group_visibilities, model_hash)
      expect(model_hash[:agent_group_visibilities][:group_id]).to eq([])
    end

    it 'returns nil when agent_group_visibilities is blank' do
      model_hash[:agent_group_visibilities] = nil
      expect(config.send(:resolve_agent_group_visibilities, model_hash)).to be_nil
    end

    it 'preserves api_name when resolution fails' do
      unresolvable_api_name = 'non_existent_group'
      model_hash[:agent_group_visibilities][:group_id] = [unresolvable_api_name]
      allow(config).to receive(:resolve).with(:AgentGroupConfiguration, unresolvable_api_name).and_return(nil)

      config.send(:resolve_agent_group_visibilities, model_hash)
      expect(model_hash[:agent_group_visibilities][:group_id]).to eq([unresolvable_api_name])
    end

    it 'handles mixed resolvable and unresolvable api names' do
      model_hash[:agent_group_visibilities][:group_id] = %w[agent_group_1 non_existent_group]
      allow(config).to receive(:resolve).with(:AgentGroupConfiguration, 'non_existent_group').and_return(nil)

      config.send(:resolve_agent_group_visibilities, model_hash)
      expect(model_hash[:agent_group_visibilities][:group_id]).to eq([1, 'non_existent_group'])
    end
  end

  describe '#resolve_requester_group_visibilities' do
    let(:model_hash) do
      {
        requester_group_visibilities: {
          group_id: %w[requester_group_1 requester_group_2]
        }
      }
    end

    before do
      allow(config).to receive(:resolve).with(:RequesterGroupConfiguration, 'requester_group_1').and_return(1)
      allow(config).to receive(:resolve).with(:RequesterGroupConfiguration, 'requester_group_2').and_return(2)
    end

    it 'resolves requester group api names to IDs' do
      config.send(:resolve_requester_group_visibilities, model_hash)
      expect(model_hash[:requester_group_visibilities][:group_id]).to eq([1, 2])
    end

    it 'handles empty group visibilities' do
      model_hash[:requester_group_visibilities][:group_id] = []
      config.send(:resolve_requester_group_visibilities, model_hash)
      expect(model_hash[:requester_group_visibilities][:group_id]).to eq([])
    end

    it 'returns nil when requester_group_visibilities is blank' do
      model_hash[:requester_group_visibilities] = nil
      expect(config.send(:resolve_requester_group_visibilities, model_hash)).to be_nil
    end

    it 'filters out unresolved group IDs' do
      model_hash[:requester_group_visibilities][:group_id] = %w[existing_group non_existent_group]
      allow(config).to receive(:resolve).with(:RequesterGroupConfiguration, 'existing_group').and_return(1)
      allow(config).to receive(:resolve).with(:RequesterGroupConfiguration, 'non_existent_group').and_return(nil)

      config.send(:resolve_requester_group_visibilities, model_hash)
      expect(model_hash[:requester_group_visibilities][:group_id]).to eq([1])
    end

    it 'handles nil group_id array' do
      model_hash[:requester_group_visibilities][:group_id] = nil
      config.send(:resolve_requester_group_visibilities, model_hash)
      expect(model_hash[:requester_group_visibilities][:group_id]).to eq([])
    end
  end

  describe '#resolve_agent_ws_visibilities' do
    let(:model_hash) do
      {
        agent_workspace_visibilities: {
          group_id: %w[ws_1 ws_2]
        }
      }
    end
    let(:workspaces_relation) { double('ActiveRecord::Relation') }

    before do
      allow(Account.current).to receive(:workspaces_from_cache).and_return(workspaces_relation)
      allow(workspaces_relation).to receive(:where)
        .with(api_name: %w[ws_1 ws_2])
        .and_return(double('ActiveRecord::Relation', pluck: [10, 20]))
    end

    it 'resolves workspace api names to display IDs' do
      config.send(:resolve_agent_ws_visibilities, model_hash)
      expect(model_hash[:agent_workspace_visibilities][:group_id]).to eq([10, 20])
    end

    it 'handles empty workspace visibilities' do
      model_hash[:agent_workspace_visibilities][:group_id] = []
      allow(workspaces_relation).to receive(:where).with(api_name: []).and_return(double('ActiveRecord::Relation', pluck: []))

      config.send(:resolve_agent_ws_visibilities, model_hash)
      expect(model_hash[:agent_workspace_visibilities][:group_id]).to eq([])
    end

    it 'returns nil when agent_workspace_visibilities is blank' do
      model_hash[:agent_workspace_visibilities] = nil
      expect(config.send(:resolve_agent_ws_visibilities, model_hash)).to be_nil
    end

    it 'handles non-existent workspace api names' do
      allow(workspaces_relation).to receive(:where)
        .with(api_name: %w[ws_1 ws_2])
        .and_return(double('ActiveRecord::Relation', pluck: []))

      config.send(:resolve_agent_ws_visibilities, model_hash)
      expect(model_hash[:agent_workspace_visibilities][:group_id]).to eq([])
    end
  end

  describe '#existing_api_name' do
    let(:fields) do
      [
        double('Field', name: 'field1', id: 1),
        double('Field', name: 'field2', id: 2),
        double('Field', name: 'field3', id: 3)
      ]
    end

    it 'returns a hash mapping field names to their IDs' do
      expected_hash = {
        'field1' => 1,
        'field2' => 2,
        'field3' => 3
      }
      expect(config.send(:existing_api_name, fields)).to eq(expected_hash)
    end

    it 'handles empty fields array' do
      expect(config.send(:existing_api_name, [])).to eq({})
    end

    it 'handles fields with nil values' do
      fields = [
        double('Field', name: 'field1', id: nil),
        double('Field', name: 'field2', id: 2)
      ]
      expected_hash = {
        'field1' => nil,
        'field2' => 2
      }
      expect(config.send(:existing_api_name, fields)).to eq(expected_hash)
    end

    it 'handles fields with duplicate names' do
      fields = [
        double('Field', name: 'field1', id: 1),
        double('Field', name: 'field1', id: 2)
      ]
      expected_hash = {
        'field1' => 2  # Last value should win
      }
      expect(config.send(:existing_api_name, fields)).to eq(expected_hash)
    end
  end

  describe 'Catalog::ItemFormField#transform_co_lookup' do
    let(:category) { create_service_category(nil, account_id: Account.current.id, workspace_id: Workspace.current.display_id) }
    let(:catalog_item) { create_service_item(category.id, {workspace_id: Workspace.current.display_id}) }
    let(:business_object) { create_business_object_with_lego_fields }
    let(:item_form_field) { catalog_item.create_field(type: 1010, label: 'Test Field', required: false) }

    it 'transforms condition with auto_complete lego field type using ImLegoFieldsHelper' do
      lego_field = business_object.lego_fields.find { |f| f.type == Itil::BusinessObject::BoConstants::FIELD_TYPES[:auto_complete] }
      cond = { 'name' => lego_field.name, 'value' => 'test_value' }

      expect(Itil::BusinessObject::ImLegoFieldsHelper).to receive(:transform_cond_value)
        .with(lego_field, cond, true, lego_field_partially_completed: true)
        .and_return([cond, [lego_field]])

      field_dependency = item_form_field.send(:transform_co_lookup, business_object, cond, [])

      expect(field_dependency).to include(lego_field)
    end

    it 'transforms condition with relationship lego field type using ImLegoFieldsHelper' do
      lego_field = create_lego_field_with_type(:relationship)
      business_object.lego_entity.instance_variable_set('@fields', business_object.lego_fields + [lego_field])

      cond = { 'name' => lego_field.name, 'value' => 'test_value' }

      expect(Itil::BusinessObject::ImLegoFieldsHelper).to receive(:transform_cond_value)
        .with(lego_field, cond, true, lego_field_partially_completed: true)
        .and_return([cond, [lego_field]])

      field_dependency = item_form_field.send(:transform_co_lookup, business_object, cond, [])

      expect(field_dependency).to include(lego_field)
    end

    it 'transforms condition with section lego field type using ImLegoFieldsHelper' do
      lego_field = create_lego_field_with_type(:section)
      business_object.lego_entity.instance_variable_set('@fields', business_object.lego_fields + [lego_field])

      cond = { 'name' => lego_field.name, 'value' => 'test_value' }

      expect(Itil::BusinessObject::ImLegoFieldsHelper).to receive(:transform_cond_value)
        .with(lego_field, cond, true, lego_field_partially_completed: true)
        .and_return([cond, [lego_field]])

      field_dependency = item_form_field.send(:transform_co_lookup, business_object, cond, [])

      expect(field_dependency).to include(lego_field)
    end

    it 'handles item_fields parent_value correctly' do
      source_field = catalog_item.create_field(type: 1001, label: 'Source Field', required: false)
      cond = { 'parent_value' => 'item_fields', 'value' => source_field.name }
      all_field_obj = [source_field]

      field_dependency = item_form_field.send(:transform_co_lookup, business_object, cond, all_field_obj)

      expect(cond['value']).to eq(source_field.api_name)
      expect(field_dependency).to include(source_field)
    end

    it 'handles current_user parent_value correctly' do
      contact_field = Account.current.all_contact_fields.first
      cond = { 'parent_value' => 'current_user', 'value' => contact_field.name }

      field_dependency = item_form_field.send(:transform_co_lookup, business_object, cond, [])

      expect(cond['value']).to eq(contact_field.api_name)
      expect(field_dependency).to include(contact_field)
    end
  end

  describe 'Itil::BusinessObject::ImLegoFieldsHelper#transform_cond_value' do
    let(:business_object) { create_business_object_with_lego_fields }

    it 'sets lego_field_partially_completed option when passed in options hash' do
      lego_field = business_object.lego_fields.first
      cond = { 'name' => lego_field.name, 'value' => 'test_value' }

      result = Itil::BusinessObject::ImLegoFieldsHelper.transform_cond_value(
        lego_field,
        cond,
        false,
        lego_field_partially_completed: true
      )

      expect(result[:lego_field_partially_completed]).to eq(true)
    end

    it 'does not set lego_field_partially_completed when option is not passed' do
      lego_field = business_object.lego_fields.first
      cond = { 'name' => lego_field.name, 'value' => 'test_value' }

      result = Itil::BusinessObject::ImLegoFieldsHelper.transform_cond_value(
        lego_field,
        cond,
        false
      )

      expect(result.key?(:lego_field_partially_completed)).to eq(false)
    end

    it 'sets lego_field_partially_completed to false when explicitly passed' do
      lego_field = business_object.lego_fields.first
      cond = { 'name' => lego_field.name, 'value' => 'test_value' }

      result = Itil::BusinessObject::ImLegoFieldsHelper.transform_cond_value(
        lego_field,
        cond,
        false,
        lego_field_partially_completed: false
      )

      expect(result[:lego_field_partially_completed]).to eq(false)
    end

    it 'returns condition and dependency_hash when dep_required is true' do
      lego_field = business_object.lego_fields.first
      cond = { 'name' => lego_field.name, 'value' => 'test_value' }

      result_cond, result_dependency = Itil::BusinessObject::ImLegoFieldsHelper.transform_cond_value(
        lego_field,
        cond,
        true,
        lego_field_partially_completed: true
      )

      expect(result_cond[:lego_field_partially_completed]).to eq(true)
      expect(result_dependency).to include(lego_field)
    end

    it 'handles empty options hash gracefully' do
      lego_field = business_object.lego_fields.first
      cond = { 'name' => lego_field.name, 'value' => 'test_value' }

      result = Itil::BusinessObject::ImLegoFieldsHelper.transform_cond_value(
        lego_field,
        cond,
        false
      )

      expect(result).to be_a(Hash)
      expect(result[:name_api_name]).to eq(lego_field.entity_api_name)
    end
  end

  private

  def model_for_api_name(name = Faker::Name.name)
    @category = Workspace.current.catalog_categories.last || create_service_category(nil, **{account_id: Account.current.id, workspace_id: Workspace.current.display_id})
    create_service_item(@category.id, { name: name, workspace_id: Workspace.current.display_id })
  end

  def mock_data
    Workspace.current.cache_configuration(:CatalogCategoryConfiguration, @category.api_name, @category.id)
    allow_any_instance_of(Catalog::Item).to receive(:category).and_return(@category)
    allow_any_instance_of(InstanceManagement::Modules::CatalogItemConfiguration).to receive(:operation_context).and_return(InstanceManagement::ConfigSet.operation_contexts[:clone_account])
  end

  def model_scoper
    Account.current.catalog_items.where(workspace_id: Workspace.current.display_id)
  end

  def successful_import_model
    new_model_data_from_source
  end

  def expected_keys
    %i[name description short_description cost cost_visibility quantity
       quantity_visibility delivery_time delivery_time_visibility visibility
       deleted icon_name group_visibility attachment_visibility package
       create_child configs item_type agent_group_visibility
       category_api_name document_api_name fields icon display_id br_limit shared_field_api_names]
  end

  def update_attribute_value
    [:name, Faker::Name.name]
  end

  def create_requester_group(account)
    requester_group = FactoryBot.build(:itil_requester_group, name: Faker::Lorem.characters(number: 30),
                                        description: Faker::Lorem.paragraph,
                                        account_id: account.id,
                                        filter_data: {match_type: "all", filters: [{"name" => "departments", "operator" => "includes_any", "value" => "4"}]})
    requester_group.save
    requester_group
  end

  def new_model_data_from_source
    previous_account = @account = Account.current
    @account = @source_account.make_current
    source_category = create_service_category(nil, account_id: @source_account.id, workspace_id: @source_workspace.display_id)
    item = create_item_will_all_configs(@source_account.id, {category_id: source_category.id, workspace_id: @source_workspace.display_id})
    @account = @target_account.make_current
    @target_workspace = Account.current.workspaces.first.make_current
    create_service_category(nil, name: source_category.name, workspace_id: @target_workspace.display_id)
    previous_account.make_current
    previous_account.id.eql?(@target_account.id) ? @target_workspace.make_current : @source_workspace.make_current
    item
  end

  def new_model_data_with_loaner_dependency
    ci_type = Account.current.ci_types.hardware
    product = Account.current.itil_products.last
    source_category = create_service_category(nil, account_id: Account.current.id, workspace_id: Workspace.current.display_id)
    item = create_item_will_all_configs(
      Account.current.id, {
        category_id: source_category.id,
        workspace_id: Workspace.current.display_id,
        ci_type_id: ci_type.id,
        product_id: product.id,
        visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft],
        item_type: Catalog::ItemConstants::ITEM_TYPE[:loaner]
      })
    item
  end

  def new_model_data_with_dependency
    group = create_group(Account.current)
    req_group = create_requester_group(Account.current)
    ci_type = Account.current.ci_types.computer
    product = Account.current.itil_products.last
    source_category = create_service_category(nil, **{account_id: Account.current.id, workspace_id: Workspace.current.display_id})
    item = create_item_will_all_configs(Account.current.id, {category_id: source_category.id, workspace_id: Workspace.current.display_id})
    item.agent_group_visibilities = {"group_id": [group.id]}
    item.requester_group_visibilities = {"group_id": [req_group.id]}
    item.agent_workspace_visibilities = {"group_id": [Workspace.current.display_id]}
    item.ci_type_id = ci_type.id
    item.product_id = product.id
    child_item = create_service_item(source_category.id)
    item.item_mappings_attributes = { child_item.id => {"additional_item_id": child_item.id, "mandatory": true} }
    item.create_child = true
    item.package = true
    item.save
    item
  end

  def model_with_same_name(source_name)
    expect { model_for_api_name(source_name) }.to raise_error(ActiveRecord::RecordInvalid)
  end

  def model_dependency_list
    %w(Catalog::Category Catalog::Item Itil::Product Group Itil::RequesterGroup Cmdb::CiType)
  end

  def max_name_length
    53
  end

  def create_business_object_with_lego_fields
    business_object = Account.current.business_objects.new({
      'title' => Faker::Name.name,
      'description' => Faker::Name.name,
      'id_field' => true
    })

    field_types = %i(text number)
    lego_entity = LegoEntityFaker.lego_entity(field_types)
    lego_fields = [
      lego_field_with_auto_complete,
      lego_field_with_relationship
    ]
    lego_entity.instance_variable_set('@fields', lego_entity.fields + lego_fields)
    lego_entity.save
    business_object.lego_entity_id = lego_entity.id
    business_object.save(validate: false)
    business_object.instance_variable_set('@lego_entity', lego_entity)
    business_object
  end

  def lego_field_with_auto_complete
    field = LegoEntityFaker.lego_entity_field(:auto_complete, {
      'source_id' => Itil::BusinessObject::BoConstants::LOOKUP_ID_BY_NAME[:custom_object],
      'field_type' => Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:auto_complete],
      'custom_object_id' => Faker::Number.number(digits: 2),
      'related_entity_id' => Faker::Number.number(digits: 5).to_i
    })
    # transform_co_lookup resolves by field name; avoid Faker collisions with base entity fields.
    field.name = "im_spec_lego_auto_complete_#{SecureRandom.hex(4)}"
    field.label = field.name
    field
  end

  def lego_field_with_relationship
    field = LegoEntityFaker.lego_entity_field(:relationship, {
      'source_id' => Itil::BusinessObject::BoConstants::LOOKUP_ID_BY_NAME[:custom_object],
      'field_type' => Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:auto_complete],
      'custom_object_id' => Faker::Number.number(digits: 2),
      'related_entity_id' => Faker::Number.number(digits: 5).to_i
    })
    field.name = "im_spec_lego_relationship_#{SecureRandom.hex(4)}"
    field.label = field.name
    field
  end

  def create_lego_field_with_type(field_type)
    field = case field_type
            when :relationship
              LegoEntityFaker.lego_entity_field(:relationship, {
                'source_id' => Itil::BusinessObject::BoConstants::LOOKUP_ID_BY_NAME[:custom_object],
                'field_type' => Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:auto_complete],
                'custom_object_id' => Faker::Number.number(digits: 2),
                'related_entity_id' => Faker::Number.number(digits: 5).to_i
              })
            when :section
              LegoEntityFaker.lego_entity_field(:section, {
                'field_type' => Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:section]
              })
            when :auto_complete
              LegoEntityFaker.lego_entity_field(:auto_complete, {
                'source_id' => Itil::BusinessObject::BoConstants::LOOKUP_ID_BY_NAME[:custom_object],
                'field_type' => Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:auto_complete],
                'custom_object_id' => Faker::Number.number(digits: 2),
                'related_entity_id' => Faker::Number.number(digits: 5).to_i
              })
    end
    # Avoid Faker::Lorem.word collisions with other fields on the same BO when tests resolve by name.
    field.name = "im_spec_lego_#{field_type}_#{SecureRandom.hex(4)}"
    field.label = field.name
    field
  end
end
