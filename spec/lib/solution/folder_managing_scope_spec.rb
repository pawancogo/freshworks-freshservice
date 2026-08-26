# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Solution::FolderManagingScope do
  include SolutionsHelper
  include WorkspaceHelper
  include GroupHelper
  include WorkspacesHelper

  describe '#call' do
    context 'when calling folder managing' do
      context 'when account mode is ITSM' do
        before do
          account = Account.current
          workspace = create_workspaces
          group = create_group(account)
          group.agent_groups.create(user_id: account.id)
          cat = create_category
          root_folder = create_folder(category_id: cat.id, visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:groups])
          create_folder(category_id: cat.id, ancestry: root_folder.id, visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:groups], workspace_id: workspace.display_id )
        end

        it 'returns folders which are having managing_group_accesses' do
          account = Account.current
          allow_any_instance_of(User).to(receive(:agent_groups).and_return(AgentGroup.all))
          allow_any_instance_of(Solution::Folder).to(receive(:managing_group_accesses).and_return(Solution::Folder.all))
          folders = account.folders.includes(managing_group_folder: :group_accesses)
          groups = User.current.agent_groups.map(&:group_id)
          no_group_access_scopes = folders.where(group_accesses: { group_id: nil })
          user_workspaces = User.current.workspaces.present? ? User.current.workspaces.pluck(:display_id) : nil
          group_access_scope = folders.where(group_accesses: { group_id: groups })
          no_group_access_scope = no_group_access_scopes.where(workspace_id: user_workspaces)
          combined_scope = group_access_scope.or(no_group_access_scope)
          output = Solution::FolderManagingScope.new(context: account).call
          expect(output.map(&:id)).to eq(account.folders.where(id: combined_scope.ids).where(ancestry: nil).map(&:id))
        end

        it 'returns folders which are not having managing_group_accesses' do
          account = Account.current
          folders = account.folders.includes(managing_group_folder: :group_accesses)
          groups = User.current.agent_groups.map(&:group_id)
          no_group_access_scopes = folders.where(group_accesses: { group_id: nil })
          user_workspaces = User.current.workspaces.present? ? User.current.workspaces.pluck(:display_id) : nil
          group_access_scope = folders.where(group_accesses: { group_id: groups })
          no_group_access_scope = no_group_access_scopes.where(workspace_id: user_workspaces)
          combined_scope = group_access_scope.or(no_group_access_scope)
          allow_any_instance_of(Solution::Folder).to(receive(:group_accesses).and_return(Solution::Folder.all))
          output = Solution::FolderManagingScope.new(context: account).call
          expect(output.map(&:id)).to eq(account.folders.where(id: combined_scope.ids).where(ancestry: nil).map(&:id))
        end

        it 'returns folders which are not having managing_group_accesses with solution_folder_hierarchy is enabled' do
          account = Account.current
          allow_any_instance_of(Account).to(receive(:solution_folder_hierarchy_allowed?).and_return(true))
          allow_any_instance_of(Solution::Folder).to(receive(:managing_group_accesses).and_return(Solution::Folder.all))
          folders = account.folders.includes(managing_group_folder: :group_accesses)
          groups = User.current.agent_groups.map(&:group_id)
          no_group_access_scopes = folders.where(group_accesses: { group_id: nil })
          user_workspaces = User.current.workspaces.present? ? User.current.workspaces.pluck(:display_id) : nil
          group_access_scope = folders.where(group_accesses: { group_id: groups })
          no_group_access_scope = no_group_access_scopes.where(workspace_id: user_workspaces)
          combined_scope = group_access_scope.or(no_group_access_scope)
          output = Solution::FolderManagingScope.new(context: account).call
          expect(output.map(&:id)).to eq(account.folders.where(id: combined_scope.ids).where(ancestry: nil).map(&:id))
        end

        it 'returns folders which are not having managing_group_accesses in an esm account, where user belongs to workspace' do
          account = Account.current
          user = account.users.find_by(id: 1)
          allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
          workspace = user.workspaces.new({name:  Faker::Lorem.sentence(word_count: 10), state: Workspace::WORKSPACE_STATE[:active], template_type:  Workspace::TEMPLATE_TYPE.except(:global).values.sample, primary: false, display_id: FactoryBot.generate(:workspace_helper_display_id) })
          workspace.save
          create_folder(category_id: create_category.id, ancestry: nil, visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:groups], workspace_id: workspace.display_id )
          allow_any_instance_of(Solution::Folder).to(receive(:group_accesses).and_return(Solution::Folder.all))
          folders = account.folders.includes(managing_group_folder: :group_accesses)
          groups = User.current.agent_groups.map(&:group_id)
          no_group_access_scopes = folders.where(group_accesses: { group_id: nil })
          user_workspaces = User.current.workspaces.present? ? User.current.workspaces.pluck(:display_id) : nil
          group_access_scope = folders.where(group_accesses: { group_id: groups })
          no_group_access_scope = no_group_access_scopes.where(workspace_id: user_workspaces)
          combined_scope = group_access_scope.or(no_group_access_scope)
          output = Solution::FolderManagingScope.new(context: account, privilege: :view_solutions).call
          expect(output.map(&:id)).to eq(account.folders.where(id: combined_scope.ids).where(ancestry: nil).map(&:id))
        end

        it 'uses with_deleted scope when include_deleted is true' do
          account = Account.current
          allow_any_instance_of(User).to(receive(:agent_groups).and_return(AgentGroup.all))
          output = Solution::FolderManagingScope.new(context: account, include_deleted: true).call
          expect(output).to be_a(ActiveRecord::Relation)
        end
      end

      context 'when account mode is MSP', account_mode: :msp do
        let(:msp_client) { create_workspace(name: 'MSP Client') }
        let(:category) { create_category(workspace_id: msp_client.display_id) }

        context 'when user has access to workspace' do
          before do
            allow_any_instance_of(User).to receive(:workspaces).and_return([msp_client])
          end

          context 'when user is not part of the group' do
            let!(:folder) { create_folder(category_id: category.id, workspace_id: msp_client.display_id, applicable_to_workspace_ids: [msp_client.display_id]) }

            it 'returns empty folder' do
              output = Solution::FolderManagingScope.new(context: @account, privilege: :view_solutions).call
              expect(output.map(&:id)).to be_empty
            end
          end

          context 'when user is part of the group' do
            before do
              group.agent_groups.create(user_id: User.current.id, group_id: group.id)
            end

            let(:group) { @account.groups.first }
            let!(:folder) { create_folder(category_id: category.id, workspace_id: msp_client.display_id, applicable_to_workspace_ids: [msp_client.display_id], managing_group_folder_attributes: { group_ids: [group.id] }) }

            it 'returns the folder' do
              output = Solution::FolderManagingScope.new(context: @account, privilege: :view_solutions).call
              expect(output.map(&:id)).to include(folder.id)
            end
          end
        end
      end
    end
  end
end
