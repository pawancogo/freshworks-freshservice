# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Asset::ServicesFilterHelper do
  include WorkspacesHelper
  include WorkspaceHelper
  include RolesHelper

  subject do
    Class.new.include(described_class)
  end

  before_all do
    @subtree_ids = Cmdb::CiType.find_from_cache({id: @account.ci_types.services.id}, true).subtree_ids
  end

  describe 'construct filter query ' do
    context 'when single value is passed' do
      it 'constructs condition query for asset_id' do
        expected_response = "(ci_type_id: #{@subtree_ids.join(',')})"
        actual_response = subject.new.construct_filter_params([{ 'condition' => 'asset_type_id', 'operator' => 'is', 'value' => [1] }])
        expect(actual_response).to eq(expected_response)
      end

      it 'constructs condition query for department_id' do
        expected_response = "(department_id: 1) AND (ci_type_id: #{@subtree_ids.join(',')})"
        actual_response = subject.new.construct_filter_params([{ 'condition' => 'department_id', 'operator' => 'is_in', 'value' => [1] }])
        expect(actual_response).to eq(expected_response)
      end

      it 'constructs condition query for name' do
        expected_response = "(name: 'test asset') AND (ci_type_id: #{@subtree_ids.join(',')})"
        actual_response = subject.new.construct_filter_params([{ 'condition' => 'name', 'operator' => 'is_in', 'value' => ['test asset'] }])
        expect(actual_response).to eq(expected_response)
      end

      it 'constructs condition query for asset tag' do
        expected_response = "(asset_tag: 'TAG-123') AND (ci_type_id: #{@subtree_ids.join(',')})"
        actual_response = subject.new.construct_filter_params([{ 'condition' => 'asset_tag', 'operator' => 'is_in', 'value' => ['TAG-123'] }])
        expect(actual_response).to eq(expected_response)
      end

      it 'constructs condition query for location_id' do
        expected_response = "(location_id: 1) AND (ci_type_id: #{@subtree_ids.join(',')})"
        actual_response = subject.new.construct_filter_params([{ 'condition' => 'location_id', 'operator' => 'is_in', 'value' => [1] }])
        expect(actual_response).to eq(expected_response)
      end

      it 'constructs condition query for user_id' do
        expected_response = "(user_id: 1) AND (ci_type_id: #{@subtree_ids.join(',')})"
        actual_response = subject.new.construct_filter_params([{ 'condition' => 'user_id', 'operator' => 'is_in', 'value' => [1] }])
        expect(actual_response).to eq(expected_response)
      end

      it 'constructs condition query for agent_id' do
        expected_response = "(agent_id: 1) AND (ci_type_id: #{@subtree_ids.join(',')})"
        actual_response = subject.new.construct_filter_params([{ 'condition' => 'agent_id', 'operator' => 'is_in', 'value' => [1] }])
        expect(actual_response).to eq(expected_response)
      end

      it 'constructs condition query for health' do
        expected_response = "(health: 2) AND (ci_type_id: #{@subtree_ids.join(',')})"
        actual_response = subject.new.construct_filter_params([{ 'condition' => 'health', 'operator' => 'is_in', 'value' => ['operational'] }])
        expect(actual_response).to eq(expected_response)
      end

      it 'constructs condition query for impact' do
        expected_response = "(impact: 1) AND (ci_type_id: #{@subtree_ids.join(',')})"
        actual_response = subject.new.construct_filter_params([{ 'condition' => 'impact', 'operator' => 'is_in', 'value' => ['low'] }])
        expect(actual_response).to eq(expected_response)
      end

      it 'constructs condition query for created_at' do
        expected_response = "created_at :> '#{Time.zone.now.beginning_of_day.utc.iso8601}' AND created_at :< '#{Time.zone.now.end_of_day.utc.iso8601}' AND (ci_type_id: #{@subtree_ids.join(',')})"
        actual_response = subject.new.construct_filter_params([{ 'condition' => 'created_at', 'operator' => 'is', 'value' => 'today' }])
        expect(actual_response).to eq(expected_response)
      end

      it 'constructs condition query for updated_at' do
        expected_response = "updated_at :> '#{Time.zone.now.beginning_of_day.utc.iso8601}' AND updated_at :< '#{Time.zone.now.end_of_day.utc.iso8601}' AND (ci_type_id: #{@subtree_ids.join(',')})"
        actual_response = subject.new.construct_filter_params([{ 'condition' => 'updated_at', 'operator' => 'is', 'value' => 'today' }])
        expect(actual_response).to eq(expected_response)
      end

      context 'when ESM is enabled' do
        before_all do
          @workspace = create_workspaces({state: Workspace::WORKSPACE_STATE[:active], primary: false})
          ci_role = create_role({ privilege_list: [:view_ci, :manage_ci, :delete_ci] })
          ws_info = {
            workspace_info: [
              {workspace_id: @workspace.display_id, observer_of: [], member_of: [], roles:[{role_id: ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
            ]
          }
          @user = add_test_esm_agent(@account, ws_info)
        end

        before { @user.make_current }

        context 'when single value is passed' do
          before do
            allow_any_instance_of(subject).to receive(:privileges).and_return(%w[view_ci])
          end

          it 'constructs condition query for workspace_id' do
            expected_response = "(workspace_id: #{@workspace.display_id}) AND (ci_type_id: #{@subtree_ids.join(',')})"
            actual_response = subject.new.construct_filter_params([{ 'condition' => 'workspace_id', 'operator' => 'is_in', 'value' => [@workspace.display_id] }])
            expect(actual_response).to eq(expected_response)
          end
        end
      end
    end

    context 'when multiple values are passed' do
      it 'constructs condition query for department_id' do
        expected_response = "(department_id: 1 OR department_id: 2) AND (ci_type_id: #{@subtree_ids.join(',')})"
        actual_response = subject.new.construct_filter_params([{ 'condition' => 'department_id', 'operator' => 'is_in', 'value' => [1, 2] }])
        expect(actual_response).to eq(expected_response)
      end

      it 'constructs condition query for location_id' do
        expected_response = "(location_id: 1 OR location_id: 2) AND (ci_type_id: #{@subtree_ids.join(',')})"
        actual_response = subject.new.construct_filter_params([{ 'condition' => 'location_id', 'operator' => 'is_in', 'value' => [1, 2] }])
        expect(actual_response).to eq(expected_response)
      end

      it 'constructs condition query for user_id' do
        expected_response = "(user_id: 1 OR user_id: 2) AND (ci_type_id: #{@subtree_ids.join(',')})"
        actual_response = subject.new.construct_filter_params([{ 'condition' => 'user_id', 'operator' => 'is_in', 'value' => [1, 2] }])
        expect(actual_response).to eq(expected_response)
      end

      it 'constructs condition query for agent_id' do
        expected_response = "(agent_id: 1 OR agent_id: 2) AND (ci_type_id: #{@subtree_ids.join(',')})"
        actual_response = subject.new.construct_filter_params([{ 'condition' => 'agent_id', 'operator' => 'is_in', 'value' => [1, 2] }])
        expect(actual_response).to eq(expected_response)
      end

      it 'constructs condition query for health' do
        expected_response = "(health: 1 OR health: 2) AND (ci_type_id: #{@subtree_ids.join(',')})"
        actual_response = subject.new.construct_filter_params([{ 'condition' => 'health', 'operator' => 'is_in', 'value' => %w(needs_attention operational) }])
        expect(actual_response).to eq(expected_response)
      end

      it 'constructs condition query for impact' do
        expected_response = "(impact: 1 OR impact: 2) AND (ci_type_id: #{@subtree_ids.join(',')})"
        actual_response = subject.new.construct_filter_params([{ 'condition' => 'impact', 'operator' => 'is_in', 'value' => %w(low medium) }])
        expect(actual_response).to eq(expected_response)
      end
    end

    context 'when no value is passed' do
      shared_examples 'no_value_passed' do |condition|
        context "when condition is #{condition}" do
          it "constructs condition query with ci_type_id" do
            expected_response = "(ci_type_id: #{@subtree_ids.join(',')})"
            actual_response = subject.new.construct_filter_params([{ 'condition' => condition, 'operator' => 'is', 'value' => [] }])
            expect(actual_response).to eq(expected_response)
          end
        end
      end

      include_examples 'no_value_passed', 'asset_id'
      include_examples 'no_value_passed', 'department_id'
      include_examples 'no_value_passed', 'location_id'
      include_examples 'no_value_passed', 'user_id'
      include_examples 'no_value_passed', 'agent_id'
      include_examples 'no_value_passed', 'health'
      include_examples 'no_value_passed', 'impact'

      context 'when ESM is enabled' do
        before_all do
          @workspaces = []
          2.times { @workspaces << create_workspaces({state: Workspace::WORKSPACE_STATE[:active], primary: false}) }
          ci_role = create_role({ privilege_list: [:view_ci, :manage_ci, :delete_ci] })
          ws_info = {
            workspace_info: [
              {workspace_id: @workspaces.first.display_id, observer_of: [], member_of: [], roles:[{role_id: ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]},
              {workspace_id: @workspaces.last.display_id, observer_of: [], member_of: [], roles:[{role_id: ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]},
            ]
          }
          @user = add_test_esm_agent(@account, ws_info)
        end

        before do
          @user.make_current
          allow_any_instance_of(subject).to receive(:privileges).and_return(%w[view_ci])
        end

        it 'constructs condition query for workspace_id' do
          expected_response = "(workspace_id: #{@workspaces.first.display_id} OR workspace_id: #{@workspaces.last.display_id}) AND (ci_type_id: #{@subtree_ids.join(',')})"
          actual_response = subject.new.construct_filter_params([{ 'condition' => 'workspace_id', 'operator' => 'is_in', 'value' => [@workspaces.first.display_id, @workspaces.last.display_id] }])
          expect(actual_response).to eq(expected_response)
        end
      end
    end

    it 'constructs condition query when invalid value is passed for condition' do
      expected_response = "(ci_type_id: #{@subtree_ids.join(',')})"
      actual_response = subject.new.construct_filter_params([{ 'condition' => 'invalid', 'operator' => 'is_in', 'value' => 'invalid' }])
      expect(actual_response).to eq(expected_response)
    end

    it 'constructs condition query when invalid value is passed for health' do
      expected_response = "(health: ) AND (ci_type_id: #{@subtree_ids.join(',')})"
      actual_response = subject.new.construct_filter_params([{ 'condition' => 'health', 'operator' => 'is_in', 'value' => ['invalid'] }])
      expect(actual_response).to eq(expected_response)
    end

    it 'constructs condition query when invalid value is passed for impact' do
      expected_response = "(impact: ) AND (ci_type_id: #{@subtree_ids.join(',')})"
      actual_response = subject.new.construct_filter_params([{ 'condition' => 'impact', 'operator' => 'is_in', 'value' => ['invalid'] }])
      expect(actual_response).to eq(expected_response)
    end

    context 'when ESM is enabled' do
      before_all do
        @workspace = create_workspaces({state: Workspace::WORKSPACE_STATE[:active], primary: false})
        ci_role = create_role({ privilege_list: [:view_ci, :manage_ci, :delete_ci] })
        ws_info = {
          workspace_info: [
            {workspace_id: @workspace.display_id, observer_of: [], member_of: [], roles:[{role_id: ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
          ]
        }
        @user = add_test_esm_agent(@account, ws_info)
      end

      before do
        @user.make_current
        allow_any_instance_of(subject).to receive(:privileges).and_return(%w[view_ci])
      end

      it 'constructs condition query when invalid value is passed for workspace_id' do
        expected_response = "(workspace_id: #{@workspace.display_id}) AND (ci_type_id: #{@subtree_ids.join(',')})"
        actual_response = subject.new.construct_filter_params([{ 'condition' => 'workspace_id', 'operator' => 'is_in', 'value' => [@workspace.display_id, Faker::Number.number(digits: 8).to_i] }])
        expect(actual_response).to eq(expected_response)
      end
    end
  end
end
