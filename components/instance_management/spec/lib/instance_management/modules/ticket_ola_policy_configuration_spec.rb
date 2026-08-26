# frozen_string_literal: true
require_relative('../../../spec_helper')

RSpec.describe InstanceManagement::Modules::TicketOlaPolicyConfiguration, instance_management: true do
  include GroupHelper

  before do
    @account = @source_account
    @account.all_ticket_fields_from_cache.each do |field|
      field.workspace.make_current
      field.safe_send(:populate_configuration)
    end
  end

  it_should_behave_like :ConfigurationActions,
                       module_name: 'TicketOlaPolicyConfiguration',
                       _partial_status: false,
                       _dependencies: false,
                       global: true

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
    allow(InstanceManagement::InstanceModulesConfiguration).to receive(:fetch_configuration).with(:instance_configurations, :CONFIGURATIONS).and_return(InstanceManagement::Constants.const_get(:CONFIGURATIONS))
    allow(InstanceManagement::InstanceModulesConfiguration).to receive(:fetch_configuration).with(:formserv_configurations, :FORMSERV_CONFIGURATIONS).and_return(InstanceManagement::Constants.const_get(:FORMSERV_CONFIGURATIONS))
  end

  context 'internal url' do
    before(:each) do
      @source_workspace = @source_account.workspaces.primary_workspace
    end

    it 'returns internal url for dynamic model' do
      ola_policy = create_new_ola_policy
      instance_config = Account.current.instance_configurations.find_by(
        entity_api_name: ola_policy.api_name,
        module_type: 'TicketOlaPolicyConfiguration'
      )
      internal_url = described_class.new.internal_url(instance_config)
      expect(internal_url).to be_eql("/ws/#{ola_policy.workspace_id}/admin/ola_policies/#{ola_policy.id}/edit")
    ensure
      ola_policy.destroy
    end
  end

  it 'exports and imports during selective_sync' do
    ola = create_new_ola_policy
    obj = described_class.new
    res = obj.export(ola)
    api_name = ola.api_name
    ola.delete

    obj.operation_context = InstanceManagement::ConfigSet.operation_contexts[:selective_sync]
    obj.source_account_id = Account.current.id
    obj.source_workspace = Workspace.current
    obj.import(nil, api_name, res)
    ola_sync = Account.current.ola_policies.find_by(api_name: api_name)
    expect(ola_sync.present?).to be_eql(true)
  end

  describe '#resolve_escalation_value' do
    let(:user1) { FactoryBot.build(:user, id: 123) }
    let(:user2) { FactoryBot.build(:user, id: 456) }
    let(:agent_group1) { FactoryBot.build(:agent_group, id: 12) }
    let(:agent_group2) { FactoryBot.build(:agent_group, id: 24) }
    let(:model_hash) do
      {
        escalations: {
          'first_response' => {
            'level1' => {
              agents_id: %w[agent1 agent2],
              ag_list: [agent_group1.id, agent_group2.id]
            }
          }
        }
      }
    end

    before do
      allow(subject).to receive(:resolve)
        .with(:UserConfiguration, 'agent1').and_return(user1.id)
      allow(subject).to receive(:resolve)
        .with(:UserConfiguration, 'agent2').and_return(user2.id)
      allow(subject).to receive(:resolve)
        .with(:AgentGroupConfiguration, agent_group1.id).and_return(agent_group1.id)
      allow(subject).to receive(:resolve)
        .with(:AgentGroupConfiguration, agent_group2.id).and_return(agent_group2.id)
    end

    it 'resolves user and agent group IDs for escalations' do
      result = subject.send(:resolve_escalation_value, model_hash, 'first_response')
      escalation = result[:escalations]['first_response']['level1']

      expect(escalation[:agents_id]).to eq([user1.id, user2.id])
      expect(escalation[:ag_list]).to eq([agent_group1.id, agent_group2.id])
    end

    it 'returns original hash when escalation type is not present' do
      result = subject.send(:resolve_escalation_value, model_hash, 'resolution')
      expect(result).to eq(model_hash)
    end

    it 'converts escalations to ActionController::Parameters' do
      result = subject.send(:resolve_escalation_value, model_hash, 'first_response')
      expect(result[:escalations]).to be_a(ActionController::Parameters)
    end
  end

  describe '#field_choice_module_type' do
    before do
      allow(subject).to receive(:evaluate_on).and_return(evaluate_on)
    end

    context 'when evaluate_on is ticket_task_form' do
      let(:evaluate_on) { 'ticket_task_form' }

      it 'returns task form field choice configuration type' do
        expect(subject.send(:field_choice_module_type))
          .to eq(:'Itil::ItTaskFormFieldChoiceConfiguration')
      end
    end

    context 'when evaluate_on is not ticket_task_form' do
      let(:evaluate_on) { 'something_else' }

      it 'returns ticket picklist configuration type' do
        expect(subject.send(:field_choice_module_type))
          .to eq(:TicketPicklistConfiguration)
      end
    end
  end

  describe '#fetch_picklist' do
    let(:field) { double('Field') }
    let(:field_value) { 'test_value' }
    let(:fetch_type) { :id }

    before do
      allow(subject).to receive(:evaluate_on).and_return(evaluate_on)
      allow(subject).to receive(:module_name).and_return(:ticket)
    end

    context 'when evaluate_on is ticket_task_form' do
      let(:evaluate_on) { 'ticket_task_form' }
      let(:choice) { double('Choice', entity_api_name: field_value, id: 123) }

      before do
        allow(field).to receive(:choices).and_return([choice])
      end

      it 'finds choice by entity_api_name' do
        expect(subject.send(:fetch_picklist, field, field_value, fetch_type)).to eq(123)
      end

      it 'returns nil when choice not found' do
        expect(subject.send(:fetch_picklist, field, 'non_existent', fetch_type)).to be_nil
      end
    end

    context 'when evaluate_on is not ticket_task_form' do
      let(:evaluate_on) { 'something_else' }

      it 'calls parent class fetch_picklist with same arguments' do
        allow_any_instance_of(InstanceManagement::Modules::TicketSlaPolicyConfiguration)
          .to receive(:fetch_picklist).with(field, field_value, fetch_type).and_return('test_result')

        result = subject.send(:fetch_picklist, field, field_value, fetch_type)

        expect(result).to eq('test_result')
      end
    end
  end

  describe '#fallback_url' do
    it 'returns the SLA policies URL for the workspace' do
      workspace_id = 123
      expected_url = "/ws/#{workspace_id}/admin/sla_policies"

      expect(subject.send(:fallback_url, workspace_id)).to eq(expected_url)
    end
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
    source = Helpdesk::TicketSource.last
    task_field = Account.current.ticket_task_form.create_field(field_data, true)
    task_field.safe_send(:populate_configuration)
    ola_policy = FactoryBot.build(
      :ola_policies,
      name: 'name test sla',
      description: Faker::Lorem.paragraph,
      account_id: Account.current.id,
      conditions: {
        all: [
          { name: 'group_id', operator: 'is', value: group.id },
          { name: 'source', operator: 'is', value: source.id },
          {
            name: task_field.name,
            operator: 'is',
            value: task_field.choices.first.id,
            evaluate_on: 'ticket_task_form'
          }
        ]
      },
      workspace_id: Workspace.current.display_id
    )
    ola_policy.save(validate: false)
    ola_policy.reload

    ola_details = FactoryBot.build(
      :ola_details,
      resolution_time: 900,
      account_id: @account.id,
      override_bhrs: 'false',
      escalation_enabled: '1',
      sla_policy_id: ola_policy.id
    )
    ola_details.save(validate: false)
    ola_policy.reload
  end

  def field_data
    choice1_name = Faker::Lorem.word
    choice2_name = Faker::Lorem.word
    {
      label: Faker::Name.name,
      type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown],
      default: false,
      deleted: false,
      required: false,
      visible: true,
      field_options: {},
      choices: [
        {
          internal_name: choice1_name,
          value: choice1_name,
          position: 1
        },
        {
          internal_name: choice2_name,
          value: choice2_name,
          position: 2
        }
      ]
    }
  end

  def model_for_api_name(name = nil)
    ola_policy = FactoryBot.build(
      :ola_policies,
      name: name || Faker::Name.name,
      description: Faker::Lorem.paragraph,
      account_id: Account.current.id,
      workspace_id: Workspace.current.display_id
    )
    ola_policy.conditions = ActionController::Parameters.new(all: [])
    ola_policy.save(validate: false)
    ola_policy.reload
  end

  def model_scoper
    Workspace.current.ws_ola_policies.where(
      parent_entity: OlaPolicy::Constants::PARENT_ENTITY_VALUE_TO_KEY_MAP['ticket']
    )
  end

  def model_with_same_name(source_name)
    expect { model_for_api_name(source_name) }.to raise_error(ActiveRecord::RecordNotUnique)
  end
end
