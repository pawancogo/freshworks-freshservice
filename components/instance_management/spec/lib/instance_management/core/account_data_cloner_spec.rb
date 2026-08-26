# frozen_string_literal: true
require_relative '../../../spec_helper'
RSpec.describe InstanceManagement::Core::AccountDataCloner, instance_management: true do
  include UsersHelper

  it 'should test basic instance cloner' do
    allow_any_instance_of(Account).to receive(:default_friendly_email).and_return('default@example.com')
    current_user_email = @source_account.users.where(helpdesk_agent: true).first.email
    @target_account.make_current
    add_agent(@target_account, {email: current_user_email})
    @source_account.make_current
    InstanceManagement::Core::AccountDataCloner.new.clone(cloned_instance: @target_cloned_instance, current_user_email: current_user_email)
    expect(InstanceManagement::ConfigSet.find_by(source_account_id: @source_account.id, target_account_id: @target_account.id, operation_type: :export_set, operation_context: :clone_account).status).to eql('completed')
  end

  it 'should not export import for same account' do
    current_user_email = @source_account.users.where(helpdesk_agent: true).first.email
    @target_account.make_current
    expect(Rails.logger).to receive(:error).at_least(:once)
    InstanceManagement::Core::AccountDataCloner.new.clone(cloned_instance: @target_cloned_instance, current_user_email: current_user_email)
  end

  def setup_data_cloner
    @current_user_email = @source_account.users.where(helpdesk_agent: true).first.email
    @target_account.make_current
    add_agent(@target_account, { email: @current_user_email })
    @source_account.make_current
    InstanceManagement::Core::AccountDataCloner.new
  end

  it 'should skip Export & Import if sandbox flag is enabled' do
    allow_any_instance_of(Account).to receive(:default_friendly_email).and_return('default@example.com')
    class_obj = setup_data_cloner
    allow(Account.current).to receive(:er_sandbox_sdk?).and_return(true)
    allow(Rails.logger).to receive(:info)
    class_obj.clone(cloned_instance: @target_cloned_instance, current_user_email: @current_user_email)
    expect(Rails.logger).to have_received(:info).with(/Remote services were initiated - skipping EXPORT & IMPORT - Source: /).at_least(:once)
  end

  describe 'config_set_items' do
    let(:cloner) { described_class.new }
    let(:cloned_instance) { Account.current.current_instance || FactoryBot.create(:cloned_instance, { name: 'Prod', status: 'completed' }) }
    before do
      @config_set = FactoryBot.create(:config_set, target_instance_id: cloned_instance.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    end
    it 'should skip remote modules in global_config_set_items' do
      allow_any_instance_of(InstanceManagement::InstanceConfigurationHelper).to receive(:filtered_global_module_order).and_return({DepartmentConfiguration: {remote: true}, UserConfiguration: {remote: false}})
      allow_any_instance_of(InstanceManagement::Modules::UserConfiguration).to receive(:scoper).and_return(Account.current.users.limit(1))
      config_set_items = cloner.send(:global_config_set_items, Account.current.workspaces.find_by(display_id: 1), @config_set)
      expect(config_set_items.size).to eq(1)
    end

    it 'should skip remote modules in local_config_set_items' do
      allow_any_instance_of(InstanceManagement::InstanceConfigurationHelper).to receive(:filtered_local_module_order).and_return({SurveyConfiguration: {remote: true}, AgentGroupConfiguration: {remote: false}})
      allow_any_instance_of(InstanceManagement::Modules::AgentGroupConfiguration).to receive(:scoper).and_return(Account.current.groups.limit(1))
      config_set_items = cloner.send(:local_config_set_items, Account.current.workspaces.find_by(display_id: 2), @config_set)
      expect(config_set_items.size).to eq(1)
    end
  end

  describe '#clone' do
    let(:cloned_instance) { FactoryBot.create(:cloned_instance, { name: 'Prod', status: 'completed', cloned_account_id: 123 }) }
    let(:clone_params) { { cloned_instance: cloned_instance, current_user_email: 'test@example.com' } }
    let(:account_data_cloner) { described_class.new }

    before do
      @config_set = FactoryBot.create(:config_set, target_instance_id: cloned_instance.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      allow(Account.current).to receive(:er_sandbox_sdk?).and_return(true)
      user = User.new(email: 'test@example.com')
      allow(Account.current).to receive(:users).and_return(user)
      allow(user).to receive(:find_by).and_return(user)
      allow(account_data_cloner).to receive(:compose_account_config_set).and_return(@config_set)

      allow(MicroserviceFlowService).to receive(:update_services_meta)
      allow(cloned_instance).to receive(:populate_configuration_for_source_account)
    end

    after do
      @config_set&.destroy
    end

    it 'logs the correct message and updates services meta when er_sandbox_sdk is enabled' do
      expect(MicroserviceFlowService).to receive(:update_services_meta).with(@config_set)
      expect(cloned_instance).to receive(:populate_configuration_for_source_account).with(@config_set.id)

      account_data_cloner.clone(clone_params)
    end
  end
end
