# frozen_string_literal: true

module Integration
  module DocumentGenerator
    module RequestedDocumentPermissionsHelper
      BASE_DOC_PRIVILEGES = %w[manage_tickets reply_ticket forward_ticket merge_or_split_ticket edit_conversation edit_ticket_properties view_time_entries].freeze

      # Ensures workspace privilege cache keys used by filter + PermissibleQuery (not legacy generate_view_docs alone).
      DOC_LIST_VIEW_PRIVILEGES = %w[
        view_requested_document
        view_requested_document_restricted
        generate_requested_document
        generate_requested_document_restricted
      ].freeze

      # v2 agent map_workspace* endpoints require Authorization in addition to the admin session cookie.
      def doc_permission_admin_headers(user)
        {
          'CONTENT_TYPE' => 'application/json',
          'ACCEPT' => 'application/json',
          'HTTP_COOKIE' => generate_cookie(user),
          'Authorization' => generate_authorization_header(user)
        }
      end

      def it_agent_role
        make_account_current
        Account.current.roles.find_by!(name: Itil::RolesConstants::IT_AGENT_ROLE_NAME)
      end

      def it_agent_role_id(admin_headers)
        make_account_current
        roles_data = list_agent_roles(headers: admin_headers)
        roles = roles_data['roles'] || []
        role = roles.find { |r| r['name'] == Itil::RolesConstants::IT_AGENT_ROLE_NAME } ||
               roles.find { |r| r['name'].to_s.include?('IT Agent') }
        api_id = role&.dig('id')
        return api_id if api_id.present? && api_id.to_i.positive?

        db_id = it_agent_role.id
        raise Integration::SetupError, "IT Agent role not found (api roles: #{roles.size}, db id: #{db_id.inspect})" unless db_id.to_i.positive?

        db_id
      end

      def create_document_permission_role(privileges:, admin_headers:)
        make_account_current
        name = "doc_perm_role_#{SecureRandom.hex(6)}"
        body = create_role(
          name: name,
          role_type: Role::ROLE_TYPES[:data],
          privileges: privileges,
          headers: admin_headers
        )
        raise Integration::SetupError, "Role creation failed: #{response.status} #{response.body}" unless response.status == 201 && body.is_a?(Hash) && body['role']

        body['role']
      end

      def create_document_role_from_it_agent(extra_privileges: [], without: [], admin_headers:)
        base = it_agent_role.abilities.map(&:to_s)
        privs = (base + Array(extra_privileges)).uniq - Array(without)
        create_document_permission_role(privileges: privs, admin_headers: admin_headers)
      end

      def create_agent_with_workspace_role(role_id: nil, assignment_scope:, workspace_id:, admin_headers:, email: nil, member_of: nil, role_groups: nil)
        make_account_current
        role_id = resolve_doc_permission_role_id(role_id, admin_headers)
        membership_group_ids = member_of.presence
        membership_group_ids ||= role_groups if assignment_scope == 'specified_groups'

        # specified_groups requires role.groups ⊆ member_of; group_ids is stripped on create (deprecated).
        # Bootstrap with entire_helpdesk + member_of, then remap workspace to specified_groups.
        create_scope = assignment_scope
        create_role_groups = role_groups
        if assignment_scope == 'specified_groups' && role_groups.present?
          create_scope = 'entire_helpdesk'
          create_role_groups = nil
        end

        user = build_doc_permission_agent(
          role_id: role_id,
          assignment_scope: create_scope,
          admin_headers: admin_headers,
          email: email,
          role_groups: create_role_groups,
          member_of: membership_group_ids
        )
        map_doc_permission_agent_workspace!(
          user_id: user.id,
          role_id: role_id,
          assignment_scope: assignment_scope,
          workspace_id: workspace_id,
          admin_headers: admin_headers,
          member_of: membership_group_ids,
          role_groups: role_groups
        )
        refresh_doc_permission_agent_privileges!(user)
        user
      end

      def refresh_doc_permission_agent_privileges!(user)
        user.clear_privileged_workspaces_cache
        user.clear_workspace_privileges_from_cache
        user.clear_privilege_groups_esm_cache
        user.clear_agent_member_group_ids_from_cache
        user.clear_agent_observer_group_ids_from_cache
        user.remove_instance_variable(:@workspace_agent_group_mapping) if user.instance_variable_defined?(:@workspace_agent_group_mapping)
        user.reload
      end

      # member_groups scope: group is created after the agent; remap member_of then refresh group caches.
      def setup_member_groups_agent(workspace:, admin_headers:, group_name: nil)
        workspace_id = workspace.display_id
        agent = create_agent_with_workspace_role(
          assignment_scope: 'member_groups',
          workspace_id: workspace_id,
          admin_headers: admin_headers
        )
        group_id = create_doc_permission_group(
          name: group_name || "doc_vis_group_#{SecureRandom.hex(6)}",
          admin_headers: admin_headers,
          workspace_id: workspace_id,
          agent_ids: [agent.id]
        )
        map_workspace_groups(
          user_id: agent.id,
          headers: admin_headers,
          workspace_id: workspace_id,
          member_of: [group_id]
        )
        raise Integration::SetupError, "Agent workspace group mapping failed: #{response.status} #{response.body}" unless response.status == 200

        refresh_doc_permission_agent_privileges!(agent)
        [agent, group_id]
      end

      def doc_list_view_role_id(admin_headers)
        @doc_list_view_role_id ||= create_document_role_from_it_agent(
          extra_privileges: DOC_LIST_VIEW_PRIVILEGES,
          admin_headers: admin_headers
        )['id']
      end

      def doc_list_view_role_without_restricted_id(admin_headers)
        @doc_list_view_role_without_restricted_id ||= create_document_role_from_it_agent(
          extra_privileges: %w[view_requested_document generate_requested_document],
          without: %w[
            view_requested_document_restricted
            generate_requested_document_restricted
            delete_requested_document_restricted
            generate_view_restricted_docs
          ],
          admin_headers: admin_headers
        )['id']
      end

      def resolve_doc_list_view_role_id(restricted:, admin_headers:)
        restricted ? doc_list_view_role_id(admin_headers) : doc_list_view_role_without_restricted_id(admin_headers)
      end

      def mark_requested_document_restricted!(doc)
        make_account_current
        doc.document_template.update!(restricted: true)
        doc.update!(restricted: true)
        doc.reload
      end

      # Re-sync workspace role cache after template/document permission changes (HTTP clears Account.current).
      def refresh_agent_doc_permissions_after_template_change!(agent:, assignment_scope:, workspace_id:, admin_headers:, restricted_view: true)
        make_account_current
        role_id = resolve_doc_list_view_role_id(restricted: restricted_view, admin_headers: admin_headers)
        map_doc_permission_agent_workspace!(
          user_id: agent.id,
          role_id: role_id,
          assignment_scope: assignment_scope,
          workspace_id: workspace_id,
          admin_headers: admin_headers
        )
        refresh_doc_permission_agent_privileges!(agent)
      end

      def resolve_doc_permission_role_id(role_id, admin_headers)
        role_id = doc_list_view_role_id(admin_headers) if role_id.nil? || role_id.to_i <= 0
        raise Integration::SetupError, "Invalid role_id for agent create: #{role_id.inspect}" if role_id.to_i <= 0

        role_id
      end

      def build_doc_permission_agent(role_id:, assignment_scope:, admin_headers:, email: nil, role_groups: nil, member_of: nil)
        email ||= "doc_agent_#{SecureRandom.hex(6)}@yopmail.com"
        role_entry = { role_id: role_id, assignment_scope: assignment_scope }
        role_entry[:groups] = role_groups if role_groups.present?
        create_attrs = {
          headers: admin_headers,
          email: email,
          first_name: Faker::Name.first_name,
          roles: [role_entry]
        }
        create_attrs[:member_of] = member_of if member_of.present?
        agent_hash = create_agent!(**create_attrs)
        user_id = agent_hash['user_id'] || agent_hash['id']
        User.find(user_id).tap { |u| u.update_column(:active, true) unless u.active? }
      ensure
        make_account_current
      end

      def map_doc_permission_agent_workspace!(user_id:, role_id:, assignment_scope:, workspace_id:, admin_headers:, member_of: nil, role_groups: nil)
        make_account_current
        role_entry = { role_id: role_id, assignment_scope: assignment_scope }
        role_entry[:groups] = role_groups if role_groups.present?
        attrs = {
          workspace_id: workspace_id,
          roles: [role_entry]
        }
        attrs[:member_of] = member_of if member_of.present?

        map_workspace_groups_and_roles(
          user_id: user_id,
          headers: admin_headers.merge('Content-Type' => 'application/json'),
          **attrs
        )
        return if response.status == 200

        raise Integration::SetupError, "Agent workspace mapping failed: #{response.status} #{response.body}"
      end

      def create_doc_delete_role(admin_headers:)
        create_document_role_from_it_agent(
          extra_privileges: %w[view_requested_document delete_requested_document],
          admin_headers: admin_headers
        )
      end

      def ensure_document_template_form!(template)
        make_account_current
        if template.form.blank?
          form = template.build_form(name: "#{template.name} Form", account_id: Account.current.id)
          form.fields = []
          form.save!
        end
        template.reload
        raise Integration::SetupError, "Document template form missing for template #{template.id}" if template.form.blank?

        template
      end

      def create_completed_requested_document(user:, workspace:, restricted: false, owner_id: nil, group_id: nil)
        prepare_completed_requested_document_context!(user: user, workspace: workspace)
        template, requested_item, ticket = build_completed_requested_document_setup(
          workspace: workspace,
          restricted: restricted,
          user: user,
          owner_id: owner_id,
          group_id: group_id
        )

        DocumentDataGenerator.create_catalog_requested_document(
          template_id: template.id,
          user_id: user.id,
          requested_item_id: requested_item.id,
          workspace_id: workspace.display_id,
          owner_id: owner_id || user.id,
          group_id: group_id || ticket.group_id,
          restricted: restricted,
          active: true,
          status: :completed
        )
      end

      def create_doc_permission_group(name:, admin_headers:, workspace_id:, agent_ids: [])
        body = create_agent_group_v2(
          name: name,
          agent_ids: agent_ids,
          workspace_id: workspace_id,
          headers: admin_headers.merge('Content-Type' => 'application/json')
        )
        raise Integration::SetupError, "Group creation failed: #{response.status} #{response.body}" unless response.status == 201 && body.is_a?(Hash) && body['group']

        body['group']['id']
      end

      def filter_document_ids(json)
        Array(json['requested_documents']).map { |row| row['id'] }
      end

      def index_document_ids(json)
        Array(json['documents']).map { |row| row['id'] }
      end

      private

      def prepare_completed_requested_document_context!(user:, workspace:)
        make_account_current
        user.make_current
        workspace.make_current
      end

      def build_completed_requested_document_setup(workspace:, restricted:, user:, owner_id:, group_id:)
        template = build_doc_template(workspace_id: workspace.display_id, state: :active, attachment: true)
        ensure_document_template_form!(template)
        template.update!(restricted: true) if restricted
        catalog_item = build_catalog_item(workspace_id: workspace.display_id, template_id: template.id)
        requested_item = build_requested_item(workspace_id: workspace.display_id, catalog_item_id: catalog_item.id)
        ticket = assign_completed_document_ticket!(requested_item.service_request, user: user, owner_id: owner_id, group_id: group_id)

        [template, requested_item, ticket]
      end

      # Completed docs set user_id from ticket requested_for on publish (not generator user_id).
      def assign_completed_document_ticket!(ticket, user:, owner_id:, group_id:)
        ticket.requester_id = user.id
        ticket.service_requested_for = user
        ticket.responder_id = owner_id if owner_id.present?
        ticket.group_id = group_id if group_id.present?
        ticket.save!
        ticket
      end
    end
  end
end
