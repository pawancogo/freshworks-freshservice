# frozen_string_literal: true
module DocumentGenerator
  class RequestedDocumentsController < DocumentGenerator::ApplicationController
    include ESignature::Utils
    include ::Ticket::TicketConcern
    include SignatureUtils

    before_action :validate_index_params, only: [:index]
    before_action :validate_bulk_action_params, only: [:bulk_destroy, :bulk_download]
    before_action :load_objects, only: [:index]
    before_action :load_object, only: [:show, :signature_requests, :cancel, :update_status, :update, :update_storage_status, :destroy]
    before_action :check_view_access, only: [:show]
    before_action :check_generate_access, only: [:update]
    before_action :check_delete_access, only: [:destroy]
    before_action :validate_esign_app_id, only: [:update]
    before_action :check_associated_entity, only: [:signature_requests, :cancel]
    before_action :check_valid_status, only: [:update_status]
    before_action :check_terminal_status, only: [:update_status]
    before_action :verify_document_state, only: [:signature_requests, :cancel]
    before_action :verify_signature_id_presence, only: [:signature_requests, :cancel]

    def index
      render_data({documents: []}) and return if @items.blank?
      include_params = (params[:include] || []).each_with_object({}) { |param, obj| obj[param.to_sym] = true }
      render_view(::RequestedDocumentBlueprint, @items, :ok, {view: :public_api_index, root: :documents, **include_params})
    end

    def update_status
      status = params.require(:status)
      meta = params.fetch(:meta, {}).permit(:completed_file_url, :error_code, :signature_id)
      result = DocumentGenerator::Services::DocumentStatusUpdate.call(document: @item, status: , meta: meta || {})

      if result.success?
        @json_response = { success: true }.to_json
        render '/json_response', status: :ok
      else
        head :unprocessable_entity
      end
    end

    def update_storage_status
      permitted_params = params[cname].permit(:storage_status, :actual_storage_path, :error_code)
      storage_status = permitted_params[:storage_status]
      storage_meta = permitted_params.to_h.except(:storage_status)
      result = DocumentGenerator::Services::DocumentStorageStatusUpdate.call(document: @item, storage_status: storage_status, storage_meta: storage_meta)

      if result.success?
        @json_response = { success: true }.to_json
        render '/json_response', status: :ok
      else
        log_and_render_errors
      end
    end

    def show
      render_view(RequestedDocumentBlueprint, @item, :ok, view: :private_api)
    end

    def update
      if @item.update(update_params)
        render_view(RequestedDocumentBlueprint, @item, :ok, view: :private_api)
      else
        log_and_render_errors
      end
    end

    def signature_requests
      render_view(Signature::RequestBlueprint, @item.signature_requests, :ok, { root: :signature_requests, view: :private_api })
    end

    def cancel
      if @item.cancel
        render_view(RequestedDocumentBlueprint, @item, :ok, view: :basic)
      else
        log_and_render_errors
      end
    end

    def destroy
      @item.skip_note_deletion = true
      if @item.destroy
        head :no_content
      else
        log_and_render_errors
      end
    end

    def bulk_destroy
      filter_result = BulkActionsUtils.filter_documents(params[:ids], privilege: :delete_requested_document)
      BulkActionsUtils.enqueue_destroy_worker(filter_result[:accessible_ids]) if filter_result[:accessible_ids].any?
      response = BulkActionsUtils.build_destroy_response(filter_result)
      render_data(response[:data], status: response[:status])
    end

    def bulk_download
      filter_result = BulkActionsUtils.filter_documents(params[:ids], privilege: :view_requested_document)
      job_id = BulkActionsUtils.enqueue_download_worker(filter_result[:accessible_ids]) if filter_result[:accessible_ids].any?
      response = BulkActionsUtils.build_download_response(job_id)
      render_data(response[:data], status: response[:status])
    end

    def filter
      query_params = RequestedDocument::QueryParams.new(**filter_params)
      result = DocumentGenerator::Services::RequestedDocumentFilterService.call(user: User.current, query_params:)
      return head :internal_server_error if result.failure?

      options = { root: :requested_documents, view: :list_view, meta: result.value[:meta] }
      render_view(RequestedDocumentBlueprint, result.value[:records], :ok, options)
    end

    private

    def update_params
      permitted = params[cname].permit(
        :esign_app_id,
        reply_note: [:body, :from_email, { cc_emails: [], bcc_emails: [] }]
      )
      @item.add_signature_meta(permitted.delete(:reply_note)) if permitted[:reply_note].present?
      permitted
    end

    def filter_params
      permitted = params[cname].permit(:page, :per_page, :sort_by, :sort_order, :conditions)
      normalized = permitted.to_h.symbolize_keys
      normalized[:conditions] = normalized[:conditions]&.map { |c| c.to_h.symbolize_keys } || []
      normalized[:conditions] += [
        { condition: 'active', operator: 'is', value: true },
        { condition: 'status', operator: 'is', value: Catalog::RequestedDocument.statuses[:completed] }
      ]
      normalized
    end

    def check_associated_entity
      ticket = @item.requested_item.service_request
      verify_ticket_permission(api_current_user, ticket, true)
    end

    def validate_esign_app_id
      return if installed_esign_apps.any? { |app| app[:id].to_s == params[:esign_app_id].to_s }
      @response_data = { error: I18n.t('js_translations.document_template.invalid_e_sign_provider') }
      render '/response', status: :bad_request
    end

    def scoper
      Account.current.catalog_requested_documents
    end

    def load_object(items = scoper)
      @item = items.find_by(id: params[:id])
      log_and_render_404 unless @item
    end

    def load_objects
      documents = paginate_items(scoper.includes([{ requested_item: :service_request }, :user, :attachment, :document_template]).where(id: params[:ids]))
      @items = documents.select { |doc| doc.viewable?(api_current_user) }
    end

    def validate_filter_params(additional_fields = [:ids, :include])
      super(additional_fields)
    end

    def verify_document_state
      return if @item.active

      @item.errors.add(:base, 'Invalid Document State')
      log_and_render_errors
    end

    def verify_signature_id_presence
      return if @item.signature_request_id.present?

      @item.errors.add(:base, 'Signature request ID is missing')
      log_and_render_errors
    end

    def check_valid_status
      return if Catalog::RequestedDocument.statuses.key?(params[:status])

      head :bad_request
    end

    def check_terminal_status
      return unless @item.terminal_status?

      head :unprocessable_entity
    end

    def validate_index_params
      validate_ids_param
      validate_include_param
    end

    def validate_ids_param
      return render_error_and_return(:blank_ids, :bad_request) if params[:ids].blank?

      params[:ids] = params[:ids].split(',').map(&:strip)
      return render_error_and_return(:invalid_ids, :bad_request) if params[:ids].any?(&:blank?) || !params[:ids].all? { |id| id.match?(/^\d+$/) }
      return render_error_and_return(:too_many_ids, :bad_request) if params[:ids].size > DocTemplate::Constants::MAX_PER_PAGE
    end

    def check_view_access
      access_denied unless @item.viewable?(api_current_user)
    end

    def check_generate_access
      access_denied unless @item.generatable?(api_current_user)
    end

    def check_delete_access
      access_denied unless @item.deletable?(api_current_user)
    end

    def validate_include_param
      return unless params.key?(:include)

      params[:include] = params[:include].split(',').map(&:strip)
      invalid_values = params[:include] - %w[requester storage_meta]
      render_error_and_return(:invalid_include_values, :bad_request) if invalid_values.any?
    end

    def validate_bulk_action_params
      return render_error_and_return(:blank_ids, :bad_request) if params[:ids].blank?
      normalize_bulk_ids
      return render_error_and_return(:invalid_ids, :bad_request) if params[:ids].any?(&:blank?) || !params[:ids].all? { |id| id.to_s.match?(/^\d+$/) }
    end

    def normalize_bulk_ids
      params[:ids] = params[:ids].is_a?(Array) ? params[:ids] : params[:ids].split(',').map(&:strip)
    end

    def log_and_render_errors
      Rails.logger.tagged('REQUESTED-DOCUMENT-CONTROLLER') { Rails.logger.error("account_id:#{Account.current.id} Document ID: #{@item.id} - error:#{@item.errors.full_messages.first}") }
      NewRelic::Agent.notice_error('Requested Document Controller Errors', {account_id: Account.current.id, error: @item.errors.full_messages.first})
      render_custom_errors(@item)
    end
  end
end
