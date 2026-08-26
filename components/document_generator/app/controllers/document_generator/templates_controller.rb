# frozen_string_literal: true

=begin
  This controller is used for document template CRUD.
  Functions used in this controller: create, update, delete, link_attachment,
  extracting_placeholders, image_conversion
=end
module DocumentGenerator
  class TemplatesController < DocumentGenerator::ApplicationController
    include ::DocumentGenerator::EsignatureAnalyticsConcern
    include DefaultLocaleConcern
    include SignatureUtils
    include DocumentGenerator::TemplateUtils
    include GettingStarted::AccountOnboardingConcern

    before_action :link_upload_data, only: [:create, :update]
    before_action :sort_signature_config, only: [:create, :update]
    before_action :validate_esign_provider, only: [:esign_settings, :create, :update]
    skip_before_action :load_object, only: [:extract_placeholders, :preview, :preview_progress, :download_sample_file, :e_sign_consumption, :fetch_usage_widget, :esign_settings, :get_esign_settings, :storage_app_placeholder, :auto_suggest, :fields]
    after_action :save_onboarding_progress, only: [:create], if: -> { can_save_progress? }

=begin
  @param [Hash] params
  @option params [Integer] :workspace_id
  @option params [String]  :name
  @option params [String]  :state
  @option params [String]  :description
  @option params [Integer] :attachment
  @option params [Boolean] :delete_documents_on_ticket_delete
  @option params [Hash]    :form - with fields array
  Example: { "name": "Test", "state": "active", "description": "test descr", "attachment" }
  @return [Hash] returns the created document_template
=end
    def create
      @item.form_params = @form_params
      render_custom_errors(@item) and return unless @item.save
      render_view(DocumentGenerator::TemplateBlueprint, @item.reload, 201, {view: :show, root: :document_template})
    end

=begin
  @param [Hash] params
  @option params [String]  :name
  @option params [String]  :state
  @option params [String]  :description
  @option params [Integer] :attachment
  @option params [Boolean] :delete_documents_on_ticket_delete
  @option params [Hash]    :form - with fields array
  Example: { "name": "Test", "state": "active", "description": "test descr", "attachment" }
  @return [Hash] returns the updated document_template
=end
    def update
      @item.mark_service_items_as_draft = params.delete(:mark_service_items_as_draft) == true
      @item.form_params = @form_params
      render_custom_errors(@item) and return unless @item.update(update_params)
      render_view(DocumentGenerator::TemplateBlueprint, @item.reload, 200, {view: :show, root: :document_template})
    end

=begin
  @param [Integer] workspace_id
  @return [Hash] document_templates for the given workspace_id
=end
    def index
      super
      meta = { has_next: response.headers['Link'].present? }
      options = {
        view: :basic_with_layout,
        root: :document_templates,
        meta: meta
      }

      template_ids = @items.map(&:id)
      include_keys = params[:include].to_s.split(',').map(&:strip)

      if include_keys.include?('service_items_count')
        counts = Catalog::Item.items_count_per_template(template_ids)
        options[:service_items_count] = counts
      end

      if include_keys.include?('first_service_item')
        first_items = Catalog::Item.first_item_per_template(template_ids).index_by(&:template_id)
        options[:first_service_item] = first_items
      end

      render_view(DocumentGenerator::TemplateBlueprint, @items, 200, options)
    end

=begin
  @param [Integer] workspace_id
  @param [Integer] id
  @return [Hash] document_templates for the given document_template_id
=end
    def show
      render_view(DocumentGenerator::TemplateBlueprint, @item, 200, {view: :show, root: :document_template})
    end

=begin
  @param [Integer] workspace_id
  @param [Integer] id
  Soft deletes the document_template by setting deleted: true
=end
    def destroy
      if @item.update(deleted: true)
        head :no_content
      else
        render_custom_errors
      end
    end

=begin
  @param [Integer] workspace_id
  @param [Integer] attachment_id
  @return [Hash] returns extracted placeholders from the attachment
  Example: {"extract_placeholders":["{{Todays Date}}","{{CF1}}","{{CF2}}"]}
