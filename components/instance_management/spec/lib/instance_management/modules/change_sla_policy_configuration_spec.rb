# frozen_string_literal: true
require_relative('../../../spec_helper')

RSpec.describe InstanceManagement::Modules::ChangeSlaPolicyConfiguration, instance_management: true do
  include GroupHelper
  include Itil::AdminHelper
  include WorkspaceHelper
  include Itil::ChangeHelper

  before do
    @account = @source_account
    @account.all_change_fields_from_cache.each do |field|
      field.workspace.make_current
      field.safe_send(:populate_configuration)
    end
  end

  it_should_behave_like :ConfigurationActions, {module_name: 'ChangeSlaPolicyConfiguration', _partial_status: false, _partial_status: false, global: true}

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  it "should return field_choice_module_type" do
    module_handler = InstanceManagement::Modules::ChangeSlaPolicyConfiguration.new
    expect(module_handler.send(:field_choice_module_type)).to eq(:ChangePicklistConfiguration)
  end

  private

  def successful_import_model
    create_new_change_sla_policy
  end

  def expected_keys
    %i[name description is_default escalations conditions active deleted policy_type policy_type position parent_entity sla_details_attributes]
  end

  def update_attribute_value
    [:name, Faker::Name.name]
  end

  def new_model_data_from_source
    create_new_change_sla_policy
  end

  def create_new_change_sla_policy(account = @account, workspace = Workspace.primary_workspace)
    workspace = Workspace.primary_workspace
    workspace.make_current
    department = account.departments.first
    vendor = account.itil_vendors.first
    lookup_field = create_change_lookup_field(data_source: 6)
    sla_policy = FactoryBot.build(:sla_policies,
                                   { name: "name test sla change #{rand}",
                                     description: Faker::Lorem.paragraph,
                                     account_id: account.id,
                                     conditions: { all: [
                                                     { name: 'department', operator: 'is', value: department.id },
                                                     { name: lookup_field.name, operator: 'is', value: vendor.id, evaluate_on: 'change', getter: 'lookup_fields', column_name: 'lf_bigint_01', data_source: 'vendors', field_type: 'custom_lookup'}
                                                   ]
                                                   },
                                     workspace_id: Workspace.current.display_id,
                                     parent_entity: Sla::PolicyConstants::PARENT_ENTITY[:change]
                                     }
                                   )
    sla_policy.save(validate: false)
    details = { "4": { level: "urgent" }, "3": { level: "high" }, "2": { level: "medium" }, "1": { level:"low" } }
    details.each_pair do |k, v|
      sla_details = FactoryBot.build(:sla_details, name: "SLA for #{v[:level]} priority", priority: "#{k}", response_time: "900",
                                      resolution_time: "900", account_id: account.id, override_bhrs: "false",
                                      escalation_enabled: "1", sla_policy_id: sla_policy.id)
      sla_details.save(validate: false)
    end
    sla_policy.reload
  end

  def model_dependency_list
    ['Itil::Department']
  end

  def new_model_data_with_dependency
    create_new_change_sla_policy(Account.current, Workspace.current)
  end

  def model_for_api_name(name = nil)
    sla_policy = FactoryBot.build(:sla_policies,
            { name: name || Faker::Name.name,
              description: Faker::Lorem.paragraph,
              account_id: account.id,
              workspace_id: Workspace.current.display_id,
              parent_entity: Sla::PolicyConstants::PARENT_ENTITY[:change]
            }
          )
    sla_policy.conditions = ActionController::Parameters.new({ all: [] })
    sla_policy.save(validate: false)
    sla_policy
  end

  def model_scoper
    Workspace.current.ws_sla_policies.where(parent_entity: Sla::PolicyConstants::PARENT_ENTITY[:change])
  end

  def model_with_same_name(source_name)
    expect { model_for_api_name(source_name) }.to raise_error(ActiveRecord::RecordNotUnique)
  end
end
