# frozen_string_literal: true
require_relative('../../spec/spec_helper')
require Rails.root.join('components/cmdb/lib/cmdb/cmdb_helper.rb')

RSpec.describe ::Asset::AssignmentHistories, type: :model do
  before do
    @account.make_current
    User.first.make_current
    @user_one = add_new_user(@account)
    @user_two_id = add_new_user(@account).id
    @params = { cmdb_config_item: { name: 'Test Asset 1', ci_type_id: 1, asset_tag: 'ASSET-123', user_id: @user_one.id, assigned_on: '2024-01-24T21:22:00+05:30' } }
  end

  describe '#assignment_history_on_create' do
    it 'should create a new assignment entry when user is assigned during asset creation' do
      asset = Cmdb::ConfigItem.create!(@params[:cmdb_config_item])
      assignment_history = Cmdb::AssetAssignmentHistory.where(account_id: @account.id, assigned_till: nil, asset_id: asset.id, user_id: @user_one.id).last
      expect(assignment_history).to_not be_nil
      expect(assignment_history.assigned_by).to eq(User.current.id)
      expect(assignment_history.assigned_by_source_id).to eq(Cmdb::CmdbHelper::USER_AUTHOR_SOURCE_ID)
      expect(assignment_history.unassigned_by).to be_nil
      expect(assignment_history.assigned_on).to eq(asset.assigned_on)
    end

    it 'should create a new assignment entry from other discovery source when user is assigned during asset creation' do
      RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL[Cmdb::CmdbHelper::PROBE_AUTHOR]
      asset = Cmdb::ConfigItem.create!(@params[:cmdb_config_item])
      assignment_history = Cmdb::AssetAssignmentHistory.where(account_id: @account.id, assigned_till: nil, asset_id: asset.id, user_id: @user_one.id).last
      expect(assignment_history).to_not be_nil
      expect(assignment_history.assigned_by).to be_nil
      expect(assignment_history.assigned_by_source_id).to eq(Cmdb::CmdbHelper::SOURCE_ID_BY_AUTHOR_TYPE[Cmdb::CmdbHelper::PROBE_AUTHOR])
      expect(assignment_history.unassigned_by).to be_nil
      expect(assignment_history.assigned_on).to eq(asset.assigned_on)
    end

    it 'should not create a new assignment entry when user is not assigned during asset creation' do
      initial_count = Cmdb::AssetAssignmentHistory.count
      Cmdb::ConfigItem.create!(name: 'Test Asset 1', ci_type_id: 1, asset_tag: 'ASSET-123')
      expect(Cmdb::AssetAssignmentHistory.count).to eq(initial_count)
    end

  end

  describe '#assignment_history_on_update' do
    it 'should update the old assignment and create a new assignment entry when the asset is reassigned to a different user without any change to assigned_on field' do
      asset = Cmdb::ConfigItem.create!(@params[:cmdb_config_item])
      asset.update!(user_id: @user_two_id)
      old_assignment = Cmdb::AssetAssignmentHistory.where(account_id: @account.id, asset_id: asset.id, user_id: @user_one.id).last
      new_assignment_history = Cmdb::AssetAssignmentHistory.where(account_id: @account.id, asset_id: asset.id, user_id: @user_two_id).last
      expect(new_assignment_history).to_not be_nil
      expect(new_assignment_history.assigned_by).to eq(User.current.id)
      expect(new_assignment_history.assigned_by_source_id).to eq(Cmdb::CmdbHelper::USER_AUTHOR_SOURCE_ID)
      expect(new_assignment_history.assigned_on).to be_nil
      expect(old_assignment).to_not be_nil
      expect(old_assignment.unassigned_by).to eq(User.current.id)
      expect(old_assignment.unassigned_by_source_id).to eq(Cmdb::CmdbHelper::USER_AUTHOR_SOURCE_ID)
      expect(old_assignment.assigned_till).to_not be_nil
    end

    it 'should update the old assignment and create a new assignment entry from other discovery source when the asset is reassigned to a different user without any change to assigned_on field' do
      RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL[Cmdb::CmdbHelper::PROBE_AUTHOR]
      asset = Cmdb::ConfigItem.create!(@params[:cmdb_config_item])
      asset.update!(user_id: @user_two_id)
      old_assignment = Cmdb::AssetAssignmentHistory.where(account_id: @account.id, asset_id: asset.id, user_id: @user_one.id).last
      new_assignment_history = Cmdb::AssetAssignmentHistory.where(account_id: @account.id, asset_id: asset.id, user_id: @user_two_id).last
      expect(new_assignment_history).to_not be_nil
      expect(new_assignment_history.assigned_by).to be_nil
      expect(new_assignment_history.assigned_by_source_id).to eq(Cmdb::CmdbHelper::SOURCE_ID_BY_AUTHOR_TYPE[Cmdb::CmdbHelper::PROBE_AUTHOR])
      expect(new_assignment_history.assigned_on).to be_nil
      expect(old_assignment).to_not be_nil
      expect(old_assignment.unassigned_by).to be_nil
      expect(old_assignment.unassigned_by_source_id).to eq(Cmdb::CmdbHelper::SOURCE_ID_BY_AUTHOR_TYPE[Cmdb::CmdbHelper::PROBE_AUTHOR])
      expect(old_assignment.assigned_till).to_not be_nil
    end

    it 'should update the old assignment and create a new assignment entry from workflow when the asset is reassigned to a different user without any change to assigned_on field' do
      asset = Cmdb::ConfigItem.create!(@params[:cmdb_config_item])
      Thread.current[:"va_action_#{asset.id}_#{Account.current.id}"] = true
      asset.update!(user_id: @user_two_id)
      old_assignment = Cmdb::AssetAssignmentHistory.where(account_id: @account.id, asset_id: asset.id, user_id: @user_one.id).last
      new_assignment_history = Cmdb::AssetAssignmentHistory.where(account_id: @account.id, asset_id: asset.id, user_id: @user_two_id).last
      expect(new_assignment_history).to_not be_nil
      expect(new_assignment_history.assigned_by).to be_nil
      expect(new_assignment_history.assigned_by_source_id).to eq(Cmdb::CmdbHelper::SOURCE_ID_BY_AUTHOR_TYPE[Cmdb::CmdbHelper::WORKFLOW_AUTHOR])
      expect(new_assignment_history.assigned_on).to be_nil
      expect(old_assignment).to_not be_nil
      expect(old_assignment.unassigned_by).to be_nil
      expect(old_assignment.unassigned_by_source_id).to eq(Cmdb::CmdbHelper::SOURCE_ID_BY_AUTHOR_TYPE[Cmdb::CmdbHelper::WORKFLOW_AUTHOR])
      expect(old_assignment.assigned_till).to_not be_nil
    ensure
      Thread.current[:"va_action_#{asset.id}_#{Account.current.id}"] = nil
    end

    it 'should update old assignment entry and create new assignment entry when asset is updated with used_by field alone' do
      updated_assigned_on_date = '2024-02-14T16:10:00+05:30'
      asset = Cmdb::ConfigItem.create!(@params[:cmdb_config_item])
      asset.update!(user_id: @user_two_id)
      old_assignment = Cmdb::AssetAssignmentHistory.where(account_id: @account.id, asset_id: asset.id, user_id: @user_one.id).last
      new_assignment_history = Cmdb::AssetAssignmentHistory.where(account_id: @account.id, asset_id: asset.id, user_id: @user_two_id).last
      expect(new_assignment_history).to_not be_nil
      expect(new_assignment_history.assigned_by).to eq(User.current.id)
      expect(new_assignment_history.assigned_by_source_id).to eq(Cmdb::CmdbHelper::USER_AUTHOR_SOURCE_ID)
      expect(old_assignment).to_not be_nil
      expect(old_assignment.unassigned_by).to eq(User.current.id)
      expect(old_assignment.assigned_by_source_id).to eq(Cmdb::CmdbHelper::USER_AUTHOR_SOURCE_ID)
    end

    it 'should update old assignment entry and create new assignment entry when asset is updated with used_by and assigned_on fields' do
      updated_assigned_on_date = '2024-02-14T16:10:00+05:30'
      asset = Cmdb::ConfigItem.create!(@params[:cmdb_config_item])
      asset.update!(user_id: @user_two_id, assigned_on: updated_assigned_on_date)
      old_assignment = Cmdb::AssetAssignmentHistory.where(account_id: @account.id, asset_id: asset.id, user_id: @user_one.id).last
      new_assignment_history = Cmdb::AssetAssignmentHistory.where(account_id: @account.id, asset_id: asset.id, user_id: @user_two_id).last
      expect(new_assignment_history).to_not be_nil
      expect(new_assignment_history.assigned_by).to eq(User.current.id)
      expect(new_assignment_history.assigned_by_source_id).to eq(Cmdb::CmdbHelper::USER_AUTHOR_SOURCE_ID)
      expect(new_assignment_history.assigned_on).to eq(updated_assigned_on_date)
      expect(old_assignment).to_not be_nil
      expect(old_assignment.unassigned_by).to eq(User.current.id)
      expect(old_assignment.assigned_by_source_id).to eq(Cmdb::CmdbHelper::USER_AUTHOR_SOURCE_ID)
      expect(old_assignment.assigned_till).to eq(updated_assigned_on_date)
    end

    it 'should update old assignment entry when asset is assigned to none' do
      asset = Cmdb::ConfigItem.create!(@params[:cmdb_config_item])
      asset.update!(user_id: nil)
      assignment_history = Cmdb::AssetAssignmentHistory.where(account_id: @account.id, asset_id: asset.id, user_id: @user_one.id).last
      expect(assignment_history).to_not be_nil
      expect(assignment_history.unassigned_by).to eq(User.current.id)
      expect(assignment_history.assigned_by_source_id).to eq(Cmdb::CmdbHelper::USER_AUTHOR_SOURCE_ID)
      expect(assignment_history.assigned_till).not_to be_nil
    end

    it 'should update old assignment entry from other discovery source when asset is assigned to none' do
      asset = Cmdb::ConfigItem.create!(@params[:cmdb_config_item])
      RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL[Cmdb::CmdbHelper::PROBE_AUTHOR]
      asset.update!(user_id: nil)
      assignment_history = Cmdb::AssetAssignmentHistory.where(account_id: @account.id, asset_id: asset.id, user_id: @user_one.id).last
      expect(assignment_history).to_not be_nil
      expect(assignment_history.assigned_by).to eq(User.current.id)
      expect(assignment_history.assigned_by_source_id).to eq(Cmdb::CmdbHelper::USER_AUTHOR_SOURCE_ID)
      expect(assignment_history.unassigned_by).to be_nil
      expect(assignment_history.unassigned_by_source_id).to eq(Cmdb::CmdbHelper::SOURCE_ID_BY_AUTHOR_TYPE[Cmdb::CmdbHelper::PROBE_AUTHOR])
      expect(assignment_history.assigned_till).not_to be_nil
    end

    it 'should update assigned_on of existing assignment entry when asset is updated with new assigned_on date' do
      updated_assigned_on_date = '2024-02-14T16:10:00+05:30'
      asset = Cmdb::ConfigItem.create!(@params[:cmdb_config_item])
      asset.update!(assigned_on: updated_assigned_on_date)
      old_assignment = Cmdb::AssetAssignmentHistory.where(account_id: @account.id, asset_id: asset.id, user_id: @user_one.id).last
      expect(old_assignment).to_not be_nil
      expect(old_assignment.assigned_on).to eq(updated_assigned_on_date)
    end

    it 'should add a new entry when asset used_by is updated from none to a user' do
      Cmdb::ConfigItem.create!(@params[:cmdb_config_item].except(:user_id))
      asset = @account.config_items.find_by(name: 'Test Asset 1')
      asset.update!(user_id: @user_two_id)
      assignment_history = Cmdb::AssetAssignmentHistory.where(account_id: @account.id, asset_id: asset.id).last
      expect(assignment_history).to_not be_nil
      expect(assignment_history.user_id).to eq(@user_two_id)
    end

    it 'should not create a new entry during reassignment if old assignment is not present' do
      allow_any_instance_of(Cmdb::ConfigItem).to receive(:used_by_changed?).and_return(false)
      Cmdb::ConfigItem.create!(@params[:cmdb_config_item])
      asset = @account.config_items.find_by(name: 'Test Asset 1')
      expect(Cmdb::AssetAssignmentHistory.where(account_id: @account.id, asset_id: asset.id, user_id: @user_one.id, assigned_till: nil).count).to eq(0)
      allow_any_instance_of(Cmdb::ConfigItem).to receive(:used_by_changed?).and_call_original
      asset.update!(user_id: @user_two_id)
      expect(Cmdb::AssetAssignmentHistory.where(account_id: @account.id, asset_id: asset.id, user_id: @user_two_id, assigned_till: nil).count).to eq(0)
    end
  end
end
