# frozen_string_literal: true
require 'spec_helper'

describe FreshidWorkspaceMapping, type: :model do
  let(:account) { double('Account', er_rbac_platform_integration?: true, freshid_account_id: 123, org_domain: 'test.freshservice.com') }
  let(:user) { double('User', freshid_user_id: 'freshid_user_123') }
  let(:workspace) { double('Workspace', id: 456, present?: true) }

  # Create a dummy class to test the concern
  let(:dummy_class) do
    Class.new do
      include FreshidWorkspaceMapping

      attr_accessor :user, :workspace, :leader

      def self.name
        'DummyModel'
      end

      const_set(:FRESHID_WORKSPACE_RELATION, 'HAS_ACCESS_TO')

      def initialize(user:, workspace:, leader: false)
        @user = user
        @workspace = workspace
        @leader = leader
      end

      def respond_to?(method_name)
        method_name == :leader || super
      end
    end
  end

  let(:instance) { dummy_class.new(user: user, workspace: workspace) }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(Users::Permissions::VersionManager).to receive(:increment_if_successful)
  end

  describe '#map_user_to_workspace_in_freshid' do
    context 'when freshid_mapping_eligible? returns false' do
      before do
        allow(account).to receive(:er_rbac_platform_integration?).and_return(false)
      end

      it 'returns early without calling FreshID API' do
        expect(Freshid::V2::Models::UserWorkspace).not_to receive(:map_user_to_workspace)
        instance.send(:map_user_to_workspace_in_freshid)
      end
    end

    context 'when freshid_mapping_eligible? returns true' do
      it 'builds workspace_mapping_params with product_workspace_id' do
        expect(Freshid::V2::Models::UserWorkspace).to receive(:map_user_to_workspace) do |params, _|
          expect(params[:product_workspaces_to_map].first[:product_workspace_id]).to eq(workspace.id.to_s)
        end
        instance.send(:map_user_to_workspace_in_freshid)
      end

      it 'includes is_leader when model has leader attribute set to true' do
        instance.leader = true
        expect(Freshid::V2::Models::UserWorkspace).to receive(:map_user_to_workspace) do |params, _|
          expect(params[:product_workspaces_to_map].first[:is_leader]).to eq(true)
        end
        instance.send(:map_user_to_workspace_in_freshid)
      end

      it 'does not include is_leader when leader is false' do
        instance.leader = false
        expect(Freshid::V2::Models::UserWorkspace).to receive(:map_user_to_workspace) do |params, _|
          expect(params[:product_workspaces_to_map].first).not_to have_key(:is_leader)
        end
        instance.send(:map_user_to_workspace_in_freshid)
      end

      it 'calls build_freshid_params with product_workspaces_to_map' do
        expect(instance).to receive(:build_freshid_params).with(
          product_workspaces_to_map: [{ product_workspace_id: workspace.id.to_s }]
        ).and_call_original
        allow(Freshid::V2::Models::UserWorkspace).to receive(:map_user_to_workspace)
        instance.send(:map_user_to_workspace_in_freshid)
      end

      it 'calls FreshID API with correct params and org_domain' do
        expect(Freshid::V2::Models::UserWorkspace).to receive(:map_user_to_workspace).with(
          hash_including(
            user_id: 'freshid_user_123',
            account_id: '123',
            workspace_relation: 'HAS_ACCESS_TO'
          ),
          'test.freshservice.com'
        )
        instance.send(:map_user_to_workspace_in_freshid)
      end
    end
  end

  describe '#unmap_user_from_workspace_in_freshid' do
    context 'when freshid_mapping_eligible? returns false' do
      before do
        allow(account).to receive(:er_rbac_platform_integration?).and_return(false)
      end

      it 'returns early without calling FreshID API' do
        expect(Freshid::V2::Models::UserWorkspace).not_to receive(:unmap_user_from_workspace)
        instance.send(:unmap_user_from_workspace_in_freshid)
      end
    end

    context 'when freshid_mapping_eligible? returns true' do
      it 'calls build_freshid_params with product_workspace_ids_to_unmap' do
        expect(instance).to receive(:build_freshid_params).with(
          product_workspace_ids_to_unmap: [workspace.id.to_s]
        ).and_call_original
        allow(Freshid::V2::Models::UserWorkspace).to receive(:unmap_user_from_workspace).and_return({ status: true })
        instance.send(:unmap_user_from_workspace_in_freshid)
      end

      it 'calls FreshID unmap API' do
        expect(Freshid::V2::Models::UserWorkspace).to receive(:unmap_user_from_workspace).with(
          hash_including(
            user_id: 'freshid_user_123',
            account_id: '123',
            product_workspace_ids_to_unmap: [workspace.id.to_s]
          ),
          'test.freshservice.com'
        ).and_return({ status: true })
        instance.send(:unmap_user_from_workspace_in_freshid)
      end

      context 'when response is successful' do
        it 'does not log error' do
          allow(Freshid::V2::Models::UserWorkspace).to receive(:unmap_user_from_workspace).and_return({ status: true })
          expect(Rails.logger).not_to receive(:error)
          instance.send(:unmap_user_from_workspace_in_freshid)
        end
      end

      context 'when response is unsuccessful' do
        it 'logs error with freshid_params and response' do
          failed_response = { status: false, error: 'Something went wrong' }
          allow(Freshid::V2::Models::UserWorkspace).to receive(:unmap_user_from_workspace).and_return(failed_response)

          expect(Rails.logger).to receive(:error).with(
            a_string_matching(/\[FreshID Workspace Mapping\] unmap_user_from_workspace failed/)
            .and(matching(/User: freshid_user_123/))
            .and(matching(/Workspace: #{workspace.id}/))
          )
          instance.send(:unmap_user_from_workspace_in_freshid)
        end
      end
    end
  end

  describe '#build_freshid_params' do
    it 'builds params hash with user_id, account_id, and workspace_relation' do
      result = instance.send(:build_freshid_params, test_param: 'value')

      expect(result[:user_id]).to eq('freshid_user_123')
      expect(result[:account_id]).to eq('123')
      expect(result[:workspace_relation]).to eq('HAS_ACCESS_TO')
      expect(result[:test_param]).to eq('value')
    end
  end

  describe '#sync_leader_status_to_freshid' do
    let(:instance) { dummy_class.new(user: user, workspace: workspace, leader: true) }

    context 'when conditions are not met' do
      it 'returns early when er_rbac_platform_integration is false' do
        allow(account).to receive(:er_rbac_platform_integration?).and_return(false)
        expect(Freshid::V2::Models::UserWorkspace).not_to receive(:update_user_workspace_mapping_properties)
        instance.send(:sync_leader_status_to_freshid)
      end

      it 'returns early when freshid_user_id is nil' do
        allow(user).to receive(:freshid_user_id).and_return(nil)
        expect(Freshid::V2::Models::UserWorkspace).not_to receive(:update_user_workspace_mapping_properties)
        instance.send(:sync_leader_status_to_freshid)
      end

      it 'returns early when workspace is nil' do
        instance.workspace = nil
        expect(Freshid::V2::Models::UserWorkspace).not_to receive(:update_user_workspace_mapping_properties)
        instance.send(:sync_leader_status_to_freshid)
      end
    end

    context 'when all conditions are met' do
      it 'builds params with user_id, account_id, workspace_id, is_leader' do
        expect(Freshid::V2::Models::UserWorkspace).to receive(:update_user_workspace_mapping_properties) do |params, _|
          expect(params[:user_id]).to eq('freshid_user_123')
          expect(params[:account_id]).to eq('123')
          expect(params[:product_workspace_id]).to eq(workspace.id.to_s)
          expect(params[:is_leader]).to eq(true)
          expect(params[:workspace_relation]).to eq('HAS_ACCESS_TO')
        end
        instance.send(:sync_leader_status_to_freshid)
      end

      it 'gets org_domain from Account.current' do
        expect(account).to receive(:org_domain).and_return('test.freshservice.com')
        allow(Freshid::V2::Models::UserWorkspace).to receive(:update_user_workspace_mapping_properties)
        instance.send(:sync_leader_status_to_freshid)
      end

      it 'calls update_user_workspace_mapping_properties with params and org_domain' do
        expect(Freshid::V2::Models::UserWorkspace).to receive(:update_user_workspace_mapping_properties).with(
          hash_including(user_id: 'freshid_user_123'),
          'test.freshservice.com'
        )
        instance.send(:sync_leader_status_to_freshid)
      end
    end
  end

  describe '#response_successful?' do
    it 'returns true when response status is true' do
      response = { status: true }
      expect(instance.send(:response_successful?, response)).to be true
    end

    it 'returns false when response status is false' do
      response = { status: false }
      expect(instance.send(:response_successful?, response)).to be false
    end

    it 'returns false when response is nil' do
      expect(instance.send(:response_successful?, nil)).to be false
    end

    it 'returns false when response does not have status key' do
      response = { error: 'something' }
      expect(instance.send(:response_successful?, response)).to be false
    end
  end

  describe '#freshid_mapping_eligible?' do
    it 'returns true when all conditions are met' do
      allow(account).to receive(:er_rbac_platform_integration?).and_return(true)
      expect(instance.send(:freshid_mapping_eligible?)).to be true
    end

    it 'returns false when er_rbac_platform_integration is false' do
      allow(account).to receive(:er_rbac_platform_integration?).and_return(false)
      expect(instance.send(:freshid_mapping_eligible?)).to be false
    end

    it 'returns false when freshid_user_id is nil' do
      allow(user).to receive(:freshid_user_id).and_return(nil)
      expect(instance.send(:freshid_mapping_eligible?)).to be false
    end

    it 'returns false when workspace is nil' do
      instance.workspace = nil
      expect(instance.send(:freshid_mapping_eligible?)).to be false
    end
  end

  describe '.sync_workspace_mappings_for_user' do
    let(:global_workspace) { double('Workspace', id: 456, display_id: 1, present?: true, blank?: false) }
    let(:primary_workspace) { double('Workspace', id: 789, display_id: 2, present?: true, blank?: false) }
    let(:global_ws_privilege) { dummy_class.new(user: user, workspace: global_workspace) }
    let(:primary_ws_privilege) { dummy_class.new(user: user, workspace: primary_workspace) }

    context 'when Account.current is nil' do
      before do
        allow(Account).to receive(:current).and_return(nil)
      end

      it 'returns early without calling map_user_to_workspace_in_freshid' do
        expect(Freshid::V2::Models::UserWorkspace).not_to receive(:map_user_to_workspace)
        dummy_class.sync_workspace_mappings_for_user(user)
      end
    end

    context 'when er_rbac_platform_integration is false' do
      before do
        allow(account).to receive(:er_rbac_platform_integration?).and_return(false)
      end

      it 'returns early without calling map_user_to_workspace_in_freshid' do
        expect(Freshid::V2::Models::UserWorkspace).not_to receive(:map_user_to_workspace)
        dummy_class.sync_workspace_mappings_for_user(user)
      end
    end

    context 'when user freshid_user_id is blank' do
      before do
        allow(user).to receive(:freshid_user_id).and_return(nil)
      end

      it 'returns early without calling map_user_to_workspace_in_freshid' do
        expect(Freshid::V2::Models::UserWorkspace).not_to receive(:map_user_to_workspace)
        dummy_class.sync_workspace_mappings_for_user(user)
      end
    end

    context 'when user is nil' do
      it 'returns early without calling map_user_to_workspace_in_freshid' do
        expect(Freshid::V2::Models::UserWorkspace).not_to receive(:map_user_to_workspace)
        dummy_class.sync_workspace_mappings_for_user(nil)
      end
    end

    context 'when user has no workspace privileges' do
      before do
        allow(user).to receive(:workspace_privileges).and_return([])
      end

      it 'does not call map_user_to_workspace_in_freshid' do
        expect(Freshid::V2::Models::UserWorkspace).not_to receive(:map_user_to_workspace)
        dummy_class.sync_workspace_mappings_for_user(user)
      end
    end

    context 'when workspace privilege has blank workspace' do
      let(:ws_privilege_without_workspace) { dummy_class.new(user: user, workspace: nil) }

      before do
        allow(user).to receive(:workspace_privileges).and_return([ws_privilege_without_workspace])
        allow(ws_privilege_without_workspace).to receive(:workspace).and_return(nil)
      end

      it 'skips the privilege without calling map_user_to_workspace_in_freshid' do
        expect(Freshid::V2::Models::UserWorkspace).not_to receive(:map_user_to_workspace)
        dummy_class.sync_workspace_mappings_for_user(user)
      end
    end

    context 'when user has multiple workspace privileges' do
      before do
        allow(user).to receive(:workspace_privileges).and_return([global_ws_privilege, primary_ws_privilege])
      end

      it 'calls map_user_to_workspace_in_freshid for each workspace privilege' do
        expect(Freshid::V2::Models::UserWorkspace).to receive(:map_user_to_workspace).twice
        dummy_class.sync_workspace_mappings_for_user(user)
      end
    end

    context 'when user has single workspace privilege' do
      before do
        allow(user).to receive(:workspace_privileges).and_return([global_ws_privilege])
      end

      it 'calls map_user_to_workspace_in_freshid with correct params' do
        expect(Freshid::V2::Models::UserWorkspace).to receive(:map_user_to_workspace).with(
          hash_including(
            user_id: 'freshid_user_123',
            account_id: '123',
            workspace_relation: 'HAS_ACCESS_TO'
          ),
          'test.freshservice.com'
        )
        dummy_class.sync_workspace_mappings_for_user(user)
      end
    end
  end
end
