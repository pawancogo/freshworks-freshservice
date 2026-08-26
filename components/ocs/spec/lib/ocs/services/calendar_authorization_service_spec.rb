# frozen_string_literal: true
require 'spec_helper'

require Rails.root.join('components/ocs/spec/spec_helper.rb')
require(Rails.root.join("spec/support/workspaces_helper.rb"))

RSpec.describe Ocs::Services::CalendarAuthorizationService, type: :serviceobject do
  include UsersHelper
  include RolesHelper
  include GroupHelper
  include WorkspaceHelper
  include TicketHelper
  include AgentHelper

  let(:account) { Account.first.make_current }
  let(:workspace) { account.workspaces.create(name: Faker::Name.name, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it]) }
  let(:workspace2) { account.workspaces.create(name: Faker::Name.name, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it]) }

  let(:user) do
    Account.current.agents.first.user
  end

  let(:ocs_group_in_workspace) { User.current.groups.create!(ocs_schedule_id: 100, name: 'Test Group 1', workspace_id: workspace.display_id) }
  let(:ocs_group_in_workspace2) { User.current.groups.create!(ocs_schedule_id: 101, name: 'Test Group 2', workspace_id: workspace2.display_id) }

  before do
    user.make_current
    ocs_group_in_workspace
    ocs_group_in_workspace2
    Account.current.remove_instance_variable(:@groups_from_cache)
  end

  describe '#call' do
    context 'when user is an account admin' do
      it 'returns all schedule IDs' do
        result = described_class.new.call
        expect(result).to contain_exactly(ocs_group_in_workspace.ocs_schedule_id, ocs_group_in_workspace2.ocs_schedule_id)
      end
    end

    context 'when user is a workspace admin' do
      before do
        allow_any_instance_of(User).to receive(:is_account_admin?).and_return(false)
        allow_any_instance_of(User).to receive(:workspace_admin?).with(workspace).and_return(true)
        allow_any_instance_of(User).to receive(:workspace_admin?).with(workspace2).and_return(false)
      end

      it 'returns schedule IDs for accessible workspaces' do
        result = described_class.new.call
        expect(result).to contain_exactly(ocs_group_in_workspace.ocs_schedule_id)
      end
    end

    context 'when user is an agent with group privileges' do
      it 'returns schedule IDs for groups with privileges with account admin' do
        result = described_class.new.call
        expect(result).to contain_exactly(ocs_group_in_workspace.ocs_schedule_id, ocs_group_in_workspace2.ocs_schedule_id)
      end

      it 'returns schedule IDs for groups with privileges without account admin or workspace admin' do
        allow_any_instance_of(User).to receive(:is_account_admin?).and_return(false)
        allow_any_instance_of(described_class).to receive(:workspace_admin?).and_return(false)

        result = described_class.new.call
        expect(result).to eq([])
      end
    end

    context 'when schedule_id is provided' do
      context 'and user has access to the group' do
        before do
          allow_any_instance_of(User).to receive(:is_account_admin?).and_return(false)
          allow_any_instance_of(User).to receive(:workspace_admin?).with(workspace).and_return(true)
        end

        it 'returns the schedule ID' do
          result = described_class.new(schedule_id: ocs_group_in_workspace.ocs_schedule_id).call
          expect(result).to eq([ocs_group_in_workspace.ocs_schedule_id])
        end

        it 'returns an empty array when the group is not found' do
          result = described_class.new(schedule_id: Faker::Number.number(digits: 2)).call
          expect(result).to eq([])
        end
      end

      context 'and user does not have access to the group' do
        it 'returns an empty array' do
          allow_any_instance_of(User).to receive(:privilege?).and_return(false)
          result = described_class.new(schedule_id: ocs_group_in_workspace.ocs_schedule_id).call
          expect(result).to eq([])
        end

        it 'returns an empty array when there are no groups associated with any schedule' do
          allow_any_instance_of(User).to receive(:privilege?).and_return(false)
          result = described_class.new.call
          expect(result).to eq([])
        end
      end
    end
  end

  context 'when context is delegate_shifts' do
    let(:account) { Account.first.make_current }

    let(:user) do
      Account.current.agents.first.user
    end

    before do
      user.make_current
      ocs_group_in_workspace
      ocs_group_in_workspace2
    end

    context 'when user has account-level access for all required privileges' do
      before do
        [:manage_tickets, :view_schedules, :delegate_oncall_shifts, :override_shifts].each do |privilege|
          allow(user).to receive(:privilege?).with(privilege, nil, options: { account_level_access: true }).and_return(true)
        end
        allow_any_instance_of(User).to receive(:user_workspaces).with(anything).and_return([workspace, workspace2])
      end

      it 'returns intersected schedule IDs from all privileges' do
        result = described_class.new(context: 'delegate_shifts').call
        expect(result).to contain_exactly(ocs_group_in_workspace.ocs_schedule_id, ocs_group_in_workspace2.ocs_schedule_id)
      end
    end

    context 'when user does not have account-level access and fallback to accessible groups' do
      before do
        [:manage_tickets, :view_schedules, :delegate_oncall_shifts, :override_shifts].each do |privilege|
          allow(user).to receive(:privilege?).with(privilege, nil, options: { account_level_access: true }).and_return(false)
        end

        allow(user).to receive(:accessible_groups).with(:manage_tickets).and_return([ocs_group_in_workspace.id])
        allow(user).to receive(:accessible_groups).with(:view_schedules).and_return([ocs_group_in_workspace2.id])
        allow(user).to receive(:accessible_groups).with(:delegate_oncall_shifts).and_return([ocs_group_in_workspace.id])
        allow(user).to receive(:accessible_groups).with(:override_shifts).and_return([ocs_group_in_workspace2.id])
      end

      it 'returns intersected schedule IDs from accessible groups' do
        result = described_class.new(context: 'delegate_shifts').call
        expect(result).to contain_exactly(ocs_group_in_workspace.ocs_schedule_id, ocs_group_in_workspace2.ocs_schedule_id)
      end
    end
  end
end
