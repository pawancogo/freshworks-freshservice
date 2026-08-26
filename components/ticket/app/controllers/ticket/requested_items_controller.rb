# frozen_string_literal: true
class Ticket::RequestedItemsController < Ticket::ApplicationController
  include Ticket::TicketConcern
  include ApiRequestedItemsHelper
  include Support::Catalog::Items::PlaceOrder
  include Support::Catalog::Items::Access
  include BusinessRules::ExecControllerMethods
  include BusinessRules::ModelHelper
  include Helpdesk::Utils::LocaleMethods
  include ApiBrRequestItemHelper
  include Ticket::BrCustomValidationExclusionConcern
  include ArchivalConcern
  include DocumentGenerator::Ticket::CommonMethods
  include Ticket::ItamLookupFieldsLoader
  include CloudFilesHelper

  before_action :set_language, only: [:index]
  before_action :api_set_locale, only: [:show, :template_properties, :fetch_draft_document, :generate_document, :document_preview, :fetch_update_preview, :active_requested_document]
  before_action :set_locale, only: [:create, :update], if: -> { translations_supported? }
  before_action :validate_parent_business_rules, only: [:create, :update]
  before_action :sr_approvals?,          only: [:create, :update, :destroy]
  before_action :load_object,            only: [:show, :update_stage, :edit, :update, :destroy, :template_properties, :generate_document, :document_preview, :fetch_draft_document, :fetch_update_preview, :active_requested_document, :custom_attachment_fields]
  before_action :loaned_service_request?, :creatable?, :load_requesting_item,          only: [:create]
  before_action :permit_params, if: :allowed_permit_action?
  before_action :set_show_view,          only: [:show]
  before_action :stage_updateable?, :validate_stage_request, :validate_checklist_for_stage_update, only: [:update_stage]
  before_action :editable?,              only: [:edit, :update]
  before_action :updateable?,            only: [:update]
  before_action :load_requested_item_itam_lookup_fields_values, only:[:show, :edit]
  before_action :validate_params, :process_request_params,                    only: [:create, :update]
  before_action(only: [:create]) do |c|
    c.validate_business_rules(:agent, :new_form, create_params_for_br, nil, @service_request, false, nil, context: :catalog_item, api_version: :v2) unless WorkspaceStrategies::Helpers::ServiceCatalog.fetch('skip_sr_business_rules?')
  end
  before_action :process_params,  only: [:create, :update]
  before_action :build_object,           only: [:create]
  before_action(only: [:update]) do |c|
    # Remove the Private API check to support business rules validations for public API.
    c.validate_business_rules(:agent, :edit_form, update_params_for_br, nil, @service_request, false, nil, context: :catalog_item, api_version: :v2) if Current.private_api? && !WorkspaceStrategies::Helpers::ServiceCatalog.fetch('skip_sr_business_rules?')
  end
  before_action :validate_sr_with_br_exclusion, only: [:create, :update]
  before_action :deletable?,             only: [:destroy]
  before_action :load_requested_items,   only: [:index, :active_requested_documents, :document_fulfillment_settings]
  before_action :verify_restricted_doc_permission, only: [:template_properties, :fetch_draft_document, :generate_document, :document_preview, :fetch_update_preview], unless: -> { Account.current.old_sandbox? }

  # In options[:translate] not included flag check, to support label in choices  even if the flag is not enabled
  def index
    # respond based on private (ember/non-ember) or public
    render_view(::Ticket::RequestedItemBlueprint, @items, 200, @options)
  end

  def show
    options = { view: @show_view_name, root: :requested_item }
    options[:approver_visible_fields] = params[:approver_visible_fields] == 'true'
    if @show_view_name == :more_info
      options[:translate] = true if !is_native_mobile?
      render_view(::Ticket::RequestedItemBlueprint, @item, 200, options, false, {business_rules: { hidden_req_item_fields: format_field_names(business_rule_executor.hidden_req_item_fields), non_editable_item_fields: business_rule_executor.non_editable_item_fields }})
    else
      options[:ticket_id] = @service_request.display_id
      render_view(::Ticket::RequestedItemBlueprint, @item, 200, options)
    end
  end

  def permit_cname
    cname
  end

  def allowed_permit_action?
    create? || update? || action.eql?(:update_stage)
  end

  def accessible_permit_keys
    allowed_params_list = allowed_params
    allowed_params_list.map do |item|
      if item.eql?("custom_fields")
        {custom_fields: {}}
      else
        item
      end
    end
  end

  def update_stage
    @item.update(params[cname])
    render_view(Ticket::RequestedItemBlueprint, @item, 200, { view: :update_stage, root: :requested_item })
  end

  def create
    Current.add_item_key = true
    if @service_request.errors.empty? && @item.save
      @service_request.catalog_requested_item_added = true
      process_loaned_item if @item.loaned?
      @service_request.save
      handle_requested_item_attachments(@item)
      render_view(::Ticket::RequestedItemBlueprint, @item, 200, { view: :private_api_show, root: :requested_item, ticket_id: @service_request.display_id, translate: !is_native_mobile? })
    else
      render_errors(@service_request.errors)
    end
  end

  def edit
    render_view(::Ticket::RequestedItemBlueprint, @item, 200, { view: :edit_info, root: :requested_item })
  end

  def update
    if @service_request.errors.empty? && @item.update(update_params)
      handle_requested_item_attachments(@item)
      render_view(::Ticket::RequestedItemBlueprint, @item, 200, { view: :private_api_show, root: :requested_item, ticket_id: @service_request.display_id, translate: !is_native_mobile? })
    else
      render_errors(@item.errors) and return unless @item.errors.empty?
      render_errors(@service_request.errors)
    end
  end

  def destroy
    if @item.destroy
      @service_request.catalog_requested_item_removed = true
      @service_request.save
    end
    head 204
  end

  def document_fulfillment_settings
    render_view(Catalog::ItemBlueprint, @items.map(&:item).uniq, :ok, view: :document_fulfillment_settings, root: :service_items)
  end

  def active_requested_document
    if @item.active_requested_document.blank?
      render_data(nil)
      return
    end

    response = RequestedDocumentBlueprint.render_as_hash(@item.active_requested_document, view: :active_requested_document)
    render_data(response)
  end

  def active_requested_documents
    render_data({requested_documents: []}) and return if @items.blank?
    requested_documents = @items.filter_map(&:active_requested_document)
    render_view(::RequestedDocumentBlueprint, requested_documents, :ok, {view: :private_list_api, root: 'requested_documents'})
  end

  def template_properties
    template_key = params[:template_key]
    begin
      resolved_props = document_template_properties(@item, @service_request, template_key: template_key)
      all_properties_present = @item.item.all_mandatory_placeholders_resolved?(resolved_props[:doc_template_props])
    rescue Liquid::SyntaxError, Liquid::FilterNotFound, Liquid::StandardError => ex
      Rails.logger.error("Exception raised while liquid parsing - template_properties, error_message: #{ex.message}, error_class: #{ex.class}")
      resolved_props = {}
    end
    doc_template = @item.item.document_template
    mandatory_placeholders = @item.item.mandatory_document_placeholders.to_set

    # TODO: esm_doc_list_view flag cleanup - After removing esm_doc_list_view? flag, only format 'field_name' will be supported.
    # The else branch can be removed and template_properties will always be resolved_props[:doc_template_props]
    if template_key == 'field_name'
      template_properties = resolved_props[:doc_template_props]
      resolved_props_for_preview = resolved_props[:doc_template_props]
    else
      template_properties = resolved_props[:doc_template_props].map { |placeholder, value| [placeholder, [value, mandatory_placeholders.include?(placeholder)]] }.to_h
      resolved_props_for_preview = resolved_props[:doc_template_props]
    end

    @response_data = {
          template_properties:,
          esign_props: resolved_props[:esign_props],
          document_properties: {
            id: doc_template.id,
            name: doc_template.attachment.content_file_name,
            configs: doc_template.configs,
            attachment_id: doc_template.attachment.id,
            attachment_url: doc_template.attachment.attachment_url_for_api,
            pdf_attachment_url: doc_template.pdf_attachment&.attachment_url_for_api
          }
    }
    if params[:view_mode] != "true" && all_properties_present
      @response_data[:preview_code] = UUIDTools::UUID.timestamp_create.hexdigest
      document_preview_helper(resolved_props_for_preview,  @response_data[:preview_code], template_key: template_key)
    end
    render '/response', status: :ok
  end

  def generate_document
    attachment_id = fetch_attachment_id
    args = { attachment_id: attachment_id, preview_code: UUIDTools::UUID.timestamp_create.hexdigest, generator_type: 'pdf',
                parent_entity_id: @item.id }
    SidekiqWorker.enqueue(Catalog::DocumentGenerator, args)
    @response_data = {preview_code: args[:preview_code]}
    render '/response', status: :ok
  end

  def fetch_draft_document
    preview_data = BaseRedis.get_key(params[:preview_code])
    if preview_data.present?
      @response_data = JSON.parse(preview_data)
      BaseRedis.remove_key(params[:preview_code])
      if @response_data['status'] == ::DocumentGenerator::Constants::FAILED
        if @response_data['error_code'] == 'another_generation_in_progress' || @response_data['error_code'] == 'previous_signature_cancellation_failed'
          render '/response', status: :unprocessable_entity
          return
        end
      end
    else
      @response_data = {status: ::DocumentGenerator::Constants::PENDING}
    end
    render '/response', status: :ok
  end

  def document_preview
    preview_code = UUIDTools::UUID.timestamp_create.hexdigest
    template_key = params[:template_key]
    resolved_properties = params[:resolved_properties] || {}
    document_preview_helper(resolved_properties, preview_code, signature_meta: params[:signature_meta], template_key: template_key)

    @response_data = {preview_code: preview_code}
    render '/response', status: :ok
  end

  def document_preview_helper(template_props, preview_code, signature_meta: {}, template_key: nil)
    args = { requested_item_id: @item.id, resolved_properties: template_props, preview_code: preview_code, user_id: api_current_user.id, signature_meta:, template_key: }
    SidekiqWorker.enqueue(Catalog::UpdatePreview, args)
  end

  def fetch_update_preview
    preview_data = BaseRedis.get_key(params[:preview_code])
    if preview_data.present?
      @response_data = JSON.parse(preview_data)
      BaseRedis.remove_key(params[:preview_code])
    else
      @response_data = {status: ::DocumentGenerator::Constants::PENDING}
    end
    render '/response', status: :ok
  end

  def custom_attachment_fields
    render_view(::Helpdesk::AttachmentBlueprint, @item.field_attachments, 200, { view: :custom_attachment_field_with_url, root: :custom_attachment_fields })
  end

  private

    def check_privilege
      load_parent_object and return true if (index? || show? || (action == :custom_attachment_fields)) && sharer_access?
      return false unless super  # break if there is no enough privilege.

      # load parent and return 404 if parent doesn't exist in case of APIs which has its id in url
      return false if !load_parent_object
      verify_ticket_permission(api_current_user, @service_request)
      verify_doc_generate_permission if params[:action].in?(DocumentGenerator::Constants::REQUESTER_ACTIONS)
    end

    def sharer_access?
      return false unless load_parent_object

      @service_request.sharer_access?(current_user)
    end

    def translations_supported?
      private_api?
    end

    def set_language
      translations_supported? ? set_locale : api_set_locale
    end

    def verify_doc_generate_permission
      access_denied unless api_current_user.privilege?(:reply_ticket, nil, options: { workspace_id: @service_request.try(:workspace_id) }) && api_current_user.privilege?(:edit_ticket_properties, nil, options: { workspace_id: @service_request.try(:workspace_id) })
    end

    def verify_restricted_doc_permission
      privilege = ::DocumentGenerator::PermissionUtils.resolve_privilege(@item.item.document_template.restricted, :generate)
      access_denied unless api_current_user.privilege?(privilege, @item.service_request, options: { workspace_id: @service_request.try(:workspace_id) })
    end

    def load_requested_items
      if (ember_source? || is_native_mobile?) && action.eql?(:index)
        @options = { view: :private_ember_index, root: :requested_items, ticket_id: @service_request.display_id, meta: ember_meta, translate: !is_native_mobile? }
        @items = scoper.includes([:location, item: [:ci_type, :icon]]).order("is_parent DESC")
      elsif [:active_requested_documents, :document_fulfillment_settings].include?(action)
        @items = scoper.includes([{ item: { document_template: :workspace } }, :active_requested_document])
      else
        @options = private_api? ? { view: :bots_api } : { view: :public_api, root: :requested_items }
        @items = paginate_items(get_filtered_items)
      end
    end

    def fetch_attachment_id
      if Account.current.esm_doc_list_view_m1?
        catalog_requested_document = Catalog::RequestedDocument
          .where(requested_item_id: @item.id)
          .unpublished_by_status
          .first
      else
        catalog_requested_document = Catalog::RequestedDocument.find_by(requested_item_id: @item.id, note_id: nil)
      end
      attachment_id = Helpdesk::Attachment.where(attachable_id: catalog_requested_document.id, attachable_type: 'Catalog::RequestedDocument', account_id: Account.current.id).order(updated_at: :desc).first.id
      attachment_id
    end

    # To use for fulfill assets search in Ember UI
    def ember_meta
      return {} unless Account.current.ham_enabled?
      meta = Account.current.itam_powered_from_device42? ? {} :
      {
        hardware_ci_type_id: Cmdb::CiType.hardware.id,
        consumable_ci_type_id: Cmdb::CiType.consumable.id
      }
      meta.merge!({ e_signature_limit_reached: !Metering::Helper.metering_method(:e_signature, :permitted?) })
      meta
    end

    def load_archive_supported_actions
      [:index, :show]
    end

    def archival_scoper
      current_account.archived_tickets.request_type_tickets
    end

    def load_parent_object
      @service_request ||= fetch_parent_ticket || fetch_archived_entity(params[:ticket_id], true)
      log_and_render_404 and return unless @service_request
      @service_request
    end

    def scoper
      @service_request.requested_catalog_items.exclude_archived_ws({ join_table: :item, association_name: 'catalog_items' }) if @service_request
    end

    def feature_name
      FeatureConstants::SERVICE_CATALOG
    end

    def validate_filter_params
      params.permit([:ticket_id], *ApiConstants::DEFAULT_INDEX_FIELDS)
      requested_item_filter = RequestedItemFilterValidation.new(params, nil, string_request_params?)
      render_errors(requested_item_filter.errors, requested_item_filter.error_options) unless requested_item_filter.valid?
    end

    def get_filtered_items
      order_by = params[:order_by] || :created_at
      order_type = params[:order_type] || :desc
      filtered_items = scoper.unscope(:order).preload(:item, :requested_item_value)
      filtered_items.order({ order_by => order_type })
    end

    def fetch_parent_ticket
      return unless params.key?(:ticket_id)
      current_account.tickets.request_type_tickets.find_by(display_id: params[:ticket_id])
    end

    def load_requesting_item
      @catalog_item ||= current_account.catalog_items.active.visible.find_by(display_id: params[cname][:item_id])
      render_errors({ item_id: 'Invalid item_id' }) and return if @catalog_item.nil? || (scoper.first && @catalog_item.loaned?) || @catalog_item.package?
      access_denied if item_not_visible?(@catalog_item, api_current_user)
    end

    def feature_name
      FeatureConstants::SERVICE_CATALOG
    end

    def set_show_view
      @show_view_name = (params[:view] == 'more_info') ? :more_info : :private_api_show
    end

    def validate_parent_business_rules
      return unless current_account.business_rules_enabled? && Account.current.br_system_action_enabled?
      action_verify = @action.eql?(:create) ? ADD_SERVICE_ITEM : EDIT_SERVICE_ITEM
      render_errors(@service_request.errors) if br_action_resticted?(@service_request, action_verify)
    end

    def update_params_for_br
      br_update_params = {
        catalog_requested_item: params[:requested_item],
        id: params[:ticket_id],
        requested_item_id: params[:id]
      }
      br_update_params[:attachments] = attachment_from_params.attachments if params[cname][:attachments].present?
      br_update_params[:cloud_attachments] = attachment_from_params.cloud_attachments if params[cname][:cloud_attachments].present?
      br_update_params
    end

    def create_params_for_br
      br_create_params = {
        requested_item_values: {
          params[:requested_item][:item_id] => {
            item_id: @catalog_item.id,
            requested_item_value_attributes: params[:requested_item][:requested_item_value_attributes],
            selected: true
          }
        }
      }
      br_create_params[:attachments] = attachment_from_params.attachments if params[cname][:attachments].present?
      br_create_params[:cloud_attachments] = attachment_from_params.cloud_attachments if params[cname][:cloud_attachments].present?
      br_create_params
    end

    def sr_approvals?
      return access_denied if (@service_request.approval_requested_or_approved? &&
        (@action.eql?(:delete) || !br_action_configured?(:ticket, (@action.eql?(:create) ? ADD_SERVICE_ITEM : EDIT_SERVICE_ITEM), @service_request.workspace_id, !private_api?))) &&
        (private_api? || !only_stage?(params[cname]))
    end

    def loaned_service_request?
      @loaner_sr ||= scoper.first.try(:loaned?)
    end

    def sr_invalid_status?
      @service_request.is_closed_or_deleted? || @service_request.resolved?
    end

    def creatable?
      return access_denied if sr_invalid_status? || @service_request.spam? || @loaner_sr
    end

    def editable?
      return access_denied if @service_request.spam? || @service_request.is_closed_or_deleted? || @item.item.deleted?
    end

    def updateable?
      return access_denied if @service_request.resolved? && (private_api? || !only_stage?(params[cname]))
    end

    def stage_updateable?
      return access_denied if @service_request.spam? || @service_request.is_closed_or_deleted? || @item.item.deleted?
    end

    def deletable?
      return access_denied if @item.is_parent || sr_invalid_status?
    end

    def validate_stage_request
      params[cname].permit(allowed_params)
      requested_item_validator = RequestedItemValidation.new(params[cname], nil, @item, nil, @action)
      render_errors(requested_item_validator.errors, requested_item_validator.error_options) unless requested_item_validator.valid?
    end

    def validate_checklist_for_stage_update
      return unless Catalog::RequestedItem.checklist_freezable_stage?(params[cname][:stage].to_i, loaned: @item.loaned?)
      return if @item.checklist_completed?

      render_errors({ stage: :checklist_mandatory_items_incomplete })
    end

    def validate_params
      valid_params = allowed_params
      input_params = params[cname].clone
      input_params.delete(:custom_fields)
      (input_params || {}).permit(valid_params)
      @requested_item_validator = RequestedItemValidation.new(params[cname], valid_params, @item, @catalog_item, @action, service_request: @service_request)
      @is_valid = @requested_item_validator.valid? # To compute field_param_name
      @field_param_name = @requested_item_validator.field_param_name[@catalog_item.display_id]
    end

    def validate_sr_with_br_exclusion
      return if @is_valid
      field_exclusions = Current.private_api? ? service_request_field_unmandate_list : {}
      jwt_token ||= params.delete('br_validation_excludes')
      field_exclusions = br_exclusion_list(jwt_token, field_exclusions)
      @requested_item_validator.item_field_name_error.each do |item_id, errors|
        errors.each do |error|
          @requested_item_validator.errors.delete(error[:error_key], :custom_validation) if custom_validation_error_overridden_by_business_rules?(jwt_token, error, item_id)
          next unless %w(missing_field blank).include?(error[:error_value].to_s) && field_exclusions.key?(item_id) && field_exclusions[item_id].include?(error[:field_name])
          @requested_item_validator.errors.delete(error[:error_key])
        end
      end
      render_errors(@requested_item_validator.errors, @requested_item_validator.error_options) if @requested_item_validator.errors.any?
    end

    def br_exclusion_list(jwt_token, field_exclusions, fields = true)
      @_br_excluded_fields, @_br_excluded_items = merge_sr_br_exc_from_form(jwt_token, field_exclusions)
      Rails.logger.info("BR validation exclusions #{@_br_excluded_fields} #{@_br_excluded_items}")
      fields ? @_br_excluded_fields : @_br_excluded_items
    end

    def allowed_params
      if @action.eql?(:update_stage)
        update_stage_params
      elsif @action.eql?(:create)
        @is_item_loaned ||= @catalog_item.loaned?
        create_update_params([:item_id])
      elsif @action.eql?(:update)
        @is_item_loaned ||= @item.loaned?
        @catalog_item ||= @item.item
        private_api? ? create_update_params : (create_update_params | update_stage_params)
      end
    end

    def update_stage_params
      cancel_stage_request?(params[cname][:stage]) ? ALLOWED_CANCEL_STAGE_PARAMS : ALLOWED_STAGE_PARAMS
    end

  def create_update_params(req_params = [])
    req_params << "ApiRequestedItemsHelper::ALLOWED_#{@action.to_s.upcase}_LOANED_ITEM_PARAMS".constantize if @is_item_loaned
    req_params << 'quantity' if @catalog_item.is_quantity_visible?
    req_params << ATTACHMENT_PARAMS if @catalog_item.attachment_visibility
    req_params << CUSTOM_FIELDS_PARAM
    req_params << BR_TOKEN_PARAM
    req_params.flatten
  end

    def build_object
      values = params[cname]
      values[:selected] = true
      values[:item_id] = @catalog_item.id
      catalog_requested_item = @service_request.build_requested_catalog_items(@catalog_item, values, @service_request.requested_catalog_items.size.zero?)
      @item = catalog_requested_item
    end

    def process_params
      params[cname][:quantity] = @item&.quantity || 1 unless @catalog_item.is_quantity_visible?
      return unless (@item || @catalog_item).loaned?
      params[cname][:from_date] = Time.zone.parse(params[cname][:from_date]) if params[cname][:from_date]
      params[cname][:to_date] = Time.zone.parse(params[cname][:to_date]) if params[cname][:to_date]
    end

    def process_request_params
      input_attributes = params[cname].delete(:custom_fields) || {}
      params[cname].delete('br_validation_excludes') # Not required inside cname params as requested item is built with these.
      requested_item_value_attributes = (@item ? @item.custom_fields_hash(strip_id: false, raw_lookup: true) : Hash.new)

      # Get custom field attachments metadata from validator for public API file uploads
      custom_field_attachments = @requested_item_validator&.custom_field_attachments || {}

      input_attributes.each do |k, v|
        sanitized_key = "#{k}_#{Account.current.id}"
        attachment_info = custom_field_attachments[sanitized_key]

        # Public API: Convert uploaded files to IDs
        v = build_custom_field_attachments(v) if attachment_info&.dig(:is_uploaded_file)
        requested_item_value_attributes[@field_param_name[k]] = v
      end
      ParamsHelper.convert_values_to_ids(@catalog_item, requested_item_value_attributes)

      # Compute formula field values and merge into attributes
      adapter = FormService::Formula::Adapters::CatalogItemAdapter.new(@catalog_item)
      handler = FormService::Formula::FieldHandler.call(adapter: adapter, attributes: requested_item_value_attributes)
      if handler&.retry_formula_sync_after_commit?
        params[cname][:retry_formula_sync_after_commit] = true
        params[cname][:formula_sync_retry_after_seconds] = handler.retry_after_seconds
      end

      params[cname][:requested_item_value_attributes] = permit_hash(requested_item_value_attributes)
      validate_lookup_field_params(@catalog_item, params[cname])
    end

    def update_params
      params[cname].except(*ATTACHMENT_PARAMS)
    end

    def attachment_from_params
      @_attachment_params ||= OpenStruct.new(attachments: { @catalog_item.display_id => params[cname][:attachments] },
                                  cloud_attachments: { @catalog_item.display_id => params[cname][:cloud_attachments] })
    end

    def attachment_ids?
      private_api? # incase of private APIs attachment will be in Ids
    end

    def process_loaned_item
      @service_request.set_lsr_details(@item.from_date)
      @service_request.cmdb_requests.destroy_all   # Converted from INC to SR
    end

    def load_hidden_fields
      @service_request.reload unless show?
      init_business_rules_hidden_fields(@service_request, :agent)
      format_field_names(@hidden_req_item_fields) if @hidden_req_item_fields.present?
    end

  def business_rule_executor
    @executor ||= sr_br_executor(@service_request, :agent)
  end

    def format_field_names(hidden_fields_hash)
      hidden_fields_hash.each do |sr_id, field_array|
        item_id = @service_request.requested_catalog_items.find_by(id: sr_id)&.item_id
        next if item_id.blank?
        set_sr_item_fields(item_id)
        field_array = rename_field_name(field_array, '', :service_request, item_id)
        field_array = field_array.map do |field_name|
          field_name = field_name.split('_')[1..].join('_') if field_name.starts_with?('cf_') && field_name.split('_').present?
          field_name
        end
        hidden_fields_hash[sr_id] = field_array
      end
      hidden_fields_hash
    end

    def valid_content_type?
      return true if super
      allowed_content_types = Catalog::ApiItemConstants::ALLOWED_CONTENT_TYPE_FOR_ACTION[action_name.to_sym]
      allowed_content_types.include?(request.content_mime_type.ref)
    end

    def self.wrap_params
      Catalog::ApiItemConstants::WRAP_PARAMS
    end

    wrap_parameters(*wrap_params)
end
