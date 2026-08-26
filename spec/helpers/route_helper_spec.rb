# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Itil::RouteHelper, type: :helper do

  it 'return no exception if single workspace' do
    allow(Workspace).to(receive(:single_workspace_mode).and_return(true))
    workspace_id = Workspace.primary_workspace_display_id
    result = url_generator('/test_url')
    value = "/ws/#{workspace_id}/test_url"
    expect(result).to include(value)
  end

  it 'return no exception if workspace_id param is nil and cookies defined' do
    allow(Workspace).to(receive(:single_workspace_mode).and_return(false))
    allow(User.current).to receive(:user_workspaces).with(:view_admin).and_return(@account.workspaces)
    workspace_id = @account.workspaces.first.display_id
    cookies['current_workspace_id'] = workspace_id
    Workspace.reset_current
    result = url_generator('/test_url')
    value = "/ws/#{workspace_id}/test_url"
    expect(result).to include(value)
  end

  it 'return no exception if workspace_id param is nil and cookies undefined' do
    allow(Workspace).to(receive(:single_workspace_mode).and_return(false))
    allow(User.current).to receive(:user_workspaces).with(:view_admin).and_return(@account.workspaces)
    @account.workspaces.first.make_current
    workspace_id = @account.workspaces.first.display_id
    Workspace.reset_current
    result = url_generator('/test_url')
    value = "/ws/#{workspace_id}/test_url"
    expect(result).to include(value)
  end

  it 'return no exception if workspace_id param is nil and cookies undefined and privileged ws nil' do
    allow(Workspace).to(receive(:single_workspace_mode).and_return(false))
    allow(User.current).to receive(:user_workspaces).with(:view_admin).and_return([])
    Workspace.reset_current
    result = url_generator('test_url')
    value = 'test_url'
    expect(result).to include(value)
  end

  it 'return no exception if workspace_id param is nil and cookies defined with invalid ws id' do
    @account.workspaces.first.make_current
    allow(Workspace).to(receive(:single_workspace_mode).and_return(false))
    allow(User.current).to receive(:user_workspaces).with(:view_admin).and_return(@account.workspaces)
    workspace_id = @account.workspaces.first.display_id
    cookies['current_workspace_id'] = 1100
    Workspace.reset_current
    result = url_generator('/test_url')
    value = "/ws/#{workspace_id}/test_url"
    expect(result).to include(value)
  end

end