=end
    def extract_placeholders
      @item = Account.current.itil_attachments.find_by(id: params[:attachment_id])
      return log_and_render_404(params[:attachment_id]) unless @item
      result = DocumentGenerator::PlaceholderUtils.extract_placeholders(@item)
      if result.success?
        upload_temp_storage(params[:attachment_id]).store(:placeholders, result.value.to_json)
        render_data({placeholders: result.value})
      else
        render_data(result.api_errors, status: :unprocessable_entity)
      end
    end

    def preview
      SidekiqWorker.enqueue(DocumentGenerator::PdfGenerator, attachment_id: params[:attachment_id], template_id: params[:template_id], workspace_id: params[:workspace_id])
      render_data({ status: :started }, status: :accepted)
    end

    def preview_progress
      result = upload_temp_storage(params[:attachment_id]).fetch

      response = if result['error'].present?
        error_response = { status: :failed }
        error_response[:error_code] = result['error_code'] if result['error_code'].present?
        error_response
      elsif result['pdf_attachment_id'].present?
        pdf_attachment = Account.current.itil_attachments.find_by(id: result['pdf_attachment_id'])
        { status: :ready, pdf_attachment: Helpdesk::AttachmentBlueprint.render_as_hash(pdf_attachment, view: :private_api) }
      else
        { status: :pending }
      end

      render_data(response, status: :ok)
    end

=begin
  @return redirects to the link with downloadable sample document
=end
    def download_sample_file
      options = { expires_in: 120, secure: true }
      options.merge!(Helpdesk::AttachmentDownload::Util::CONTENT_DISPOSITION_OPTION)
      redir_url = CloudAdapter::Storage.url_for(DocTemplate::Constants::SAMPLE_FIXTURE_PATH, S3_CONFIG[:bucket], options)
      redirect_to redir_url
    end

    def check_existing_document_access?(params)
      return User.current.privilege?(:edit_service_catalog, nil, options: { workspace_id: @document_template.workspace_id }) && params[:workspace_id].to_i == @document_template.workspace_id
    end

    def render_access_denied
      @response_data = { error: 'Access denied' }
      render '/response', status: :forbidden
    end

    def e_sign_consumption
      data = Metering::Helper.metering_method(:e_signature, :usage_detail)
      data[:left_trans] = data[:left_trabs] # fixing typo from old code.
      data.delete(:left_trabs)
      render_view(AddonBlueprint, data, 200, { view: :fs_orch_pack_skeleton})
    end

    def fetch_usage_widget
      widget_type = 'total_signature_credit_usage'
      duration = 3
      filter = {
        'type': 'SINGLE',
        'value': Workspace.current.display_id,
        'displayValue': Workspace.current.name
      }
      @response_data = { 'current_ws_url': widget_url_token(widget_type, build_filters_map(duration, 'IS', filter))}
      @response_data['all_ws_url'] = widget_url_token(widget_type, build_filters_map(duration, 'IS_ANY', {})) if Account.current.multi_workspace_mode?
      render '/response', status: :ok
    end

    def build_filters_map(duration, operator, filter)
      {
        '1': {
          'attribute': {
            'label': 'Workspace'
          },
          'operator': operator,
          'filterValue': filter
        },
        '2': {
           'attribute': {
             'label': 'Created Date'
           },
           'operator': 'IN_THE_LAST',
           'filterValue': {
             'type': 'TIMEDURATION',
             'value': duration,
             'unit': 'MONTHS'
           }
        }
      }
    end

    def widget_url_token(widget_type, nested_filter)
      payload = get_payload(User.current, FRESHVISUALS_CONFIG['resource_identifier'][widget_type], nested_filter)
      token = JWT.encode(payload, WorkspaceStrategies::Helpers::Analytics.fetch('client_secret'), 'HS256')
      FRESHVISUALS_CONFIG['base_url'] + '/?auth=' + token + '&appName=' + WorkspaceStrategies::Helpers::Analytics.fetch('client_name')
    end

    def fetch_catalog_items
      pagination_meta = paginate_meta_options(@item.catalog_items.count) # since we need to show the page count
      options = {
        view: :doc_template_linked_catalog_items,
        root: :catalog_items,
        meta: pagination_meta
      }
      catalog_items = @item.catalog_items.paginate(pagination_meta)
      render_view(Catalog::ItemBlueprint, catalog_items, 200, options)
    end

    def esign_settings
      Config.update_esign_provider(Workspace.current, params[:esign_app_id])
      head :no_content
    end

    def get_esign_settings
      @response_data = { 'esign_app_id': Workspace.current.esign_app_id }
      render '/response', status: :ok
    end

    def storage_app_placeholder
      @response_data = ::PlaceholderUtils.get_placeholders_by_dom_type(dom_type: 'text')
      render '/response', status: :ok
    end

    def auto_suggest
      result = DocumentGenerator::Services::AutoSuggest.call(
        workspace_ids: User.current.user_workspace_ids(:view_requested_document),
        query: params[:q],
        limit: params[:limit] || 10,
        include_deleted: params[:include_deleted] == 'true'
      )

      return head :internal_server_error if result.failure?

      render_view(DocumentGenerator::TemplateBlueprint, result.value[:records], :ok, view: :auto_suggest)
    end

    def fields
      form = DocumentTemplate.find(params[:id]).form
      return head :internal_server_error if form.blank?

      render_view(DocumentGenerator::DocumentTemplateFieldBlueprint, form.fields, :ok, root: :fields, view: :show)
    end

    private

    def validate_esign_provider
      esign_app_id = params[:esign_app_id]
      return if esign_app_id.nil? || esign_app_enabled?(esign_app_id)
      @response_data = { error: 'invalid_or_disabled_esign_provider' }
      render '/response', status: :bad_request
    end

    def admin_module
      true
    end

    def scoper
      Workspace.current.document_templates.not_deleted
    end

    def accessible_permit_keys
      DocTemplate::Constants::PERMITTED_PARAMS
    end

    def validate_params
      doc_template = DocumentGenerator::TemplateValidation.new(params[cname].merge({workspace_id: params[:workspace_id].to_i}), @item)
      render_custom_errors(doc_template, true) and return unless doc_template.valid?(params[:action].to_sym)
    end

    def validate_filter_params
      params.permit(*DocTemplate::Constants::PERMITTED_INDEX_FILTER_PARAMS, *ApiConstants::DEFAULT_INDEX_FIELDS)
      template_param_filter = DocumentGenerator::TemplateFilterValidation.new(params, nil, true)
      render_errors(template_param_filter.errors, template_param_filter.error_options) unless template_param_filter.valid?
    end

    def sanitize_params
      @attachment_id = params[cname].delete(:attachment)
      @form_params = params[cname].delete(:form)
    end

