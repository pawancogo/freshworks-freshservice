# frozen_string_literal: true
require_relative('../../../spec_helper')
require Rails.root.join('components/service_catalog/spec/helpers/shared_fields_helper.rb')

RSpec.describe InstanceManagement::Modules::ServiceRequestBusinessRuleConfiguration, instance_management: true do
  include Catalog::ItemHelper
  include SharedFieldsHelper

  before(:each) do
    @account = @source_account
  end

  it_should_behave_like :ConfigurationActions, {module_name: 'ServiceRequestBusinessRuleConfiguration', _partial_status: false, _dependencies: false, global: false}

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  it "should return field_module_type" do
    module_handler = InstanceManagement::Modules::ServiceRequestBusinessRuleConfiguration.new
    module_transformer = ServiceRequestBusinessRuleTransformer.new
    item_field = Catalog::ItemFormField.new
    user_field = ContactField.new
    allow(module_handler).to receive(:fields_list).and_return([item_field])
    allow(module_transformer).to receive(:fields_list).and_return([item_field])
    allow_any_instance_of(Account).to receive(:contact_form).and_return(OpenStruct.new(contact_fields_from_cache: [user_field]))

    expect(module_handler.safe_send(:fields_based_on_type, :service_request).try(:first)).to be_eql(item_field)
    expect(module_handler.safe_send(:fields_based_on_type, :current_user).try(:first)).to be_eql(user_field)
    expect(module_handler.safe_send(:fields_based_on_type, :requester).try(:first)).to be_eql(user_field)
    expect(module_handler.safe_send(:fields_based_on_type, :requested_for).try(:first)).to be_eql(user_field)

    expect(module_handler.send(:field_module_type, :current_user)).to eq(:UserFieldConfiguration)
    expect(module_handler.send(:field_module_type, :requester)).to eq(:UserFieldConfiguration)
    expect(module_handler.send(:field_module_type, :requested_for)).to eq(:UserFieldConfiguration)
    expect(module_handler.send(:field_module_type)).to eq(:CatalogItemFormFieldConfiguration)

    expect(module_transformer.safe_send(:field_module_type, :current_user)).to be_eql(:UserFieldConfiguration)
    expect(module_transformer.safe_send(:field_module_type, :requester)).to be_eql(:UserFieldConfiguration)
    expect(module_transformer.safe_send(:field_module_type, :requested_for)).to be_eql(:UserFieldConfiguration)
    expect(module_transformer.safe_send(:field_module_type, :service_request)).to be_eql(:CatalogItemFormFieldConfiguration)

    expect(module_transformer.safe_send(:fields_based_on_type, :service_request).try(:first)).to be_eql(item_field)
    expect(module_transformer.safe_send(:fields_based_on_type, :current_user).try(:first)).to be_eql(user_field)
    expect(module_transformer.safe_send(:fields_based_on_type, :requester).try(:first)).to be_eql(user_field)
    expect(module_transformer.safe_send(:fields_based_on_type, :requested_for).try(:first)).to be_eql(user_field)
  end

  it 'should export import BR sr with bundle items' do
    category = Account.current.catalog_categories.last
    item = create_service_item_with_all_custom_fields(category.id)
    field = item.fields.detect { |field| field.field_type == 'nested_field' }
    field.safe_send(:populate_configuration)
    field_name = field.name
    rule_data = { "action_data": { 'action' => [{ 'name' => [field_name], 'values' => [{ 'display_id' => 1, 'nested_options' => [{ 'display_id' => 7, 'nested_options' => [{ 'display_id' => 10, 'nested_options' => nil }] }] }], 'property' => 'populate', 'nested_levels' => %w[sub_category item_category] }, {"name": ["bundleitem_#{item.id}"], "property": 'enable'}] },
                 "condition_data": {"all": [{"name": field_name, "value": "23", "operator": "is", "field_type": "nested_field", "evaluate_on": "service_request" }]}}
    business_rule = FactoryBot.build(:business_rule, rule_data: rule_data.to_json, flags: 1, rule_type: 1, module_type: ::BusinessRules::Constants::MODULE_TYPE[:service_request])
    business_rule.name = Faker::Name.name
    business_rule.item_id = item.id
    business_rule.workspace_id = Workspace.current.display_id
    business_rule.save(validate: false)
    output = described_class.new.export(business_rule)
    described_class.new.import(business_rule, business_rule.api_name, output)
    expect(output).to_not be_nil
  end

  it 'should transform BR sr with stale SR' do
    category = Account.current.catalog_categories.last
    item = create_multi_select_bundle_item(category.id)
    field_list = item.fields.collect(&:name)
    field_name = field_list.first
    rule_data = { "action_data": { 'action' => [{ 'name' => ['category'], 'values' => [{ 'display_id' => 1, 'nested_options' => [{ 'display_id' => 7, 'nested_options' => [{ 'display_id' => 10, 'nested_options' => nil }] }] }], 'property' => 'populate', 'nested_levels' => %w[sub_category item_category] }, {"name": ["bundleitem_#{item.id}"], "property": 'enable'}] },
                 "condition_data": {"all": [{"name": field_name, "value": "23", "operator": "is", "field_type": "custom_number", "evaluate_on": "service_request" }]}}
    business_rule = FactoryBot.build(:business_rule, rule_data: rule_data.to_json, flags: 1, rule_type: 1, module_type: ::BusinessRules::Constants::MODULE_TYPE[:service_request])
    business_rule.name = Faker::Name.name
    business_rule.item_id = item.id
    business_rule.workspace_id = Workspace.current.display_id
    business_rule.save(validate: false)
    item.destroy
    output = described_class.new.export(business_rule)
    described_class.new.import(business_rule, business_rule.api_name, output)
    expect(output).to_not be_nil
  end

  it 'should transform custom object ticket lookup source in condition' do
    test_instance = Object.new.extend(::InstanceManagement::BusinessRuleExportConcern)
    bo_api_name = Faker::Lorem.characters(number: 10)
    bo = Account.current.business_objects.new.tap do |business_object|
      business_object.lego_entity_id = Faker::Number.number(digits: 5).to_i
      business_object.title = Faker::Lorem.characters(number: 10)
      business_object.api_name = bo_api_name
      business_object.save!(validate: false)
    end
    original_bo_id = bo.id

    condition = {name: 'hello_9999999', value: ['1'], getter: 'lookup_field', operator: 'includes',
      field_type: 'custom_multi_lookup', data_source: "bo_#{original_bo_id}", evaluate_on: 'service_request'}
    allow(test_instance).to receive(:construct_dependency).and_return(bo_api_name)
    test_instance.safe_send(:transform_custom_object_data_source_in_condition, condition)
    expect(condition[:bo_api_name]).to be_eql(bo_api_name)

    condition = {name: 'hello_9999999', value: ['1'], getter: 'lookup_field', operator: 'includes',
      field_type: 'custom_multi_lookup', data_source: "bo_#{original_bo_id}", evaluate_on: 'service_request'}
    allow(test_instance).to receive(:construct_dependency).and_return(nil)
    test_instance.safe_send(:transform_custom_object_data_source_in_condition, condition)
    expect(condition).to be_eql(condition)

    condition = {name: 'hello_9999999', value: ['1'], getter: 'lookup_field', operator: 'includes',
      field_type: 'custom_multi_lookup', data_source: "bo_8888888", evaluate_on: 'service_request'}
    test_instance.safe_send(:transform_custom_object_data_source_in_condition, condition)
    expect(condition).to be_eql(condition)

    condition = {name: 'hello_9999999', operator: 'is', field_type: 'custom_text', evaluate_on: 'ticket', value: '1'}
    test_instance.safe_send(:transform_custom_object_data_source_in_condition, condition)
    expect(condition).to be_eql(condition)
  ensure
    bo.try(:delete)
  end

  it 'should resolve custom object ticket lookup source in conditions' do
    test_instance = Object.new.extend(InstanceManagement::Modules::Concerns::BusinessRuleImportConcern)
    bo_api_name = Faker::Lorem.characters(number: 10)
    original_bo_id = 9999999
    resolved_bo_id = 8888888

    condition = {name: 'hello_9999999', value: ['1'], getter: 'lookup_field', operator: 'includes',
      field_type: 'custom_multi_lookup', data_source: "bo_#{original_bo_id}", evaluate_on: 'service_request', bo_api_name: bo_api_name}
    allow(test_instance).to receive(:resolve).with(:BusinessObjectConfiguration, bo_api_name).and_return(resolved_bo_id)
    test_instance.safe_send(:resolve_custom_object_data_source_in_condition, condition)
    expect(condition[:data_source]).to be_eql("bo_#{resolved_bo_id}")
    expect(condition[:bo_api_name]).to be_nil

    condition = {name: 'hello_9999999', value: ['1'], getter: 'lookup_field', operator: 'includes',
      field_type: 'custom_multi_lookup', data_source: "bo_#{original_bo_id}", evaluate_on: 'service_request', bo_api_name: bo_api_name}
    allow(test_instance).to receive(:resolve).with(:BusinessObjectConfiguration, bo_api_name).and_return(nil)
    test_instance.safe_send(:resolve_custom_object_data_source_in_condition, condition)
    expect(condition[:data_source]).to be_eql("bo_#{original_bo_id}")
    expect(condition[:bo_api_name]).to be_nil

    condition = {name: 'hello_9999999', operator: 'is', field_type: 'custom_text', evaluate_on: 'ticket', value: '1'}
    test_instance.safe_send(:resolve_custom_object_data_source_in_condition, condition)
    expect(condition).to be_eql(condition)
  end

  it 'should transform custom object ticket lookup source in actions' do
    test_instance = Object.new.extend(::InstanceManagement::BusinessRuleExportConcern)
    bo_api_name = Faker::Lorem.characters(number: 10)
    bo = Account.current.business_objects.new.tap do |business_object|
      business_object.lego_entity_id = Faker::Number.number(digits: 5).to_i
      business_object.title = Faker::Lorem.characters(number: 10)
      business_object.api_name = bo_api_name
      business_object.save!(validate: false)
    end
    original_bo_id = bo.id

    action = {name: ['msf_hello_9999999'], values: [1], property: 'populate', data_source: "bo_#{original_bo_id}"}
    allow(test_instance).to receive(:construct_dependency).and_return(bo_api_name)
    test_instance.safe_send(:transform_custom_object_data_source_in_action, action)
    expect(action[:bo_api_name]).to be_eql(bo_api_name)

    action = {name: ['msf_hello_9999999'], values: [1], property: 'populate', data_source: "bo_#{original_bo_id}"}
    allow(test_instance).to receive(:construct_dependency).and_return(nil)
    test_instance.safe_send(:transform_custom_object_data_source_in_action, action)
    expect(action).to be_eql(action)

    action = {name: %w(add_service_item edit_service_item add_child_ticket), property: 'show'}
    test_instance.safe_send(:transform_custom_object_data_source_in_action, action)
    expect(action).to be_eql(action)
  ensure
    bo.try(:delete)
  end

  it 'should resolve custom object ticket lookup source in actions' do
    test_instance = Object.new.extend(InstanceManagement::Modules::Concerns::BusinessRuleImportConcern)
    bo_api_name = Faker::Lorem.characters(number: 10)
    original_bo_id = 9999999
    resolved_bo_id = 8888888

    action = {name: ['msf_hello_9999999'], values: [1], property: 'populate', data_source: "bo_#{original_bo_id}", bo_api_name: bo_api_name}
    allow(test_instance).to receive(:resolve).with(:BusinessObjectConfiguration, bo_api_name).and_return(resolved_bo_id)
    test_instance.safe_send(:resolve_custom_object_data_source_in_action, action)
    expect(action[:data_source]).to be_eql("bo_#{resolved_bo_id}")
    expect(action[:bo_api_name]).to be_nil

    action = {name: ['msf_hello_9999999'], values: [1], property: 'populate', data_source: "bo_#{original_bo_id}", bo_api_name: bo_api_name}
    allow(test_instance).to receive(:resolve).with(:BusinessObjectConfiguration, bo_api_name).and_return(nil)
    test_instance.safe_send(:resolve_custom_object_data_source_in_action, action)
    expect(action[:data_source]).to be_eql("bo_#{original_bo_id}")
    expect(action[:bo_api_name]).to be_nil

    action = {name: %w(add_service_item edit_service_item add_child_ticket), property: 'show'}
    test_instance.safe_send(:resolve_custom_object_data_source_in_action, action)
    expect(action).to be_eql(action)
  end

  context 'Business Rules with RTE, Attachment and Formula Fields' do
    it 'should export and import business rule with RTE field in actions' do
      category = Account.current.catalog_categories.last || create_service_category(nil, account_id: @source_account.id)
      item = create_service_item(category.id)

      item.create_field(
        type: 1028,
        label: "RTE #{Faker::Name.name}",
        required: false,
        field_options: construct_create_field_params(field_type: :custom_rich_text)[:field_options]
      )
      item.reload

      rte_field_after_reload = item.fields.find { |field| field.field_type == 'custom_rich_text' }
      rte_field_after_reload.safe_send(:populate_configuration)
      field_name = rte_field_after_reload.name

      rule_data = {
        "action_data": { 'action' => [{ 'name' => [field_name], 'values' => ['<p>Auto content</p>'], 'property' => 'set' }] },
        "condition_data": {
          "all": [{
                    "name": "status",
                    "value": "2",
                    "operator": "is",
                    "field_type": "default",
                    "evaluate_on": "service_request"
                  }]
        }
      }

      business_rule = FactoryBot.build(:business_rule,
                                       rule_data: rule_data.to_json,
                                       flags: 1,
                                       rule_type: 1,
                                       module_type: ::BusinessRules::Constants::MODULE_TYPE[:service_request]
      )
      business_rule.name = Faker::Name.name
      business_rule.item_id = item.id
      business_rule.workspace_id = Workspace.current.display_id
      business_rule.save(validate: false)

      output = described_class.new.export(business_rule)
      expect(output).not_to be_nil
      expect(output[:rule_data][:action_data][:action].first[:name].first).to be_present

      described_class.new.import(business_rule, business_rule.api_name, output)
    end

    it 'should export and import business rule with Attachment field in conditions' do
      category = Account.current.catalog_categories.last || create_service_category(nil, account_id: @source_account.id)
      item = create_service_item(category.id)

      item.create_field(
        type: 1014,
        label: "Attachment #{Faker::Name.name}",
        required: false,
        field_options: construct_create_field_params(field_type: :custom_attachment)[:field_options]
      )
      item.reload

      attachment_field_after_reload = item.fields.find { |field| field.field_type == 'custom_attachment' }
      attachment_field_after_reload.safe_send(:populate_configuration)
      field_name = attachment_field_after_reload.name

      rule_data = {
        "action_data": { 'action' => [{ 'name' => ['priority'], 'values' => ['3'], 'property' => 'set' }] },
        "condition_data": {
          "all": [{
                    "name": field_name,
                    "operator": "is_not_empty",
                    "field_type": "no_value",
                    "evaluate_on": "service_request"
                  }]
        }
      }

      business_rule = FactoryBot.build(:business_rule,
                                       rule_data: rule_data.to_json,
                                       flags: 1,
                                       rule_type: 1,
                                       module_type: ::BusinessRules::Constants::MODULE_TYPE[:service_request]
      )
      business_rule.name = Faker::Name.name
      business_rule.item_id = item.id
      business_rule.workspace_id = Workspace.current.display_id
      business_rule.save(validate: false)

      output = described_class.new.export(business_rule)
      expect(output).not_to be_nil
      conditional_data = output[:rule_data][:condition_data]
      expect(conditional_data[:all].first[:name]).to be_present

      described_class.new.import(business_rule, business_rule.api_name, output)
    end

    it 'should export and import business rule with Formula field in conditions' do
      category = Account.current.catalog_categories.last || create_service_category(nil, account_id: @source_account.id)
      item = create_service_item(category.id)

      item.create_field(
        type: 1001,
        label: "Formula #{Faker::Name.name}",
        required: false,
        field_options: construct_create_field_params(field_type: :custom_text)[:field_options].merge(
          'formula' => 'true',
          'expr' => "concat('Result: ', {{requester.name}})"
        )
      )
      item.reload

      formula_field_after_reload = item.fields.find { |field| field.field_type == 'custom_text' }
      formula_field_after_reload.safe_send(:populate_configuration)
      field_name = formula_field_after_reload.name

      rule_data = {
        "action_data": { 'action' => [{ 'name' => ['group_id'], 'values' => ['1'], 'property' => 'set' }] },
        "condition_data": {
          "all": [{
                    "name": field_name,
                    "value": "Result:",
                    "operator": "contains",
                    "field_type": "custom_text",
                    "evaluate_on": "service_request"
                  }]
        }
      }

      business_rule = FactoryBot.build(:business_rule,
                                       rule_data: rule_data.to_json,
                                       flags: 1,
                                       rule_type: 1,
                                       module_type: ::BusinessRules::Constants::MODULE_TYPE[:service_request]
      )
      business_rule.name = Faker::Name.name
      business_rule.item_id = item.id
      business_rule.workspace_id = Workspace.current.display_id
      business_rule.save(validate: false)

      output = described_class.new.export(business_rule)
      expect(output).not_to be_nil
      expect(output[:rule_data][:condition_data]).not_to be_nil

      described_class.new.import(business_rule, business_rule.api_name, output)
    end

    it 'should export and import business rule with actions on RTE and Attachment fields' do
      category = Account.current.catalog_categories.last || create_service_category(nil, account_id: @source_account.id)
      item = create_service_item(category.id)

      item.create_field(
        type: 1028,
        label: "RTE Action #{Faker::Name.name}",
        required: false,
        field_options: construct_create_field_params(field_type: :custom_rich_text)[:field_options]
      )
      item.create_field(
        type: 1014,
        label: "Attachment Action #{Faker::Name.name}",
        required: false,
        field_options: construct_create_field_params(field_type: :custom_attachment)[:field_options]
      )
      item.reload

      rte_field_after_reload = item.fields.find { |field| field.field_type == 'custom_rich_text' }
      attachment_field_after_reload = item.fields.find { |field| field.field_type == 'custom_attachment' }
      rte_field_after_reload.safe_send(:populate_configuration)
      attachment_field_after_reload.safe_send(:populate_configuration)

      rule_data = {
        "action_data": {
          'action' => [
            { 'name' => [rte_field_after_reload.name], 'values' => ['<p>Auto-filled content</p>'], 'property' => 'set' },
            { 'name' => [attachment_field_after_reload.name], 'property' => 'show' }
          ]
        },
        "condition_data": {
          "all": [{
                    "name": 'status',
                    "value": "2",
                    "operator": "is",
                    "field_type": "default",
                    "evaluate_on": "service_request"
                  }]
        }
      }

      business_rule = FactoryBot.build(:business_rule,
                                       rule_data: rule_data.to_json,
                                       flags: 1,
                                       rule_type: 1,
                                       module_type: ::BusinessRules::Constants::MODULE_TYPE[:service_request]
      )
      business_rule.name = Faker::Name.name
      business_rule.item_id = item.id
      business_rule.workspace_id = Workspace.current.display_id
      business_rule.save(validate: false)

      output = described_class.new.export(business_rule)
      expect(output).not_to be_nil
      expect(output[:rule_data][:action_data][:action].count).to eq(2)

      described_class.new.import(business_rule, business_rule.api_name, output)
    end

    it 'should handle business rules with RTE in actions and Attachment, Formula in conditions' do
      category = Account.current.catalog_categories.last || create_service_category(nil, account_id: @source_account.id)
      item = create_service_item(category.id)

      item.create_field(
        type: 1028,
        label: "Multi RTE #{Faker::Name.name}",
        required: false,
        field_options: construct_create_field_params(field_type: :custom_rich_text)[:field_options]
      )
      item.create_field(
        type: 1014,
        label: "Multi Attachment #{Faker::Name.name}",
        required: false,
        field_options: construct_create_field_params(field_type: :custom_attachment)[:field_options]
      )
      item.create_field(
        type: 1001,
        label: "Multi Formula #{Faker::Name.name}",
        required: false,
        field_options: construct_create_field_params(field_type: :custom_text)[:field_options].merge(
          'formula' => 'true',
          'expr' => "concat('Result: ', {{requester.name}})"
        )
      )
      item.reload

      rte_field_after_reload = item.fields.find { |field| field.field_type == 'custom_rich_text' }
      attachment_field_after_reload = item.fields.find { |field| field.field_type == 'custom_attachment' }
      formula_field_after_reload = item.fields.find { |field| field.field_type == 'custom_text' }

      rte_field_after_reload.safe_send(:populate_configuration)
      attachment_field_after_reload.safe_send(:populate_configuration)
      formula_field_after_reload.safe_send(:populate_configuration)

      rule_data = {
        "action_data": {
          'action' => [
            { 'name' => [rte_field_after_reload.name], 'values' => ['<p>Auto content</p>'], 'property' => 'set' },
            { 'name' => ['status'], 'values' => ['3'], 'property' => 'set' }
          ]
        },
        "condition_data": {
          "all": [
            {
              "name": attachment_field_after_reload.name,
              "operator": "is_not_empty",
              "field_type": "no_value",
              "evaluate_on": "service_request"
            },
            {
              "name": formula_field_after_reload.name,
              "value": "test",
              "operator": "is",
              "field_type": "custom_text",
              "evaluate_on": "service_request"
            }
          ]
        }
      }

      business_rule = FactoryBot.build(:business_rule,
                                       rule_data: rule_data.to_json,
                                       flags: 1,
                                       rule_type: 1,
                                       module_type: ::BusinessRules::Constants::MODULE_TYPE[:service_request]
      )
      business_rule.name = Faker::Name.name
      business_rule.item_id = item.id
      business_rule.workspace_id = Workspace.current.display_id
      business_rule.save(validate: false)

      output = described_class.new.export(business_rule)
      expect(output).not_to be_nil
      expect(output[:rule_data][:condition_data][:all].count).to eq(2)
      expect(output[:rule_data][:action_data][:action].count).to eq(2)

      described_class.new.import(business_rule, business_rule.api_name, output)
    end

    it 'should preserve RTE field placeholder values in business rule actions' do
      category = Account.current.catalog_categories.last || create_service_category(nil, account_id: @source_account.id)
      item = create_service_item(category.id)

      item.create_field(
        type: 1028,
        label: "Placeholder RTE #{Faker::Name.name}",
        required: false,
        field_options: construct_create_field_params(field_type: :custom_rich_text)[:field_options].merge(
          'prepopulation_value' => '{{requester.email}}'
        )
      )
      item.reload

      rte_field_after_reload = item.fields.find { |field| field.field_type == 'custom_rich_text' }
      rte_field_after_reload.safe_send(:populate_configuration)

      rule_data = {
        "action_data": {
          'action' => [
            { 'name' => [rte_field_after_reload.name], 'values' => ['<p>{{requester.email}}</p>'], 'property' => 'set' },
            { 'name' => ['status'], 'values' => ['2'], 'property' => 'set' }
          ]
        },
        "condition_data": {
          "all": [{
                    "name": 'priority',
                    "value": "1",
                    "operator": "is",
                    "field_type": "default",
                    "evaluate_on": "service_request"
                  }]
        }
      }

      business_rule = FactoryBot.build(:business_rule,
                                       rule_data: rule_data.to_json,
                                       flags: 1,
                                       rule_type: 1,
                                       module_type: ::BusinessRules::Constants::MODULE_TYPE[:service_request]
      )
      business_rule.name = Faker::Name.name
      business_rule.item_id = item.id
      business_rule.workspace_id = Workspace.current.display_id
      business_rule.save(validate: false)

      output = described_class.new.export(business_rule)
      rte_action = output[:rule_data][:action_data][:action].find { |a| a[:values]&.first&.include?('{{requester.email}}') }
      expect(rte_action).to be_present
      expect(rte_action[:values].first).to include('{{requester.email}}')

      described_class.new.import(business_rule, business_rule.api_name, output)
    end

    it 'should export and import business rule with Formula field in actions' do
      category = Account.current.catalog_categories.last || create_service_category(nil, account_id: @source_account.id)
      item = create_service_item(category.id)

      item.create_field(
        type: 1001,
        label: "Formula Action #{Faker::Name.name}",
        required: false,
        field_options: construct_create_field_params(field_type: :custom_text)[:field_options].merge(
          'formula' => 'true',
          'expr' => "concat('Result: ', {{requester.name}})"
        )
      )
      item.reload

      formula_field_after_reload = item.fields.find { |field| field.field_type == 'custom_text' }
      formula_field_after_reload.safe_send(:populate_configuration)
      field_name = formula_field_after_reload.name

      rule_data = {
        "action_data": {
          'action' => [
            { 'name' => [field_name], 'property' => 'show' },
            { 'name' => ['group_id'], 'values' => ['1'], 'property' => 'set' }
          ]
        },
        "condition_data": {
          "all": [{
                    "name": 'status',
                    "value": "2",
                    "operator": "is",
                    "field_type": "default",
                    "evaluate_on": "service_request"
                  }]
        }
      }

      business_rule = FactoryBot.build(:business_rule,
                                       rule_data: rule_data.to_json,
                                       flags: 1,
                                       rule_type: 1,
                                       module_type: ::BusinessRules::Constants::MODULE_TYPE[:service_request]
      )
      business_rule.name = Faker::Name.name
      business_rule.item_id = item.id
      business_rule.workspace_id = Workspace.current.display_id
      business_rule.save(validate: false)

      output = described_class.new.export(business_rule)
      expect(output).not_to be_nil
      expect(output[:rule_data][:action_data][:action].count).to eq(2)

      described_class.new.import(business_rule, business_rule.api_name, output)
    end
  end

  private

  def successful_import_model
    create_new_sr_br(@source_workspace.display_id)
  end

  def expected_keys
    %i[name description module_type user_type form_type version rule_type state flags rule_data item_id position]
  end

  def update_attribute_value
    [:description, Faker::Name.name]
  end

  def new_model_data_from_source
    create_new_sr_br(@source_workspace.display_id)
  end

  def create_new_sr_br(workspace_id, name = nil)
    previous_account = @account = Account.current
    category = @source_workspace.catalog_categories.last || create_service_category(nil, **{account_id: Account.current.id, workspace_id: workspace_id })
    item = create_service_item_with_custom_fields(category.id, {label_value: [:number, :decimal, :checkbox], workspace_id: workspace_id})
    @source_workspace.cache_configuration(:CatalogItemConfiguration, item.api_name, item.id)
    field_list = item.fields.collect(&:name)
    field_name = field_list.first
    rule_data = {"action_data": {"action": [{"name": ["attachment_ids"], "property": 'enable'}]},
                 "condition_data": {"all": [{"name": field_name, "value": "23", "operator": "is", "field_type": "custom_number", "evaluate_on": "service_request" }]}}
    business_rule = FactoryBot.build(:business_rule, rule_data: rule_data.to_json, flags: 1, rule_type: 1, module_type: ::BusinessRules::Constants::MODULE_TYPE[:service_request])
    business_rule.name = name || Faker::Name.name
    business_rule.item_id = item.id
    business_rule.workspace_id = workspace_id
    business_rule.save(validate: false)
    @target_account.make_current
    @target_workspace = Account.current.workspaces.first.make_current
    target_cat = Account.current.catalog_categories.find_by(api_name: category.api_name) || create_service_category(nil, **{ name: category.name, workspace_id: @target_workspace.display_id, account_id: @target_account.id })
    create_service_item_with_custom_fields(target_cat.id, { name: item.name, label_value: [:number, :decimal, :checkbox], workspace_id: @target_workspace.display_id })
    business_rule
  ensure
    previous_account.make_current
    previous_account.id.eql?(@target_account.id) ? @target_workspace.make_current : @source_workspace.make_current
  end

  def create_department
    dep = FactoryBot.build(:itil_department, account_id: Account.current.id)
    dep.api_name = dep.name
    dep.save(validate: false)
    dep
  end

  def new_model_data_with_dependency
    dep = create_department
    group = create_group(Account.current)
    category = create_service_category(nil, **{ account_id: Account.current.id, workspace_id: Workspace.current.display_id })
    item = create_service_item_with_custom_fields(category.id, { label_value: [:number, :decimal, :checkbox], workspace_id: Workspace.current.display_id })
    Workspace.current.cache_configuration(:CatalogItemConfiguration, item.api_name, item.id)
    field_list = item.fields.collect(&:name)
    field_name = field_list.first
    rule_data = {"action_data": {"action": [{"name": ["attachment_ids"], "property": 'enable'}]},
                 "condition_data": {"all": [{"name": field_name, "value": "23", "operator": "is", "field_type": "custom_number", "evaluate_on": "service_request" },
                  {"name": 'department_id', "value": dep.id, "operator": "is", "evaluate_on": "service_request"},
                  {"name": 'group_id', "value": group.id, "operator": "is", "evaluate_on": "service_request"}]}}
    business_rule = FactoryBot.build(:business_rule, rule_data: rule_data.to_json, flags: 1, rule_type: 1, module_type: ::BusinessRules::Constants::MODULE_TYPE[:service_request])
    business_rule.name = Faker::Name.name
    business_rule.item_id = item.id
    business_rule.save(validate: false)
    business_rule.workspace_id = Workspace.current.display_id
    business_rule.save
    business_rule
  end

  def model_dependency_list
    %w(Group Itil::Department Catalog::Item Catalog::ItemFormField)
  end

  def model_for_api_name(name = nil)
    create_new_sr_br(Workspace.current.display_id, name)
  end

  def model_scoper
    BusinessRule.where(module_type: BusinessRules::Constants::MODULE_TYPE[:service_request], workspace_id: Workspace.current.display_id)
  end
end
