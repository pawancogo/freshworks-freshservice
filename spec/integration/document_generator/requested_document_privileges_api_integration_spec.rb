# frozen_string_literal: true

require_relative '../../integration_spec_helper'
require Rails.root.join('components/document_generator/spec/document_generator_helper.rb')

# Maps automatable FreshRelease cases from requested_document_permissions_export_2026-05-25.csv
RSpec.describe 'Requested Document Privileges API', type: :request do
  include DocumentGeneratorHelper
  include Integration::DocumentGenerator::RequestedDocumentsApiHelper
  include Integration::DocumentGenerator::RequestedDocumentPermissionsHelper
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::AgentRoleApiHelper

  before_all do
    @account = make_account_current
    @account.reload
  end

  let_it_be(:admin_user) { User.find_by!(email: 'sample@freshservice.com') }
  let_it_be(:it_agent_role) { @account.roles.find_by!(name: 'IT Agent') }

  let(:admin_headers) { doc_permission_admin_headers(admin_user) }
  let(:workspace) { Workspace.primary_workspace || @account.workspaces.visible.first }
  let(:it_supervisor_role) { @account.roles.find_by!(name: 'IT Supervisor') }

  before do
    @account.make_current
    enable_feature(:custom_roles)
    enable_flag(:esm_doc_list_view)
    enable_flag(:esm_doc_list_view_m1)
    stub_request(:any, /fs-attachment-test\.s3\.amazonaws\.com/).to_return(status: 200, body: '', headers: {}) if defined?(WebMock)
    stub_request(:any, /formserv-staging.freshworksapi.com/).to_rack(FakeFormserv) if defined?(WebMock)
  end

  def ticket_only_role
    create_document_permission_role(
      privileges: Integration::DocumentGenerator::RequestedDocumentPermissionsHelper::BASE_DOC_PRIVILEGES,
      admin_headers: admin_headers
    )
  end

  def delete_doc_role
    create_doc_delete_role(admin_headers: admin_headers)
  end

  def list_documents_as(agent:, doc:)
    @account.make_current
    refresh_doc_permission_agent_privileges!(agent)
    list_documents(ids: doc.id, headers: auth_headers_for(agent))
  end

  describe 'GET /api/v2/documents' do
    it 'returns the document when agent has view_requested_document', testID: 'TC-61800510' do
      skip 'No workspace' if workspace.blank?

      agent = create_agent_with_workspace_role(
        assignment_scope: 'entire_helpdesk',
        workspace_id: workspace.display_id,
        admin_headers: admin_headers
      )
      doc = create_completed_requested_document(user: agent, workspace: workspace, restricted: false, owner_id: agent.id)

      body = list_documents_as(agent: agent, doc: doc)
      expect(response).to have_http_status(:ok)
      expect(index_document_ids(body)).to include(doc.id)
    end

    it 'returns the restricted document when agent has view_requested_document_restricted', testID: 'TC-61800513' do
      skip 'No workspace' if workspace.blank?

      agent = create_agent_with_workspace_role(
        assignment_scope: 'entire_helpdesk',
        workspace_id: workspace.display_id,
        admin_headers: admin_headers
      )
      doc = create_completed_requested_document(user: agent, workspace: workspace, restricted: true, owner_id: agent.id)

      body = list_documents_as(agent: agent, doc: doc)
      expect(response).to have_http_status(:ok)
      expect(index_document_ids(body)).to include(doc.id)
    end

    it 'denies list access when agent has no document privileges', testID: 'TC-61800528' do
      skip 'No workspace' if workspace.blank?

      role = ticket_only_role
      agent = create_agent_with_workspace_role(
        role_id: role['id'],
        assignment_scope: 'entire_helpdesk',
        workspace_id: workspace.display_id,
        admin_headers: admin_headers
      )
      doc = create_completed_requested_document(user: admin_user, workspace: workspace, restricted: false, owner_id: admin_user.id)

      @account.make_current
      refresh_doc_permission_agent_privileges!(agent)
      list_documents(ids: doc.id, headers: auth_headers_for(agent))
      expect(response).to have_http_status(:forbidden)
      expect(parsed_response['code']).to eq('access_denied')
    end
  end

  describe 'DELETE /api/_/requested_documents/:id' do
    it 'allows delete when agent has delete_requested_document', testID: 'TC-61800512' do
      skip 'No workspace' if workspace.blank?

      role = delete_doc_role
      agent = create_agent_with_workspace_role(
        role_id: role['id'],
        assignment_scope: 'entire_helpdesk',
        workspace_id: workspace.display_id,
        admin_headers: admin_headers
      )
      doc = create_completed_requested_document(user: agent, workspace: workspace, restricted: false, owner_id: agent.id)

      delete_requested_document(id: doc.id, headers: cookie_headers_for(agent))
      expect(response).to have_http_status(:no_content)
    end

    it 'denies delete when agent has only view via ticket role without delete', testID: 'TC-61800551' do
      skip 'No workspace' if workspace.blank?

      role = ticket_only_role
      agent = create_agent_with_workspace_role(
        role_id: role['id'],
        assignment_scope: 'entire_helpdesk',
        workspace_id: workspace.display_id,
        admin_headers: admin_headers
      )
      doc = create_completed_requested_document(user: agent, workspace: workspace, restricted: false, owner_id: agent.id)

      delete_requested_document(id: doc.id, headers: cookie_headers_for(agent))
      expect(response).to have_http_status(:forbidden)
    end
  end

  describe 'POST /api/_/roles' do
    it 'includes document view on IT Supervisor default role', testID: 'TC-61800535' do
      body = get_role_v2(id: it_supervisor_role.id, headers: admin_headers)
      expect(response).to have_http_status(:ok)
      privileges = Array(body.dig('role', 'privileges') || body['privileges']).map(&:to_s)
      expect(privileges.any? { |p| p.include?('requested_document') || p.include?('generate_view_docs') }).to be(true)
    end
  end
end
