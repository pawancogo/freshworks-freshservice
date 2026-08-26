# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ::InstanceManagement::ConfigurationConcern, instance_management: true, type: :model do
  include Ticket::TicketFieldsTestHelper

  class UserModel < ApplicationRecord
    include ::InstanceManagement::ConfigurationConcern
    self.table_name = :users
    self.primary_key = :id

    alias_attribute :title , :name
    alias_attribute :api_name, :name
  end

  class SlaModel < ApplicationRecord
    include ::InstanceManagement::ConfigurationConcern
    self.table_name = :sla_policies
    self.primary_key = :id

    alias_attribute :title , :name
    alias_attribute :api_name, :name
  end

  before_all do
    create_base_workspaces
    Account.current.clear_global_workspace_cache
    Account.current.clear_workspaces_from_cache
    @account.make_current
    @agent.make_current
  end

  before do
    Account.current.features.instance_management.create
    Account.current.features.instance_management_enable.create
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:can_populate_configuration?).and_return(true)
  end

  describe '#populate_configuration' do
    let(:user) { UserModel.new(name: 'Api_test_workspace', persistence_token: 'asdwerKAsdWEaASD', email: 'test_email@email.com', account_id: @account.id) }
    let(:sla) { SlaModel.new(name: 'Api_sla_workspace', account_id: @account.id) }

    before(:each) do
      InstanceManagement::InstanceConfiguration.destroy_all
    end

    after(:each) do
      InstanceManagement::InstanceConfiguration.destroy_all
    end

    it 'creates an instance configuration with the correct parameters - user' do
      allow_any_instance_of(Workspace).to receive(:api_name).and_return(:global)
      user.save
      response = InstanceManagement::InstanceConfiguration.find_by(entity_api_name: user.api_name)
      expect(response.present?).to be(true)
      user.reload
      user.destroy
    end

    it 'creates an instance configuration with the correct parameters - sla' do
      allow_any_instance_of(Workspace).to receive(:api_name).and_return(:global)
      sla.save
      response = InstanceManagement::InstanceConfiguration.find_by(entity_api_name: sla.api_name)
      expect(response.present?).to be(true)
      sla.update(name: 'sla_name')
      response = InstanceManagement::InstanceConfiguration.find_by(entity_api_name: sla.api_name)
      expect(response.title).to eq('sla_name')
      sla.update(deleted: true)
      response = InstanceManagement::InstanceConfiguration.find_by(entity_api_name: sla.api_name)
      expect(response.present?).to be(false)
      sla.destroy
    end

    it 'rescues and logs any errors' do
      allow_any_instance_of(InstanceManagement::InstanceConfiguration).to receive(:save).and_raise(RuntimeError, 'Some error')
      user.save
      response = InstanceManagement::InstanceConfiguration.find_by(entity_api_name: user.api_name)
      expect(response.present?).to be(false)
    end

    it 'should not enqueue dependency computation worker if redis is set and skip_im_dep_comp is true' do
      test_instance = Object.new.extend(::InstanceManagement::ConfigurationConcern)
      instance_config = InstanceManagement::InstanceConfiguration.new(entity_api_name: Time.now.to_i.to_s, module_type: 'LocationConfiguration', workspace_api_name: 'it:it', entity_type: 'Cmdb::Location')
      allow(test_instance).to receive(:set_compute_dependencies_enqueued_keys).and_return(true)
      allow(BaseRedis).to receive(:key_exists?).and_return(true)
      allow(RequestStore.store).to receive(:[]) do |key|
        case key
        when :skip_im_dep_comp then true
        when :force_comp_dep then false
        end
      end
      expect(SidekiqWorker).not_to receive(:enqueue).with(InstanceManagement::ComputeDependenciesWorker, anything)
      test_instance.safe_send(:compute_dependencies, instance_config)
    end

    it 'should enqueue a duplicate dependency computation worker if force_comp_dep is true' do
      expect { InstanceManagement::Utils.force_comp_dep }.to raise_error

      test_instance = Object.new.extend(::InstanceManagement::ConfigurationConcern)
      instance_config = InstanceManagement::InstanceConfiguration.new(entity_api_name: Time.now.to_i.to_s, module_type: 'LocationConfiguration', workspace_api_name: 'it:it', entity_type: 'Cmdb::Location')
      allow(test_instance).to receive(:set_compute_dependencies_enqueued_keys).and_return(true)
      allow(BaseRedis).to receive(:key_exists?).and_return(true)
      allow(RequestStore.store).to receive(:[]) do |key|
        case key
        when :skip_im_dep_comp then true
        when :force_comp_dep then true
        end
      end
      expect(SidekiqWorker).to receive(:enqueue).with(InstanceManagement::ComputeDependenciesWorker, anything).and_return(Faker::Number.number)
      test_instance.safe_send(:compute_dependencies, instance_config)
    end

    it 'should validate fetch_global_workspace method' do
      sample_model = Account.current.ticket_fields.last

      result = sample_model.send(:fetch_global_workspace)
      expect(result.present?).to eq(true)

      sample_model.send(:ws_id)
      sample_model.workspace_id = nil
      sample_model.send(:ws_id)

      allow_any_instance_of(Account).to receive(:global_workspace_from_cache).and_return(nil)
      result = sample_model.send(:fetch_global_workspace)
      expect(result.present?).to eq(false)
    end

    it 'should validate workspace_api_name method' do
      sample_model = Account.current.ticket_fields.last

      valid_ws_id = Account.current.workspaces.primary_workspace.display_id
      result = sample_model.send(:workspace_api_name, valid_ws_id)

      expect(result.present?).to eq(true)

      invalid_ws_id = Account.current.workspaces.maximum(:display_id) + 1
      result = sample_model.send(:workspace_api_name, invalid_ws_id)

      expect(result.present?).to eq(false)
    end

    it 'should validate bulk_config_values' do
      @account = Account.current
      p_ws = Account.current.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
      p_ws.make_current
      field_name = Faker::Lorem.characters(number: 30)
      ticket_dp = create_custom_field_dropdown(field_name, Array.new(5) { Faker::Lorem.characters(number: 7) }, true, p_ws.display_id)
      ticket_dp.reload

      ticket_dp.api_name = nil
      ticket_dp.save(validate: false)

      fields = Account.current.ticket_fields.all

      result = Helpdesk::TicketField.send(:bulk_config_values, fields)

      expect(result.present?).to eq(true)
    end
  end

  describe '#remove_configuration' do
    let(:user) { UserModel.new(name: 'Api_test_workspace', persistence_token: 'asdwerKAsdWEaASD', email: 'test_email@email.com', account_id: @account.id) }

    before(:each) do
      InstanceManagement::InstanceConfiguration.destroy_all
    end

    after(:each) do
      user.destroy
      InstanceManagement::InstanceConfiguration.destroy_all
    end

    it 'creates an instance configuration with the correct parameters' do
      user.save
      user.destroy
      response = InstanceManagement::InstanceConfiguration.find_by(entity_api_name: user.api_name)
      expect(response.present?).to be(false)
    end

    it 'returns early if entity_api_name is blank' do
      user.api_name = nil
      user.remove_configuration
      expect(@account.instance_configurations).not_to receive(:find_by)
    end

    it 'rescues and logs any errors' do
      user.save
      user.reload
      allow_any_instance_of(InstanceManagement::InstanceConfiguration).to receive(:find_by).and_raise(RuntimeError, 'Some error')
      user.remove_configuration
      response = InstanceManagement::InstanceConfiguration.find_by(entity_api_name: user.api_name)
      expect(response.present?).to be(false)
    end

    it 'workspace if changed and workspace exist' do
      allow_any_instance_of(UserModel).to receive(:workspace_changed?).and_return(true)
      allow_any_instance_of(UserModel).to receive(:saved_change_to_workspace_id).and_return([1, 1])
      user.name = "#{user.name} updated"
      user.save
      user.reload
      response = InstanceManagement::InstanceConfiguration.find_by(entity_api_name: user.api_name)
      expect(response.present?).to be(true)
    end

    it 'workspace if changed and workspace does not exist' do
      allow_any_instance_of(UserModel).to receive(:workspace_changed?).and_return(true)
      allow_any_instance_of(UserModel).to receive(:saved_change_to_workspace_id).and_return([4, 1])
      user.name = "#{user.name} updated"
      user.save
      user.reload
      response = InstanceManagement::InstanceConfiguration.find_by(entity_api_name: user.api_name)
      expect(response.present?).to be(true)
    end
  end
end
