# frozen_string_literal: true
require_relative('../../../spec_helper')

RSpec.describe InstanceManagement::Modules::TicketBusinessRuleConfiguration, instance_management: true do
  include TicketHelper
  include BusinessCalendarsHelper
  include WorkspaceHelper
  include Ticket::TicketFieldsSpecHelper
  include Catalog::ItemHelper

  before(:each) do
    @account = @source_account
    delete_all_business_calendar_except_default
    @account.all_ticket_fields_from_cache.each do |field|
      field.workspace.make_current
      field.safe_send(:populate_configuration)
    end
  end

  it_should_behave_like :ConfigurationActions, {module_name: 'TicketBusinessRuleConfiguration', _partial_status: false, _dependencies: false, global: true}

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
    allow(InstanceManagement::InstanceModulesConfiguration).to receive(:fetch_configuration).with(:instance_configurations, :CONFIGURATIONS).and_return(InstanceManagement::Constants.const_get(:CONFIGURATIONS))
    allow(InstanceManagement::InstanceModulesConfiguration).to receive(:fetch_configuration).with(:formserv_configurations, :FORMSERV_CONFIGURATIONS).and_return(InstanceManagement::Constants.const_get(:FORMSERV_CONFIGURATIONS))
  end

  it "should return field_module_type" do
    module_handler = InstanceManagement::Modules::TicketBusinessRuleConfiguration.new
    expect(module_handler.send(:field_module_type, :current_user)).to eq(:UserFieldConfiguration)
    expect(module_handler.send(:field_module_type, :requester)).to eq(:UserFieldConfiguration)
    expect(module_handler.send(:field_module_type, :requested_for)).to eq(:UserFieldConfiguration)
    expect(module_handler.send(:field_module_type)).to eq(:TicketFieldConfiguration)

    module_transformer = TicketBusinessRuleTransformer.new
    expect(module_transformer.safe_send(:field_module_type, :current_user)).to be_eql(:UserFieldConfiguration)
    expect(module_transformer.safe_send(:field_module_type, :requester)).to be_eql(:UserFieldConfiguration)
    expect(module_transformer.safe_send(:field_module_type, :requested_for)).to be_eql(:UserFieldConfiguration)
    expect(module_transformer.safe_send(:field_module_type, :ticket)).to be_eql(:TicketFieldConfiguration)
  end

  it 'should transform integer to string' do
    obj = Object.new.extend(InstanceManagement::Modules::Concerns::BusinessRuleImportConcern)
    allow(obj).to receive(:resolve_api_name_to_value).and_return([1, 2, 'test'])
    res = obj.send(:resolve_value, 'department_id', 'department_id', :condition, nil)
    expect(res).to eq(%w[1 2 test])
    allow(obj).to receive(:resolve_api_name_to_value).and_return(1)
    res = obj.send(:resolve_value, 'department_id', 'department_id', :condition, nil)
    expect(res).to eq('1')
    res = obj.send(:resolve_value, 'department_id', 'department_id', :action, nil)
    expect(res).to eq(1)
  end

  it 'Should transform and resolve nested field with deleted choices' do
    field = create_ticket_nested_field
    obj = TicketBusinessRuleTransformer.new
    picklists = field.first.picklist_values
    nested_choices = [{ display_id: field.first.picklist_values.map(&:display_id).first },
                      { display_id: field.first.picklist_values.map(&:display_id).second }, { display_id: field.first.picklist_values.map(&:display_id).second + 4 }]
    obj.transform_nested_options(nested_choices, picklists, 1)
    nested_choices = [{ display_id: field.first.picklist_values.map(&:display_id).first },
                      { display_id: field.first.picklist_values.map(&:display_id).second }, { display_id: field.first.picklist_values.map(&:display_id).second + 4 }]
    res = obj.transform_category_options(nested_choices, picklists, 1)
    nested_data = { name: [field.first.name],
                    values: [{ display_id: field.first.picklist_values.first.display_id, nested_options: nil }], property: 'populate', nested_levels: [field.last.name] }
    ticket_obj = InstanceManagement::Modules::TicketBusinessRuleConfiguration.new
    allow(ticket_obj).to receive(:fields_list).and_return(field)
    ticket_obj.resolve_nested_action_values(nested_data)
    allow(field.first).to receive(:category_field?).and_return(true)
    ticket_obj.resolve_nested_action_values(nested_data)
    change_obj = InstanceManagement::Modules::ChangeBusinessRuleConfiguration.new
    change_obj.field_choice_module_type
    change_obj.nested_choice_type = 'category'
    expect(change_obj.nested_choice_module_type).to eq('ItilSharedPicklistConfiguration')
    change_obj.nested_choice_type = 'custom_nested_field'
    expect(change_obj.nested_choice_module_type).to eq('ChangePicklistConfiguration')
    expect(res.count).to eq(3)
  end

  it 'Should resolve custom field' do
    field = create_dropdown_field

    # ticket
    obj = InstanceManagement::Modules::TicketBusinessRuleConfiguration.new
    allow(obj).to receive(:fields_list).and_return([field])
    allow(obj).to receive(:resolve).and_return(field.id)
    res = obj.resolve_field_value(field.name, field.api_name, :action)
    expect(res).to eq(field.id)
    allow(obj).to receive(:resolve).and_return(field.picklist_values.first.id)
    res = obj.resolve_field_value(field.name, field.api_name, :action)
    expect(res).to eq(field.picklist_values.first.display_id)
    allow(obj).to receive(:resolve).and_return(field.picklist_values.first.value)
    res = obj.resolve_field_value(field.name, field.api_name, :action)
    expect(res).to eq(field.picklist_values.first.value)

    # sr
    obj = InstanceManagement::Modules::ServiceRequestBusinessRuleConfiguration.new
    item = create_service_item(create_service_category.id)
    item.fields = [get_field({ type: :custom_dropdown })]
    item.save!
    fields = item.fields
    allow(obj).to receive(:fields_list).and_return(fields)
    res = obj.resolve_field_value(fields.first.name, fields.first.picklist_values.first.api_name, :action)
    expect(res).to eq(fields.first.picklist_values.first.id)
    res = obj.resolve_field_value(fields.first.name, fields.first.picklist_values.first.api_name + 'test', :action)
    expect(res).to eq(fields.first.picklist_values.first.api_name + 'test')
  end

  it "should resolve status value" do
    module_handler = InstanceManagement::Modules::TicketBusinessRuleConfiguration.new
    status = Account.current.ticket_statuses.new({ is_default: true, name: 'open1', status_id: 10})
    status.safe_send(:set_api_name)
    status.save(validate: false)
    expect(module_handler.send(:resolve_status_value, status.api_name)).to eq(status.status_id)
    expect(module_handler.send(:resolve_status_value, "test")).to eq("test")
  ensure
    status&.delete
  end

  it "should resolve source value" do
    module_handler = InstanceManagement::Modules::TicketBusinessRuleConfiguration.new
    knowledge_cue_source = double('Helpdesk::TicketSource', choice_id: 17, api_name: 'knowledge_cues'  )
    allow(Account).to receive(:current).and_return(@account)
    allow(@account).to receive(:ticket_sources_from_cache).and_return([knowledge_cue_source])
    expect(module_handler.send(:resolve_source_value, knowledge_cue_source.api_name)).to eq(knowledge_cue_source.choice_id)
    expect(module_handler.send(:resolve_source_value, "test")).to eq("test")
  end

  it 'should select proper configuration by field type during transformation' do
    test_instance = TicketBusinessRuleTransformer.new
    expect(test_instance.safe_send(:field_module_type, :current_user)).to be_eql(:UserFieldConfiguration)
    expect(test_instance.safe_send(:field_module_type, :requester)).to be_eql(:UserFieldConfiguration)
    expect(test_instance.safe_send(:field_module_type, :requested_for)).to be_eql(:UserFieldConfiguration)
    expect(test_instance.safe_send(:field_module_type, :ticket)).to be_eql(:TicketFieldConfiguration)
  end

  it 'should throw the system error for error_handling' do
    allow_any_instance_of(InstanceManagement::Modules::TicketBusinessRuleConfiguration).to receive(:selective_sync?).and_return(true)
    module_handler = InstanceManagement::Modules::TicketBusinessRuleConfiguration.new
    expect do
      module_handler.safe_send(:with_error_handling, :workspace_not_present) do
        module_handler.send(:resolve, :WorkspaceConfiguration, "test2")
      end
    end.to raise_error(InstanceManagement::Exceptions::ImportValidationException, "The workspace you are referrring to does not exist")
    expect do
      module_handler.safe_send(:with_error_handling, :system_failed) do
        module_handler.send(:resolve, :TicketFieldConfiguration, "test2")
      end
    end.to raise_error(InstanceManagement::Exceptions::ImportValidationException, "System error. Try again later")
  end

  context 'internal url' do
    before(:each) do
      @source_workspace = @source_account.workspaces.primary_workspace
    end

    it 'should return internal url for dynamic model' do
      br = create_new_br
      instance_config = Account.current.instance_configurations.find_by(entity_api_name: br.api_name, module_type: 'TicketBusinessRuleConfiguration')
      internal_url = described_class.new.internal_url(instance_config)
      expect(internal_url).to be_eql("/ws/#{br.workspace_id}/admin/business_rules/#{br.id}/edit")
    end
  end

  describe '#workspace field in condition' do
    it 'should export and import workspace field successfully' do
      @prev_ws = Workspace.current
      Account.current.global_workspace_from_cache.make_current
      workspace_ids = Account.current.workspaces.visible.collect(&:display_id)
      rule_data = {action_data: {action: [{name: ["test"], property: "message"}]}, condition_data: {all: [{name: "workspace_id", value: workspace_ids, operator: "includes", evaluate_on: "ticket" }]}}
      br = create_new_br(Faker::Name.name, rule_data)
      obj = InstanceManagement::Modules::TicketBusinessRuleConfiguration.new
      res = obj.export(br)
      api_name = br.api_name
      br.delete

      obj.operation_context = InstanceManagement::ConfigSet.operation_contexts[:selective_sync]
      obj.source_account_id = Account.current.id
      obj.source_workspace = Workspace.current
      obj.import(nil, api_name, res)
      br = Account.current.business_rules.find_by(api_name: api_name)
      expect(br.present?).to be_eql(true)
    ensure
      @prev_ws.make_current
    end

    it 'should export and import workspace field will fail if workspace not present in target' do
      @prev_ws = Workspace.current
      Account.current.global_workspace_from_cache.make_current
      workspace_ids = [rand(20..100)]
      rule_data = {action_data: {action: [{name: ["test"], property: "message"}]}, condition_data: {all: [{name: "workspace_id", value: workspace_ids, operator: "includes", evaluate_on: "ticket" }]}}
      br = create_new_br(Faker::Name.name, rule_data)
      obj = InstanceManagement::Modules::TicketBusinessRuleConfiguration.new
      res = obj.export(br)
      api_name = br.api_name
      br.delete

      obj.operation_context = InstanceManagement::ConfigSet.operation_contexts[:selective_sync]
      obj.source_account_id = Account.current.id
      obj.source_workspace = Workspace.current
      obj.import(nil, api_name, res)
      br = Account.current.business_rules.find_by(api_name: api_name)
      expect(br.present?).to be_eql(true)
    ensure
      @prev_ws.make_current
    end

    it 'should export import with category field' do
      rule_data = { "action_data": { 'action' => [{ 'name' => ['category'], 'values' => [{ 'display_id' => 1, 'nested_options' => [{ 'display_id' => 7, 'nested_options' => [{ 'display_id' => 10, 'nested_options' => nil }] }] }], 'property' => 'populate', 'nested_levels' => %w[sub_category item_category] },
                                                  { 'name' => ['category1'], 'values' => [{ 'display_id' => 1, 'nested_options' => [{ 'display_id' => 7, 'nested_options' => [{ 'display_id' => 10, 'nested_options' => nil }] }] }], 'property' => 'populate', 'nested_levels' => %w[sub_category item_category] }] },
                    "condition_data": {"all": [{"name": 'category', "value": "Hardware", "operator": "is", "field_type": "nested_field", "evaluate_on": "change" }]}}
      business_rule = FactoryBot.build(:business_rule, rule_data: rule_data.to_json, flags: 1, rule_type: 1,
                                                       module_type: 1, name: Faker::Lorem.sentence(word_count: 3))
      business_rule.save(validate: false)
      business_rule
      export_hash = described_class.new.export(business_rule)
      described_class.new.import(business_rule, business_rule.api_name, export_hash)
      expect(export_hash).to_not be_nil
    ensure
      business_rule.destroy!
    end

    it 'should export import with custom nested field' do
      allow_any_instance_of(Helpdesk::TicketField).to receive(:category_field?).and_return(false)
      rule_data = { "action_data": { 'action' => [{ 'name' => ['category'], 'values' => [{ 'display_id' => 1, 'nested_options' => [{ 'display_id' => 7, 'nested_options' => [{ 'display_id' => 10, 'nested_options' => nil }] }] }], 'property' => 'populate', 'nested_levels' => %w[sub_category item_category] },
                                                  { 'name' => ['category1'], 'values' => [{ 'display_id' => 1, 'nested_options' => [{ 'display_id' => 7, 'nested_options' => [{ 'display_id' => 10, 'nested_options' => nil }] }] }], 'property' => 'populate', 'nested_levels' => %w[sub_category item_category] }] },
                    "condition_data": {"all": [{"name": 'category', "value": "Hardware", "operator": "is", "field_type": "nested_field", "evaluate_on": "change" }]}}
      business_rule = FactoryBot.build(:business_rule, rule_data: rule_data.to_json, flags: 1, rule_type: 1,
                                                       module_type: 1, name: Faker::Lorem.sentence(word_count: 3))
      business_rule.save(validate: false)
      business_rule
      export_hash = described_class.new.export(business_rule)
      described_class.new.import(business_rule, business_rule.api_name, export_hash)
      expect(export_hash).to_not be_nil
    ensure
      business_rule.destroy!
    end
  end

  private

  def successful_import_model
    create_new_br
  end

  def expected_keys
    %i[name description module_type user_type form_type version rule_type state flags rule_data item_id position]
  end

  def update_attribute_value
    [:name, Faker::Name.name]
  end

  def new_model_data_from_source
    create_new_br
  end

  def create_new_br(name = nil, rule_data = nil)
    dropdown_field = create_dropdown_field.name
    text_field = create_custom_text_field.name

    rule_data ||= { "action_data": { "action": [{ "name": ["#{text_field}", "source" "status"], "property": 'message' }] },
                "condition_data": { "all": [{ "name": dropdown_field, "value": "First Choice", "operator": "is", "evaluate_on": "ticket" }] } }
    business_rule = FactoryBot.build(:business_rule, rule_data: rule_data.to_json, flags: 1, rule_type: 1, module_type: 1, name: name || Faker::Lorem.sentence(word_count: 3))
    business_rule.save(validate: false)
    business_rule
  end

  def create_department
    dep = FactoryBot.build(:itil_department, account_id: Account.current.id)
    dep.api_name = dep.name
    dep.save(validate: false)
    dep
  end

  def new_model_data_with_dependency
    dropdown_field = create_dropdown_field.name
    text_field = create_custom_text_field.name
    dep = create_department
    group = create_group(Account.current)
    rule_data = {"action_data": {"action": [{"name": ["#{text_field}", "source" "status"], "property": 'message'}]},
                "condition_data": {"all": [{"name": dropdown_field, "value": "First Choice", "operator": "is", "evaluate_on": "ticket"},
                                  {"name": 'department_id', "value": dep.id, "operator": "is", "evaluate_on": "ticket"},
                                  {"name": 'group_id', "value": group.id, "operator": "is", "evaluate_on": "ticket"},
                                  {'name': "description", "value": 'test', "operator": "is", "evaluate_on": "ticket"}]}}
    business_rule = FactoryBot.build(:business_rule, rule_data: rule_data.to_json, flags: 1, rule_type: 1, module_type: 1)
    business_rule.save(validate: false)
    business_rule.workspace_id = Workspace.current.display_id
    business_rule.save
    business_rule
  end

  def model_dependency_list
    %w(Group Itil::Department Helpdesk::TicketField)
  end

  def model_for_api_name(name = nil)
    create_new_br(name)
  end

  def model_scoper
    BusinessRule.where(module_type: BusinessRules::Constants::MODULE_TYPE[:ticket], workspace_id: Workspace.current.display_id)
  end
end
