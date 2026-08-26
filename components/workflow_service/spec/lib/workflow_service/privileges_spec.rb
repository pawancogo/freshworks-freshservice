# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe WorkflowService::Privileges do
  include WorkspaceHelper
  include UsersHelper

  setup :activate_authlogic

  describe '.for' do
    it 'returns an array of workspace privileges for a user' do
      create_workspaces({state: Workspace::WORKSPACE_STATE[:active], primary: false})
      user = login_admin
      allow(user).to receive(:privilege?).and_return(true)
      result = WorkflowService::Privileges.for(user)
      expect(result).to be_an(Array)
    end

    it 'returns an array of workspace privileges for a user - negative case' do
      create_workspaces({state: Workspace::WORKSPACE_STATE[:active], primary: false})
      user = login_admin
      allow(user).to receive(:privilege?).and_return(false)
      result = WorkflowService::Privileges.for(user)
      expect(result).to be_an(Array)
    end
  end
end
