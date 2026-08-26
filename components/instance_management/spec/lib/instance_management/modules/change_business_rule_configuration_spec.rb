# frozen_string_literal: true
require_relative('../../../spec_helper')

RSpec.describe InstanceManagement::Modules::ChangeBusinessRuleConfiguration, instance_management: true do
  include Itil::ChangeHelper
  include WorkspaceHelper

  before(:each) do
    @account = @source_account
    Account.current.business_calendar.destroy_all
    @account.all_change_fields_from_cache.each do |field|
      field.workspace.make_current
      field.safe_send(:populate_configuration)
    end
  end

  it_should_behave_like :ConfigurationActions, {module_name: 'ChangeBusinessRuleConfiguration', _partial_status: false, _dependencies: false, global: true}

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  it "should return field_module_type" do
    module_handler = InstanceManagement::Modules::ChangeBusinessRuleConfiguration.new
    expect(module_handler.send(:field_module_type, :requester)).to eq(:UserFieldConfiguration)
    expect(module_handler.send(:field_module_type, :change_analysis)).to eq(:ChangeAnalysisFieldConfiguration)
    expect(module_handler.send(:field_module_type)).to eq(:ChangeFieldConfiguration)
  end

  it "should return field_type" do
    module_handler = InstanceManagement::Modules::ChangeBusinessRuleConfiguration.new
    expect(module_handler.send(:field_type)).to eq(:change)
    expect(module_handler.send(:field_type, 'Itil::ChangeAnalysisField')).to eq(:change_analysis)
    expect(module_handler.send(:field_type, 'Itil::ChangeField')).to eq(:change)
  end

  it "should resolve staus value" do
    module_handler = InstanceManagement::Modules::ChangeBusinessRuleConfiguration.new
    custom_field = Account.current.change_fields.first
    status = Account.current.change_statuses.new({ is_default: true, name: 'open1', status_id: 10, custom_field_id: custom_field.id})
    status.safe_send(:set_api_name)
    Itil::Status.upsert_all([status.attributes])
    status = Itil::Status.find_by(name: 'open1')
    expect(module_handler.send(:resolve_status_value, status.api_name)).to eq(status.status_id)
    expect(module_handler.send(:resolve_status_value, "test")).to eq("test")
  ensure
    status&.delete
  end

  it "should resolve action name which is in hash format" do
    module_handler = InstanceManagement::Modules::ChangeBusinessRuleConfiguration.new
    action_data = { name: [{ name: 'Impact', type: 'change_analysis'}] }
    allow_any_instance_of(InstanceManagement::Modules::ChangeBusinessRuleConfiguration)
      .to(receive(:fetch_field_name)).with('Impact', 'change_analysis').and_return('Impact - planning field')
    expect(module_handler.send(:resolve_action_names, action_data)).to eq({ name: ['Impact - planning field']})
  end

  it "should resolve action name which is in string format" do
    module_handler = InstanceManagement::Modules::ChangeBusinessRuleConfiguration.new
    action_data = { name: ['Impact'] }
    allow_any_instance_of(InstanceManagement::Modules::ChangeBusinessRuleConfiguration)
      .to(receive(:fetch_field_name)).with('Impact', :change).and_return('Impact - change field')
    expect(module_handler.send(:resolve_action_names, action_data)).to eq({ name: ['Impact - change field']})
  end

  it 'should export import with stale category field' do
    rule_data = { "action_data": { 'action' => [{ 'name' => ['category'], 'values' => [{ 'display_id' => 1, 'nested_options' => [{ 'display_id' => 7, 'nested_options' => [{ 'display_id' => 10, 'nested_options' => nil }] }] }], 'property' => 'populate', 'nested_levels' => %w[sub_category item_category] },
                                                { 'name' => ['category1'], 'values' => [{ 'display_id' => 1, 'nested_options' => [{ 'display_id' => 7, 'nested_options' => [{ 'display_id' => 10, 'nested_options' => nil }] }] }], 'property' => 'populate', 'nested_levels' => %w[sub_category item_category] }] },
                  "condition_data": {"all": [{"name": 'category', "value": "Hardware", "operator": "is", "field_type": "nested_field", "evaluate_on": "change" }]}}
    business_rule = FactoryBot.build(:business_rule, rule_data: rule_data.to_json, flags: 1, rule_type: 1,
                                                     module_type: 4, name: Faker::Lorem.sentence(word_count: 3))
    business_rule.save(validate: false)
    business_rule
    export_hash = described_class.new.export(business_rule)
    described_class.new.import(business_rule, business_rule.api_name, export_hash)
    expect(export_hash).to_not be_nil
  ensure
    business_rule.destroy!
  end

  it 'should export import with custom nested field' do
    allow_any_instance_of(Itil::ChangeField).to receive(:category_field?).and_return(false)
    rule_data = { "action_data": { 'action' => [{ 'name' => ['category'], 'values' => [{ 'display_id' => 1, 'nested_options' => [{ 'display_id' => 7, 'nested_options' => [{ 'display_id' => 10, 'nested_options' => nil }] }] }], 'property' => 'populate', 'nested_levels' => %w[sub_category item_category] },
                                                { 'name' => ['category1'], 'values' => [{ 'display_id' => 1, 'nested_options' => [{ 'display_id' => 7, 'nested_options' => [{ 'display_id' => 10, 'nested_options' => nil }] }] }], 'property' => 'populate', 'nested_levels' => %w[sub_category item_category] }] },
                  "condition_data": {"all": [{"name": 'category', "value": "Hardware", "operator": "is", "field_type": "nested_field", "evaluate_on": "change" }]}}
    business_rule = FactoryBot.build(:business_rule, rule_data: rule_data.to_json, flags: 1, rule_type: 1,
                                                     module_type: 4, name: Faker::Lorem.sentence(word_count: 3))
    business_rule.save(validate: false)
    business_rule
    export_hash = described_class.new.export(business_rule)
    described_class.new.import(business_rule, business_rule.api_name, export_hash)
    expect(export_hash).to_not be_nil
  ensure
    business_rule.destroy!
  end

  it 'should transform category field and should not return ticket category as dependency' do
    br = create_new_with_category
    br.save!
    res = BusinessRuleBlueprint.render_as_hash(br, view: :config_dependencies)
    expect(res[:dependencies].count).to eq(2)
    expect(res[:dependencies].first[:module_type]).to eq(:ChangeFieldConfiguration)
    expect(res[:dependencies].first[:api_name]).to eq('category')
    field = Account.current.change_fields.find_by(api_name: res[:dependencies].last[:api_name])
    expect(field.field_type).to eq('custom_multi_select_dropdown')
  ensure
    br.destroy!
    field.destroy!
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

  def create_new_br(name = nil)
    dropdown_field = create_change_multiselect_dropdown_field

    rule_data = { "action_data": { "action": [{ "name": ["source" "status"], "property": 'message' }] },
                "condition_data": { "all": [{ "name": dropdown_field.name, "value": "First Choice", "operator": "is", "evaluate_on": "change",  "getter": "multi_select_fields", "column_name": dropdown_field.column_name }] } }
    business_rule = FactoryBot.build(:business_rule, rule_data: rule_data.to_json, flags: 1, rule_type: 1, module_type: 4, name: name || Faker::Lorem.sentence(word_count: 3))
    business_rule.save(validate: false)
    business_rule
  end

  def create_new_with_category(name = nil)
    dropdown_field = create_change_multiselect_dropdown_field

    rule_data = { "action_data": { 'action' => [{ 'name' => ['category'], 'values' => [{ 'display_id' => 1, 'nested_options' => [{ 'display_id' => 7, 'nested_options' => [{ 'display_id' => 10, 'nested_options' => nil }] }] }], 'property' => 'populate', 'nested_levels' => %w[sub_category item_category] }] },
                  "condition_data": { "all": [{ "name": dropdown_field.name,
                                                "value": [dropdown_field.picklist_values.first.display_id], "operator": 'includes', "evaluate_on": 'change', "getter": 'multi_select_fields', "column_name": dropdown_field.column_name }] } }
    business_rule = FactoryBot.build(:business_rule, rule_data: rule_data.to_json, flags: 1, rule_type: 1,
                                                     module_type: 4, name: name || Faker::Lorem.sentence(word_count: 3))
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
    dropdown_field = create_change_multiselect_dropdown_field
    dep = create_department
    group = create_group(Account.current)
    rule_data = {"action_data": {"action": [{"name": ["source" "status"], "property": 'message'}]},
                "condition_data": {"all": [{"name": dropdown_field.name, "value": "First Choice", "operator": "is", "evaluate_on": "change",  "getter": "multi_select_fields", "column_name": dropdown_field.column_name},
                  {"name": 'department_id', "value": dep.id, "operator": "is", "evaluate_on": "change"},
                  {"name": 'description', "value": 'test dependency', "operator": 'is', "evaluate_on": "change"},
                  {"name": 'group_id', "value": group.id, "operator": "is", "evaluate_on": "change"}]}}
    business_rule = FactoryBot.build(:business_rule, rule_data: rule_data.to_json, flags: 1, rule_type: 1, module_type: 4)
    business_rule.save(validate: false)
    business_rule.workspace_id = Workspace.current.display_id
    business_rule.save
    business_rule
  end

  def model_dependency_list
    %w(Group Itil::Department Itil::ChangeField)
  end

  def model_for_api_name(name = nil)
    create_new_br(name)
  end

  def model_scoper
    BusinessRule.where(module_type: BusinessRules::Constants::MODULE_TYPE[:change], workspace_id: Workspace.current.display_id)
  end
end
