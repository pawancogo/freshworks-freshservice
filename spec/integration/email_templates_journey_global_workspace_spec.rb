
# frozen_string_literal: true

require_relative '../integration_spec_helper'

# Integration tests for GET /api/_/ws/:workspace_id/email-templates/:id
# when workspace is global (1) and template is a journey notification.
# Access is allowed when user has view_journeys or create_journeys in any workspace;
# otherwise 403.
# Pattern follows spec/api/controllers/email_templates_controller_spec.rb (setup, auth, helpers).
RSpec.describe 'API Email templates (journey, global workspace)', type: :request do
  include IntegrationTestHelpers
  include UsersTestHelper
  include RolesHelper

  let(:journey_template_id) { Itil::EmailNotificationConstants::JRN_INITIATED } # 1701

  let(:headers) { {} }
  let(:global_workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
  let(:email_template_path) { "/api/_/ws/#{global_workspace_id}/email-templates/#{journey_template_id}" }

  before_all do
    @account = make_account_current
    host! @account.full_domain
  end

  before do
    make_account_current
    enable_feature(:journeys)
    ensure_journey_template_exists
  end

  after do
    make_account_current { disable_feature(:journeys) }
  end

  def ensure_journey_template_exists(workspace_id = nil)
    ws_id = workspace_id || Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    workspace = @account.workspaces.find_by(display_id: ws_id)
    return unless workspace
    existing = Itil::EmailNotification.find_by(
      account_id: @account.id,
      workspace_id: workspace.display_id,
      notification_type: journey_template_id
    )
    return if existing
    Itil::EmailNotification.create!(
      account_id: @account.id,
      workspace_id: workspace.display_id,
      notification_type: journey_template_id,
      requester_notification: true,
      agent_notification: false,
      requester_subject_template: 'Journey request initiated: {{journey.id}}',
      requester_template: '<p>Hi {{journey.requester.name}}</p>'
    )
  end

  def ensure_non_journey_template_exists(workspace_id, notification_type)
    workspace = @account.workspaces.find_by(display_id: workspace_id)
    return unless workspace
    existing = Itil::EmailNotification.find_by(
      account_id: @account.id,
      workspace_id: workspace.display_id,
      notification_type: notification_type
    )
    return if existing
    Itil::EmailNotification.create!(
      account_id: @account.id,
      workspace_id: workspace.display_id,
      notification_type: notification_type,
      requester_notification: true,
      agent_notification: true,
      requester_subject_template: 'Subject {{placeholder}}',
      requester_template: '<p>Requester body</p>',
      agent_subject_template: 'Agent subject',
      agent_template: '<p>Agent body</p>'
    )
  end

  describe 'GET /api/_/ws/1/email-templates/:id (global workspace, journey template)' do
    context 'when user has view_journeys in any workspace' do
      it 'returns 200 and email_template', testID: '-' do
        role = create_role(name: "role_view_journeys_#{Time.now.to_i}", privilege_list: %w[view_journeys])
        primary_ws = @account.workspaces.primary_workspace
        agent = add_agent(@account, workspace_info: [{ workspace_id: primary_ws.display_id, roles: [{ role_id: role.id }] }])
        headers['Authorization'] = generate_authorization_header(agent)

        get email_template_path, params: { agent_notification: 'false' }, headers: headers

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json).to have_key('email_template')
        expect(json.dig('email_template', 'id')).to eq(journey_template_id)
      end
    end

    context 'when user has create_journeys in any workspace' do
      it 'returns 200 and email_template', testID: '-' do
        role = create_role(name: "role_create_journeys_#{Time.now.to_i}", privilege_list: %w[create_journeys, view_journeys])
        primary_ws = @account.workspaces.primary_workspace
        agent = add_agent(@account, workspace_info: [{ workspace_id: primary_ws.display_id, roles: [{ role_id: role.id }] }])
        headers['Authorization'] = generate_authorization_header(agent)

        get email_template_path, params: { agent_notification: 'false' }, headers: headers

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json).to have_key('email_template')
        expect(json.dig('email_template', 'id')).to eq(journey_template_id)
      end
    end

    context 'when user has neither view_journeys nor create_journeys' do
      it 'returns 403', testID: '-' do
        role = create_role(name: "role_no_journey_#{Time.now.to_i}", privilege_list: %w[view_contacts])
        primary_ws = @account.workspaces.primary_workspace
        agent = add_agent(@account, workspace_info: [{ workspace_id: primary_ws.display_id, roles: [{ role_id: role.id }] }])
        headers['Authorization'] = generate_authorization_header(agent)

        get email_template_path, params: { agent_notification: 'false' }, headers: headers

        expect(response).to have_http_status(:forbidden)
        expect(response.body).to include('access_denied').or include('not authorized')
      end
    end
  end

  describe 'GET /api/_/ws/:workspace_id/email-templates/:id (invalid id)' do
    it 'returns 403 when template id is not present (data not found) for the global workspace', testID: '-' do
      invalid_id = 99_999
      role = create_role(name: "role_view_journeys_#{Time.now.to_i}", privilege_list: %w[view_journeys])
      primary_ws = @account.workspaces.primary_workspace
      agent = add_agent(@account, workspace_info: [{ workspace_id: primary_ws.display_id, roles: [{ role_id: role.id }] }])
      headers['Authorization'] = generate_authorization_header(agent)

      get "/api/_/ws/#{global_workspace_id}/email-templates/#{invalid_id}", params: { agent_notification: 'false' }, headers: headers

      expect(response).to have_http_status(:forbidden)
    end
  end

  describe 'GET /api/_/ws/:workspace_id/email-templates/:id (non-journey template, primary workspace)' do
    it 'returns 200 when user has manage_tickets in primary workspace and requests non-journey template', testID: '-' do
      primary_ws = @account.workspaces.primary_workspace
      non_journey_template_id = Itil::EmailNotification::SERVICE_REQUEST_APPROVAL # 99
      ensure_non_journey_template_exists(primary_ws.display_id, non_journey_template_id)

      role = create_role(name: "role_manage_tickets_#{Time.now.to_i}", privilege_list: %w[manage_tickets])
      agent = add_agent(@account, workspace_info: [{ workspace_id: primary_ws.display_id, roles: [{ role_id: role.id }] }])
      headers['Authorization'] = generate_authorization_header(agent)

      get "/api/_/ws/#{primary_ws.display_id}/email-templates/#{non_journey_template_id}", params: { agent_notification: 'true' }, headers: headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json).to have_key('email_template')
      expect(json.dig('email_template', 'id')).to eq(non_journey_template_id)
    end
  end
end
