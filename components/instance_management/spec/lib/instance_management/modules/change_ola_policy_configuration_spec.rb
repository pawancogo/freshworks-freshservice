# frozen_string_literal: true
require_relative('../../../spec_helper')

RSpec.describe InstanceManagement::Modules::ChangeOlaPolicyConfiguration, instance_management: true do
  include GroupHelper
  include Itil::AdminHelper
  include WorkspaceHelper

  before(:each) do
    @account = @source_account
    @account.all_change_fields_from_cache.each do |field|
      field.workspace.make_current
      field.safe_send(:populate_configuration)
    end
  end

  it_should_behave_like :ConfigurationActions, {module_name: 'ChangeOlaPolicyConfiguration', _partial_status: false, _dependencies: false, global: true}

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  it "should return field_choice_module_type" do
    module_handler = InstanceManagement::Modules::ChangeOlaPolicyConfiguration.new
    module_handler.evaluate_on = 'change_task_form'
    expect(module_handler.send(:field_choice_module_type)).to eq('Itil::ItTaskFormFieldChoiceConfiguration'.to_sym)

    module_handler.evaluate_on = 'change'
    expect(module_handler.send(:field_choice_module_type)).to eq(:ChangePicklistConfiguration)
  end

  private

  def successful_import_model
    create_new_ola_policy
  end

  def expected_keys
    %i[name description is_default escalations conditions active deleted policy_type policy_type position parent_entity ola_details_attributes]
  end

  def update_attribute_value
    [:name, Faker::Name.name]
  end

  def new_model_data_from_source
    create_new_ola_policy
  end

  def create_new_ola_policy(account = @account)
    workspace = Workspace.primary_workspace
    workspace.make_current
    group = create_group(account)
    text_field = create_custom_field('change', {field_type: 'custom_text', workspace_id: Workspace.current.id })
    create_pcr_field_mapping(account.id, { workspace_id: workspace.display_id })
    Workspace.primary_workspace.make_current
    clear_ws_itil_field_cache(workspace)

    ola_policy = FactoryBot.build(:ola_policies,
            { name: 'name test sla',
              description: Faker::Lorem.paragraph,
              account_id: Account.current.id,
              conditions: { all: [
                          { name: 'group_id', operator: 'is', value: group.id },
                          { name: text_field.name, operator: 'is', field_type: :custom_text, value: 'test text' }
                        ]
                      },
               workspace_id: Workspace.current.display_id,
               parent_entity: OlaPolicy::Constants::PARENT_ENTITY_VALUE_TO_KEY_MAP['change']
            }
          )
    ola_policy.save(validate: false)
    ola_policy.reload
  end

  def model_dependency_list
    ['Group']
  end

  def new_model_data_with_dependency
    create_new_ola_policy(Account.current)
  end

  def model_for_api_name(name = nil)
    ola_policy = FactoryBot.build(:ola_policies,
            { name: name || Faker::Name.name,
              description: Faker::Lorem.paragraph,
              account_id: Account.current.id,
              workspace_id: Workspace.current.display_id,
              parent_entity: OlaPolicy::Constants::PARENT_ENTITY_VALUE_TO_KEY_MAP['change']
            }
          )
    ola_policy.conditions = ActionController::Parameters.new({ all: [] })
    ola_policy.save(validate: false)
    ola_policy.reload
  end

  def model_scoper
    Workspace.current.ws_ola_policies.where(parent_entity: OlaPolicy::Constants::PARENT_ENTITY_VALUE_TO_KEY_MAP['change'])
  end

  def model_with_same_name(source_name)
    expect { model_for_api_name(source_name) }.to raise_error(ActiveRecord::RecordNotUnique)
  end
end
