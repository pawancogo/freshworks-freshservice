# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Solution::FolderVisibilityScope do
  include SolutionsHelper
  include WorkspacesHelper
  include WorkspaceHelper

  describe '#call' do
    context 'when user is not logged in' do
      it 'returns only folders visible to all users' do
        scoper = double('scoper')
        allow_any_instance_of(described_class).to receive(:scoper).and_return(scoper)
        expect(scoper).to receive(:where).with({visibility: Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[:anyone]})
        Solution::FolderVisibilityScope.new(user: nil).call
      end

      it 'returns primary ws folders as visible' do
        response = Solution::FolderVisibilityScope.new(user: nil).call
        expect(response.pluck(:workspace_id)).to eq([Workspace::PRIMARY_WORKSPACE_DISPLAY_ID])
      end
    end

    context 'when user can view all solutions' do
      context 'when folder hierarchy is enabled' do
        it 'returns all folders with children' do
          user = double('User', agent?: true, can_view_all_solutions?: true)
          allow_any_instance_of(Account).to receive(:solution_folder_hierarchy_allowed?).and_return(true)
          response = Solution::FolderVisibilityScope.new(user: user).call
          expect(response).to_not be_nil
        end
      end
      context 'when folder hierarchy is disabled' do
        it 'returns all folders with children' do
          user = double('User', agent?: true, can_view_all_solutions?: true)
          allow_any_instance_of(Account).to receive(:solution_folder_hierarchy_allowed?).and_return(false)
          response = Solution::FolderVisibilityScope.new(user: user).call
          expect(response).to_not be_nil
        end
      end
    end

    context 'when user is an agent' do
      context 'when account mode is ITSM' do
        context 'when esm is enabled' do
          it 'returns folders accessible to the agent' do
            account = Account.current
            cat = create_category
            create_folder(category_id: cat.id)
            scoper = account.folders.where(parent_id: nil)

            allow_any_instance_of(described_class).to receive(:scoper).and_return(scoper)
            allow(scoper).to receive(:where).and_return(scoper)
            allow(scoper).to receive(:where).with({id: [], visibility: Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[:workspaces]}).and_return(scoper)
            allow(scoper).to receive(:where).with({visibility: Solution::Folder::VISIBILITY_KEYS_BY_TOKEN.fetch_values(:anyone, :logged_users, :agents, :departments, :requester_groups)}).and_return(scoper)
            allow(scoper).to receive(:or).and_return(scoper)
            user = double('User', can_view_all_solutions?: false, agent?: true, workspace_visible_folders: [], fetch_groups_folders: [], can_manage_solutions?: true, client_accessible_folder_ids: [])
            Solution::FolderVisibilityScope.new(user: user).call
          end
        end

        context 'when user can manage solutions' do
          let(:category) { create_category }
          let!(:folder) { create_folder(category_id: category.id) }
          let(:user) { double('User', can_view_all_solutions?: false, agent?: true, customer?: false, can_manage_solutions?: true, workspace_visible_folders: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID], fetch_groups_folders: [], client_accessible_folder_ids: []) }

          it 'returns all folders' do
            response = Solution::FolderVisibilityScope.new(user: user).call
            expect(response.pluck(:workspace_id).uniq).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, Workspace::PRIMARY_WORKSPACE_DISPLAY_ID])
          end
        end

        context 'when user cannot manage solutions' do
          let(:new_ws) { create_workspace }
          let(:default_ws_category) { create_category(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID) }
          let(:new_ws_category) { create_category(workspace_id: new_ws.display_id) }
          let!(:default_ws_folder) { create_folder(category_id: default_ws_category.id) }
          let!(:new_ws_folder) { create_folder(category_id: new_ws_category.id, workspace_id: new_ws.id) }
          let(:user) { double('User', can_view_all_solutions?: false, agent?: true, customer?: false, can_manage_solutions?: false, workspace_visible_folders: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID], fetch_groups_folders: [], client_accessible_folder_ids: []) }

          it 'returns only accessible ws folders' do
            response = Solution::FolderVisibilityScope.new(user: user).call
            expect(response.pluck(:workspace_id).uniq).to eq([Workspace::PRIMARY_WORKSPACE_DISPLAY_ID])
          end
        end
      end

      context 'when account mode is MSP', account_mode: :msp do
        let(:user) { double('User', can_view_all_solutions?: false, agent?: true, customer?: false, fetch_groups_folders: [], client_accessible_folder_ids: [msp_folder.id], can_manage_solutions?: true, workspace_visible_folders: []) }
        let(:msp_client) { create_workspace(name: 'MSP Client') }
        let(:msp_category) { create_category(workspace_id: msp_client.display_id) }
        let!(:msp_folder) { create_folder(category_id: msp_category.id, workspace_id: msp_client.display_id, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]) }

        it 'returns folders accessible to the agent' do
          response = Solution::FolderVisibilityScope.new(user: user).call
          expect(response.ids).to eq([msp_folder.id])
        end
      end
      context 'when esm workspace preview is enabled' do
        it 'returns folders accessible to the agent based on workspace given in visibility settings' do
          # When there are workspaces w1 and w2, and an agent is part of only workspace w1, but visibility settings for folders under workspace w2
          # specify "Agents in workspace w1 can only access this workspace",
          # do not return folders from w2 even though the visibility settings apply to this user, as this user is not added to workspace w2.
          draft_ws1 = create_workspaces(state: Workspace::WORKSPACE_STATE[:draft])
          draft_ws2 = create_workspaces(state: Workspace::WORKSPACE_STATE[:draft])
          category2 = create_category(
            name: unique_solution_category_name('folder_visibility_scope'),
            description: "#{Faker::Lorem.sentence(word_count: 3)}",
            is_default: false,
            workspace_id: draft_ws2.display_id
          )
          folder = create_folder(category_id: category2.id, visibility: Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[:workspaces])
          view_solution_role = create_role(name: Faker::Name.name, privilege_list: ['view_solutions'])
          ws_info = {
            workspace_info: [
              {
                workspace_id: draft_ws1.display_id,
                observer_of: [],
                member_of: [],
                roles: [{ role_id: view_solution_role.id }]
              }
            ]
          }
          draft_ws1_member = add_test_esm_agent(@account, ws_info)
          allow(User).to receive(:current).and_return(draft_ws1_member)
          allow(User.current).to receive(:workspace_visible_folders).and_return([folder.id])
          response = Solution::FolderVisibilityScope.new(user: draft_ws1_member).call
          response.map(&:id).should include(folder.id)
        end
      end
    end

    context 'when user is a customer' do
      context 'when account mode is ITSM' do
        it 'returns folders accessible to the customer' do
          account = Account.current
          cat = create_category
          create_folder(category_id: cat.id)
          scoper = account.folders.where(parent_id: nil)
          allow_any_instance_of(described_class).to receive(:scoper).and_return(scoper)
          allow(scoper).to receive(:where).and_return(scoper)
          allow(scoper).to receive(:where).with({id: [], visibility: Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[:departments]}).and_return(scoper)
          allow(scoper).to receive(:where).with({visibility: Solution::Folder::VISIBILITY_KEYS_BY_TOKEN.fetch_values(:anyone, :logged_users)}).and_return(scoper)
          allow(scoper).to receive(:or).and_return(scoper)

          user = double('User', can_view_all_solutions?: false, agent?: false, customer?: true, fetch_user_department_folders: [], fetch_requester_groups_folders: [], client_accessible_folder_ids: [])
          Solution::FolderVisibilityScope.new(user: user).call
        end

        context 'when user can manage solutions' do
          let(:category) { create_category }
          let!(:folder) { create_folder(category_id: category.id) }
          let(:user) { double('User', can_view_all_solutions?: false, agent?: false, customer?: true, fetch_user_department_folders: [], fetch_requester_groups_folders: [], client_accessible_folder_ids: []) }

          it 'returns all folders' do
            response = Solution::FolderVisibilityScope.new(user: user).call
            expect(response.pluck(:workspace_id).uniq).to eq([Workspace::PRIMARY_WORKSPACE_DISPLAY_ID])
          end
        end

        context 'when user cannot manage solutions' do
          let(:new_ws) { create_workspace }
          let(:default_ws_category) { create_category(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID) }
          let(:new_ws_category) { create_category(workspace_id: new_ws.display_id) }
          let!(:default_ws_folder) { create_folder(category_id: default_ws_category.id) }
          let!(:new_ws_folder) { create_folder(category_id: new_ws_category.id, workspace_id: new_ws.id) }
          let(:user) { double('User', can_view_all_solutions?: false, agent?: false, customer?: true, can_manage_solutions?: false, fetch_user_department_folders: [], fetch_requester_groups_folders: [], client_accessible_folder_ids: []) }

          it 'returns only accessible ws folders' do
            response = Solution::FolderVisibilityScope.new(user: user).call
            expect(response.pluck(:workspace_id).uniq).to eq([Workspace::PRIMARY_WORKSPACE_DISPLAY_ID])
          end
        end
      end

      context 'when account mode is MSP', account_mode: :msp do
        let(:user) { double('User', can_view_all_solutions?: false, agent?: false, customer?: true, fetch_user_department_folders: [], fetch_requester_groups_folders: [], client_accessible_folder_ids: [msp_folder.id]) }
        let(:msp_client) { create_workspace(name: 'MSP Client') }
        let(:msp_category) { create_category(workspace_id: msp_client.display_id) }
        let!(:msp_folder) { create_folder(category_id: msp_category.id, workspace_id: msp_client.display_id, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]) }

        it 'returns folders accessible to the customer' do
          response = Solution::FolderVisibilityScope.new(user: user).call
          expect(response.ids).to eq([msp_folder.id])
        end
      end
    end

    context 'when user is none of agent or customer' do
      it 'returns no folders' do
        user = double('User', can_view_all_solutions?: false, agent?: false, customer?: false)
        response = Solution::FolderVisibilityScope.new(user: user).call
        expect(response).to eq(Solution::Folder.none)
      end
    end
  end
end
