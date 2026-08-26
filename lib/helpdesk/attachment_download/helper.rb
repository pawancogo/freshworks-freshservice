# frozen_string_literal: true
module Helpdesk
  module AttachmentDownload
    module Helper
      include Helpdesk::AttachmentDownload::Util
      include Journeys::JourneyPermission

      PRIVILEGE_HASH = { 'Itil::Problem' => :view_problems, 'Itil::Release' => :view_releases, 'Cmdb::Contract' => :view_contracts, 'Cmdb::ConfigItem' => :view_ci, 'Pom::PurchaseOrder' => :view_purchase_orders}
      SHARED_ATTACHMENT_TYPE = 'Account'
      PORTAL = 'Portal'
      POST = 'Post'
      ONBOARDING_DATA = 'OnboardingData'
      OFFBOARDING_DATA = 'Offboarding::OffboardingData'
      REQUESTED_DOCUMENT = 'Catalog::RequestedDocument'.freeze
      TRANSLATED_DATA = 'MultiLingual::MasterDownload'.freeze
      REQUESTED_ITEM_ATTACHMENT = 'Catalog::RequestedItem'.freeze
      JOURNEY = 'Journey'.freeze
      TASK = 'Itil::ItTask'.freeze
      JOURNEY_CONFIG_ACTIVITY = 'JourneyConfigActivity'.freeze

      def get_redirect_url(style, item, params)
        options = { expires_in: 120, secure: true, response_content_type: item.content_content_type }
        options.merge!(CONTENT_DISPOSITION_OPTION) if params[:download] || force_download?(item)
        redir_url = CloudAdapter::Storage.url_for(item.content.path(style.to_sym), item.content.bucket_name, options)
        redir_url
      end

      def attachment_meta_data(attachment_id)
        return if @item.attachable_ticket.blank?
        attachments = @item.attachable_ticket.load_linked_attachments(params[:attachable_type], params[:requested_item_ids])
        {
          'count' => attachments.count,
          'page' => attachments.where('helpdesk_attachments.id >= ?', attachment_id).count,
          'previous_attachment_id' => attachments.where('helpdesk_attachments.id > ?', attachment_id).pick(:id),
          'next_attachment_id' => attachments.where('helpdesk_attachments.id < ?', attachment_id).order(id: :desc).pick(:id)
        }
      end

      def can_download?(item, params)
        return item.attachable if item.attachable_type == POST
        return true if item.attachable_type == SHARED_ATTACHMENT_TYPE
        # Enabling OnboardingData/OffboardingData attachment downloadable on public pages for submitted stakeholder forms without additional privilege checks.
        return true if [ONBOARDING_DATA, OFFBOARDING_DATA, TRANSLATED_DATA].include?(item.attachable_type)

        can_download_attachment? item, params
      end

      def can_download_attachment?(item, params)
        case item.attachable_type
        when 'Helpdesk::Ticket', 'Helpdesk::Note', 'Helpdesk::ArchivedDB::Ticket', 'Catalog::RequestedItem'
          can_download_tickets?(item, params)
        when 'Catalog::RequestedDocument'
          can_download_crd_attachment?(item, params)
        when 'DataExport'
          can_download_data_export?(item, params)
        when 'Itil::FormTemplate'
          template_priv?(item.attachable)
        when 'Itil::Note'
          can_download_itil_note?(item, params)
        when 'Itil::Change', 'Itil::BackoutPlan', 'Itil::ChangeImpact', 'Itil::ChangePlan', 'Itil::ChangeReason', 'Itil::ChangeReview', 'Itil::ChangeAnalysisPlan'
          can_download_change?(item, params)
        when 'Itil::Problem', 'Itil::Release', 'Cmdb::ConfigItem', 'Cmdb::Contract', 'Pom::PurchaseOrder'
          privilege?(PRIVILEGE_HASH[item.attachable_type], item.attachable)
        when 'Itil::ProblemCause', 'Itil::ProblemSymptom', 'Itil::ProblemImpact', 'Itil::BuildPlan', 'Itil::TestPlan'
          can_download_prblm_release?(item)
        when 'Solution::Article'
          can_download_solution_article?(item)
        when 'Communication::CommunicationMessage'
          can_download_communication_attachment?(item, params)
        when 'DocumentTemplate'
          can_download_document_template?(item)
        when JOURNEY
          can_download_journey_attachment?(item) # initiator form
        when TASK
          can_download_task_attachment?(item)
        when PORTAL
          can_download_portal?
        when *Channel::Device42::Constants::ALLOWED_ATTACHABLE_TYPES
          can_download_d42_attachment?
        when JOURNEY_CONFIG_ACTIVITY
          can_download_journey_config_activity?
        end
      end

      def can_download_journey_config_activity?
        privilege?(:view_journeys)
      end

      def can_download_d42_attachment?
        current_account.itam_powered_from_device42?
      end

      def can_download_tickets? (item, params)
        if item.attachable.is_a?(Helpdesk::Note)
          return false if item.attachable.deleted?
          is_note = true
          ticket = item.attachable.notable
        elsif item.attachable.is_a?(Catalog::RequestedItem)
          ticket = item.attachable.service_request
          ticket = ticket.major_ticket if ticket.minor_ticket? && current_user.try(:customer?)
        else
          ticket = item.attachable
        end
        ticket = Helpdesk::Archived::Ticket.get_sudo_archived_object(ticket) if ticket.is_a?(Helpdesk::ArchivedDB::Ticket)
        ticket_permission?(is_note, ticket, item, params)
      end

      # def validate_params
      #   params.permit(PERMITTED_ATTACHMENT_VARIABLES, *ApiConstants::DEFAULT_INDEX_FIELDS)
      # end

      # to delete the shared attachment created via canned response for ticket and notes
      def ticket_access?(ticket, item, params, is_note = false)
        (current_user && (ticket_accesss_through_req_or_cc?(ticket) || ticket_access_through_department?(ticket) || current_user.shared_ticket?(ticket))) || access_through_token?(ticket, item, is_note) || public_approvals_page?(item, params)
      end

      def access_through_token?(ticket, item, is_note)
        is_note ? (!item.attachable.private? && ticket_access_through_token?(ticket)) : ticket_access_through_token?(ticket)
      end

      def ticket_accesss_through_req_or_cc?(ticket)
        ticket.requester_id == current_user.id || ticket.included_in_cc?(current_user.email)
      end

      def ticket_access_through_department?(ticket)
        privilege?(:department_head) && ticket.department && current_user.departments.include?(ticket.department)
      end

      def ticket_access_through_token?(ticket)
        params[:access_token] && (ticket.access_token == params[:access_token])
      end

      # rubocop:disable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Cop/CopDisableFinder
      def ticket_permission? (is_note, ticket, item, params)
        if !Account.current.old_sandbox? && is_note && item.attachable.document?
          requested_for_user_id = item.attachable.requested_document.user_id
          return true if current_user&.id == requested_for_user_id
          return true if !item.requested_document_restricted? && current_user && current_user.customer?
          doc_privilege = item.requested_document_restricted? ? :generate_view_restricted_docs : :generate_view_docs
          return false unless (current_user && current_user.agent? && current_user.has_ticket_permission?(ticket)) && (current_user.privilege?(doc_privilege, ticket, options: { workspace_id: item.attachable.notable.try(:workspace_id) }) || params['action'] == 'preview_attachment')
        end
        return true if (current_user && current_user.agent? && current_user.has_ticket_permission?(ticket))
        return item.attachable.requester_can_download_private_note? if is_note && current_user&.customer? && item.attachable.private?
        return false if is_note && item.inactive_generated_doc?
        ticket_access? ticket, item, params, is_note
      end
      # rubocop:enable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Cop/CopDisableFinder

      def can_download_change? (item, params)
        # If the user has high enough permissions, let them download it
        # Or if the attachment belongs to a change, and the requester is the originator of the change
        attachable = item.attachable
        change = attachable.is_a?(Itil::Change) ? attachable : attachable.change
        privilege?(:view_changes, change) || change_access?(attachable, params) || public_approvals_page?(item, params)
      end

      def can_download_itil_note? (item, params)
        # If the user has high enough permissions, let them download it
        # Or if the note belongs to a change, and the requester is the originator of the change
        item_note = item.attachable.notable
        privilege?(item_note.view_privilege_key, item_note) || change_access?(item_note, params) || public_approvals_page?(item, params)
      end

      def can_download_data_export?(item, params)
        privilege?(:manage_account) || item.attachable.owner?(current_user) || params[:email] == "others"
      end

      def can_download_communication_attachment?(item, params)
        ticket = ticket_for_communication_attachment_download(item)
        return false if ticket.blank?

        ticket_permission?(false, ticket, item, params)
      end

      def can_download_document_template?(item)
        privilege?(:edit_service_catalog, item.attachable)
      end

      def can_download_portal?
        params[:format]&.eql?('json') ? false : true
      end

      def can_download_solution_article?(item)
        item.attachable.folder.visible?(current_user)
      end

      def can_download_crd_attachment?(item, params)
        return false unless current_user
        return true if current_user.id == item.attachable.user_id
        return false unless current_user.agent? && !Account.current.old_sandbox?
        doc_privilege = ::DocumentGenerator::PermissionUtils.resolve_privilege(item.attachable.restricted, :view)
        return false unless User.current.privilege?(doc_privilege, item.attachable.requested_item.service_request, options: { workspace_id: item.attachable.requested_item.service_request.try(:workspace_id) }) || params['action'] == 'preview_attachment'
        true
      end

      def change_access?(item, params)
        return false unless current_user
        item_name = item.class.name
        (item_name == 'Itil::Change'.freeze && item.requester_id == current_user.id) || can_view_change_assoc_with_department?(item, item_name) ||
        (HelpdeskControllerMethods::CHANGE_PLANNING_ITEMS.include?(item_name) && item.change.requester_id == current_user.id)
      end

      def can_view_change_assoc_with_department?(item, item_name)
        department_id = (item_name == 'Itil::Change'.freeze) ? item.department_id : item.change.department_id
        current_user.customer? && current_user.view_department_changes_in_portal? && user_belongs_to_department_of_item?(department_id)
      end

      def user_belongs_to_department_of_item?(department_id)
        current_user.department_users.where(department_id: department_id).exists?
      end

      def public_approvals_page?(item, params)
        return false unless params[:approval_token]
        if current_account.approvals_writes_to_service?
          approvals_resp = Approval::ApprovalActionService.call(params: { token: params[:approval_token], responded_approvals: true }, action: :view_public_approval)
          return false if approvals_resp.code == 404
          approval = approvals_resp.success? ? Approval::Record::Base.call(response: approvals_resp.response[:approval]) : nil
        else
          json_payload = Itil::Approval.decode_jwt_token(params[:approval_token])
          return false unless json_payload
          approval = current_account.approvals.find_by(id: json_payload[0][0])
        end
        approval&.approvable_id == attachable_id(item)
      end

      def attachable_id(item)
        return item.attachable.change_id if (HelpdeskControllerMethods::CHANGE_PLANNING_ITEMS).include? item.attachable_type
        return item.attachable.service_request_id if REQUESTED_ITEM_ATTACHMENT.eql?(item.attachable_type)
        item.attachable_id
      end

      def can_download_prblm_release?(item)
        attachable_mod = %w(Itil::ProblemCause Itil::ProblemSymptom Itil::ProblemImpact).include?(item.attachable_type) ? :problem : :release
        attachable = item.attachable.safe_send(attachable_mod)
        privilege?(attachable.view_privilege_key, attachable)
      end

      def can_download_journey_attachment?(item)
        journey_request_view_permission?(item.attachable_id)
      end

      def can_download_task_attachment?(item)
        attachable_id = item.attachable_id
        it_task = Account.current.itil_tasks.includes(:owner, :group, :task_state).find_by(id: attachable_id)

        check_journey_task_view_permission(it_task, User.current)
      end

      private

      def ticket_for_communication_attachment_download(item)
        message = item.attachable
        ticket = message.try(:messagable)
        return if ticket.blank?

        ticket.is_a?(Helpdesk::ArchivedDB::Ticket) ? Helpdesk::Archived::Ticket.get_sudo_archived_object(ticket) : ticket
      end
    end
  end
end
