# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe InstanceManagement::Modules::DepartmentConfiguration, instance_management: true do
  include UsersHelper
  include_examples :ConfigurationActions, { module_name: 'DepartmentConfiguration', _partial_status: false, _dependencies: false, global: true }

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  it "imports when department has date and checkbox custom fields" do
    @target_account.make_current
    @target_workspace = @target_account.workspaces.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE)
    department_form = Account.current.department_forms.last
    @checkbox_field = department_form.custom_checkbox_fields.first || department_form.create_field(field_data(:custom_checkbox), true)
    @date_field = department_form.custom_date_fields.first || department_form.create_field(field_data(:custom_date_time), true)
    department_form.reload

    date = Time.zone.today
    model_hash = {
      name: Faker::Name.name,
      custom_field: {
        "#{@checkbox_field.name}": false,
        "#{@date_field.name}": date.to_s,
      }
    }
    status, _imported_model_id, imported_model = import_config_item_in_target(InstanceManagement::Modules::DepartmentConfiguration.new, unique_department_entity_api_name, model_hash)
    expect(status).to eql(InstanceManagement::ConfigSetItem.statuses[:completed])
    expect(imported_model.send(@checkbox_field.name)).to eq(false)
    expect(imported_model.send(@date_field.name)).to eq(date)
  end

  it 'should set status as success if requester is referred as members' do
    # selective sync - pass condition not met
    user = add_new_user(Account.current)
    model_hash = {
      name: Faker::Name.name,
      custom_field: {},
      members: [user.api_name]
    }
    status, _imported_model_id, _imported_model = import_config_item_in_target(InstanceManagement::Modules::DepartmentConfiguration.new, unique_department_entity_api_name, model_hash)
    expect(status).to eq(InstanceManagement::ConfigSetItem.statuses['partially_completed'])
    # selective sync - pass condition met
    model_hash = {
      name: Faker::Name.name,
      custom_field: {},
      members: [user.api_name]
    }
    status, _imported_model_id, _imported_model = import_config_item_in_target(InstanceManagement::Modules::DepartmentConfiguration.new, unique_department_entity_api_name, model_hash, { pass: 3 })
    expect(status).to eq(InstanceManagement::ConfigSetItem.statuses['completed'])
    model_hash = {
      name: Faker::Name.name,
      custom_field: {},
      members: [user.api_name]
    }
    allow_any_instance_of(InstanceManagement::Modules::DepartmentConfiguration).to receive(:selective_sync?).and_return(true)
    status, _imported_model_id, _imported_model = import_config_item_in_target(InstanceManagement::Modules::DepartmentConfiguration.new, unique_department_entity_api_name, model_hash, { pass: 3 })
    expect(status).to eq(InstanceManagement::ConfigSetItem.statuses['completed'])
  end

  it 'domain with invalid data' do
    begin
      department = FactoryBot.build(:itil_department, account_id: Account.current.id, name: Faker::Lorem.characters(number: 30))
      department.save

      department_domain = department.department_domains.new(name: '@rec.com')
      department_domain.save

      department = Account.current.departments.find_by(id: department.id)

      result = department.invalid_domains_present?
      expect(result).to eq(true)

      department.department_domains.destroy_all
      department_domain = department.department_domains.new(name: 'brec.com')
      department_domain.save
      department = Account.current.departments.find_by(id: department.id)

      result = department.invalid_domains_present?
      expect(result).to eq(false)
    ensure
      department.destroy
    end
  end

  it 'domain with skip domain validation enabled' do
    begin
      department = FactoryBot.build(:itil_department, account_id: Account.current.id, name: Faker::Lorem.characters(number: 30))
      department.skip_domain_validation = true
      department_domain = department.department_domains.new(name: '@rec.com')
      department_domain.save

      result = department.send(:validate_domain_names)

      expect(result).to eq(nil)
    ensure
      department.destroy
    end
  end

  it 'department user configuration callback should safely handle incorrect users' do
    test_instance = @account.department_users.new(department_id: Faker::Number.number(digits: 5).to_i, user_id: Faker::Number.number(digits: 5).to_i)
    user = @account.users.first
    allow(test_instance).to receive(:user).and_return(user)
    allow(user).to receive(:populate_configuration).and_return(true)

    allow(user).to receive(:im_dependency_root).and_return(user)
    allow(user).to receive(:can_populate_configuration?).and_return(true)
    test_instance.safe_send(:update_dependency_im_configuration)

    allow(user).to receive(:im_dependency_root).and_return(nil)
    allow(user).to receive(:can_populate_configuration?).and_return(false)
    test_instance.safe_send(:update_dependency_im_configuration)
  end

  it 'callbacks for department user associations should not fail for invalid user' do
    test_instance = Itil::DepartmentUser.new
    test_instance.account_id = @account.id
    test_instance.department_id = @account.departments.order('id').first.id
    test_instance.user_id = Faker::Number.number
    expect { test_instance.safe_send(:update_dependency_im_configuration) }.not_to raise_error
  end

  it 'internal_url should return nil if domain is not present' do
    allow(Account.current).to receive(:er_sandbox_sdk?).and_return(false)
    department_configuration = described_class.new
    test_model = Account.current.departments.last
    instance_config = Account.current.instance_configurations.find_or_create_by(entity_id: test_model.id, entity_api_name: test_model.api_name, entity_type: 'Itil::Department', module_type: 'DepartmentConfiguration', workspace_api_name: Account.current.workspaces.find_by(display_id: 1).api_name, title: test_model.name)
    expect(department_configuration.internal_url(instance_config)).to eq("/itil/departments/#{test_model.id}")
  end

  it 'internal_url should return nil if domain is not present' do
    allow(Account.current).to receive(:er_sandbox_sdk?).and_return(false)
    allow(InstanceManagement::InstanceModulesConfiguration).to receive(:formserv_configurations).and_return(['DepartmentFieldConfiguration'])
    department_field_configuration = InstanceManagement::Modules::DepartmentFieldConfiguration.new
    test_model = Account.current.department_form_from_cache.fields.last
    instance_config = Account.current.instance_configurations.find_or_create_by(entity_id: test_model.id, entity_api_name: test_model.api_name, entity_type: 'DepartmentFormField', module_type: 'DepartmentFieldConfiguration', workspace_api_name: Account.current.workspaces.find_by(display_id: 1).api_name, title: test_model.name)
    expect(department_field_configuration.internal_url(instance_config)).to eq('/admin/department_fields')
  end

  private

  # Faker::Lorem.word can repeat or collide with existing departments' api_name (unique per account/workspace).
  def unique_department_entity_api_name
    "im_spec_dept_#{SecureRandom.hex(10)}"
  end

  def successful_import_model
    Account.current.departments.last
  end

  def import_config_item_in_target(module_handler, entity_api_name, model_hash, import_options = {})
    @target_account.make_current
    ActsAsTenant.current_tenant = @target_account
    @target_workspace.make_current
    record_by_api_name = module_handler.find_configs_by_api_names((@config_set_item&.entity_api_name || []))
    record = record_by_api_name.dig(entity_api_name) if record_by_api_name.present?
    @target_workspace.init_configuration_cache
    module_handler.import(record, entity_api_name, model_hash, import_options)
  ensure
    @source_account.make_current
    ActsAsTenant.current_tenant = @source_account
  end

  def expected_keys
    %i[name description domain_names custom_field head prime_user members skip_domain_validation]
  end

  def update_attribute_value
    [:name, Faker::Lorem.characters(number: 3)]
  end

  def new_model_data_from_source
    test_department = FactoryBot.build(:itil_department, account_id: Account.current.id)
    test_department.save
    test_department
  end

  def model_dependency_list
    %w[Agent Agent]
  end

  def new_model_data_with_dependency
    head = add_test_agent(Account.current)
    prime_user = add_test_agent(Account.current)
    test_department = FactoryBot.build(:itil_department, account_id: Account.current.id)
    test_department.head_id = head.id
    test_department.prime_user_id = prime_user.id
    test_department.save
    test_department
  end

  def field_data(field_type)
    {
      label: Faker::Name.name,
      type: DepartmentFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[field_type],
      default: false,
      deleted: false,
      required: false,
      visible: true,
      choices: []
    }
  end

  def model_for_api_name(name = nil)
    test_department = FactoryBot.build(:itil_department, account_id: Account.current.id, name: name || Faker::Lorem.characters(number: 30))
    test_department.save
    test_department
  end

  def model_scoper
    Account.current.departments
  end
end
