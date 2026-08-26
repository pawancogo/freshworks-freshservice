# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe InstanceManagement::Modules::CabConfiguration, instance_management: true do
  it_should_behave_like :ConfigurationActions, { module_name: 'CabConfiguration', _partial_status: false, _dependencies: false, global: true }

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  private

  def successful_import_model
    new_model_data_from_source
  end

  def expected_keys
    %i[name description user_api_names]
  end

  def update_attribute_value
    [:name, Faker::Name.name]
  end

  def new_model_data_from_source
    cab_group = FactoryBot.build(:itil_cab, account_id: Account.current.id)
    cab_group.save
    cab_group
  end

  def model_dependency_list
    %w[Agent]
  end

  def new_model_data_with_dependency
    test_agent = add_test_agent(Account.current)
    cab_group = FactoryBot.build(:itil_cab, account_id: Account.current.id)
    cab_group.user_ids = [test_agent.id]
    cab_group.save
    cab_group
  end

  def model_for_api_name(name = nil)
    cab_group = FactoryBot.build(:itil_cab, account_id: Account.current.id, name: name || Faker::Lorem.words(number: 1).join)
    cab_group.save
    cab_group
  end

  def model_scoper
    Account.current.cabs
  end

  let(:configuration) { described_class.new }
  let(:account) { Account.current }

  describe '#transform_cab_members' do
    let(:group) { instance_double('Itil::Cab', new_record?: false) }
    let(:agent_group1) { instance_double('Itil::AgentGroup', user_id: 1, id: 100) }
    let(:agent_group2) { instance_double('Itil::AgentGroup', user_id: 2, id: 200) }
    let(:model_hash) { { user_api_names: %w[user1_api_name user2_api_name invalid_user] } }

    before do
      allow(group).to receive(:agent_groups).and_return([agent_group1, agent_group2])
    end

    context 'when group is an existing record' do
      it 'transforms user api names to agent groups attributes' do
        allow(configuration).to receive(:resolve).with(:UserConfiguration, 'user1_api_name').and_return(1)
        allow(configuration).to receive(:resolve).with(:UserConfiguration, 'user2_api_name').and_return(2)
        allow(configuration).to receive(:resolve).with(:UserConfiguration, 'invalid_user').and_return(nil)

        configuration.send(:transform_cab_members, group, model_hash)

        expect(model_hash[:agent_groups_attributes]).to contain_exactly(
          { id: 100, user_id: 1 },
          { id: 200, user_id: 2 }
        )
        expect(model_hash).not_to include(:user_api_names)
      end
    end

    context 'when group is a new record' do
      let(:group) { instance_double('Itil::Cab', new_record?: true) }

      it 'transforms user api names to agent groups attributes without ids' do
        allow(configuration).to receive(:resolve).with(:UserConfiguration, 'user1_api_name').and_return(1)
        allow(configuration).to receive(:resolve).with(:UserConfiguration, 'user2_api_name').and_return(2)
        allow(configuration).to receive(:resolve).with(:UserConfiguration, 'invalid_user').and_return(nil)

        configuration.send(:transform_cab_members, group, model_hash)

        expect(model_hash[:agent_groups_attributes]).to contain_exactly(
          { id: nil, user_id: 1 },
          { id: nil, user_id: 2 }
        )
        expect(model_hash).not_to include(:user_api_names)
      end
    end

    it 'skips invalid user api names' do
      allow(configuration).to receive(:resolve).with(:UserConfiguration, 'user1_api_name').and_return(nil)
      allow(configuration).to receive(:resolve).with(:UserConfiguration, 'user2_api_name').and_return(nil)
      allow(configuration).to receive(:resolve).with(:UserConfiguration, 'invalid_user').and_return(nil)

      configuration.send(:transform_cab_members, group, model_hash)

      expect(model_hash[:agent_groups_attributes]).to be_empty
      expect(model_hash).not_to include(:user_api_names)
    end
  end

  describe '#workspace_based_condition' do
    it 'returns an empty hash' do
      expect(configuration.send(:workspace_based_condition)).to eq({})
    end
  end

  describe '#construct_hyperlink' do
    let(:cab) { instance_double('Itil::Cab', id: 123) }

    it 'returns the correct hyperlink format' do
      result = configuration.send(:construct_hyperlink, cab)
      expect(result).to eq('/itil/cabs/123/edit')
    end
  end

  describe '#fallback_url' do
    it 'returns the correct fallback url' do
      result = configuration.send(:fallback_url, 456)
      expect(result).to eq('/itil/cabs')
    end

    it 'ignores the workspace_id parameter' do
      expect(configuration.send(:fallback_url, 123)).to eq(configuration.send(:fallback_url, 456))
    end
  end
end
