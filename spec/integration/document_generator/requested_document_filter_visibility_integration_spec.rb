# frozen_string_literal: true

require_relative '../../integration_spec_helper'
require Rails.root.join('components/document_generator/spec/document_generator_helper.rb')

# Maps FreshRelease export TC-61828006 … TC-61828025 (document list view / filter visibility).
# CSV: spec/support/integration/document_generator/TC/requested_document_permissions_export_2026-05-25.csv
RSpec.describe 'Requested Document Filter Visibility', type: :request do
  include DocumentGeneratorHelper
  include Integration::DocumentGenerator::RequestedDocumentsApiHelper
  include Integration::DocumentGenerator::RequestedDocumentSearchStubHelper
  include Integration::DocumentGenerator::RequestedDocumentPermissionsHelper
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::AgentRoleApiHelper
  include Integration::UserManagement::AgentGroupApiHelper

  before_all do
    @account = make_account_current
    @account.reload
  end

  let_it_be(:admin_user) { User.find_by!(email: 'sample@freshservice.com') }
  let_it_be(:it_agent_role) { @account.roles.find_by!(name: 'IT Agent') }

  let(:admin_headers) { doc_permission_admin_headers(admin_user) }
  let(:workspace) { Workspace.primary_workspace || @account.workspaces.visible.first }

  before do
    @account.make_current
    enable_feature(:custom_roles)
    enable_flag(:esm_doc_list_view)
    enable_flag(:esm_doc_list_view_m1)
    stub_request(:any, /fs-attachment-test\.s3\.amazonaws\.com/).to_return(status: 200, body: '', headers: {}) if defined?(WebMock)
    stub_request(:any, /formserv-staging.freshworksapi.com/).to_rack(FakeFormserv) if defined?(WebMock)
  end

  def agent_with_scope(assignment_scope:, restricted: false, groups: nil)
    create_agent_with_workspace_role(
      role_id: resolve_doc_list_view_role_id(restricted: restricted, admin_headers: admin_headers),
      assignment_scope: assignment_scope,
      workspace_id: workspace.display_id,
      admin_headers: admin_headers,
      member_of: groups
    )
  end

  def filter_as(agent:, doc:, assert_permissible: true)
    @account.make_current
    refresh_doc_permission_agent_privileges!(agent)
    agent.make_current
    if assert_permissible
      assert_agent_sees_document_in_filter_scope!(agent: agent, doc: doc)
    else
      assert_agent_does_not_see_document_in_filter_scope!(agent: agent, doc: doc)
    end
    stub_requested_document_listview(ids: [doc.id], account_id: @account.id)
    filter_requested_documents(headers: cookie_headers_for(agent))
  end

  def assert_agent_does_not_see_document_in_filter_scope!(agent:, doc:)
    return unless Catalog::RequestedDocument.permissible.where(id: doc.id).exists?

    raise Integration::SetupError,
          "Agent #{agent.id} should not pass filter permissible scope for doc #{doc.id} " \
          "(owner_id=#{doc.owner_id}, group_id=#{doc.group_id}, workspace_id=#{doc.workspace_id})"
  end

  def assert_agent_sees_document_in_filter_scope!(agent:, doc:)
    visible = Catalog::RequestedDocument.permissible.where(id: doc.id).exists?
    return if visible

    priv_ws = agent.privileged_workspace_from_cache[:view_requested_document] || []
    restricted_ws = agent.privileged_workspace_from_cache[:view_requested_document_restricted] || []
    raise Integration::SetupError,
          "Agent #{agent.id} cannot pass filter permissible scope for doc #{doc.id} " \
          "(owner_id=#{doc.owner_id}, user_id=#{doc.user_id}, workspace_id=#{doc.workspace_id}, " \
          "restricted=#{doc.restricted}, view_ws=#{priv_ws.inspect}, restricted_ws=#{restricted_ws.inspect})"
  end

  shared_examples 'filter includes generated document' do |test_id:, restricted: false, assignment_scope: 'entire_helpdesk', groups: nil|
    it 'returns the document in filter results', testID: test_id do
      skip 'No workspace' if workspace.blank?

      agent = agent_with_scope(
        assignment_scope: assignment_scope,
        restricted: restricted,
        groups: groups
      )
      doc = create_completed_requested_document(
        user: agent,
        workspace: workspace,
        restricted: restricted,
        owner_id: agent.id
      )

      body = filter_as(agent: agent, doc: doc)
      expect(response).to have_http_status(:ok)
      expect(filter_document_ids(body)).to include(doc.id)
    end
  end

  shared_examples 'filter excludes document for other agent' do |test_id:, restricted: false, assignment_scope:, groups: nil|
    it 'does not return the document for the other agent', testID: test_id do
      skip 'No workspace' if workspace.blank?

      generator = agent_with_scope(assignment_scope: 'entire_helpdesk', restricted: restricted)
      other = agent_with_scope(assignment_scope: assignment_scope, restricted: restricted, groups: groups)
      doc = create_completed_requested_document(
        user: generator,
        workspace: workspace,
        restricted: restricted,
        owner_id: generator.id
      )

      body = filter_as(agent: other, doc: doc, assert_permissible: false)
      expect(response).to have_http_status(:ok)
      expect(filter_document_ids(body)).not_to include(doc.id)
    end
  end

  describe 'POST /api/_/requested_documents/filter — list view visibility' do
    include_examples 'filter includes generated document',
                     test_id: 'TC-61828006', restricted: false
    include_examples 'filter includes generated document',
                     test_id: 'TC-61828007', restricted: true

    describe 'assignment scope visibility for generator' do
      include_examples 'filter includes generated document',
                       test_id: 'TC-61828008', restricted: false, assignment_scope: 'entire_helpdesk'
      include_examples 'filter includes generated document',
                       test_id: 'TC-61828009', restricted: true, assignment_scope: 'entire_helpdesk'
      include_examples 'filter includes generated document',
                       test_id: 'TC-61828010', restricted: false, assignment_scope: 'assigned_items'
      include_examples 'filter includes generated document',
                       test_id: 'TC-61828011', restricted: true, assignment_scope: 'assigned_items'

      it 'returns the document for member_groups scope', testID: 'TC-61828012' do
        skip 'No workspace' if workspace.blank?

        agent, group_id = setup_member_groups_agent(
          workspace: workspace,
          admin_headers: admin_headers,
          group_name: "doc_vis_group_#{SecureRandom.hex(4)}"
        )

        doc = create_completed_requested_document(
          user: agent,
          workspace: workspace,
          restricted: false,
          owner_id: agent.id,
          group_id: group_id
        )
        body = filter_as(agent: agent, doc: doc)
        expect(response).to have_http_status(:ok)
        expect(filter_document_ids(body)).to include(doc.id)
      end

      it 'returns the restricted document for member_groups scope', testID: 'TC-61828013' do
        skip 'No workspace' if workspace.blank?

        agent, group_id = setup_member_groups_agent(
          workspace: workspace,
          admin_headers: admin_headers,
          group_name: "doc_vis_group_r_#{SecureRandom.hex(4)}"
        )

        doc = create_completed_requested_document(
          user: agent,
          workspace: workspace,
          restricted: true,
          owner_id: agent.id,
          group_id: group_id
        )
        body = filter_as(agent: agent, doc: doc)
        expect(response).to have_http_status(:ok)
        expect(filter_document_ids(body)).to include(doc.id)
      end

      it 'returns the document for specified_groups scope', testID: 'TC-61828014' do
        skip 'No workspace' if workspace.blank?

        group_id = create_doc_permission_group(
          name: "doc_spec_group_#{SecureRandom.hex(4)}",
          admin_headers: admin_headers,
          workspace_id: workspace.display_id
        )
        agent = create_agent_with_workspace_role(
          assignment_scope: 'specified_groups',
          workspace_id: workspace.display_id,
          admin_headers: admin_headers,
          role_groups: [group_id]
        )

        doc = create_completed_requested_document(
          user: agent,
          workspace: workspace,
          restricted: false,
          owner_id: agent.id,
          group_id: group_id
        )
        body = filter_as(agent: agent, doc: doc)
        expect(response).to have_http_status(:ok)
        expect(filter_document_ids(body)).to include(doc.id)
      end

      it 'returns the restricted document for specified_groups scope', testID: 'TC-61828015' do
        skip 'No workspace' if workspace.blank?

        group_id = create_doc_permission_group(
          name: "doc_spec_group_r_#{SecureRandom.hex(4)}",
          admin_headers: admin_headers,
          workspace_id: workspace.display_id
        )
        agent = create_agent_with_workspace_role(
          assignment_scope: 'specified_groups',
          workspace_id: workspace.display_id,
          admin_headers: admin_headers,
          role_groups: [group_id]
        )

        doc = create_completed_requested_document(
          user: agent,
          workspace: workspace,
          restricted: true,
          owner_id: agent.id,
          group_id: group_id
        )
        body = filter_as(agent: agent, doc: doc)
        expect(response).to have_http_status(:ok)
        expect(filter_document_ids(body)).to include(doc.id)
      end
    end

    describe 'other agents cannot see generator documents outside scope' do
      include_examples 'filter excludes document for other agent',
                       test_id: 'TC-61828016', restricted: false, assignment_scope: 'assigned_items'
      include_examples 'filter excludes document for other agent',
                       test_id: 'TC-61828017', restricted: true, assignment_scope: 'assigned_items'

      it 'does not return the document for another agent in member_groups scope', testID: 'TC-61828018' do
        skip 'No workspace' if workspace.blank?

        generator = agent_with_scope(assignment_scope: 'entire_helpdesk', restricted: false)
        document_group_id = create_doc_permission_group(
          name: "doc_g1_#{SecureRandom.hex(4)}",
          admin_headers: admin_headers,
          workspace_id: workspace.display_id
        )
        # Agent B has member_groups scope but is not a member of G1 (document group).
        other = agent_with_scope(assignment_scope: 'member_groups', restricted: false)

        doc = create_completed_requested_document(
          user: generator,
          workspace: workspace,
          restricted: false,
          owner_id: generator.id,
          group_id: document_group_id
        )
        body = filter_as(agent: other, doc: doc, assert_permissible: false)
        expect(response).to have_http_status(:ok)
        expect(filter_document_ids(body)).not_to include(doc.id)
      end

      it 'does not return the restricted document for another agent in member_groups scope', testID: 'TC-61828019' do
        skip 'No workspace' if workspace.blank?

        generator = agent_with_scope(assignment_scope: 'entire_helpdesk', restricted: true)
        document_group_id = create_doc_permission_group(
          name: "doc_g1_r_#{SecureRandom.hex(4)}",
          admin_headers: admin_headers,
          workspace_id: workspace.display_id
        )
        other = agent_with_scope(assignment_scope: 'member_groups', restricted: false)

        doc = create_completed_requested_document(
          user: generator,
          workspace: workspace,
          restricted: true,
          owner_id: generator.id,
          group_id: document_group_id
        )
        body = filter_as(agent: other, doc: doc, assert_permissible: false)
        expect(response).to have_http_status(:ok)
        expect(filter_document_ids(body)).not_to include(doc.id)
      end

      it 'does not return the document for another agent in specified_groups scope', testID: 'TC-61828020' do
        skip 'No workspace' if workspace.blank?

        generator = agent_with_scope(assignment_scope: 'entire_helpdesk', restricted: false)
        document_group_id = create_doc_permission_group(
          name: "doc_g1_#{SecureRandom.hex(4)}",
          admin_headers: admin_headers,
          workspace_id: workspace.display_id
        )
        scope_group_id = create_doc_permission_group(
          name: "agent_g2_#{SecureRandom.hex(4)}",
          admin_headers: admin_headers,
          workspace_id: workspace.display_id
        )
        other = create_agent_with_workspace_role(
          assignment_scope: 'specified_groups',
          workspace_id: workspace.display_id,
          admin_headers: admin_headers,
          role_groups: [scope_group_id]
        )

        doc = create_completed_requested_document(
          user: generator,
          workspace: workspace,
          restricted: false,
          owner_id: generator.id,
          group_id: document_group_id
        )
        body = filter_as(agent: other, doc: doc, assert_permissible: false)
        expect(response).to have_http_status(:ok)
        expect(filter_document_ids(body)).not_to include(doc.id)
      end

      it 'does not return the restricted document for another agent in specified_groups scope', testID: 'TC-61828021' do
        skip 'No workspace' if workspace.blank?

        generator = agent_with_scope(assignment_scope: 'entire_helpdesk', restricted: true)
        document_group_id = create_doc_permission_group(
          name: "doc_g1_r_#{SecureRandom.hex(4)}",
          admin_headers: admin_headers,
          workspace_id: workspace.display_id
        )
        scope_group_id = create_doc_permission_group(
          name: "agent_g2_r_#{SecureRandom.hex(4)}",
          admin_headers: admin_headers,
          workspace_id: workspace.display_id
        )
        other = create_agent_with_workspace_role(
          assignment_scope: 'specified_groups',
          workspace_id: workspace.display_id,
          admin_headers: admin_headers,
          role_groups: [scope_group_id]
        )

        doc = create_completed_requested_document(
          user: generator,
          workspace: workspace,
          restricted: true,
          owner_id: generator.id,
          group_id: document_group_id
        )
        body = filter_as(agent: other, doc: doc, assert_permissible: false)
        expect(response).to have_http_status(:ok)
        expect(filter_document_ids(body)).not_to include(doc.id)
      end
    end

    describe 'requester access after role or template changes' do
      it 'keeps document visible after narrowing assignment scope', testID: 'TC-61828022' do
        skip 'No workspace' if workspace.blank?

        agent = agent_with_scope(assignment_scope: 'entire_helpdesk', restricted: false)
        doc = create_completed_requested_document(user: agent, workspace: workspace, restricted: false, owner_id: agent.id)
        body = filter_as(agent: agent, doc: doc)
        expect(filter_document_ids(body)).to include(doc.id)

        map_workspace_roles(
          user_id: agent.id,
          headers: admin_headers,
          workspace_id: workspace.display_id,
          roles: [{ role_id: doc_list_view_role_id(admin_headers), assignment_scope: 'assigned_items' }]
        )
        expect(response).to have_http_status(:ok)
        refresh_doc_permission_agent_privileges!(agent)

        body = filter_as(agent: agent, doc: doc)
        expect(filter_document_ids(body)).to include(doc.id)
      end

      it 'keeps restricted document visible after narrowing assignment scope', testID: 'TC-61828023' do
        skip 'No workspace' if workspace.blank?

        agent = agent_with_scope(assignment_scope: 'entire_helpdesk', restricted: true)
        doc = create_completed_requested_document(user: agent, workspace: workspace, restricted: true, owner_id: agent.id)
        body = filter_as(agent: agent, doc: doc)
        expect(filter_document_ids(body)).to include(doc.id)

        map_workspace_roles(
          user_id: agent.id,
          headers: admin_headers,
          workspace_id: workspace.display_id,
          roles: [{ role_id: doc_list_view_role_id(admin_headers), assignment_scope: 'assigned_items' }]
        )
        expect(response).to have_http_status(:ok)
        refresh_doc_permission_agent_privileges!(agent)

        body = filter_as(agent: agent, doc: doc)
        expect(filter_document_ids(body)).to include(doc.id)
      end

      it 'keeps document visible after template is marked restricted', testID: 'TC-61828024' do
        skip 'No workspace' if workspace.blank?

        agent = agent_with_scope(assignment_scope: 'assigned_items', restricted: false)
        doc = create_completed_requested_document(user: agent, workspace: workspace, restricted: false, owner_id: agent.id)
        mark_requested_document_restricted!(doc)
        # Template restrict-access: agent keeps list visibility for own doc (requester + restricted view on workspace).
        refresh_agent_doc_permissions_after_template_change!(
          agent: agent,
          assignment_scope: 'assigned_items',
          workspace_id: workspace.display_id,
          admin_headers: admin_headers,
          restricted_view: true
        )

        body = filter_as(agent: agent, doc: doc)
        expect(filter_document_ids(body)).to include(doc.id)
      end

      it 'keeps restricted document visible after view_restricted is removed from role', testID: 'TC-61828025' do
        skip 'No workspace' if workspace.blank?

        restricted_doc_privileges = %w[
          generate_view_restricted_docs
          view_requested_document_restricted
          generate_requested_document_restricted
          delete_requested_document_restricted
        ]
        base_doc_privileges = %w[view_requested_document generate_requested_document]

        role = create_document_role_from_it_agent(
          extra_privileges: base_doc_privileges,
          without: restricted_doc_privileges,
          admin_headers: admin_headers
        )
        agent = create_agent_with_workspace_role(
          role_id: role['id'],
          assignment_scope: 'entire_helpdesk',
          workspace_id: workspace.display_id,
          admin_headers: admin_headers
        )
        doc = create_completed_requested_document(user: agent, workspace: workspace, restricted: true, owner_id: agent.id)

        update_role(
          id: role['id'],
          headers: admin_headers,
          privileges: (it_agent_role.abilities.map(&:to_s) + base_doc_privileges - restricted_doc_privileges).uniq
        )
        expect(response).to have_http_status(:ok)

        @account.make_current
        refresh_doc_permission_agent_privileges!(agent)
        body = filter_as(agent: agent, doc: doc)
        expect(filter_document_ids(body)).to include(doc.id)
      end
    end
  end
end
