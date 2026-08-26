# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Ocs::Privileges, type: :serviceobject do
  include UsersHelper
  include RolesHelper
  include GroupHelper
  include WorkspaceHelper

  let(:account) do
    @account.make_current
  end

  let(:privileges_cache) do
    {
      "admin" => {
        "helpdesk_actions" => 0,
        "view_schedules" => 1,
        "manage_schedules" => 2,
        "override_shifts" => 3
      },
      "agent" => {
        "delegate_oncall_shifts" => 3
      }
    }
  end

  let(:resource_privileges_cache) do
    {
      "PUT" => {
        "/{scheduleId}/shifts/{shiftId}/rosters/override" => "delegate_oncall_shifts"
      }
    }
  end

  before do
    allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
  end

  describe 'privileges for esm account' do
    before(:each) do
      @account = Account.current
      @account.reload
      @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
      @primary_ws = Workspace.primary_workspace
    end

    let(:wg) do
      create_group(@account, workspace_id: @primary_ws.display_id)
    end

    let(:default_path) { "/api/v1/schedules" }
    let(:default_method) { "PUT" }

    it 'should return zero privileges for ESM account with no privileges for user all workspace' do
      test_user = add_agent(@account)
      allow_any_instance_of(User).to receive(:privilege?).and_return(false)
      Ocs::Privileges.for(test_user, default_path, default_method).map do |privilege|
        expect(privilege[:privileges]).to eq("0")
      end
    end

    it 'should return all privileges for ESM account with all privileges for user for particular workspace' do
      test_role = create_role(privilege_list: %w[manage_schedules view_schedules])
      ws_info = {
        role: test_role.id,
        workspace_info: [
          { workspace_id: @primary_ws.display_id, observer_of: [], member_of: [wg.id], roles: [{ role_id: test_role.id }] }
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      resp = { workspace_id: @primary_ws.display_id, privileges: "7" }
      Ocs::Privileges.for(user, default_path, default_method).each do |privilege|
        if privilege[:workspace_id] == resp[:workspace_id]
          expect(privilege[:privileges]).to eq(resp[:privileges])
        else
          expect(privilege[:privileges]).to eq("1")
        end
        expect(privilege[:agent_privileges]).to be_a(Hash)
      end
    ensure
      user.try(:destroy)
      test_role.try(:destroy)
    end

    it 'should return view_schedules privileges for ESM account with view_schedules privileges for user for particular workspace' do
      test_role = create_role(privilege_list: %w[view_schedules])
      ws_info = {
        role: test_role.id,
        workspace_info: [
          { workspace_id: @primary_ws.display_id, observer_of: [], member_of: [wg.id], roles: [{ role_id: test_role.id }] }
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      resp = { workspace_id: @primary_ws.display_id, privileges: "3" }
      Ocs::Privileges.for(user, default_path, default_method).each do |privilege|
        if privilege[:workspace_id] == resp[:workspace_id]
          expect(privilege[:privileges]).to eq(resp[:privileges])
        else
          expect(privilege[:privileges]).to eq("1")
        end
        expect(privilege[:agent_privileges]).to be_a(Hash)
      end
    ensure
      user.try(:destroy)
      test_role.try(:destroy)
    end

    it 'should return manage_schedules privileges for ESM account with manage_schedules privileges for user for particular workspace' do
      test_role = create_role(privilege_list: %w[manage_schedules])
      ws_info = {
        role: test_role.id,
        workspace_info: [
          { workspace_id: @primary_ws.display_id, observer_of: [], member_of: [wg.id], roles: [{ role_id: test_role.id }] }
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      resp = { workspace_id: @primary_ws.display_id, privileges: "5" }
      Ocs::Privileges.for(user, default_path, default_method).each do |privilege|
        if privilege[:workspace_id] == resp[:workspace_id]
          expect(privilege[:privileges]).to eq(resp[:privileges])
        else
          expect(privilege[:privileges]).to eq("1")
        end
        expect(privilege[:agent_privileges]).to be_a(Hash)
      end
    ensure
      user.try(:destroy)
      test_role.try(:destroy)
    end

    it 'should return correct agent_privileges for a given path and method' do
      test_role = create_role(privilege_list: %w[delegate_oncall_shifts])
      ws_info = {
        role: test_role.id,
        workspace_info: [
          { workspace_id: @primary_ws.display_id, observer_of: [], member_of: [wg.id], roles: [{ role_id: test_role.id }] }
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      override_path = "/120/shifts/240/rosters/override"
      override_method = "PUT"

      allow_any_instance_of(Ocs::Privileges).to receive(:accessible_schedules)
                                                        .with(user, Account.current, "delegate_oncall_shifts")
                                                        .and_return([123, 456])

      group1 = double("Group", id: 1234, ocs_schedule_id: 123)
      group2 = double("Group", id: 5678, ocs_schedule_id: 456)
      group3 = double("Group", id: 9999, ocs_schedule_id: nil)

      allow(Account).to receive(:current).and_return(@account)
      allow(@account).to receive(:groups_from_cache).and_return([group1, group2, group3])

      allow(MemcacheKeys).to receive(:get_from_cache).and_return(nil) # Default stub to avoid unexpected calls
      allow(MemcacheKeys).to receive(:get_from_cache).with(MemcacheKeys.key(:privileges, "oncall"))
                                                     .and_return(privileges_cache)
      allow(MemcacheKeys).to receive(:get_from_cache).with(MemcacheKeys.key(:resource_privileges, "oncall"))
                                                     .and_return(resource_privileges_cache)
      Ocs::Privileges.for(user, override_path, override_method).each do |privilege|
        expect(privilege[:agent_privileges]).to be_a(Hash)
        expect(privilege[:agent_privileges].keys).to contain_exactly("8")
        expect(privilege[:agent_privileges]["8"]).to eq([1234, 5678])
      end
    ensure
      user.try(:destroy)
      test_role.try(:destroy)
    end

    it 'should return empty agent_privileges for an unprivileged path and method' do
      test_role = create_role(privilege_list: %w[delegate_oncall_shifts])
      ws_info = {
        role: test_role.id,
        workspace_info: [
          { workspace_id: @primary_ws.display_id, observer_of: [], member_of: [wg.id], roles: [{ role_id: test_role.id }] }
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      override_path = "/120/shifts/240/preview"
      override_method = "POST"
      Ocs::Privileges.for(user, override_path, override_method).each do |privilege|
        expect(privilege[:agent_privileges]).to be_empty
      end
    ensure
      user.try(:destroy)
      test_role.try(:destroy)
    end

    it 'should return empty agent_privileges when accessible_schedules returns empty groups' do
      test_role = create_role(privilege_list: %w[manage_schedules])
      ws_info = {
        role: test_role.id,
        workspace_info: [
          { workspace_id: @primary_ws.display_id, observer_of: [], member_of: [wg.id], roles: [{ role_id: test_role.id }] }
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      override_path = "/120/shifts/240/rosters/override"
      override_method = "PUT"
      allow_any_instance_of(Ocs::Privileges).to receive(:accessible_schedules).and_return([])
      Ocs::Privileges.for(user, override_path, override_method).each do |privilege|
        expect(privilege[:agent_privileges]).to be_empty
      end
    ensure
      user.try(:destroy)
      test_role.try(:destroy)
    end
  end

  describe 'compute_encoded_agent_privilege_value' do
    let(:user) { double('User') }
    let(:options) { { workspace_id: 'test_workspace' } }

    before do
      allow(described_class).to receive(:privileges).and_return(
        'agent' => {
          'test_privilege' => 3,
          'other_privilege' => 4
        }
      )
      allow(described_class).to receive(:resource_privileges).and_return({})
    end

    it 'skips privileges that dont match required_privilege' do
      allow(described_class).to receive(:find_privileges_required_for_path).and_return('test_privilege')
      allow_any_instance_of(Ocs::Privileges).to receive(:accessible_schedules)
                                                        .with(user, Account.current, 'test_privilege')
                                                        .and_return([123])
      allow(Account).to receive(:current).and_return(account)
      group = double("Group", id: 123, ocs_schedule_id: 123)
      allow(account).to receive(:groups_from_cache).and_return([group])
      result = described_class.send(:compute_encoded_agent_privilege_value, user, 'path', 'method', options: options)
      expect(result.keys).to contain_exactly('8') # 2^3 = 8, assuming mask = 3
      expect(result['8']).to eq([123])
    end

    it 'returns empty hash when no privileges match required_privilege' do
      allow(described_class).to receive(:find_privileges_required_for_path).and_return('non_matching_privilege')
      result = described_class.send(:compute_encoded_agent_privilege_value, user, 'path', 'method', options: options)
      expect(result).to eq({})
    end
  end
end
