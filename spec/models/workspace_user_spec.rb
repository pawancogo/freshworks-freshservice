# frozen_string_literal: true

require 'spec_helper'

RSpec.describe WorkspaceUser, type: :model do
  include WorkspaceHelper
  include AgentHelper

  before_all do
    @account.make_current
    @workspace = create_workspaces
    @user = add_agent_to_account(
      @account,
      first_name: Faker::Name.first_name,
      last_name: Faker::Name.last_name,
      email: Faker::Internet.email,
      active: 1,
      role: 1
    ).user
  end

  before do
    @account.make_current
  end

  describe 'after_commit :clear_user_acl_cache' do
    it 'calls user.clear_user_acl_properties_cache on create' do
      workspace_user = WorkspaceUser.create!(account_id: @account.id, workspace_id: @workspace.display_id, user_id: @user.id)
      allow(workspace_user).to receive(:transaction_include_any_action?).and_return(true)
      expect(workspace_user.user).to receive(:clear_user_acl_properties_cache)

      workspace_user.run_callbacks(:commit)
    end

    it 'calls user.clear_user_acl_properties_cache on destroy' do
      workspace_user = WorkspaceUser.create!(account_id: @account.id, workspace_id: @workspace.display_id, user_id: @user.id)
      workspace_user.destroy!
      allow(workspace_user).to receive(:transaction_include_any_action?).and_return(true)
      expect(workspace_user.user).to receive(:clear_user_acl_properties_cache)

      workspace_user.run_callbacks(:commit)
    end

    context 'on update when workspace_id changes' do
      it 'calls user.clear_user_acl_properties_cache when workspace_id is updated' do
        workspace_user = WorkspaceUser.create!(account_id: @account.id, workspace_id: @workspace.display_id, user_id: @user.id)
        other_workspace = @account.workspaces.where.not(display_id: @workspace.display_id).first || create_workspaces
        expect(workspace_user.user).to receive(:clear_user_acl_properties_cache)
        workspace_user.update!(workspace_id: other_workspace.display_id)
      end

      it 'does not call clear_user_acl_properties_cache when workspace_id is unchanged' do
        workspace_user = WorkspaceUser.create!(account_id: @account.id, workspace_id: @workspace.display_id, user_id: @user.id)
        expect(workspace_user.user).not_to receive(:clear_user_acl_properties_cache)
        workspace_user.touch
      end
    end
  end
end
