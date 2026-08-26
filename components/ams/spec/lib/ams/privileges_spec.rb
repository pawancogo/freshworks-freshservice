# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Ams::Privileges, type: :serviceobject do
  include UsersHelper
  include RolesHelper
  include GroupHelper
  include WorkspaceHelper

  let(:account) do
    @account.make_current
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

    it 'should return zero privileges for ESM account with no privileges for user all workspace' do
      test_user = add_agent(@account)
      allow_any_instance_of(User).to receive(:privilege?).and_return(false)
      Ams::Privileges.for(test_user).map do |privilege|
        expect(privilege[:privileges]).to eq("0")
      end
    end

    it 'should return all privileges for ESM account with all privileges for user for particular workspace' do
      test_role = create_role(privilege_list: %w[manage_alerts view_alerts])
      ws_info = {
        role: test_role.id,
        workspace_info: [
          { workspace_id: @primary_ws.display_id, observer_of: [], member_of: [wg.id], roles: [{ role_id: test_role.id }] }
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      resp = { workspace_id: @primary_ws.display_id, privileges: "6" }
      Ams::Privileges.for(user).map do |privilege|
        check = privilege[:workspace_id].eql?(resp[:workspace_id]) ? resp[:privileges] : '0'
        expect(privilege[:privileges]).to eq(check)
      end
    ensure
      user.try(:destroy)
      test_role.try(:destroy)
    end

    it 'should return view_alerts privileges for ESM account with view_alerts privileges for user for particular workspace' do
      test_role = create_role(privilege_list: %w[view_alerts])
      ws_info = {
        role: test_role.id,
        workspace_info: [
          { workspace_id: @primary_ws.display_id, observer_of: [], member_of: [wg.id], roles: [{ role_id: test_role.id }] }
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      resp = { workspace_id: @primary_ws.display_id, privileges: "2" }
      Ams::Privileges.for(user).map do |privilege|
        check = privilege[:workspace_id].eql?(resp[:workspace_id]) ? resp[:privileges] : '0'
        expect(privilege[:privileges]).to eq(check)
      end
    ensure
      user.try(:destroy)
      test_role.try(:destroy)
    end

    it 'should return manage_alerts privileges for ESM account with manage_alerts privileges for user for particular workspace' do
      test_role = create_role(privilege_list: %w[manage_alerts])
      ws_info = {
        role: test_role.id,
        workspace_info: [
          { workspace_id: @primary_ws.display_id, observer_of: [], member_of: [wg.id], roles: [{ role_id: test_role.id }] }
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      resp = { workspace_id: @primary_ws.display_id, privileges: "4" }
      Ams::Privileges.for(user).map do |privilege|
        check = privilege[:workspace_id].eql?(resp[:workspace_id]) ? resp[:privileges] : '0'
        expect(privilege[:privileges]).to eq(check)
      end
    ensure
      user.try(:destroy)
      test_role.try(:destroy)
    end
  end
end
