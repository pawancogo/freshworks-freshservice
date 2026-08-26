# frozen_string_literal: true
require 'spec_helper'

RSpec.describe BusinessRules::ModelHelper do
  include TicketHelper
  include Catalog::ItemHelper
  include BusinessRules::Constants
  include WorkspaceHelper
  include ContactFieldsHelper
  include RolesHelper
  include BusinessRulesHelper

  let(:mock_executor_instance) { Object.new.extend(BusinessRules::ModelHelper) }

  before { @agent.make_current }
  before_all { BusinessRule.delete_all }

  context ':fetch_rules' do
    it 'should virtualize rules with reversal' do
      # Arrange
      rule1_data = {'action_data': {'action': [{'name': %W(status), 'property': 'hide'}]}, 'condition_data': {'any': [{'name': 'priority', 'value': '1', 'operator': 'is', 'evaluate_on': 'ticket'}]}}
      rule2_data = {'action_data': {'action': [{'name': %W(status category), 'property': 'hide'}]}, 'condition_data': {'any': [{'name': 'priority', 'value': '2', 'operator': 'is', 'evaluate_on': 'ticket'}]}}

      business_rule1 = FactoryBot.build(:business_rule, name: Faker::Lorem.sentence(word_count: 3), rule_data: rule1_data, flags: 0)
      business_rule2 = FactoryBot.build(:business_rule, name: Faker::Lorem.sentence(word_count: 3), rule_data: rule2_data, flags: 1)

      business_rule1.save(validate: false)
      business_rule2.save(validate: false)

      # Act
      filter = {form_type: :edit_form, user_type: :agent, module_type: :ticket, rule_type: :client_side}
      rules = mock_executor_instance.fetch_rules(filter)

      # Assert
      expect(rules.length).to eq(3)

      # Cleanup
      business_rule1.destroy
      business_rule2.destroy
    end

    it 'should not get satisfied key in the condition' do
      admin_role1 = create_role({ name: 'Admin role 1', role_type: Role::ROLE_TYPES[:admin], privilege_list: [:manage_restricted_field_group_placeholders] })
      admin_role2 = create_role({ name: 'Admin role 2', role_type: Role::ROLE_TYPES[:admin] })
      default_admin_role = @account.roles.find_by(name: 'Account Admin')
      it_supervisor_role = @account.roles.find_by(name: 'IT Supervisor')
      primary_ws = Workspace.primary_workspace.make_current
      ws_info = {
        workspace_info: [
          { workspace_id: primary_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: admin_role1.id }, { role_id: default_admin_role.id }, { role_id: it_supervisor_role.id }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      agent.make_current
      field_group = create_user_field_group(UserFieldGroup::visibilities[:specific_admins], admin_role1, admin_role2)
      text_field = create_contact_field(cf_params({ field_type: 'custom_text', label: 'test field', user_field_group_id: field_group.id }))
      agent.flexifield.set_ff_value_by_column(text_field.column_name, 'test')
      agent.flexifield.save!
      rule1_data = {'action_data': {'action': [{'name': %W(status), 'property': 'hide'}]}, 'condition_data': {'all': [{ 'name': 'priority', 'value': '1', 'operator': 'is', 'evaluate_on': 'ticket' }, {'name': text_field.name, 'value': 'test', 'operator': 'is', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'value': 'test', 'operator': 'is_not', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'value': 'test', 'operator': 'contains', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'value': 'test', 'operator': 'does_not_contain', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'value': 't', 'operator': 'starts_with', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'value': 't', 'operator': 'ends_with', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'operator': 'is_empty', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'operator': 'is_not_empty', 'evaluate_on': 'current_user' }]}}

      business_rule1 = FactoryBot.build(:business_rule, name: Faker::Lorem.sentence(word_count: 3), rule_data: rule1_data, flags: 0)
      business_rule1.save(validate: false)

      filter = {form_type: :edit_form, user_type: :agent, module_type: :ticket, rule_type: :client_side}
      rules = mock_executor_instance.fetch_rules(filter)
      expect(rules.first[:condition]['all'].last.key?(:satisfied)).to eq(false)
    ensure
      business_rule1.destroy
    end

    it 'should not get satisfied key in the condition if contact_field deleted' do
      admin_role1 = create_role({ name: 'Admin role 1', role_type: Role::ROLE_TYPES[:admin], privilege_list: [:manage_restricted_field_group_placeholders] })
      admin_role2 = create_role({ name: 'Admin role 2', role_type: Role::ROLE_TYPES[:admin] })
      default_admin_role = @account.roles.find_by(name: 'Account Admin')
      it_supervisor_role = @account.roles.find_by(name: 'IT Supervisor')
      primary_ws = Workspace.primary_workspace.make_current
      ws_info = {
        workspace_info: [
          { workspace_id: primary_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: admin_role1.id }, { role_id: default_admin_role.id }, { role_id: it_supervisor_role.id }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      agent.make_current
      field_group = create_user_field_group(UserFieldGroup::visibilities[:specific_admins], admin_role1, admin_role2)
      text_field = create_contact_field(cf_params({ field_type: 'custom_text', label: 'test field', user_field_group_id: field_group.id }))
      agent.flexifield.set_ff_value_by_column(text_field.column_name, 'test')
      agent.flexifield.save!
      rule1_data = {'action_data': {'action': [{'name': %W(status), 'property': 'hide'}]}, 'condition_data': {'all': [{ 'name': 'priority', 'value': '1', 'operator': 'is', 'evaluate_on': 'ticket' }, {'name': text_field.name, 'value': 'test', 'operator': 'is', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'value': 'test', 'operator': 'is_not', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'value': 'test', 'operator': 'contains', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'value': 'test', 'operator': 'does_not_contain', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'value': 't', 'operator': 'starts_with', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'value': 't', 'operator': 'ends_with', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'operator': 'is_empty', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'operator': 'is_not_empty', 'evaluate_on': 'current_user' }]}}

      business_rule1 = FactoryBot.build(:business_rule, name: Faker::Lorem.sentence(word_count: 3), rule_data: rule1_data, flags: 0)
      business_rule1.save(validate: false)
      text_field.destroy
      filter = {form_type: :edit_form, user_type: :agent, module_type: :ticket, rule_type: :client_side}
      rules = mock_executor_instance.fetch_rules(filter)
      expect(rules.first[:condition]['all'].last.key?(:satisfied)).to eq(false)
    ensure
      business_rule1.destroy
    end

    it 'should get satisfied key in the condition without field value' do
      admin_role1 = create_role({ name: 'Admin role 1', role_type: Role::ROLE_TYPES[:admin] })
      admin_role2 = create_role({ name: 'Admin role 2', role_type: Role::ROLE_TYPES[:admin] })
      default_admin_role = @account.roles.find_by(name: 'Account Admin')
      it_supervisor_role = @account.roles.find_by(name: 'IT Supervisor')
      primary_ws = Workspace.primary_workspace.make_current
      ws_info = {
        workspace_info: [
          { workspace_id: primary_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: admin_role1.id }, { role_id: default_admin_role.id }, { role_id: it_supervisor_role.id }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      agent.make_current
      field_group = create_user_field_group(UserFieldGroup::visibilities[:specific_admins], admin_role1, admin_role2)
      text_field = create_contact_field(cf_params({ field_type: 'custom_text', label: 'test field', user_field_group_id: field_group.id }))
      rule1_data = {'action_data': {'action': [{'name': %W(status), 'property': 'hide'}]}, 'condition_data': {'all': [{ 'name': 'priority', 'value': '1', 'operator': 'is', 'evaluate_on': 'ticket' }, {'name': text_field.name, 'value': 'test', 'evaluate_on': 'current_user'}]}}

      business_rule1 = FactoryBot.build(:business_rule, name: Faker::Lorem.sentence(word_count: 3), rule_data: rule1_data, flags: 0)
      business_rule1.save(validate: false)

      filter = {form_type: :edit_form, user_type: :agent, module_type: :ticket, rule_type: :client_side}
      rules = mock_executor_instance.fetch_rules(filter)
      expect(rules.first[:condition]['all'].last.key?(:satisfied)).to eq(true)
    ensure
      business_rule1.destroy
    end

    it 'should get satisfied key in the condition' do
      admin_role1 = create_role({ name: 'Admin role 1', role_type: Role::ROLE_TYPES[:admin] })
      admin_role2 = create_role({ name: 'Admin role 2', role_type: Role::ROLE_TYPES[:admin] })
      default_admin_role = @account.roles.find_by(name: 'Account Admin')
      it_supervisor_role = @account.roles.find_by(name: 'IT Supervisor')
      primary_ws = Workspace.primary_workspace.make_current
      ws_info = {
        workspace_info: [
          { workspace_id: primary_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: admin_role1.id }, { role_id: default_admin_role.id }, { role_id: it_supervisor_role.id }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      agent.make_current
      field_group = create_user_field_group(UserFieldGroup::visibilities[:specific_admins], admin_role1, admin_role2)
      text_field = create_contact_field(cf_params({ field_type: 'custom_text', label: 'test field', user_field_group_id: field_group.id }))
      agent.flexifield.set_ff_value_by_column(text_field.column_name, 'test')
      agent.flexifield.save!
      rule1_data = {'action_data': {'action': [{'name': %W(status), 'property': 'hide'}]}, 'condition_data': {'all': [{'name': 'priority', 'value': '1', 'operator': 'is', 'evaluate_on': 'ticket'}, {'name': text_field.name, 'value': 'test', 'operator': 'is', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'value': 'test', 'operator': 'is_not', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'value': 'test', 'operator': 'contains', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'value': 'test', 'operator': 'does_not_contain', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'value': 't', 'operator': 'starts_with', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'value': 't', 'operator': 'ends_with', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'operator': 'is_empty', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'operator': 'is_not_empty', 'evaluate_on': 'current_user'}]}}

      business_rule1 = FactoryBot.build(:business_rule, name: Faker::Lorem.sentence(word_count: 3), rule_data: rule1_data, flags: 0)
      business_rule1.save(validate: false)

      filter = {form_type: :edit_form, user_type: :agent, module_type: :ticket, rule_type: :client_side}
      rules = mock_executor_instance.fetch_rules(filter)
      expect(rules.first[:condition]['all'].last.key?(:satisfied)).to eq(true)
    ensure
      business_rule1.destroy
    end

    it 'should not get satisfied key in the condition without current user' do
      allow(User).to receive(:current).and_return(nil)
      admin_role1 = create_role({ name: 'Admin role 1', role_type: Role::ROLE_TYPES[:admin] })
      admin_role2 = create_role({ name: 'Admin role 2', role_type: Role::ROLE_TYPES[:admin] })
      default_admin_role = @account.roles.find_by(name: 'Account Admin')
      it_supervisor_role = @account.roles.find_by(name: 'IT Supervisor')
      primary_ws = Workspace.primary_workspace.make_current
      ws_info = {
        workspace_info: [
          { workspace_id: primary_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: admin_role1.id }, { role_id: default_admin_role.id }, { role_id: it_supervisor_role.id }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      agent.make_current
      field_group = create_user_field_group(UserFieldGroup::visibilities[:specific_admins], admin_role1, admin_role2)
      text_field = create_contact_field(cf_params({ field_type: 'custom_text', label: 'test field', user_field_group_id: field_group.id }))
      agent.flexifield.set_ff_value_by_column(text_field.column_name, 'test')
      agent.flexifield.save!
      rule1_data = {'action_data': {'action': [{'name': %W(status), 'property': 'hide'}]}, 'condition_data': {'all': [{'name': 'priority', 'value': '1', 'operator': 'is', 'evaluate_on': 'ticket'}, {'name': text_field.name, 'value': 'test', 'operator': 'is', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'value': 'test', 'operator': 'is_not', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'value': 'test', 'operator': 'contains', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'value': 'test', 'operator': 'does_not_contain', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'value': 't', 'operator': 'starts_with', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'value': 't', 'operator': 'ends_with', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'operator': 'is_empty', 'evaluate_on': 'current_user'}, {'name': text_field.name, 'operator': 'is_not_empty', 'evaluate_on': 'current_user'}]}}

      business_rule1 = FactoryBot.build(:business_rule, name: Faker::Lorem.sentence(word_count: 3), rule_data: rule1_data, flags: 0)
      business_rule1.save(validate: false)

      filter = {form_type: :edit_form, user_type: :agent, module_type: :ticket, rule_type: :client_side}
      rules = mock_executor_instance.fetch_rules(filter)
      expect(rules.first[:condition]['all'].last.key?(:satisfied)).to eq(false)
    ensure
      business_rule1.destroy
    end

    it 'should convert field name based for agent page' do
      @agent.make_current
      allow_any_instance_of(described_class).to receive(:current_user).and_return(@agent)
      rule_data = {'action_data': {'action': [{'name': %W(drop_#{Account.current.id}, cat_#{Account.current.id}), 'property': 'hide'}]}, 'condition_data': {'any': [{'name': "custom_drop_#{Account.current.id}", 'value': '2', 'operator': 'is', 'evaluate_on': 'ticket'}, {'name': "custom_date_#{Account.current.id}", 'value': '14,feb - 15,feb', 'operator': 'is_in_the_range', 'evaluate_on': 'ticket'}]}}
      business_rule = FactoryBot.build(:business_rule, name: Faker::Lorem.sentence(word_count: 3), rule_data: rule_data, flags: 1)
      business_rule.save(validate: false)
      rule = BusinessRuleBlueprint.render_as_json(Account.current.business_rules.where(id: business_rule.id), view: :public_api_show)
      rules = mock_executor_instance.safe_send(:handle_custom_fields, rule, 'ticket', 'cf_')
      expect(rules[0]['action_data']['action'][0]['name']).to eq(%W(cf_drop cf_cat))
      expect(rules[0]['condition_data']['any'][0]['name']).to eq('cf_custom_drop')
      expect(rules[0]['condition_data']['any'][1]['value']).to eq(%W(14,feb 15,feb))

      # Cleanup
      business_rule.destroy
    end
    it 'should convert custom multiselect field ids to values' do
      @agent.make_current
      allow_any_instance_of(described_class).to receive(:current_user).and_return(@agent)
      custom_field = create_multiselect_dropdown_field({field_alias: 'custom_multiselect_dropdown', choices: [{'value' => 'First Choice'}, {'value' => 'Second Choice'}, {'value' => 'Third Choice'}, {'value' => 'Fourth Choice'}]})
      custom_field_choices = custom_field.picklist_values.order(:id).pluck(:display_id)
      rule_data = {'action_data': {'action': [{'name': %W(drop_#{Account.current.id}, cat_#{Account.current.id}), 'property': 'hide'}]}, 'condition_data': {'all': [{'name': "#{custom_field.name}", 'value': ["#{custom_field_choices[0]}", "#{custom_field_choices[1]}"], 'getter': 'multi_select_fields', 'operator': 'includes', 'column_name': "#{custom_field.prefered_ff_col}", 'evaluate_on': 'ticket'}]}}
      business_rule = FactoryBot.build(:business_rule, name: Faker::Lorem.sentence(word_count: 3), rule_data: rule_data, flags: 1)
      business_rule.save(validate: false)
      rule = BusinessRuleBlueprint.render_as_json(Account.current.business_rules.where(id: business_rule.id), view: :public_api_show)
      rules = mock_executor_instance.safe_send(:handle_custom_fields, rule, 'ticket', 'cf_')
      expect(rules[0]['condition_data']['all'][0]['value']).to eq(['First Choice', 'Second Choice'])

      # Cleanup
      business_rule.destroy
      custom_field.destroy
    end

    it 'should set dependent fields for service items' do
      service_item = create_service_item_with_custom_nested_fields(Account.current.catalog_categories.last.id)
      mock_executor_instance.safe_send(:memoized_srs, service_item.id)
      data = mock_executor_instance.safe_send(:set_sr_item_fields, service_item.id)
      expect(data[service_item.fields.first.name].present?).to eq(true)
      field_name = data[service_item.fields.first.name].first
      formated_field_name = mock_executor_instance.safe_send(:sr_dependent_field_name, field_name, service_item.id)
      expect(formated_field_name).to eq("cd_#{field_name.split('_')[1..-1].join('_')}")
      service_item.destroy
    end

    it 'should replace - with _ for sr field names' do
      sample_field_name = 'abc-pqr-xyz_123_456'
      formated_field_name = mock_executor_instance.safe_send(:sr_dependent_field_name, sample_field_name, nil)
      expect(formated_field_name).to eq(sample_field_name.split(/[\s_-]/).join('_'))
    end

    it 'should return ms field choices for a service item' do
      service_item = create_service_item_with_multiselect_dropdown_field(Account.current.catalog_categories.last.id)
      fields = service_item.multi_select_fields_for_api
      field_name = fields.keys.first
      expected_data = fields.values.first.choices.map { |c| [c.value, c.id] }
      data = mock_executor_instance.safe_send(:ms_field_choices, :service_request, service_item.id, field_name)
      expect(data).to eq(expected_data)
    ensure
      service_item.destroy
    end

    it 'should return ms field choices for a ticket' do
      custom_field = create_multiselect_dropdown_field({field_alias: 'custom_multiselect_dropdown', choices: [{'value' => 'First Choice'}, {'value' => 'Second Choice'}, {'value' => 'Third Choice'}, {'value' => 'Fourth Choice'}]})
      expected_data = Account.current.ticket_multi_select_fields_from_cache[custom_field.name].choices
      data = mock_executor_instance.safe_send(:ms_field_choices, :ticket, nil, custom_field.name)
      expect(data).to eq(expected_data)
    ensure
      custom_field.destroy
    end

    it 'should not return ms field choices for a invalid service item id' do
      data = mock_executor_instance.safe_send(:ms_field_choices, :service_request, 9999999999, 'abc')
      expect(data).to eq(nil)
    end

    it 'should set dependent field names hash for service items' do
      service_item = create_service_item_with_custom_nested_fields(Account.current.catalog_categories.last.id)
      field_hash = {}
      nested_field = service_item.fields.last
      mock_executor_instance.safe_send(:dependent_field_hash, nested_field, field_hash)
      expect(field_hash[nested_field&.name].present?).to eq(true)
      service_item.destroy
    end

    it 'should add user details for sr view more info' do
      user = Account.current.users.last
      data = mock_executor_instance.safe_send(:requester_details, user.id)
      expect(user.as_blueprint(view: :support_business_rules)).to eq(data)
    end

    it 'should set value with placeholder for SR date field business rule' do
      item = create_service_item(Account.current.catalog_categories.last.id)
      condition_data = [{ 'name' => 'cf_from_1', 'value' => 'service_request.cf_to_1', 'operator' => 'greater_than', 'field_type' => 'custom_date', 'evaluate_on' => 'service_request', 'placeholder' => 'true' }]
      mock_executor_instance.safe_send(:instance_variable_set, '@service_item_field_names', %w(cf_to_1))
      mock_executor_instance.safe_send(:transform_custom_field_name, :service_request, 'customField.', condition_data, item.display_id, true)
      condition = condition_data.first
      expect(condition['value']).to eq('customField.cf_to')
    end

    it 'convert field name based for wrong module' do
      @category = create_service_category
      item = create_service_item(@category.id)
      rule_data = {'action_data': {'action': [{'name': ['cf_test_1'], 'property': 'unmandate'}]}, 'condition_data': {'any': nil}}
      business_rule = FactoryBot.build(:business_rule, rule_data: rule_data, flags: 1, 'module_type': 2, 'form_type': 2, item_id: item.display_id)
      business_rule.save(validate: false)
      rule = BusinessRuleBlueprint.render_as_json(Account.current.business_rules.where(id: business_rule.id), view: :public_api_show)
      allow(mock_executor_instance).to receive(:transform_custom_field_name_to_api_name).and_return([{"name": "test", "property": "unmandate"}])
      rule = mock_executor_instance.safe_send(:handle_custom_fields_name, rule, 'ticket')
      expect(rule[0]['action_data']['action'][0][:name]).to eq('test')
      business_rule.destroy
    end

    it 'should convert field name  for multiselect_dropdown_field' do
      @category = create_service_category
      item = create_service_item_with_multiselect_dropdown_field(@category.id, { label: :test})
      multi_select_field = item.multi_select_dropdown_fields.first
      multi_select_field_name = multi_select_field.name
      allow(mock_executor_instance).to receive(:get_nested_sub_level_fields).and_return([])
      multi_select_field_name = mock_executor_instance.safe_send(:remove_cf_and_acc_id, "#{multi_select_field_name}", :service_request, item.display_id)
      expect(multi_select_field_name).to eq(multi_select_field.api_name)
    end

    it 'should convert field name for attachment_field' do
      @category = create_service_category
      item = create_service_item_with_attachment_field(@category.id, { label_value: 'Test Attachment' })
      attachment_field = item.attachment_fields.first
      attachment_field_name = attachment_field.name
      allow(mock_executor_instance).to receive(:get_nested_sub_level_fields).and_return([])
      result = mock_executor_instance.safe_send(:remove_cf_and_acc_id, attachment_field_name, :service_request, item.display_id)
      expect(result).to eq(attachment_field.api_name)
    ensure
      item&.destroy
    end

    it 'should include attachment field names in fetch_ms_af_field_names for a service item' do
      @category = create_service_category
      item = create_service_item_with_attachment_field(@category.id, { label_value: 'Attachment Field' })
      expected_names = item.attachment_fields.map(&:name)
      data = mock_executor_instance.safe_send(:fetch_ms_af_field_names, item.display_id)
      expect(data).to include(*expected_names)
    ensure
      item&.destroy
    end

    it 'should convert field name for formula_field' do
      @category = create_service_category
      item = create_service_item_with_formula_field(@category.id, { label_value: 'Test Formula' })
      formula_field = item.multiselect_attachment_formula_field_names.find(&:formula_field?)
      formula_field_name = formula_field.name
      allow(mock_executor_instance).to receive(:get_nested_sub_level_fields).and_return([])
      result = mock_executor_instance.safe_send(:remove_cf_and_acc_id, formula_field_name, :service_request, item.display_id)
      expect(result).to eq(formula_field.api_name)
    ensure
      item&.destroy
    end

    it 'should include formula field names in fetch_ms_af_field_names for a service item' do
      @category = create_service_category
      item = create_service_item_with_formula_field(@category.id, { label_value: 'Formula Field' })
      expected_names = item.multiselect_attachment_formula_field_names.filter_map { |f| f.name if f.formula_field? }
      data = mock_executor_instance.safe_send(:fetch_ms_af_field_names, item.display_id)
      expect(data).to include(*expected_names)
    ensure
      item&.destroy
    end

    it 'should convert field name for nested_fields' do
      @category = create_service_category
      item = create_service_item_with_custom_nested_fields(@category.id)
      data = mock_executor_instance.safe_send(:set_sr_item_fields, item.id)
      expect(data[item.fields.first.name].present?).to eq(true)
      nested_field_name = data[item.fields.first.name].first
      @service_item_dependent_fields = data
      field_name = mock_executor_instance.safe_send(:remove_cf_and_acc_id, "#{nested_field_name}", :service_request, item.display_id)
      expect(field_name).to eq("cd_#{nested_field_name.split('_')[1..-2].join('_')}")
    end

    it 'should remove account_id for sr field name only when the suffix account id match with current account id' do
      field_name = 'cf_test_1234'
      mock_executor_instance.safe_send(:instance_variable_set, '@service_item_field_names', %w(cf_test_1234))
      data = mock_executor_instance.safe_send(:prefix_and_remove_acc_id, field_name, 'sample_prefix.', :service_request)
      expect(data).to eq('sample_prefix.cf_test_1234')
    end

    it 'should add cd_ prefix for sr field name when it is starting with a digit' do
      field_name = '123_test_name_4567'
      mock_executor_instance.safe_send(:instance_variable_set, '@service_item_field_names', %w(123_test_name_4567))
      data = mock_executor_instance.safe_send(:prefix_and_remove_acc_id, field_name, 'sample_prefix.', :service_request)
      expect(data).to eq('sample_prefix.cd_123_test_name_4567')
    end

    it 'should add cd_ prefix for sr field name when it is starting with a digit' do
      account_id = Account.current.id
      @category = create_service_category
      item = create_service_item(@category.id)
      allow(mock_executor_instance).to receive(:get_nested_sub_level_fields).and_return([])
      field_name = "cf_123test_name_#{account_id}"
      mock_executor_instance.safe_send(:instance_variable_set, '@service_item_field_names', %w(123_12test_name_4567))
      data = mock_executor_instance.safe_send(:remove_cf_and_acc_id, field_name, :service_request, item.display_id)
      expect(data).to eq('cd_123test_name')
    end

    it 'should add cd_ prefix after cf_ for sr field name when it is starting with a digit and has cf_ prefix present' do
      field_name = 'cf_123_test_name_4567'
      mock_executor_instance.safe_send(:instance_variable_set, '@service_item_field_names', %w(cf_123_test_name_4567))
      data = mock_executor_instance.safe_send(:prefix_and_remove_acc_id, field_name, 'sample_prefix.', :service_request)
      expect(data).to eq('sample_prefix.cd_123_test_name_4567')
    end

    it 'shouldnt add prefix for default service request item fields' do
      field_name = 'attachment_ids'
      mock_executor_instance.safe_send(:instance_variable_set, '@service_item_field_names', %w(cf_test_1234))
      data = mock_executor_instance.safe_send(:prefix_and_remove_acc_id, field_name, 'sample_prefix.', :service_request)
      expect(data).to eq('attachment_ids')
    end

    it 'should fetch rules from workspace' do
      Account.current.business_rules.destroy_all
      global_workspace = Account.current.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      primary_workspace = Account.current.workspaces.find_by(primary: true)

      # create global BR rules
      create_br({workspace_id: global_workspace.display_id})
      create_br({workspace_id: global_workspace.display_id})

      # create primary BR rules
      create_br({workspace_id: primary_workspace.display_id})

      filter = { form_type: :new_form, user_type: :agent, module_type: :change, rule_type: :client_side, workspace_id: global_workspace.display_id }
      rules = mock_executor_instance.fetch_rules(filter)

      expect(rules.length).to eq(4)

      filter = { form_type: :new_form, user_type: :agent, module_type: :change, rule_type: :client_side, workspace_id: primary_workspace.display_id }
      rules = mock_executor_instance.fetch_rules(filter)

      expect(rules.length).to eq(2)
    ensure

      Account.current.business_rules.destroy_all
    end

    context 'filtering with filters such as filter_by_move_form_action, filter_by_default_form_action ' do
      it 'returns actions related to move form/default form based on the filter' do
        Account.current.business_rules.destroy_all
        create_br(br_with_move_form_actions)
        filter = { state: :active, form_type: :edit_form, user_type: :agent, module_type: :ticket, rule_type: :both, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, filter_by_move_form_action: true}
        rules = mock_executor_instance.fetch_rules(filter)
        expect(rules.length).to eq(1)

        filter = { state: :active, form_type: :edit_form, user_type: :agent, module_type: :ticket, rule_type: :both, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, filter_by_default_form_action: true }
        rules = mock_executor_instance.fetch_rules(filter)
        expect(rules.length).to eq(0)
      end
    end
    end

  it 'should check if system actions are configured in workspace' do
    Account.current.business_rules.destroy_all

    allow_any_instance_of(Account).to receive(:br_system_action_enabled?).and_return(true)
    allow_any_instance_of(Account).to receive(:business_rules_enabled?).and_return(true)
    global_workspace = Account.current.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    primary_workspace = Account.current.workspaces.find_by(primary: true)
    other_ws = create_workspaces

    # create global BR rules
    create_br({workspace_id: global_workspace.display_id})
    create_br({workspace_id: global_workspace.display_id})

    # create system action related BR for primay workspace
    create_br({workspace_id: primary_workspace.display_id,
               module_type: 1,
               rule_data: {
                 form_type: 3,
                 user_type: 1,
                 rule_type: 3,
                 action_data: { action: [ {name: [BusinessRules::Constants::ADD_CHILD_TICKET], property: 'disable'} ] },
                 condition_data: { all: nil }
               }})

    # create normal business rule
    create_br({workspace_id: other_ws.display_id})

    expect(mock_executor_instance.br_action_configured?(:ticket, BusinessRules::Constants::ADD_CHILD_TICKET, primary_workspace.display_id)).to eq(true)
    expect(mock_executor_instance.br_action_configured?(:ticket, BusinessRules::Constants::ADD_CHILD_TICKET, other_ws.display_id)).to eq(false)
  ensure

    Account.current.business_rules.destroy_all
  end

  context ':filter_business_rules' do
    it 'should fetch rules from workspace' do
      Account.current.business_rules.destroy_all
      global_workspace = Account.current.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      primary_workspace = Account.current.workspaces.find_by(primary: true)

      # create global BR rules
      g_rule_one = create_br({ workspace_id: global_workspace.display_id, module_type: BusinessRules::Constants::MODULE_TYPE[:ticket], position: 1 })
      g_rule_two = create_br({ workspace_id: global_workspace.display_id, module_type: BusinessRules::Constants::MODULE_TYPE[:ticket], position: 2 })

      # create primary BR rules
      ws_rule_one = create_br({ workspace_id: primary_workspace.display_id, module_type: BusinessRules::Constants::MODULE_TYPE[:ticket], position: 1 })

      primary_workspace.make_current
      allow(mock_executor_instance).to receive(:params).and_return({})
      rules = mock_executor_instance.safe_send(:filter_business_rules, :ticket, 'new_form', 'agent')

      expect(rules.length).to eq(3)
      expect(rules.first.id).to eq(g_rule_one.id)
      expect(rules.second.id).to eq(g_rule_two.id)
      expect(rules.third.id).to eq(ws_rule_one.id)
    ensure

      Account.current.business_rules.destroy_all
    end
  end

  context '#handle_overriding_reversals' do
    it 'should slice execute_on hash when execute_on is present during reversal processing' do
      rules_array = [
        {
          id: 1,
          actor: :agent,
          page: :edit_form,
          condition: { 'all' => [{ 'name' => 'priority', 'value' => '1', 'operator' => 'is', 'evaluate_on' => 'ticket' }] },
          action: {
            'action' => [{
              'name' => %w[responder_id],
              'property' => 'hide'
            }]
          },
          reverse: true,
          validation: false,
          item_id: nil
        },
        {
          id: 2,
          actor: :agent,
          page: :edit_form,
          condition: { 'all' => [{ 'name' => 'priority', 'value' => '2', 'operator' => 'is', 'evaluate_on' => 'ticket' }] },
          action: {
            'action' => [{
              'name' => %w[responder_id group_id],
              'property' => 'hide',
              'execute_on' => {
                'responder_id' => %w[default move],
                'group_id' => %w[default move]
              }
            }]
          },
          reverse: true,
          validation: false,
          item_id: nil
        }
      ]

      # Act - Call handle_overriding_reversals directly
      result_rules = mock_executor_instance.send(:handle_overriding_reversals, rules_array, :model_helper)

      # Assert - Find the virtual rule with reversal
      virtual_rule_with_reversal = result_rules.find { |r| r[:reverse] == true && r[:id] == 2 }
      expect(virtual_rule_with_reversal).to be_present

      action_with_sliced_execute_on = virtual_rule_with_reversal[:action]['action'].first

      # Since rule1 performed 'hide' on 'responder_id', this should be removed from rule2's 'name'
      # So 'name' should only contain 'group_id'
      expected_name = %w[group_id]
      expect(action_with_sliced_execute_on['name']).to eq(expected_name)

      # execute_on should be sliced to only contain the remaining fields in 'name'
      expected_execute_on = { 'group_id' => %w[default move] }
      expect(action_with_sliced_execute_on['execute_on']).to eq(expected_execute_on)
    end

    it 'should not slice execute_on when execute_on is not present during reversal processing' do
      rules_array = [
        {
          id: 1,
          actor: :agent,
          page: :edit_form,
          condition: { 'all' => [{ 'name' => 'priority', 'value' => '1', 'operator' => 'is', 'evaluate_on' => 'ticket' }] },
          action: {
            'action' => [{
              'name' => %w[responder_id group_id],
              'property' => 'hide'
            }]
          },
          reverse: true,
          validation: false,
          item_id: nil
        },
        {
          id: 2,
          actor: :agent,
          page: :edit_form,
          condition: { 'all' => [{ 'name' => 'priority', 'value' => '2', 'operator' => 'is', 'evaluate_on' => 'ticket' }] },
          action: {
            'action' => [{
              'name' => %w[responder_id group_id status],
              'property' => 'hide'
            }]
          },
          reverse: true,
          validation: false,
          item_id: nil
        }
      ]

      # Act
      result_rules = mock_executor_instance.send(:handle_overriding_reversals, rules_array, :model_helper)

      # Assert
      virtual_rule_with_reversal = result_rules.find { |r| r[:reverse] == true && r[:id] == 2 }
      expect(virtual_rule_with_reversal).to be_present

      action_without_execute_on = virtual_rule_with_reversal[:action]['action'].first

      # Name should be modified (removing previously performed actions)
      # responder_id and group_id removed, only status remains
      expected_name = %w[status]
      expect(action_without_execute_on['name']).to eq(expected_name)

      # execute_on should remain nil
      expect(action_without_execute_on['execute_on']).to be_nil
    end
  end

  private

  def create_br(params = {})
    business_rule = Account.current.business_rules.new
    business_rule.name = Faker::Lorem.words(number: 10).join(' ')
    business_rule.description = Faker::Lorem.paragraph
    business_rule.module_type = params[:module_type] || BusinessRules::Constants::MODULE_TYPE[:change]
    business_rule.user_type = BusinessRules::Constants::USER_TYPE[:agent]
    business_rule.form_type = params[:form_type] | BusinessRules::Constants::FORM_TYPE[:new_form]
    business_rule.rule_data = params[:rule_data] || { condition_data: { any: nil}, action_data: {action: nil} }
    business_rule.state = BusinessRules::Constants::STATE[:active]
    business_rule.flags = params[:flags] || 13
    business_rule.rule_type = params[:rule_type] || BusinessRules::Constants::RULE_TYPE[:client_side]
    business_rule.position = params[:position] || Account.current.business_rules.maximum(:position).to_i + 1
    business_rule.workspace_id = params[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    business_rule.save
    business_rule
  end

  def br_params_with_all_actions
    {
      rule_data: { action_data: { action: [{name: %w(status), property: 'hide'}, {name: %w(priority), property: 'show'}, {name: %w(impact), property: 'mandate'}, {name: %w(group_id), property: 'unmandate'}, {name: %w(department_id), property: 'enable'}, {name: %w(category), property: 'disable'}, {name: %w(group_id), values: [1, 2, 3, 4], property: 'populate'}, {name: %w(responder_id), values: [1], property: 'remove'} ]}, condition_data: { all: nil }},
      new_form: BusinessRules::Constants::FORM_TYPE[:both],
      state: BusinessRules::Constants::STATE[:active],
      rule_type: BusinessRules::Constants::RULE_TYPE[:both]
    }
  end
end
