# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe InstanceManagement::Modules::AgentGroupConfiguration, instance_management: true do

  include GroupHelper
  include BusinessCalendarsHelper

  let(:instance) { described_class.new }
  let(:workspace) { Workspace.primary_workspace }
  let(:group) { create_group(Account.current, { workspace_id: workspace.display_id }) }

  before_all do
    Workspace.primary_workspace.make_current
  end

  it_should_behave_like :ConfigurationActions, {module_name: 'AgentGroupConfiguration', _partial_status: false, _dependencies: false, global: false}

  before do
    allow(InstanceManagement::InstanceModulesConfiguration).to receive(:fetch_configuration).with(:instance_configurations, :CONFIGURATIONS).and_return(InstanceManagement::Constants.const_get(:CONFIGURATIONS))
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  describe '#scoper' do
    it 'returns workspace groups with business calendar and agent groups' do
      result = instance.scoper
      expect(result).to eq(Workspace.current.groups.includes(%i[business_calendar agent_groups]))
    end
  end

  describe '#find_config_by_api_name' do
    let(:api_name) { 'test_group_api_name' }
    let(:group) { create_group(Account.current, { api_name: api_name }) }

    before do
      group # Create the group
    end

    it 'finds group by api_name' do
      result = instance.find_config_by_api_name(group.api_name)
      expect(result).to eq(group)
    end

    it 'returns nil for non-existent api_name' do
      result = instance.find_config_by_api_name('non_existent_api_name')
      expect(result).to be_nil
    end
  end

  describe '#import' do
    let(:api_name) { 'test_group_api_name' }
    let(:business_calendar) { create_business_calendar({ account: Account.current }) }
    let(:escalate_to_user) { add_test_agent(Account.current) }
    let(:agent) { add_test_agent(Account.current) }

    let(:model_hash) do
      {
        name: 'Test Group',
        description: 'Test Description',
        business_calendar: business_calendar.api_name,
        escalate_to: escalate_to_user.api_name,
        agent_groups: [
          {
            user_api_name: agent.api_name,
            leader: true,
            observer: false
          }
        ]
      }
    end

    before do
      allow(Account.current).to receive(:default_friendly_email).and_return('default@example.com')
    end

    context 'when creating a new group' do
      it 'creates group with correct attributes' do

        result = instance.import(nil, api_name, model_hash)

        expect(result[0]).to eq(1)
        created_group = result[2]
        expect(created_group.name).to eq(model_hash[:name])
        expect(created_group.description).to eq(model_hash[:description])
        expect(created_group.business_calendar_id).to eq(business_calendar.id)
        expect(created_group.escalate_to).to eq(escalate_to_user.id)
      end

      it 'creates agent group mappings correctly' do
        result = instance.import(nil, api_name, model_hash)
        created_group = result[2]

        agent_group = created_group.agent_groups.first
        expect(agent_group.user_id).to eq(agent.id)
        expect(agent_group.leader).to be true
        expect(agent_group.observer).to be false
      end

      context 'when workspace config migration is true' do
        before do
          allow(instance).to receive(:workspace_config_migration?).and_return(true)
        end

        it 'appends workspace api_name to group api_name' do
          instance.source_workspace = Workspace.current
          result = instance.import(nil, api_name, model_hash)
          expect(result[2].api_name).to eq("#{api_name}_#{Workspace.current.api_name}")
        end

        it 'prepends workspace name to group name' do
          instance.source_workspace = Workspace.current
          result = instance.import(nil, api_name, model_hash)
          expect(result[2].name).to eq("#{Workspace.current.name}-#{model_hash[:name]}")
        end
      end
    end

    context 'when updating existing group' do
      let!(:existing_group) { create_group(Account.current, { api_name: api_name }) }

      it 'updates existing group attributes' do
        instance.source_workspace = Workspace.current
        result = instance.import(existing_group, api_name, model_hash)

        expect(result[0]).to eq(1)
        updated_group = result[2]
        expect(updated_group.id).to eq(existing_group.id)
        expect(updated_group.name).to eq(model_hash[:name])
        expect(updated_group.business_calendar_id).to eq(business_calendar.id)
      end

      it 'updates agent group mappings' do
        result = instance.import(existing_group, api_name, model_hash)
        updated_group = result[2]

        expect(updated_group.agent_groups.count).to eq(1)
        agent_group = updated_group.agent_groups.first
        expect(agent_group.user_id).to eq(agent.id)
        expect(agent_group.leader).to be true
      end
    end
  end

  describe '#export' do
    it 'calls GroupBlueprint.render_as_hash' do
      model = double('Group')
      expect(GroupBlueprint).to receive(:render_as_hash).with(model, view: :config_export)
      instance.export(model)
    end
  end

  describe 'edge cases for import/transform_agent_groups' do
    let(:api_name) { 'test_group_api_name' }
    let(:business_calendar) { create_business_calendar({ account: Account.current }) }
    let(:escalate_to_user) { add_test_agent(Account.current) }
    let(:model_hash) do
      {
        name: 'Test Group',
        business_calendar: business_calendar.api_name,
        escalate_to: escalate_to_user.api_name,
        agent_groups: agent_groups
      }
    end

    before do
      allow(Account.current).to receive(:default_friendly_email).and_return('default@example.com')
    end

    context 'when agent_groups is empty' do
      let(:agent_groups) { [] }
      it 'handles empty agent_groups gracefully' do
        expect { instance.import(nil, api_name, model_hash) }.not_to raise_error
      end
    end

    context 'when agent_group has missing user_api_name' do
      let(:agent_groups) { [{ leader: true }] }
      it 'skips agent_group without user_api_name' do
        expect { instance.import(nil, api_name, model_hash) }.not_to raise_error
      end
    end
  end

  describe 'private url helpers' do
    let(:group) { double('Group', id: 42, workspace_id: 7) }
    it 'returns correct construct_hyperlink' do
      expect(instance.send(:construct_hyperlink, group)).to eq('/ws/7/admin/agent_groups/42/edit')
    end
    it 'returns correct fallback_url' do
      expect(instance.send(:fallback_url, 7)).to eq('/ws/7/admin/agent_groups')
    end
  end

  private

  def successful_import_model
    create_group(@source_account, {workspace_id: Workspace.current.display_id})
  end

  def expected_keys
    %i[name description email_on_assign assign_time ticket_assign_type type observer_notification restricted approval_required business_function escalate_to business_calendar agent_groups]
  end

  def update_attribute_value
    [:name, Faker::Name.name]
  end

  def new_model_data_from_source
    create_group(@source_account, {workspace_id: Workspace.current.display_id})
  end

  def model_dependency_list
    %w[Agent BusinessCalendar]
  end

  def new_model_data_with_dependency
    businesss_calendar = create_business_calendar({ account: Account.current })
    test_agent = add_test_agent(Account.current)
    escalate_to = add_test_agent(Account.current)
    group = create_group_with_agents(Account.current, { agent_list: [test_agent.id, escalate_to.id], business_calendar_id: businesss_calendar.id, escalate_to: escalate_to.id })
    group
  end

  def model_for_api_name(name = nil)
    create_group(Account.current, { create_new: true, workspace_id: Workspace.current.display_id, name: name || Faker::Lorem.characters(number: 30)})
  end

  def model_scoper
    Workspace.current.groups
  end
end
