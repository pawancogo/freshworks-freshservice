# frozen_string_literal: true
require 'rails_helper'
require_relative('../spec_helper')

RSpec.describe InstanceManagement::WorkspaceConfigMigrationWorker, type: :worker, instance_management: true do

  let(:source_account) { @account.make_current }
  let(:sandbox_account) { @target_account }
  let(:args) { { account_id: source_account.id, sandbox_account_id: sandbox_account.id } }
  let(:workspace_migrator) { described_class.new }

  before do
    @sandbox_cloned_instance = InstanceManagement::ClonedInstance.new({ name: 'Sandbox Account', clone_type: 2, parent_account_id: source_account.id, source_account_id: source_account.id, cloned_account_id: sandbox_account.id, status: :completed })
    @sandbox_cloned_instance.save(validate: false)
    @sandbox_cloned_instance_id = @sandbox_cloned_instance.reload.id
  end

  describe '#perform' do
    it 'should execute ensure block always' do
      config_set = FactoryBot.create(:config_set, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, target_instance_id: @sandbox_cloned_instance_id })
      allow_any_instance_of(InstanceManagement::Core::WorkspaceConfigMigrator).to receive(:send_sync_notification).and_return(true)
      workspace_migrator.perform({ account_id: Account.current.id, config_set_id: config_set.id, user_api_name: Account.current.users.first.api_name })
    end
  end
end
