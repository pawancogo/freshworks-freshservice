# frozen_string_literal: true
require 'spec_helper'

describe WorkspacePrivileges::Acl::ModelHelper, type: :helper do
  include WorkspacesHelper
  include UsersHelper

  before_all do
    @account = Account.current
    @workspace = Workspace.find_by(primary: true).make_current
    @agent_role = @account.roles.find_by(name: SpecConstants::AGENT)
    workspace_info = [{ workspace_id: Workspace.current.try(:display_id), observer_of: [], member_of: [], roles: [{ role_id: @agent_role.id }] }]
    @agent_user = add_test_esm_agent(Account.current, { workspace_info: workspace_info })
  end

  describe "#exclude_unaccessible_privileges" do

    it "should return same privileges if user is nil" do
      priv = [:test_priv]
      @agent_user.workspace_privileges.last.send(:exclude_unaccessible_privileges, priv, nil).should eql priv
    end

    it 'should return same privileges for freshworks agent when agent is nil'  do
      allow_any_instance_of(Account).to receive(:er_fw_support_mode?).and_return(true)
      user = @account.contacts.last
      priv = 32
      new_priv = @agent_user.workspace_privileges.last.send(:exclude_unaccessible_privileges, priv, user)
      expect(new_priv).to be(32)
    end

    it 'should exclude restricted privileges for freshworks agent'  do
      allow_any_instance_of(Account).to receive(:er_fw_support_mode?).and_return(true)
      user = add_agent(@account, { agent_type: Agent::FRESHWORKS_AGENT_TYPE })
      priv = 6277101735386680763835789423207666416102355444464034512928
      new_priv = user.workspace_privileges.last.send(:exclude_unaccessible_privileges, priv, user)
      expect(new_priv).to be(32)
    end
  end
end
