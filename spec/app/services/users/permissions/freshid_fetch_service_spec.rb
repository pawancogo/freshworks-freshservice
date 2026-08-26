# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Users::Permissions::FreshidFetchService, type: :service do
  include GroupHelper
  include WorkspacesHelper

  let(:user) { @agent }
  let(:account) { @account }
  let(:global_workspace) { Workspace.global_workspace }
  let(:primary_workspace) { Workspace.primary_workspace }
  let(:test_workspace) { create_workspace({ name: "Test Workspace - #{Time.zone.now}" }) }
  let(:all_group_ids) { @account.groups.where(workspace_id: primary_workspace.display_id).ids.map(&:to_s) }
  let(:agent_group1) { create_group(@account, {workspace_id: primary_workspace.display_id}) }
  let(:agent_group2) { create_group(@account, {workspace_id: primary_workspace.display_id}) }

  let(:freshid_response) do
    {
      user_permissions: {
        scoped_permissions: [
          {
            workspace_id: global_workspace.display_id.to_s,
            scope_info: [
              {
                scope: :ACCOUNT,
                permissions: %w[view_admin view_department manage_department delete_department],
                groups: [],
                user_id: nil,
                workspaces: account.workspaces.pluck(:display_id).map(&:to_s)
              }
            ]
          },
          {
            workspace_id: primary_workspace.display_id.to_s,
            scope_info: [
              {
                scope: :SPECIFIED_GROUP,
                permissions: %w[view_releases view_problems view_changes manage_tickets edit_ticket_properties reply_suggester],
                groups: [agent_group1.id.to_s, agent_group2.id.to_s], # Groups specifically mentioned during role assignment
                user_id: nil,
                workspaces: []
              },
              {
                scope: :ASSIGNED_ITEMS,
                permissions: %w[view_solutions publish_solution delete_solution],
                groups: [],
                user_id: user.id.to_s,
                workspaces: []
              },
              {
                scope: :GROUP,
                permissions: %w[view_releases view_problems view_changes create_releases create_problems create_changes],
                groups: all_group_ids[0...5], # Groups in which user is a member
                user_id: nil,
                workspaces: []
              },
              {
                scope: :WORKSPACE,
                permissions: %w[reply_ticket manage_tickets forward_ticket edit_note],
                groups: all_group_ids, # all groups present in this workspace
                user_id: nil,
                workspaces: []
              }
            ]
          }
        ]
      },
      account_data_version: 10
    }
  end

  let(:empty_response) { { user_permissions: { scoped_permissions: [] } } }
  let(:nil_scoped_permissions_response) { { user_permissions: { scoped_permissions: nil } } }

  before do
    allow(Freshid::V2::Models::RbacReadPermissions).to receive(:list_all_permissions_of_fs_user).and_return(freshid_response)
  end

  describe '#call' do
    context 'when fetch_type is :user_privileged_groups' do
      let(:service) { described_class.new(user: user, fetch_type: :user_privileged_groups) }

      context 'when FreshID returns valid permissions' do
        it 'builds user privileged groups hash correctly' do
          allow(WorkspaceStrategies::Helpers::UserRole).to receive(:fetch).with('allowed_workspaces', workspace_id: primary_workspace.display_id).and_return([primary_workspace.display_id])
          result = service.call
          expect(result).to be_a(Hash)
          expect(result[:version]).to eq(10)
          data = result[:data]
          # Only SPECIFIED_GROUP scope permissions should be included
          expect(data.keys).to include(:view_releases, :view_problems, :view_changes, :manage_tickets, :edit_ticket_properties, :reply_suggester)
          # Check structure: { permission: { workspace_id: [group_ids] } }
          expect(data[:view_releases]).to be_a(Hash)
          expect(data[:view_releases][primary_workspace.display_id]).to match_array([agent_group1.id, agent_group2.id])
          expect(data[:manage_tickets][primary_workspace.display_id]).to match_array([agent_group1.id, agent_group2.id])
          expect(data[:edit_ticket_properties][primary_workspace.display_id]).to match_array([agent_group1.id, agent_group2.id])
        end

        it 'excludes non-SPECIFIED_GROUP scopes' do
          allow(WorkspaceStrategies::Helpers::UserRole).to receive(:fetch).with('allowed_workspaces', workspace_id: global_workspace.display_id).and_return([global_workspace.display_id])
          allow(WorkspaceStrategies::Helpers::UserRole).to receive(:fetch).with('allowed_workspaces', workspace_id: primary_workspace.display_id).and_return([primary_workspace.display_id])
          result = service.call
          data = result[:data]
          # ACCOUNT, ASSIGNED_ITEMS, GROUP, WORKSPACE scope permissions should not be included
          expect(data[:view_department]).to be_nil
          expect(data[:view_solutions]).to be_nil
          expect(data[:create_releases]).to be_nil
          expect(data[:reply_ticket]).to be_nil
        end

        it 'calls FreshID with correct parameters' do
          expect(Freshid::V2::Models::RbacReadPermissions).to receive(:list_all_permissions_of_fs_user).with(
            { user_id: user.id.to_s },
            account.organisation_domain,
            'freshservice',
            account.id.to_s
          ).and_return(freshid_response)
          service.call
        end

        it 'handles allowed_workspaces correctly' do
          allowed_workspaces = [primary_workspace.display_id, 999]
          allow(WorkspaceStrategies::Helpers::UserRole).to receive(:fetch).with('allowed_workspaces', workspace_id: primary_workspace.display_id).and_return(allowed_workspaces)
          result = service.call
          expect(result[:data][:view_releases].keys).to match_array(allowed_workspaces)
          expect(result[:data][:manage_tickets].keys).to match_array(allowed_workspaces)
          expect(result[:data][:edit_ticket_properties].keys).to match_array(allowed_workspaces)
        end
      end

      context 'when workspace is not found in account' do
        let(:invalid_workspace_response) do
          {
            user_permissions: {
              scoped_permissions: [
                {
                  workspace_id: '99999',
                  scope_info: [
                    {
                      scope: :SPECIFIED_GROUP,
                      permissions: %w[view_releases],
                      groups: %w[1237],
                      user_id: nil,
                      workspaces: []
                    }
                  ]
                }
              ]
            }
          }
        end

        before do
          allow(Freshid::V2::Models::RbacReadPermissions).to receive(:list_all_permissions_of_fs_user).and_return(invalid_workspace_response)
        end

        it 'skips invalid workspace and returns empty hash' do
          result = service.call
          expect(result).to eq({ data: {}, version: nil })
        end
      end

      context 'when FreshID returns empty scoped_permissions' do
        before do
          allow(Freshid::V2::Models::RbacReadPermissions).to receive(:list_all_permissions_of_fs_user).and_return(empty_response)
        end

        it 'returns empty hash' do
          result = service.call
          expect(result).to eq({ data: {}, version: nil })
        end
      end

      context 'when FreshID returns nil scoped_permissions' do
        before do
          allow(Freshid::V2::Models::RbacReadPermissions).to receive(:list_all_permissions_of_fs_user).and_return(nil_scoped_permissions_response)
        end

        it 'returns empty hash' do
          result = service.call
          expect(result).to eq({ data: {}, version: nil })
        end
      end

      context 'when FreshID call returns nil' do
        before do
          allow(Freshid::V2::Models::RbacReadPermissions).to receive(:list_all_permissions_of_fs_user).and_return(nil)
        end

        it 'returns empty hash' do
          result = service.call
          expect(result).to eq({ data: {}, version: nil })
        end
      end
    end

    context 'when fetch_type is :user_privileged_workspaces' do
      let(:service) { described_class.new(user: user, fetch_type: :user_privileged_workspaces) }

      context 'when FreshID returns valid permissions' do
        before do
          allow(WorkspaceStrategies::Helpers::UserRole).to receive(:fetch).with('allowed_workspaces', workspace_id: global_workspace.display_id).and_return([global_workspace.display_id])
          allow(WorkspaceStrategies::Helpers::UserRole).to receive(:fetch).with('allowed_workspaces', workspace_id: primary_workspace.display_id).and_return([primary_workspace.display_id])
        end

        it 'builds user privileged workspaces hash correctly' do
          result = service.call
          expect(result).to be_a(Hash)
          expect(result[:version]).to eq(10)
          data = result[:data]
          # All scope permissions should be included
          expect(data.keys).to include(:view_department, :manage_department, :delete_department, :view_admin)
          expect(data.keys).to include(:view_releases, :view_problems, :view_changes, :manage_tickets, :edit_ticket_properties, :reply_suggester)
          expect(data.keys).to include(:view_solutions, :publish_solution, :delete_solution)
          expect(data.keys).to include(:create_releases, :create_problems, :create_changes)
          expect(data.keys).to include(:reply_ticket, :manage_tickets, :forward_ticket, :edit_note)
          # Check structure: { permission: [workspace_ids] }
          expect(data[:view_department]).to be_an(Array)
          expect(data[:view_department]).to include(global_workspace.display_id)
          expect(data[:manage_tickets]).to include(primary_workspace.display_id)
          expect(data[:view_solutions]).to include(primary_workspace.display_id)
          expect(data[:create_releases]).to include(primary_workspace.display_id)
          expect(data[:reply_ticket]).to include(primary_workspace.display_id)
          expect(data[:helpdesk_actions]).to match_array([global_workspace.display_id, primary_workspace.display_id])
        end

        it 'calls FreshID with correct parameters' do
          expect(Freshid::V2::Models::RbacReadPermissions).to receive(:list_all_permissions_of_fs_user).with(
            { user_id: user.id.to_s },
            account.organisation_domain,
            'freshservice',
            account.id.to_s
          ).and_return(freshid_response)

          service.call
        end

        it 'does not duplicate workspace IDs' do
          # Set up multiple allowed workspaces
          allowed_workspaces = [primary_workspace.display_id, primary_workspace.display_id + 1]
          allow(WorkspaceStrategies::Helpers::UserRole).to receive(:fetch).with('allowed_workspaces', workspace_id: global_workspace.display_id).and_return(allowed_workspaces)
          allow(WorkspaceStrategies::Helpers::UserRole).to receive(:fetch).with('allowed_workspaces', workspace_id: primary_workspace.display_id).and_return([primary_workspace.display_id])
          result = service.call
          # Each workspace should appear only once
          expect(result[:data][:view_department].uniq).to eq(result[:data][:view_department])
        end

        context 'when user is an agent' do
          let(:agent_user) { @agent }
          let(:service) { described_class.new(user: agent_user, fetch_type: :user_privileged_workspaces) }

          before do
            allow(agent_user).to receive_message_chain(:workspace_privileges, :pluck).with(:workspace_id).and_return([global_workspace.display_id, primary_workspace.display_id])
            allow(WorkspaceStrategies::Helpers::UserRole).to receive(:fetch).and_return([primary_workspace.display_id])
          end

          it 'includes helpdesk_actions with workspace_privileges' do
            result = service.call
            expect(result[:data][:helpdesk_actions]).to be_present
            expect(result[:data][:helpdesk_actions]).to match_array([global_workspace.display_id, primary_workspace.display_id])
          end
        end

        context 'when user is not an agent' do
          let(:agent_user) { @agent }
          let(:service) { described_class.new(user: agent_user, fetch_type: :user_privileged_workspaces) }

          before do
            allow(agent_user).to receive(:agent?).and_return(false)
            allow(Freshid::V2::Models::RbacReadPermissions).to receive(:list_all_permissions_of_fs_user).and_return(freshid_response)
            allow(WorkspaceStrategies::Helpers::UserRole).to receive(:fetch).and_return([primary_workspace.display_id])
          end

          it 'does not include helpdesk_actions' do
            result = service.call
            expect(result[:data][:helpdesk_actions]).to be_nil
          end
        end
      end

      context 'when workspace is a business workspace' do
        let(:business_workspace_response) do
          {
            user_permissions: {
              scoped_permissions: [
                {
                  workspace_id: test_workspace.display_id.to_s,
                  scope_info: [
                    {
                      scope: :WORKSPACE,
                      permissions: %w[manage_tickets reply_ticket view_changes view_problems view_releases view_solutions],
                      groups: [],
                      user_id: nil,
                      workspaces: []
                    }
                  ]
                }
              ]
            }
          }
        end

        before do
          allow(Freshid::V2::Models::RbacReadPermissions).to receive(:list_all_permissions_of_fs_user).and_return(business_workspace_response)
          allow(test_workspace).to receive(:business_workspace?).and_return(true)
          allow(WorkspaceStrategies::Helpers::UserRole).to receive(:fetch).with('allowed_workspaces', workspace_id: test_workspace.display_id).and_return([test_workspace.display_id])
        end

        it 'only includes business workspace privileges' do
          result = service.call
          # view_changes, view_problems, view_releases, should be excluded
          expect(result[:data][:view_changes]).to be_nil
          expect(result[:data][:view_problems]).to be_nil
          expect(result[:data][:view_releases]).to be_nil
          # business workspace privileges should be included
          expect(result[:data][:manage_tickets]).to include(test_workspace.display_id)
          expect(result[:data][:reply_ticket]).to include(test_workspace.display_id)
          expect(result[:data][:view_solutions]).to include(test_workspace.display_id)
        end
      end

      context 'when FreshID returns empty scoped_permissions' do
        before do
          allow(Freshid::V2::Models::RbacReadPermissions).to receive(:list_all_permissions_of_fs_user).and_return(empty_response)
        end

        it 'returns hash with helpdesk_actions permission' do
          result = service.call
          expect(result[:data]).to eq({helpdesk_actions: [global_workspace.display_id, primary_workspace.display_id]})
        end
      end

      context 'when FreshID returns nil scoped_permissions' do
        before do
          allow(Freshid::V2::Models::RbacReadPermissions).to receive(:list_all_permissions_of_fs_user).and_return(nil_scoped_permissions_response)
        end

        it 'returns empty hash' do
          result = service.call
          expect(result).to eq({ data: {}, version: nil })
        end
      end
    end

    context 'when fetch_type is invalid' do
      let(:service) { described_class.new(user: user, fetch_type: :invalid_type) }

      before do
        allow(Freshid::V2::Models::RbacReadPermissions).to receive(:list_all_permissions_of_fs_user).and_return(freshid_response)
      end

      it 'returns empty data with version from FreshID' do
        result = service.call
        expect(result).to eq({ data: {}, version: 10 })
      end
    end

    context 'when FreshID raises an exception' do
      let(:service) { described_class.new(user: user, fetch_type: :user_privileged_groups) }

      before do
        allow(Freshid::V2::Models::RbacReadPermissions).to receive(:list_all_permissions_of_fs_user).and_raise(StandardError.new('FreshID API Error'))
      end

      it 'logs the error' do
        expect(Rails.logger).to receive(:error).with(/Failed to fetch user permissions from FID/)
        service.call
      end

      it 'returns empty data with nil version' do
        result = service.call
        expect(result).to eq({ data: {}, version: nil })
      end

      it 'does not raise exception' do
        expect { service.call }.not_to raise_error
      end
    end

    context 'when scope_info has nil or empty permissions' do
      let(:nil_permissions_response) do
        {
          user_permissions: {
            scoped_permissions: [
              {
                workspace_id: primary_workspace.display_id.to_s,
                scope_info: [
                  {
                    scope: :WORKSPACE,
                    permissions: nil,
                    groups: [],
                    user_id: nil,
                    workspaces: []
                  }
                ]
              }
            ]
          }
        }
      end

      let(:service) { described_class.new(user: user, fetch_type: :user_privileged_groups) }

      before do
        allow(Freshid::V2::Models::RbacReadPermissions).to receive(:list_all_permissions_of_fs_user).and_return(nil_permissions_response)
        allow(WorkspaceStrategies::Helpers::UserRole).to receive(:fetch).with('allowed_workspaces', workspace_id: primary_workspace.display_id).and_return([primary_workspace.display_id])
      end

      it 'handles nil permissions gracefully' do
        result = service.call
        expect(result).to eq({ data: {}, version: nil })
      end
    end

    context 'when scope_info is nil or empty' do
      let(:nil_scope_info_response) do
        {
          user_permissions: {
            scoped_permissions: [
              {
                workspace_id: primary_workspace.display_id.to_s,
                scope_info: nil
              }
            ]
          }
        }
      end

      let(:service) { described_class.new(user: user, fetch_type: :user_privileged_groups) }

      before do
        allow(Freshid::V2::Models::RbacReadPermissions).to receive(:list_all_permissions_of_fs_user).and_return(nil_scope_info_response)
      end

      it 'handles nil scope_info gracefully' do
        result = service.call
        expect(result).to eq({ data: {}, version: nil })
      end
    end

    context 'when multiple workspaces have same permissions' do
      let(:multi_workspace_response) do
        {
          user_permissions: {
            scoped_permissions: [
              {
                workspace_id: primary_workspace.display_id.to_s,
                scope_info: [
                  {
                    scope: :SPECIFIED_GROUP,
                    permissions: %w[view_releases],
                    groups: %w[1001],
                    user_id: nil,
                    workspaces: []
                  }
                ]
              },
              {
                workspace_id: test_workspace.display_id.to_s,
                scope_info: [
                  {
                    scope: :SPECIFIED_GROUP,
                    permissions: %w[view_releases],
                    groups: %w[2001],
                    user_id: nil,
                    workspaces: []
                  }
                ]
              }
            ]
          }
        }
      end

      let(:service) { described_class.new(user: user, fetch_type: :user_privileged_groups) }

      before do
        allow(Freshid::V2::Models::RbacReadPermissions).to receive(:list_all_permissions_of_fs_user).and_return(multi_workspace_response)
        allow(WorkspaceStrategies::Helpers::UserRole).to receive(:fetch).with('allowed_workspaces', workspace_id: primary_workspace.display_id).and_return([primary_workspace.display_id])
        allow(WorkspaceStrategies::Helpers::UserRole).to receive(:fetch).with('allowed_workspaces', workspace_id: test_workspace.display_id).and_return([test_workspace.display_id])
      end

      it 'groups permissions correctly by workspace' do
        result = service.call
        expect(result[:data][:view_releases]).to be_a(Hash)
        expect(result[:data][:view_releases].keys).to match_array([primary_workspace.display_id, test_workspace.display_id])
        expect(result[:data][:view_releases][primary_workspace.display_id]).to eq([1001])
        expect(result[:data][:view_releases][test_workspace.display_id]).to eq([2001])
      end
    end

    context 'when allowed_workspaces returns multiple workspaces' do
      let(:service) { described_class.new(user: user, fetch_type: :user_privileged_workspaces) }
      let(:additional_workspace_ids) { [primary_workspace.display_id, primary_workspace.display_id + 1001, primary_workspace.display_id + 1002] }

      before do
        allow(WorkspaceStrategies::Helpers::UserRole).to receive(:fetch).with('allowed_workspaces', workspace_id: global_workspace.display_id).and_return(additional_workspace_ids)
        allow(WorkspaceStrategies::Helpers::UserRole).to receive(:fetch).with('allowed_workspaces', workspace_id: primary_workspace.display_id).and_return([primary_workspace.display_id])
      end

      it 'includes all allowed workspaces in the result' do
        result = service.call
        expect(result[:data][:view_department]).to match_array(additional_workspace_ids)
        expect(result[:data][:view_admin]).to match_array(additional_workspace_ids)
        expect(result[:data][:edit_ticket_properties]).to match_array([primary_workspace.display_id])
        expect(result[:data][:view_solutions]).to match_array([primary_workspace.display_id])
        expect(result[:data][:create_changes]).to match_array([primary_workspace.display_id])
        expect(result[:data][:reply_ticket]).to match_array([primary_workspace.display_id])
      end
    end
  end
end
