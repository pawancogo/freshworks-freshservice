# frozen_string_literal: true

require 'spec_helper'

RSpec.describe 'Knowledge Base admin settings', type: :request do
  include RolesHelper
  include WorkspacesHelper

  setup :activate_authlogic

  let(:account) { @account }
  let(:agent) { @agent }

  def auth_cookie(user)
    "user_credentials=#{user.persistence_token}::#{user.id};"
  end

  def knowledge_base_headers
    {
      'HTTP_COOKIE' => auth_cookie(agent),
      'HTTP_HOST' => account.full_domain,
      'Accept' => 'text/html'
    }
  end

  def get_knowledge_base
    get '/b/admin/knowledge-base', headers: knowledge_base_headers
  end

  def grant_manage_solutions!(user)
    return if user.privilege?(:manage_solutions)

    add_agent_to_workspace(
      user,
      privilege_list: %w[manage_tickets manage_solutions view_solutions admin_tasks],
      workspace_display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    )
    user.reload
    user.clear_privileged_workspaces_cache
    user.clear_workspace_privileges_from_cache if user.respond_to?(:clear_workspace_privileges_from_cache)
  end

  def ensure_workspace_setup_complete!
    settings_record = account.account_additional_settings ||
                        account.create_account_additional_settings(additional_settings: {})
    settings = settings_record.additional_settings.deep_dup
    return if settings.key?(:single_workspace_mode)

    settings_record.update!(additional_settings: settings.merge(single_workspace_mode: true))
  end

  before do
    host! account.full_domain
    account.make_current
    (account.global_workspace_from_cache || Workspace.primary_workspace)&.make_current
    grant_manage_solutions!(agent)
    agent.make_current

    allow(UserSession).to receive(:sign_cookie).and_return(false)
    UserSession.create!(agent)
    ensure_workspace_setup_complete!
    allow(account).to receive(:mee_article_lifecycle?).and_return(true)
  end

  describe 'Knowledge Base settings (TC-61824016, TC-61824017)' do
    it 'TC-61824016: GET /b/admin/knowledge-base succeeds for an agent with manage_solutions' do
      expect(agent.privilege?(:manage_solutions)).to be(true)

      get_knowledge_base

      expect(response).to have_http_status(:success)
      expect(assigns(:is_react_page)).to be(true)
    end

    it 'TC-61824017: Knowledge Base settings page loads inside the main app shell for top-level navigation' do
      get_knowledge_base

      expect(response).to have_http_status(:success)
      expect(response.body).to include('id="react-body-content"')
      expect(response.body).to include('header-tabs')
    end
  end
end
