# frozen_string_literal: true
require_relative('../../../spec_helper')

RSpec.describe InstanceManagement::Modules::ProblemOlaPolicyConfiguration, instance_management: true do
  include GroupHelper

  it_should_behave_like :ConfigurationActions, {module_name: 'ProblemOlaPolicyConfiguration', _partial_status: false, _dependencies: false, global: true}

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  it "should return field_choice_module_type" do
    module_handler = InstanceManagement::Modules::ProblemOlaPolicyConfiguration.new
    module_handler.evaluate_on = 'problem_task_form'
    expect(module_handler.send(:field_choice_module_type)).to eq('Itil::ItTaskFormFieldChoiceConfiguration'.to_sym)
    module_handler.evaluate_on = 'problem'
    expect(module_handler.send(:field_choice_module_type)).to eq(:ProblemPicklistConfiguration)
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

  def create_new_ola_policy
    group = create_group(@account)

    ola_policy = FactoryBot.build(:ola_policies,
            { name: 'name test sla',
              description: Faker::Lorem.paragraph,
              account_id: Account.current.id,
              conditions: { all: [
                          { name: 'group_id', operator: 'is', value: group.id }
                        ]
                      },
               workspace_id: Workspace.current.display_id,
               parent_entity: OlaPolicy::Constants::PARENT_ENTITY_VALUE_TO_KEY_MAP['problem']
            }
          )
    ola_policy.save(validate: false)
    ola_policy.reload
  end

  def model_for_api_name(name = nil)
    ola_policy = FactoryBot.build(:ola_policies,
            { name: name || Faker::Name.name,
              description: Faker::Lorem.paragraph,
              account_id: Account.current.id,
              workspace_id: Workspace.current.display_id,
              parent_entity: OlaPolicy::Constants::PARENT_ENTITY_VALUE_TO_KEY_MAP['problem']
            }
          )
    ola_policy.conditions = ActionController::Parameters.new({ all: [] })
    ola_policy.save(validate: false)
    ola_policy.reload
  end

  def model_scoper
    Workspace.current.ws_ola_policies.where(parent_entity: OlaPolicy::Constants::PARENT_ENTITY_VALUE_TO_KEY_MAP['problem'])
  end

  def model_with_same_name(source_name)
    expect { model_for_api_name(source_name) }.to raise_error(ActiveRecord::RecordNotUnique)
  end
end
