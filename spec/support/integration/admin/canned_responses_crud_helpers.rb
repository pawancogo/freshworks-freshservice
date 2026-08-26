# frozen_string_literal: true

module Integration
  module Admin
    # Model-level CRUD helpers + V2 API read wrappers for canned response specs.
    # Shared with canned_response_api_v2_spec via include (HC-2/HC-3).
    module CannedResponsesCrudHelpers
      include Integration::BaseApiHelper

      API_FOLDERS_PATH = '/api/v2/canned_response_folders'
      API_CR_PATH      = '/api/v2/canned_responses'

      PLACEHOLDER_SAMPLES = %w[
        ticket.id ticket.subject ticket.description ticket.url
        ticket.public_url ticket.portal_url ticket.due_by_time
        ticket.tags ticket.latest_public_comment ticket.group.name
        ticket.agent.name ticket.agent.email ticket.department
        ticket.status ticket.priority ticket.source ticket.ticket_type
        ticket.urgency ticket.impact ticket.category_def
        ticket.sub_category_def ticket.item_category_def
        ticket.requester.name ticket.requester.firstname
        ticket.requester.lastname ticket.from_email
        ticket.requester.phone ticket.requester.address
        helpdesk_name ticket.requester.location_name
      ].freeze

      def ensure_default_folders(ws_display_id)
        personal = Account.current.canned_response_folders
                          .where(workspace_id: ws_display_id, is_default: true)
                          .detect(&:personal?)
        general  = Account.current.canned_response_folders
                          .where(workspace_id: ws_display_id, is_default: true)
                          .detect(&:general?)
        raise FixtureError, 'Default Personal folder missing' unless personal
        raise FixtureError, 'Default General folder missing' unless general

        [personal, general]
      end

      def build_cr_folder!(name:, workspace_display_id:, folder_type: nil, is_default: false)
        folder = ::Admin::CannedResponses::Folder.new(
          name: name,
          account_id: Account.current.id,
          workspace_id: workspace_display_id,
          is_default: is_default
        )
        folder.folder_type = folder_type if folder_type
        folder.save!
        folder
      end

      def build_canned_response!(title:, content_html:, folder:, access_type:, group_ids: [], user_ids: [],
                                 workspace_display_id: nil)
        ws_id = workspace_display_id || folder.workspace_id
        # Plain +content+ is derived from +content_html+ by Admin::CannedResponses::Response#unhtml_it
        # (+before_create :create_content+); avoid duplicating strip_tags/HtmlSanitizer logic here.
        cr = ::Admin::CannedResponses::Response.new(
          title: title,
          content_html: content_html,
          folder_id: folder.id,
          account_id: Account.current.id,
          workspace_id: ws_id
        )
        cr.save!(validate: false)

        access = cr.create_helpdesk_accessible!(access_type: access_type, account_id: Account.current.id)
        if access_type == Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups]
          access.create_group_accesses(group_ids)
        elsif access_type == Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users]
          access.create_user_accesses(user_ids)
        end

        cr
      end

      def update_canned_response!(canned_response, title: nil, content_html: nil, folder: nil)
        canned_response.title = title if title
        canned_response.content_html = content_html if content_html
        canned_response.folder_id = folder.id if folder
        canned_response.save!(validate: false)
        canned_response.reload
      end

      def destroy_canned_response!(canned_response)
        canned_response.destroy!
      end

      def cleanup_workspace_canned_records!(ws_display_id)
        Account.current.canned_response_folders
               .where(workspace_id: ws_display_id, is_default: false)
               .destroy_all
        Account.current.canned_responses
               .where(workspace_id: ws_display_id)
               .destroy_all
      end

      # V2 API read wrappers. These are intended for the happy-path setup/assertions
      # inside "spec/integration/admin/canned_responses_spec.rb"; error-path specs
      # (403/404) in "spec/integration/admin/canned_response_api_v2_spec.rb" issue
      # raw `get` calls directly and assert on `response.status` themselves, so these
      # helpers raise on any non-200 to fail loudly rather than silently returning
      # nil/[] and masking a broken controller or an auth regression.

      def fetch_cr_via_api(cr_id, headers:)
        get "#{API_CR_PATH}/#{cr_id}", headers: headers
        parse_response_body!(expected_statuses: [200], resource_name: 'canned_response')&.dig('canned_response')
      end

      def fetch_all_crs_via_api(headers:)
        get API_CR_PATH, headers: headers
        parse_response_body!(expected_statuses: [200], resource_name: 'canned_responses')&.dig('canned_responses') || []
      end

      def fetch_folder_crs_via_api(folder_id, headers:)
        get "#{API_FOLDERS_PATH}/#{folder_id}/canned_responses", headers: headers
        parse_response_body!(expected_statuses: [200], resource_name: 'canned_responses')&.dig('canned_responses') || []
      end

      def fetch_folder_via_api(folder_id, headers:)
        get "#{API_FOLDERS_PATH}/#{folder_id}", headers: headers
        parse_response_body!(expected_statuses: [200], resource_name: 'canned_response_folder')&.dig('canned_response_folder')
      end

      def fetch_all_folders_via_api(headers:)
        get API_FOLDERS_PATH, headers: headers
        parse_response_body!(expected_statuses: [200], resource_name: 'canned_response_folders')&.dig('canned_response_folders') || []
      end

      # Returns true when the folder does not contain a canned response with the given title.
      # Treats a 404 on the folder as "empty" because the API auto-removes empty custom
      # folders after the last CR is moved or deleted; in either case the outcome
      # ("no CR named +title+ in this folder") is what the caller wants to assert.
      # Any other non-200 status surfaces via +parse_response_body!+.
      def no_cr_with_title_in_folder?(folder_id, title, headers:)
        get "#{API_FOLDERS_PATH}/#{folder_id}/canned_responses", headers: headers
        return true if response.status == 404

        crs = parse_response_body!(expected_statuses: [200], resource_name: 'canned_responses')&.dig('canned_responses') || []
        crs.none? { |cr| cr['title'] == title }
      end

      def build_placeholder_content(placeholders)
        lines = placeholders.map { |p| "{{#{p}}}" }
        "<div>Canned Response with placeholders</div><div>#{lines.join('</div><div>')}</div>"
      end
    end
  end
end
