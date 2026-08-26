# frozen_string_literal: true
require 'spec_helper'
describe Admin::HomeController do
  setup :activate_authlogic

  # ESM-todo: Will be adding positive cases after route constraint is added.

  it 'Negative case - index should redirected to login page unless feature is not enabled' do
    get :index, { workspace_id: 1 }
    response.should redirect_to '/support/login'
  end

  it 'Negative case - settings should redirected to login page unless feature is not enabled' do
    get :settings, { workspace_id: 1 }
    response.should redirect_to '/support/login'
  end

  it 'index should redirect to login page' do
    test_ws = @account.workspaces.create({ name: 'Test workspace', account_id: @account.id, display_id: FactoryBot.generate(:workspace_helper_display_id), state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:hr] })
    get :index, params: { workspace_id: test_ws.display_id }
    response.should redirect_to '/support/login'
  ensure
    test_ws&.destroy
  end

  it 'should redirect to index page' do
    test_ws = @agent.workspaces.create({ name: 'Test workspace', account_id: @account.id, display_id: FactoryBot.generate(:workspace_helper_display_id), state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:hr] })
    log_in(@agent)
    get :index, params: { workspace_id: test_ws.display_id }
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
  ensure
    test_ws&.destroy
  end
end
