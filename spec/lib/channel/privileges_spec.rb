# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Channel::Privileges do
  include WorkspaceHelper
  include UsersHelper

  setup :activate_authlogic

  describe '.for' do
    it 'throw not implemented exception' do
      create_workspaces({state: Workspace::WORKSPACE_STATE[:active], primary: false})
      user = login_admin
      expect { Channel::Privileges.for(user) }.to raise_error(NotImplementedError)
    end

    it 'returns an array of workspace privileges for a user' do
      create_workspaces({state: Workspace::WORKSPACE_STATE[:active], primary: false})
      user = login_admin
      allow(Channel::Privileges).to receive(:privileges).and_return(YAML.load_file(WorkflowService::Engine.root.join('config', 'privileges.yml')))
      allow(user).to receive(:privilege?).and_return(true)
      result = Channel::Privileges.for(user)
      expect(result).to be_an(Array)
    end

    it 'returns an array of workspace privileges for a user - negative case' do
      create_workspaces({state: Workspace::WORKSPACE_STATE[:active], primary: false})
      user = login_admin
      allow(Channel::Privileges).to receive(:privileges).and_return(YAML.load_file(WorkflowService::Engine.root.join('config', 'privileges.yml')))
      allow(user).to receive(:privilege?).and_return(false)
      result = Channel::Privileges.for(user)
      expect(result).to be_an(Array)
    end
  end
end
