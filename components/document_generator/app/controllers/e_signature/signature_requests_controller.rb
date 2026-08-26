# frozen_string_literal: true
module ESignature
  class SignatureRequestsController < DocumentGenerator::ApplicationController
    include ESignature::Utils
    include ::Ticket::TicketConcern
    before_action :load_parent_entity, only: [:create]
    before_action :load_object, only: [:remind]
    skip_before_action :before_build_object, :build_object, only: [:create]
    before_action :check_associated_entity, only: [:remind]
    before_action :verify_restricted_doc_permission, only: [:create]
    before_action :validate_checklist_for_document, only: [:create]
    before_action :verify_esign_provider, only: [:create]
    before_action :can_send_reminder?, only: [:remind]

=begin
  @param [Hash] params
  @option params [Integer] :requested_item_id
  @option params [Integer] :template_id
  @option params [Integer] :attachment_id
  @option params [hash] :email_meta
  @option params [Array] :signature_meta
  @option params [hash] :requester_note_meta
  Example: { "requested_item_id": 1, "template_id": 1, "attachment_id": 1,
             "email_meta": {
                "title": 'NDA with Acme Co.',
                "subject": 'The NDA we talked about',
                "message": 'Please sign this NDA and then we can discuss more. Let me know if you\nhave any questions.'
              },
             "signature_meta": [{"name": "Test", "email_address": "fsagent12@gmail.com", "order": 0}],
             "requester_note_meta": {
                "bcc_emails": ["fsagent12@gmail.com"],
                "cc_emails": ["fsagent12@gmail.com"],
                "from_email":  "\"testaccount\" <test@sfsagent12@gmail.com>",
                "body": ""Hi kulasekaran,<br/><br/>Your document request has been fulfilled."
             },
            }
  @return [Hash] signature_requests and signature request status for the given requested_item_id
=end
    def create
      requested_doc = Helpdesk::Attachment.find_by(id: params[:attachment_id]).attachable
      args = {
        esign_args: {
          attachment_id: params[:attachment_id],
          template_id: params[:template_id],
          requested_item_id: @requested_item.id,
          requested_document_id: requested_doc.id,
          meta_data: {
            email_meta: params[:email_meta],
            signature_meta: params[:signature_meta]
          }
        },
        esign_code: esign_code
      }
      requested_doc.add_signature_meta(params[:requester_note_meta])
      requested_doc.add_signature_meta(signatures: DocumentGenerator::SignatureUtils.build_signature_meta(requested_doc, params[:signature_meta]))
      requested_doc.save!
      SidekiqWorker.enqueue(ESignature::SignatureRequester, args)
      signature_request_pending
      head :no_content
    end

    def remind
      @response = ESignature.const_get(ESignature::SignatureService.e_signature_provider).new({ meta_data: { sign_request_id: @item.sign_request_id, email_id: @item.email_id } }).send_reminder_request
      if @response.success?
        post_persist
        # Reload to fetch updated attributes after post_persist
        @item = scoper.find_by(id: @item.id)
        render_view(::Signature::RequestBlueprint, @item, 200, { root: :signature_requests, view: :private_api })
      else
        log_and_render_errors
      end
    end

    private

=begin
  @param [Integer] requested_item_id
  @return [Boolean] returns true all the required params and validation are given
=end
    def validate_params
      signature_request = ESignature::RequestArgsValidation.new(params.deep_symbolize_keys)
      render_custom_errors(signature_request, true) and return unless signature_request.valid?
    end

    def load_parent_entity
      @requested_item = Account.current.requested_catalog_items.find_by(id: params[:requested_item_id])
      return log_and_render_404(params[:requested_item_id]) unless @requested_item
    end

    def validate_checklist_for_document
      return if @requested_item.checklist_completed?

      render_errors({ stage: :checklist_mandatory_items_incomplete })
    end

    def scoper
      Account.current.signature_requests
    end

    def verify_esign_provider
      active_requested_document = @requested_item.active_requested_document
      return if active_requested_document.document_template.native_provider?

      head :unprocessable_entity
    end

    def verify_restricted_doc_permission
      privilege = ::DocumentGenerator::PermissionUtils.resolve_privilege(@requested_item.item.document_template.restricted, :generate)
      access_denied unless api_current_user.privilege?(privilege, @requested_item.service_request, options: { workspace_id: @requested_item.service_request.try(:workspace_id) })
    end

    def load_objects
      objects = scoper.where(requested_item_id: @requested_item.id)
      super(objects)
    end

    def load_object(items = scoper)
      @item = items.find_by(id: params[:id])
      log_and_render_404 unless @item
    end

    def log_and_render_errors
      Rails.logger.tagged('SIGNATURE-REQUESTER-CONTROLLER') { Rails.logger.error("account_id:#{Account.current.id} signature_id:#{@item.id} error:#{@response.body}") }
      NewRelic::Agent.notice_error('ESign Request Controller Errors', {account_id: Account.current.id, error: @response.body})
      @item.errors.add(:signature_requests, @response.body['error']['error_msg'])
      render_custom_errors(@item)
    end

    def check_associated_entity
      ticket = @item.requested_item.service_request
      verify_ticket_permission(api_current_user, ticket, true)
    end

    # Guard check for Send Reminder as before_action using meta_info
    def can_send_reminder?
      return if reminder_status_valid? && !previous_signers_incomplete?

      @item.errors.add(:signature_requests, I18n.t('application_errors.bad_request'))
      render_custom_errors(@item)
    end

    def reminder_status_valid?
      doc = @item.requested_document
      doc.status_signature_awaiting? && @item.awaiting_signature?
    end

    def previous_signers_incomplete?
      requests = Account.current.signature_requests.where(sign_request_id: @item.sign_request_id).to_a
      return false if requests.size <= 1

      current_order = @item.meta_info['order']
      prev = requests.select { |sr| sr.meta_info['order'] < current_order }

      prev.any? { |sr| !sr.signed? }
    end
  end
end
