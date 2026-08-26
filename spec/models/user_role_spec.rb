# frozen_string_literal: true
require 'spec_helper'
require 'sidekiq/testing'

describe UserRole do
  include SandboxHelper
  include WorkflowsHelper
  include WorkspacesHelper
  include Catalog::ItemHelper
  include StateFlowHelper
  include RolesHelper
  include Sandbox::HelperMethods

  setup :activate_authlogic

  before { @agent.make_current }
  context 'copilot license update' do

    before_all do
      @test_workspace = create_workspace({name: "ws #{(Time.now.to_f * 1000).to_i}", state: Workspace::WORKSPACE_STATE[:active], primary: false})
      @test_workspace.save!
      user1 = @account.technicians.last
      role_hash = {user_id: user1.id, role_id: account.roles.last.id, workspace_id: @test_workspace.display_id, scope: 0, group_id: nil}
      @user_role = RoleAssignmentService::Create.new({role_hash: role_hash, user_obj: user1}).call
      @user_role
    end

    it 'should update license when the user role in active workspace is destroyed' do
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
      allow_any_instance_of(Role).to receive(:co_pilot_abilities?).and_return(true)
      allow_any_instance_of(UserRole).to receive(:copilot_role_absent?).and_return(true)
      expect(@user_role.update_co_pilot_usage?).to be(true)
    end

    it 'should not update license when the user role in archived workspace is destroyed' do
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
      allow_any_instance_of(Role).to receive(:co_pilot_abilities?).and_return(true)
      allow_any_instance_of(UserRole).to receive(:copilot_role_absent?).and_return(true)
      @test_workspace.update(state: Workspace::WORKSPACE_STATE[:archived])
      expect(@user_role.update_co_pilot_usage?).to be(false)
    end

    it 'validate account level elevated permissions' do
      new_role = create_role({ name: "View_dept_rolee #{(Time.now.to_f * 1000).to_i}", privilege_list: ['view_department']})
      test_agent = @account.technicians.first
      test_agent.user_roles_attributes = [{ role_id: new_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] , group_id: nil }]
      test_agent.save
      test_agent.reload
      user_role = test_agent.user_roles.first
      acc_level_elevated_roles = user_role.send(:account_level_elevated)
      expect(acc_level_elevated_roles).to include(:view_department)
    end

    it 'validate elevated permissions when workspace is type of business' do
      test_workspace = create_workspace({name: "ws #{(Time.now.to_f * 1000).to_i}", state: Workspace::WORKSPACE_STATE[:active], primary: false})
      test_workspace.save!
      new_role = create_role({ name: "View_dept_rolee #{(Time.now.to_f * 1000).to_i}", privilege_list: ['view_department']})
      test_agent = @account.technicians.first
      test_agent.user_roles_attributes = [{ role_id: new_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] , group_id: nil }]
      test_agent.save
      test_agent.reload
      user_role = test_agent.user_roles.first
      allow_any_instance_of(UserRole).to receive(:workspace).and_return(test_workspace)
      res = user_role.send(:elevated_permissions)
      expect(res).not_to be(nil)
    end

    it 'validate elevated permissions when workspace is nil' do
      new_role = create_role({ name: "View_dept_rolee #{(Time.now.to_f * 1000).to_i}", privilege_list: ['view_department']})
      test_agent = @account.technicians.first
      test_agent.user_roles_attributes = [{ role_id: new_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] , group_id: nil }]
      test_agent.save
      test_agent.reload
      user_role = test_agent.user_roles.first
      allow_any_instance_of(UserRole).to receive(:workspace).and_return(nil)
      res = user_role.send(:elevated_permissions)
      expect(res).not_to be(nil)
    end

    it 'validate elevated permissions when user id business_team_addon_agent and workspace is type of it' do
      test_workspace = create_workspace({name: "ws #{(Time.now.to_f * 1000).to_i}", state: Workspace::WORKSPACE_STATE[:active], primary: false, template_type: :it})
      test_workspace.save!
      new_role = create_role({ name: "View_dept_rolee #{(Time.now.to_f * 1000).to_i}", privilege_list: ['view_department']})
      test_agent = @account.technicians.first
      test_agent.user_roles_attributes = [{ role_id: new_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] , group_id: nil }]
      test_agent.save
      test_agent.reload
      user_role = test_agent.user_roles.first
      allow_any_instance_of(UserRole).to receive(:workspace).and_return(test_workspace)
      allow_any_instance_of(User).to receive(:business_team_addon_agent?).and_return(true)
      res = user_role.send(:elevated_permissions)
      expect(res).not_to be(nil)
    end

    it 'validate account level elevated permissions for more workspaces' do
      new_role = create_role({ name: "View_dept_roleee #{(Time.now.to_f * 1000).to_i}", privilege_list: ['view_department']})
      test_agent = @account.technicians.first
      test_agent.user_roles_attributes = [{ role_id: new_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'] , group_id: nil }]
      test_agent.save
      test_agent.reload
      user_role = test_agent.user_roles.last
      allow_any_instance_of(Account).to receive(:more_than_one_workspace?).and_return(false)
      acc_level_elevated_roles = user_role.send(:account_level_elevated)
      expect(acc_level_elevated_roles).to include(:view_department)
    end

    it 'validate account level elevated permissions for one workspaces' do
      new_role = create_role({ name: "View_dept_roleee #{(Time.now.to_f * 1000).to_i}", privilege_list: ['view_department']})
      test_agent = @account.technicians.first
      test_agent.user_roles_attributes = [{ role_id: new_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] , group_id: nil }]
      test_agent.save
      test_agent.reload
      user_role = test_agent.user_roles.last
      allow_any_instance_of(Account).to receive(:more_than_one_workspace?).and_return(false)
      acc_level_elevated_roles = user_role.send(:account_level_elevated)
      expect(acc_level_elevated_roles).to include(:view_department)
    end
  end

  context 'custom save methods' do
    let(:user_record) { @account.technicians.first }
    let(:role_record) { @account.roles.first }
    let(:workspace_record) { @account.workspaces.first }
    let(:user_role) do
      role_hash = { user_id: user_record.id, role_id: role_record.id, group_id: nil, workspace_id: workspace_record.display_id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }
      RoleAssignmentService::Create.new({role_hash: role_hash, user_obj: user_record}).call
    end

    describe '#save! with allow_save flag' do
      it 'should call super when allow_save is true' do
        user_role.allow_save = true
        expect(user_role).to receive(:log_save_action).with(:save!)
        user_role.save!
        expect(user_role.persisted?).to be(true)
      end
    end

    describe '#set_account_id' do
      it 'should return early if account_id is already set' do
        user_role.account_id = @account.id
        expect(user_role).not_to receive(:user)
        user_role.set_account_id
        expect(user_role.account_id).to eq(@account.id)
      end

      it 'should set account_id from user when account_id is nil' do
        user_role.account_id = nil
        user_role.set_account_id
        expect(user_role.account_id).to eq(user_record.account_id)
      end
    end

    describe '#perform_custom_save' do
      it 'should return false when save fails' do
        allow(user_role).to receive(:handle_save).and_return(false)
        result = user_role.send(:perform_custom_save)
        expect(result).to be(false)
      end

      it 'should return true when save succeeds' do
        allow(user_role).to receive(:handle_save).and_return(true)
        result = user_role.send(:perform_custom_save)
        expect(result).to be(true)
      end
    end

    describe '#perform_custom_save!' do
      it 'should raise ActiveRecord::RecordInvalid when save fails' do
        allow(user_role).to receive(:handle_save).and_return(false)
        expect { user_role.send(:perform_custom_save!) }.to raise_error(ActiveRecord::RecordInvalid)
      end

      it 'should return true when save succeeds' do
        allow(user_role).to receive(:handle_save).and_return(true)
        result = user_role.send(:perform_custom_save!)
        expect(result).to be(true)
      end
    end
  end

  context 'FreshID methods' do
    let_it_be(:user_record) { @agent }
    let_it_be(:role_record) { @account.admin_roles.first }
    let_it_be(:admin_role_record) { @account.admin_roles.first }
    let_it_be(:group_record) { @account.groups.first }
    let_it_be(:workspace_record) { @account.workspaces.first }
    let_it_be(:freshid_user_role_response) { { role_info: [{ user_role_mapping_id: '1234567890' }] } }
    let(:freshid_product_user_role_mapping) { double('ProductUserRoleMapping') }
    let(:organisation) { double('Organisation', domain: 'test.domain.com', org_uid: '896622500727794048') }

    let_it_be(:user_role) do
      role_hash = { user_id: user_record.id, role_id: admin_role_record.id, group_id: nil, workspace_id: workspace_record.display_id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }
      RoleAssignmentService::Create.new({role_hash: role_hash, user_obj: user_record}).call
    end

    let_it_be(:specified_groups_user_role) do
      role_hash = { user_id: user_record.id, role_id: admin_role_record.id, group_id: group_record.id, workspace_id: workspace_record.display_id, scope: User::SCOPE_MAPPING_BY_TOKEN['specified_groups'] }
      RoleAssignmentService::Create.new({role_hash: role_hash, user_obj: user_record}).call
    end

    let_it_be(:global_workspace_user_role) do
      role_hash = { user_id: user_record.id, role_id: admin_role_record.id, group_id: nil, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }
      RoleAssignmentService::Create.new({role_hash: role_hash, user_obj: user_record}).call
    end

    before do
      allow(account).to receive(:organisation).and_return(organisation)
      allow(Account).to receive(:current).and_return(account)
      allow(Rails.logger).to receive(:tagged).and_yield
      allow(Rails.logger).to receive(:info)
      allow(Rails.logger).to receive(:error)
    end

    describe 'constants' do
      it 'defines FRESHID_RESOURCE_TYPE_MAPS correctly' do
        expect(UserRole::FRESHID_RESOURCE_TYPE_MAPS).to eq({
          account: :ACCOUNT,
          workspace: :WORKSPACE,
          group: :GROUP
        })
      end

      it 'defines FRESHID_SUB_RESOURCE_TYPE_MAPS correctly' do
        expect(UserRole::FRESHID_SUB_RESOURCE_TYPE_MAPS).to eq({
          group: :GROUP
        })
      end

      it 'defines FRESHID_DATA_SCOPE_MAPS correctly' do
        expect(UserRole::FRESHID_DATA_SCOPE_MAPS).to eq({
          'account' => :ACCOUNT,
          'entire_helpdesk' => :WORKSPACE,
          'member_groups' => :GROUP,
          'specified_groups' => :SPECIFIED_GROUP,
          'assigned_items' => :ASSIGNED_ITEMS
        })
      end
    end

    describe '#create_freshid_user_role_mapping' do

      let(:create_attributes) do
        {
          organisation_id: organisation.org_uid,
          product_account_id: account.id.to_s,
          product_user_id: user_record.id.to_s,
          role_info: [{
            product_role_id: role_record.id.to_s,
            data_scope: :WORKSPACE,
            applicable_resource_type: :WORKSPACE,
            applicable_product_resource_id: workspace_record.id.to_s
          }]
        }
      end

      context 'when FreshID user role creation is successful' do
        before do
          allow(Freshid::V2::Models::ProductUserRoleMapping).to receive(:create).and_return(freshid_user_role_response)
        end

        it 'successfully creates freshid user role with regular scope and saves freshid role id' do
          user_role.create_freshid_user_role_mapping
          expect(user_role.fid_uid).to eq('1234567890')
        end

        it 'successfully creates freshid user role with specified groups scope and saves freshid role id' do
          specified_groups_user_role.create_freshid_user_role_mapping
          expect(specified_groups_user_role.fid_uid).to eq('1234567890')
        end

        it 'logs the operation with correct attributes' do
          expect(Rails.logger).to receive(:info).with(/Create freshid user role mapping attributes :: #{Regexp.escape(create_attributes.to_s)}/)
          user_role.create_freshid_user_role_mapping
        end
      end

      context 'when FreshID user role creation fails' do
        before do
          allow(Freshid::V2::Models::ProductUserRoleMapping).to receive(:create).and_return(nil)
        end
        it 'logs failure message' do
          expect(Rails.logger).to receive(:error).with(/Failed to create freshid user role mapping for product user role id: #{user_role.id}/)
          user_role.create_freshid_user_role_mapping
        end
        it 'failure when action is unknown' do
          allow(user_role).to receive(:determine_action).with(:create).and_return(:unknown)
          allow(user_role).to receive(:process_response)
          user_role.create_freshid_user_role_mapping
          expect(user_role).to have_received(:process_response).with(:unknown, nil)
        end
      end
    end

    describe '#update_freshid_user_role_mapping' do
      before do
        user_role.fid_uid = '1234567890'
      end

      context 'when FreshID user role update is successful' do
        before do
          allow(freshid_product_user_role_mapping).to receive(:update).and_return(freshid_user_role_response)
          allow(Freshid::V2::Models::ProductUserRoleMapping).to receive(:new).with(id: user_role.fid_uid).and_return(freshid_product_user_role_mapping)
        end

        it 'successfully updates freshid user role' do
          expect(Rails.logger).to receive(:info).with(/Successfully updated freshid user role mapping with fid_uid=#{user_role.fid_uid} for product user role id=#{user_role.id}/)
          user_role.update_freshid_user_role_mapping
        end
      end
    end

    describe '#delete_freshid_user_role_mapping' do
      before do
        user_role.fid_uid = '1234567890'
        specified_groups_user_role.fid_uid = '0987654321'
      end

      context 'when FreshID user role deletion is successful' do
        before do
          allow(freshid_product_user_role_mapping).to receive(:destroy).and_return(true)
          allow(specified_groups_user_role).to receive(:spec_group_user_roles).and_return([])
          allow(Freshid::V2::Models::ProductUserRoleMapping).to receive(:new).with(id: user_role.fid_uid).and_return(freshid_product_user_role_mapping)
          allow(Freshid::V2::Models::ProductUserRoleMapping).to receive(:new).with(id: specified_groups_user_role.fid_uid).and_return(freshid_product_user_role_mapping)
        end

        it 'successfully deletes freshid user role with regular scope' do
          expect(Rails.logger).to receive(:info).with(/Successfully deleted freshid user role mapping with fid_uid=#{user_role.fid_uid} for product user role id=#{user_role.id}/)
          user_role.delete_freshid_user_role_mapping
        end

        it 'successfully deletes freshid user role with specified groups scope' do
          expect(Rails.logger).to receive(:info).with(/Successfully deleted freshid user role mapping with fid_uid=#{specified_groups_user_role.fid_uid} for product user role id=#{specified_groups_user_role.id}/)
          specified_groups_user_role.delete_freshid_user_role_mapping
        end
      end

      context 'when FreshID user role deletion fails' do
        before do
          allow(freshid_product_user_role_mapping).to receive(:destroy).and_return(false)
          allow(Freshid::V2::Models::ProductUserRoleMapping).to receive(:new).with(id: user_role.fid_uid).and_return(freshid_product_user_role_mapping)
        end

        it 'logs failure message' do
          expect(Rails.logger).to receive(:error).with(/Failed to delete freshid user role mapping for product user role id: #{user_role.id}/)
          user_role.delete_freshid_user_role_mapping
        end
      end
    end

    describe '#determine_action (private)' do
      context 'when scope is not specified_groups' do
        it 'returns the base action for create' do
          result = user_role.send(:determine_action, :create)
          expect(result).to eq(:create)
        end

        it 'returns the base action for delete' do
          result = user_role.send(:determine_action, :delete)
          expect(result).to eq(:delete)
        end

        it 'returns the base action for update' do
          result = user_role.send(:determine_action, :update)
          expect(result).to eq(:update)
        end

        it 'returns the base action for any other action' do
          result = user_role.send(:determine_action, :unknown_action)
          expect(result).to eq(:unknown_action)
        end
      end

      context 'when scope is specified_groups' do
        let(:mock_spec_group_user_roles) { double('spec_group_user_roles') }
        before do
          allow(specified_groups_user_role).to receive(:spec_group_user_roles).and_return(mock_spec_group_user_roles)
        end
        context 'with create action' do
          it 'returns create when count is 1' do
            allow(mock_spec_group_user_roles).to receive(:count).and_return(1)
            result = specified_groups_user_role.send(:determine_action, :create)
            expect(result).to eq(:create)
          end

          it 'returns update when count is greater than 1' do
            allow(mock_spec_group_user_roles).to receive(:count).and_return(2)
            result = specified_groups_user_role.send(:determine_action, :create)
            expect(result).to eq(:update)
          end
        end
        context 'with delete action' do
          it 'returns delete when count is 0' do
            allow(mock_spec_group_user_roles).to receive(:count).and_return(0)
            result = specified_groups_user_role.send(:determine_action, :delete)
            expect(result).to eq(:delete)
          end

          it 'returns update when count is greater than 0' do
            allow(mock_spec_group_user_roles).to receive(:count).and_return(1)
            result = specified_groups_user_role.send(:determine_action, :delete)
            expect(result).to eq(:update)
          end
        end
        context 'with unknown action' do
          it 'returns the base action for any other action' do
            allow(mock_spec_group_user_roles).to receive(:count).and_return(1)
            result = specified_groups_user_role.send(:determine_action, :unknown_action)
            expect(result).to eq(:unknown_action)
          end
        end
      end
    end

    describe '#process_response (private)' do
      context 'when action is delete and response is false' do
        it 'logs failure message' do
          expect(Rails.logger).to receive(:error).with(/Failed to delete freshid user role mapping for product user role id: #{user_role.id}/)
          user_role.send(:process_response, :delete, false)
        end
      end

      context 'when action is unknown' do
        it 'should return nil' do
          result = user_role.send(:process_response, :unknown, true)
          expect(result).to eq(nil)
        end
      end
    end

    describe '#workspace_id_for_fid (private)' do
      context 'when workspace exists in cache' do
        it 'returns the workspace id from cache' do
          mock_workspace = double('workspace', id: 12345)
          allow(Account.current).to receive(:workspaces_from_cache_by_display_ids).and_return({workspace_record.display_id => mock_workspace})
          result = user_role.send(:workspace_id_for_fid)
          expect(result).to eq(12345)
        end
      end

      context 'when workspace does not exist in cache' do
        it 'returns nil' do
          allow(Account.current).to receive(:workspaces_from_cache_by_display_ids).and_return({})
          result = user_role.send(:workspace_id_for_fid)
          expect(result).to be_nil
        end
      end
    end

    describe '#fid_data_scope (private)' do
      context 'when workspace_id is GLOBAL_WORKSPACE_DISPLAY_ID' do
        it 'returns ACCOUNT scope' do
          result = global_workspace_user_role.send(:fid_data_scope)
          expect(result).to eq(:ACCOUNT)
        end
      end

      context 'when workspace_id is not global' do
        it 'returns appropriate scope based on User::TOKEN_MAPPING_BY_SCOPE' do
          result = user_role.send(:fid_data_scope)
          expect(result).to eq(:WORKSPACE)
        end
      end

      context 'when scope is specified_groups' do
        it 'returns SPECIFIED_GROUP scope' do
          result = specified_groups_user_role.send(:fid_data_scope)
          expect(result).to eq(:SPECIFIED_GROUP)
        end
      end
    end

    describe '#options_for_group_scope (private)' do
      context 'when scope is specified_groups' do
        let(:mock_user_role_with_fid) { double('user_role', group_id: 1, fid_uid: '12345') }
        let(:mock_user_role_without_fid) { double('user_role', group_id: 2, fid_uid: nil) }

        it 'returns fid_uid when one of the user_roles has fid_uid present' do
          allow(specified_groups_user_role).to receive(:spec_group_user_roles).and_return([mock_user_role_without_fid, mock_user_role_with_fid])
          result = specified_groups_user_role.send(:options_for_group_scope)
          expect(result[:fid_uid]).to eq('12345')
          expect(result[:group_ids]).to eq(%w[2 1])
        end

        it 'returns nil fid_uid when no user_roles have fid_uid present' do
          allow(specified_groups_user_role).to receive(:spec_group_user_roles).and_return([mock_user_role_without_fid])
          result = specified_groups_user_role.send(:options_for_group_scope)
          expect(result[:fid_uid]).to be_nil
          expect(result[:group_ids]).to eq(['2'])
        end
      end

      context 'when scope is not specified_groups' do
        it 'returns empty hash' do
          result = user_role.send(:options_for_group_scope)
          expect(result).to eq({})
        end
      end
    end
  end
end
