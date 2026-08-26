# frozen_string_literal: true
require 'spec_helper'
RSpec.describe Admin::TeamHuddleController, type: :controller do
  setup :activate_authlogic
  before do
    login_admin
  end
  it 'should redirect to access_denied_route if deprecated_team_huddle? is true' do
    primary_workspace = Workspace.primary_workspace
    test_role = @account.roles.find_by(name: 'Account Admin')
    ws_info = {
      workspace_info: [
        { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
      ]
    }
    agent = add_test_esm_agent(@account, ws_info)
    log_in(agent)
    allow_any_instance_of(Account).to receive(:deprecated_team_huddle?).and_return(true)
    get :index
    expect(response).to redirect_to(support_login_url)
  end

  it 'should redirect to access_denied_route if deprecated_team_huddle? is false' do
    primary_workspace = Workspace.primary_workspace
    test_role = @account.roles.find_by(name: 'Account Admin')
    ws_info = {
      workspace_info: [
        { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] },
        { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
      ]
    }
    agent = add_test_esm_agent(@account, ws_info)
    log_in(agent)
    allow_any_instance_of(Account).to receive(:deprecated_team_huddle?).and_return(false)
    get(:index, params: controller_params[:params])
    expect(response).to redirect_to(support_login_url)
  end
end
