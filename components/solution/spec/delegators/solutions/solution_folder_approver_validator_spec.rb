# frozen_string_literal: true
require_relative '../../spec_helper'
module Solution
  RSpec.describe SolutionFolderApproverValidator, type: :helper do
    include SolutionsHelper
    include GroupHelper

    describe '#valid?' do
      before_all do
        @account = Account.fetch_by_id(@account.id)
        @account.make_current
        @agent.make_current
        @test_agent = add_test_agent(@account)
        @test_category = create_category
        @agent_group = create_group_with_agents(@account, {workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, restricted: false, leader_list: [@agent.id], agent_list: [@agent.id]})
        @workspace = @account.workspaces.create({ name: Faker::Name.name, account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:hr]})
        @folder = create_folder(name: "folder #{Time.now.to_i}#{rand(10**8)}",
                                description: 'desc', category_id: @test_category.id, manage_by_group_ids: [@agent_group.id],
                                visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:groups], parent_id: nil)
      end

      context 'when folder is an existing folder' do
        context 'when managed by set to group' do
          context 'when visibility set to agent group' do
            it 'return false if approver doesnt belong to any group' do
              validator = Solution::SolutionFolderApproverValidator.new(params: {
                approval_settings: {approver_ids:[@test_agent.id]},
                group_ids: [@agent_group.id],
                visibility: Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[:groups],
                manage_by_group_ids: [@agent_group.id],
                workspace_ids: []
              }, folder: @folder)
              expect(validator.valid?).to eq(false)
            end
            it 'returns true if approver is part of managed_by group' do
              agent = add_test_agent(@account)
              new_group = create_group_with_agents(@account, {workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, restricted: false, leader_list: [agent.id], agent_list: [agent.id]})
              validator = Solution::SolutionFolderApproverValidator.new(params:{
                approval_settings: {approver_ids:[agent.id]},
                manage_by_group_ids:[new_group.id],
                workspace_ids:[],
                group_ids:[@agent_group.id],
                visibility: Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[:groups],
              }, folder: @folder)
              expect(validator.valid?).to eq(true)
            end
          end
        end
        context 'when visibility set to workspace' do
          it 'return false  if approver is not part of workspace' do
            group = create_group_with_agents(@account, {workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, restricted: false, leader_list: [@test_agent.id], agent_list: [@test_agent.id]})
            validator = Solution::SolutionFolderApproverValidator.new(params:{
              approval_settings: {approver_ids:[@agent.id]},
              manage_by_group_ids:[group.id],
              workspace_ids:[@workspace.id],
              visibility: Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[:workspaces],
              group_ids:[]
            }, folder: @folder)
            expect(validator.valid?).to eq(false)
          end
        end
      end

      context 'when creating a new folder' do
        context 'when managed by set to group' do
          context 'when visibility set to agent group' do
            it 'return false if approver doesnt belong to any group' do
              validator = Solution::SolutionFolderApproverValidator.new(params: {
                approval_settings: {approver_ids:[@test_agent.id]},
                group_ids: [@agent_group.id],
                manage_by_group_ids: [@agent_group.id],
                visibility: Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[:groups],
                workspace_ids: []
              })
              expect(validator.valid?).to eq(false)
            end

            it 'returns true if approver is part of managed_by group' do
              validator = Solution::SolutionFolderApproverValidator.new(params:  {
                approval_settings: {approver_ids:[@agent.id]},
                group_ids: [@agent_group.id],
                manage_by_group_ids: [@agent_group.id],
                visibility: Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[:groups],
                workspace_ids: []
              })
              expect(validator.valid?).to eq(true)
            end
            it 'returns true if approver is part of visible to groups' do
              validator = Solution::SolutionFolderApproverValidator.new(params:{
                approval_settings: {approver_ids:[@agent.id]},
                manage_by_group_ids:[],
                group_ids:[@agent_group.id],
                visibility: Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[:groups],
                workspace_ids:[]
              })
              expect(validator.valid?).to eq(true)
            end
            it 'returns true if folder managed by but not visible to approver' do
              group = create_group_with_agents(@account, {workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, restricted: false, leader_list: [@test_agent.id], agent_list: [@test_agent.id]})
              validator = Solution::SolutionFolderApproverValidator.new(params:{
                approval_settings: {approver_ids:[@agent.id]},
                manage_by_group_ids:[@agent_group.id],
                group_ids:[group.id],
                visibility: Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[:groups],
                workspace_ids:[]
              })
              expect(validator.valid?).to eq(true)
            end
          end
        end
        context 'when visibility set to workspace' do
          it 'return false if approver is not part of workspace' do
            group = create_group_with_agents(@account, {workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, restricted: false, leader_list: [@test_agent.id], agent_list: [@test_agent.id]})
            validator = Solution::SolutionFolderApproverValidator.new(params:{
              approval_settings: {approver_ids:[@agent.id]},
              manage_by_group_ids:[group.id],
              workspace_ids:[@workspace.id],
              visibility: Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[:workspaces],
              group_ids:[]
            })
            expect(validator.valid?).to eq(false)
          end
          it 'returns true if approver is part of workspace' do
            validator = Solution::SolutionFolderApproverValidator.new(params:{
              approval_settings: {approver_ids:[@agent.id]},
              manage_by_group_ids:[],
              workspace_ids:[@agent.workspace_ids.first],
              visibility: Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[:workspaces],
              group_ids:[]
            })
            expect(validator.valid?).to eq(true)
          end
        end

        context 'when visibility set to anyone' do
          it 'it returns true if approver is  part of managed by group' do
            validator = Solution::SolutionFolderApproverValidator.new(params:{
              approval_settings: {approver_ids:[@agent.id]},
              manage_by_group_ids:[@agent_group.id],
              visibility: Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[:anyone]
            })
            expect(validator.valid?).to eq(true)
          end
          it 'it returns true if approver is not part of managed by group' do
            test_agent = add_test_agent(@account)
            validator = Solution::SolutionFolderApproverValidator.new(params:{
              approval_settings: {approver_ids:[test_agent.id]},
              manage_by_group_ids:[@agent_group.id],
              visibility: Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[:anyone]
            })
            expect(validator.valid?).to eq(true)
          end
        end
      end

      context 'when approver setting not present' do
        context 'when folder already exist' do
          it 'returns true' do
            validator = Solution::SolutionFolderApproverValidator.new(params:  {
              group_ids: [@agent_group.id],
              manage_by_group_ids: [@agent_group.id],
              visibility: Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[:groups],
              workspace_ids: []
            }, folder: @folder)
            expect(validator.valid?).to eq(true)
          end
        end

        context 'when creating a new folder' do
          it 'returns true' do
            validator = Solution::SolutionFolderApproverValidator.new(params:  {
              group_ids: [@agent_group.id],
              manage_by_group_ids: [@agent_group.id],
              visibility: Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[:groups],
              workspace_ids: []
            })
            expect(validator.valid?).to eq(true)
          end
        end

      end
      context 'when managed by set to all group ' do
        context 'when folder already exist' do
          it 'returns ture' do
            new_folder = create_folder(name: "folder #{Time.now.to_i}#{rand(10**8)}",
                                    description: 'desc', category_id: @test_category.id, manage_by_group_ids: [],
                                    visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:groups], parent_id: nil)
            validator = Solution::SolutionFolderApproverValidator.new(params:{
              approval_settings: {approver_ids:[@agent.id]},
              manage_by_group_ids:[],
              workspace_ids:[@workspace.id],
              visibility: Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[:workspaces],
              group_ids:[]
            }, folder: new_folder)
            expect(validator.valid?).to eq(true)
          end
        end
        context 'when creating a new folder' do
          it 'returns true' do
            validator = Solution::SolutionFolderApproverValidator.new(params:{
              approval_settings: {approver_ids:[@agent.id]},
              manage_by_group_ids:[],
              workspace_ids:[@workspace.id],
              visibility: Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[:workspaces],
              group_ids:[]
            })
            expect(validator.valid?).to eq(true)
          end
        end
      end
    end
  end
end
