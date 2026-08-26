# frozen_string_literal: true
require_relative '../../../spec_helper'
RSpec.describe InstanceManagement::Core::SelectiveSync, instance_management: true do
  include InstanceManagement::Core::Helpers::StorageHelper

  it 'should sync configurations' do
    temp_acc = Account.current
    allow_any_instance_of(InstanceManagement::TargetAccountValidator).to receive(:validate_account).and_return(true)
    export_set = FactoryBot.create(:config_set, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, target_instance_id: @target_account.current_instance.id })
    allow_any_instance_of(InstanceManagement::Core::SelectiveSync).to receive(:validate_target_account_permission).and_return(true)
    InstanceManagement::Core::SelectiveSync.new.sync({config_set_id: export_set.id, user_api_name: Account.current.users.first.api_name})
    import_set = @target_account.config_sets.find_by(linked_config_set_id: export_set.id)
    expect(import_set).not_to be_nil
  ensure
    temp_acc.make_current
  end

  it 'should set sync_status attribute as failure on sync failure' do
    test_instance = InstanceManagement::Core::SelectiveSync.new
    export_set = InstanceManagement::ConfigSet.new(status: InstanceManagement::ConfigSet.statuses[:failed])

    allow_any_instance_of(InstanceManagement::ConfigSet.const_get('ActiveRecord_AssociationRelation')).to receive(:find_by).and_return(export_set)
    allow_any_instance_of(InstanceManagement::Core::DataExporter).to receive(:perform).and_raise(StandardError)
    allow(export_set).to receive(:update).and_return(true)
    allow(test_instance).to receive(:send_sync_notification).and_return(true)

    test_instance.sync({config_set_id: export_set.id, user_api_name: Account.current.users.first.api_name})

    expect(test_instance.sync_status).to eq('failed')
  end

  it 'should update config status when user is deleted user' do
    export_set = FactoryBot.create(:config_set, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, target_instance_id: @target_account.current_instance.id })
    allow_any_instance_of(User).to receive(:find_by).and_return(nil)
    InstanceManagement::Core::SelectiveSync.new.safe_send(:update_export_config_set_status, export_set)
  end
end