=begin
  This Before Action is used to link the attachment to document_template
  @param [Integer] attachment_id
=end
    def link_upload_data
      return if @attachment_id.blank? || @attachment_id.eql?(@item.attachment.try(:id))

      temp_upload_data = upload_temp_storage(@attachment_id).fetch
      pdf_attachment_id = temp_upload_data['pdf_attachment_id']
      placeholders = temp_upload_data['placeholders']

      if pdf_attachment_id.blank? || placeholders.blank?
        head :unprocessable_entity
        return
      end

      link_doc_attachment
      link_pdf_attachment(pdf_attachment_id)
      link_placeholders(placeholders)
    end

    def link_placeholders(placeholders)
      @item.placeholders = JSON.parse(placeholders)
    end

    def link_doc_attachment
      attachment = Account.current.itil_attachments.find_by(id: @attachment_id)
      return unless attachment.attachable.blank? || attachment.standalone?
      attachment_validator = DocumentGenerator::AttachmentValidation.new(attachment.as_json)
      render_custom_errors(attachment_validator, true) and return unless attachment_validator.valid?
      @item.attachment = attachment
    end

    def link_pdf_attachment(pdf_attachment_id)
      pdf_attachment = Account.current.itil_attachments.find_by(id: pdf_attachment_id.to_i)
      return if pdf_attachment.blank? || !pdf_attachment.standalone?

      @item.pdf_attachment = pdf_attachment

      @item.extract_and_store_page_dimensions_from_pdf(pdf_attachment)
    end

    def sort_signature_config
      signature_info = params[cname].delete(:signature_info)
      return unless signature_info.is_a?(Array)

      @item.signature_info = signature_info.sort_by { |item| item['order'] }
    end

    def paginate_meta_options(count)
      options = {}
      options[:per_page] = per_page
      options[:page] = page
      options[:total_entries] = count
      options
    end

    def update_params
      params[cname].permit(*accessible_permit_keys)
    end
  end
end
