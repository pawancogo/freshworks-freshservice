# frozen_string_literal: true
require_relative(InstanceManagement::Engine.root.join('spec/spec_helper'))
require Sla::Engine.root.join('spec/support/sla_policy_helper')

RSpec.describe InstanceManagement::Modules::ProblemSlaPolicyConfiguration, instance_management: true do
  include GroupHelper
  include Itil::AdminHelper
  include WorkspaceHelper
  include Itil::ProblemHelper
  include SlaPolicyHelper

  before do
    @account = @source_account
  end

  it_should_behave_like :ConfigurationActions, { module_name: 'ProblemSlaPolicyConfiguration', _partial_status: false, _partial_status: false, global: true }

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  it 'should return construct_hyperlink' do
    allow(Account.current).to receive(:default_friendly_email).and_return('default@example.com')
    model = create_new_problem_sla_policy
    expect(subject.send(:construct_hyperlink, model)).to eql("/ws/#{model.workspace_id}/admin/problem_sla_policies/#{model.id}/edit")
  end

  private

  def successful_import_model
    create_new_problem_sla_policy
  end

  def expected_keys
    %i[name description is_default escalations conditions active deleted policy_type policy_type position parent_entity sla_details_attributes]
  end

  def update_attribute_value
    [:name, Faker::Name.name]
  end

  def new_model_data_from_source
    create_new_problem_sla_policy
  end

  def create_new_problem_sla_policy(account = @account, workspace = Workspace.primary_workspace)
    workspace.make_current
    department = account.departments.first
    text_field = create_problem_text_field(workspace.display_id)
    Itil::CustomFormFieldWsMapping.where(workspace_id: workspace.display_id).delete_all
    create_pcr_field_mapping(account.id, { workspace_id: workspace.display_id, type: 'Itil::ProblemField' })

    create_sla_policy({ name: "name test sla problem #{rand}",
                        description: Faker::Lorem.paragraph,
                        account_id: account.id,
                        conditions: { all: [
                          { name: 'department_id', operator: 'is', value: department.id },
                          { name: text_field.name, operator: 'is', value: 'test' }
                        ]
                        },
                        workspace_id: Workspace.current.display_id,
                        parent_entity: Sla::PolicyConstants::PARENT_ENTITY[:problem]
                      })
  end

  def model_dependency_list
    %w[Itil::Department Itil::ProblemField Agent Group]
  end

  def new_model_data_with_dependency
    create_new_problem_sla_policy(Account.current, Workspace.current)
  end

  def model_for_api_name(name = nil)
    sla_policy = FactoryBot.build(:sla_policies,
            { name: name || Faker::Name.name,
              description: Faker::Lorem.paragraph,
              account_id: account.id,
              workspace_id: Workspace.current.display_id,
              parent_entity: Sla::PolicyConstants::PARENT_ENTITY[:problem]
            }
          )
    sla_policy.conditions = ActionController::Parameters.new({ all: [] })
    sla_policy.save(validate: false)
    sla_policy
  end

  def model_scoper
    Workspace.current.ws_sla_policies.where(parent_entity: Sla::PolicyConstants::PARENT_ENTITY[:problem])
  end

  def model_with_same_name(source_name)
    expect { model_for_api_name(source_name) }.to raise_error(ActiveRecord::RecordNotUnique)
  end
end
