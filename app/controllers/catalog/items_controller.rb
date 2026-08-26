class Catalog::ItemsController < Admin::AdminController

  include CurrencyMethods
  include Catalog::ItemApiMethods
  include Catalog::LoanedAssetHelper
  include Catalog::FormservMethods
  include Helpdesk::ReorderUtility
  include LookupFields::FieldConstructionMethods
  include Catalog::AdminWorkspaceUtils
  include AccountAdditionalSettings::AdditionalSettings
  include CatalogFieldLimitsHelper
  include Helpdesk::CatalogUtility
  include Itil::PlaceHoldersHelper
  include Catalog::CategoryConfigHelper
  include Catalog::CustomFieldHelper

  alias_method :reorder_additional_items, :reorder
  before_action { |c| c.requires_feature :service_catalog }
  before_action :log_all_params, only: [:create, :update]
  before_action :validate_and_load_requester, only: [:index, :show], if: :api_call?
  before_action :load_item, only: [:edit, :update, :destroy, :clone, :show,
    :reorder_additional_items, :catalog_item_fields]
  before_action :get_catalog_item_field_count_by_type, only: [:new, :edit, :clone, :create, :update]
  before_action :validate_item_version, only: :update
  before_action :validate_catalog_category, only: [:update, :bulk_update, :create]
  before_action :verify_item_permission, only: [:show], if: :api_call?
  before_action_for_account :preset_applicable_to_workspace_id, only: [:index], mode: :msp
  before_action :load_categories, only: [:index, :view_categories], unless: :api_call?
  before_action :load_category, only: [:fetch_catalog_items, :fetch_paginated_items]
  before_action :load_all_items, only: [:index]
  before_action :search_or_load_all_items, only: [:fetch_catalog_items, :fetch_paginated_items]
  before_action :select_currency, only: [:new, :edit, :update, :create, :clone]
  before_action :load_product_and_asset_type, only: [:new, :edit, :clone]
  before_action :load_loaner_item, :load_locations, only: [:locations]
  before_action :load_form_fields, only: [:update, :destroy]  # will be done while loading item - next deployment
  before_action :load_fields, only: [:new, :edit, :clone]
  before_action :load_json_data, only: [:create, :update]
  before_action :verify_delete_field_permission, only: [:update]
  before_action :parse_params, only: [:update, :create]
  before_action :sanitize_params, only: [:create, :update]
  before_action :validate_fields, only: [:create, :update]
  before_action :validate_custom_validation_limit, only: [:create, :update], if: -> { Account.current.service_catalog_custom_validation? }
  before_action :validate_additional_items, only: [:create, :update]
  before_action :validate_esign_emails, only: [:create, :update]
  before_action :validate_softwares, only: [:create]
  before_action :validate_cost_and_delivery, :validate_template_id, only: [:create, :update]
  before_action :validate_preview_language, :set_preview_context, only: [:index, :fetch_catalog_items], if: :preview_mode?
  before_action :validate_user_fields_placeholders, only: [:create, :update], if: -> { !Account.current.old_sandbox? && !User.current.privilege?(:manage_restricted_field_group_placeholders) }
  before_action :validate_applicable_placeholders, only: [:create, :update]
  before_action :validate_doc_template_field_types, only: [:create, :update], if: -> { Account.current.esm_doc_list_view? }
  before_action_for_account :load_applicable_clients_data, only: [:new, :edit, :clone], mode: :msp

  def mod
    :service_catalog
  end

  def new
    @item = scoper.new(category_id: params[:category_id])
  end

  def show
    # :nocov:
    if @requester
      Rails.logger.info "Dead Code validaiton check -  Catalog::ItemsController#show api requester email not passed in the params"
      options = {requester: true, user: @requester}
    end
    # :nocov:
    render json: @item.as_json(options || {}, true)
  end

  def index
    cookies['si_applicable_to_workspace_id'] = { value: params[:applicable_to_workspace_id], http_only: true } unless RequestStore[:skip_setting_cookie]
    set_selected_workspace(params[:applicable_to_workspace_id].to_i)
    respond_to do |format|
      format.html {}
      format.json do
        render :json => @all_items.to_json
      end
    end
  end

  def clone
    @item.name = "Copy of #{@item.name}"
  end

  def create
    if params[:catalog_item][:icon_attributes]
      params[:catalog_item][:icon_attributes].extract!('id', '_destroy')
      params[:catalog_item].extract!(:icon_attributes) if params[:catalog_item][:icon_attributes].blank?
    end
    @item = scoper.new(catalog_item_params)
    if !params[:parent_ID].blank?
      @parent = scoper.find_by_param(params[:parent_ID])
      update_icon_attribute if params[:remove_icon].eql?('0') && !@item.icon && @parent.icon
    end
    if validate_lookup_field_creation(params[:catalog_item]) && @item.save
      if Account.current.esm_agent_checklist?
        checklist_errors = save_checklist_template_mappings(@item)
        flash[:warning] = t('audit_log.checklist_template.description.linking_error') if checklist_errors.present?
      end
      if params[:parent_ID] && !params["clone_page"]
        save_item(@item, :create, resource_locator(:catalog_item, :edit, id: @item.display_id), params["action"])
      else
        handle_auto_save_item(:create, resource_locator(:catalog_item, :edit, id: @item.display_id), resource_locator(:catalog_items, :index))
      end
    else
      action = params["clone_page"] ? :clone : (params[:parent_ID] ? :edit : :new)
      failed_flash_message(action, @item.errors.full_messages[0], @parent ? @parent.display_id : nil )
    end
  end

  def validate_catalog_item_name
    name_check = current_workspace.catalog_items.active.exists?(name: params['catalog_item_name'], category_id: params['category_id'])
    render json: name_check.to_json
  end

  def update
    fields_before_update = active_fields_json
    if validate_lookup_field_creation(params[:catalog_item], @item) && @item.update(catalog_item_params)
      if Account.current.esm_agent_checklist?
        checklist_errors = save_checklist_template_mappings(@item)
        flash[:warning] = t('audit_log.checklist_template.description.linking_error') if checklist_errors.present?
      end
      handle_auto_save_item(:edit, resource_locator(:catalog_item, :edit, id: @item.display_id), resource_locator(:catalog_items, :index))
      fields_after_update = active_fields_json
      SidekiqWorker.enqueue(Sandbox::FormservMappingWorker, {
        model_name: 'Catalog::ItemFormField',
        query_model: 'Catalog::Item',
        query_hsh: { id: @item.id },
        fields_before_update: fields_before_update,
        fields_after_update: fields_after_update
      }) if Account.current.is_sandbox?
    else
      failed_flash_message(:edit, @item.errors.full_messages[0])
    end
  end

  def destroy
    err_str = ""
    if @item.is_requested? ? @item.update(deleted: true, api_name: nil) : (@item.catalog_item_fields.map(&:mark_for_destruction) and @item.destroy)
      success_flash_message(resource_locator(:catalog_items, :index), params["action"])
    else
      failed_flash_message(:edit, @item.errors.full_messages[0])
    end
  end

  #  mapping products for hardware and software category
  # :nocov:
  def fetch_products
    Rails.logger.info "Dead Code validation check - Catalog::ItemsController#fetch_products"
    result_array = {}
    category = current_account.catalog_categories.find_by(id: params[:selected_category])
    if category && (category.is_hardware? || category.is_software?)
      ci_type_id = current_account.ci_types.find_by(ref_id: category.ci_type_ref_id)
      products = current_account.itil_products.select("id, name").where(["category_id = ? ", "#{ci_type_id[:id]}"]) if ci_type_id
       result_array = {:results => products.map {|i| {:id => i.id, :text => (i.name.to_s.html_safe)} }}
       result_array[:results].unshift({:id=>0,:text=>"..."})
    end
      respond_to do |format|
        format.json {render :json => result_array.to_json}
      end
  end
  # :nocov:

  def fetch_asset_types
    asset_types= (params[:item_type].to_i == Catalog::ItemConstants::ITEM_TYPE[:loaner]) ? current_account.ci_types.hardware.visible_subtree : Cmdb::CiType.service_item_ci_types
    result_array = {:results => asset_types.map {|i| {:id => i.id, :text => (i.label.to_s.html_safe)} }}
    result_array[:results].unshift({:id=>0,:text=>"..."})
    render :json => result_array
  end

  def fetch_product_types
    ci_type = params[:ci_type]
    products = get_products(ci_type.present? ? ci_type : (params[:item_type].to_i == Catalog::ItemConstants::ITEM_TYPE[:loaner] ? current_account.ci_types.hardware.visible_subtree_ids : nil) )
    result_array = {:results => products.map {|i| {:id => i.id, :text => (i.name.to_s.html_safe), :ci_type => i.ci_type_id} }}
    result_array[:results].unshift({:id=>0,:text=>"...", :ci_type => nil})
    render :json => result_array
  end

  def fetch_catalog_items
    # Set applicable to workspace id in cookie to automatically set the selected workspace in the list page during navigation.
    cookies['si_applicable_to_workspace_id'] = { value: params[:applicable_to_workspace_id], http_only: true } if params[:applicable_to_workspace_id].present?
    # items listed for elastic search
    respond_to do |format|
      format.html { render partial: 'list_items', locals: {container: "#paginate-items", source: (params[:search_term] ? 'es' : 'main'), workspaces: { }, inPreviewMode: preview_mode?, selectedLangForPreview: params[:language]} }
      format.json { render json: {items: @all_items} }
    end
  end

  def fetch_paginated_items
    render :partial => 'item', :collection => @all_items
  end

  def search_additionals
    search_args = {
      item_id: params[:item_id],
      is_additional: true,
      only_published: true,
      item_type: Catalog::ItemConstants::ITEM_TYPE[:permanent]
    }

    if WorkspaceStrategies::Helpers::ServiceCatalog.fetch('access_to_workspace?')
      search_args[:workspace_id] = (accessible_edit_service_catalog_workspace_ids(false).join(',').presence || 0)
    else
      search_args[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    end

    items = Catalog::Item.search_item(current_account, nil, params[:search_term], search_args)
    results = {results: items.map { |item| {id: item.id, name: item.name} }}
    respond_to do |format|
        format.json { render json: results.to_json }
    end
  end

  def locations
    render :json => @locations || []
  end

  def catalog_item_fields
    res_fields = if params[:data_source]
                   @item.all_agent_fields(true, params[:data_source], params[:bo_id])
                 elsif @item
                   @item.all_agent_fields(true)
                 else
                   # :nocov:
                   Rails.logger.info("Dead Code validation check - Catalog::ItemsController#catalog_item_fields called for a non-existent item.")
                   []
      # :nocov:
    end
    render json: {fields: res_fields}
  end

  def bulk_delete
    Catalog::ItemsBulkDeleteService.new(items: items).soft_delete_and_enqueue_bg
    flash[:notice] = t('catalog.category.item.bulk_delete', count: items.length)
    head :no_content
  end

  def bulk_update
    bulk_update_service =
      Catalog::ItemsBulkUpdateService.new(params: params, items: items)
    if bulk_update_service.perform
      if params[:catalog_item][:applicable_to_workspace_ids].present?
        if params[:applicable_action_type].eql?('add')
          flash[:notice] = t('catalog.category.item.bulk_update.clients_added', count: items.length)
        else
          flash[:notice] = t('catalog.category.item.bulk_update.clients_removed', count: items.length)
        end
      else
        flash[:notice] = t('catalog.category.item.bulk_update', count: items.length)
      end
      head :no_content
    else
      flash[:warning] = t('catalog.category.item.bulk_update.failed', count: bulk_update_service.errors.length)
      render json: bulk_update_service.errors, status: :unprocessable_entity
    end
  end

  def view_categories
    respond_to do |format|
      format.html { render(partial: '/catalog/shared/view_categories') }
    end
  end

  private

  def form_update?
    params[:action] == 'update'
  end

  def log_all_params
    Rails.logger.info("All params from Catalog Items controller #{action_name}: #{params['catalog_item']}")
    key = Redis::RedisKeys.key(:catalog_items_controller_params, action_name)
    BaseRedis.sadd(key, params[:catalog_item]&.keys)
  end

  def items
    @_items ||= current_workspace.catalog_items.where(id: params[:ids])
  end

  def update_icon_attribute
    @item.icon_attributes = { content: @parent.icon.content, account_id: current_account.id }
  end

  def save_item(item, action, path, message)
    # add column field mapping for lookup fields in DB
    modify_look_up_field_mapping(@item, LOOKUP_FIELD_SUPPORTED_MODULES[:service_catalog])
    #convert params to their format to create in DB
    SidekiqWorker.enqueue(CatalogItemFormserv, {item_id: @item.id, to_db: true})
    success_flash_message(path, message)
  end

  def save_checklist_template_mappings(catalog_item)
    return unless catalog_item.persisted?

    workspace_id = current_workspace.display_id

    # Extract checklist_template_mappings from params
    checklist_template_mappings = extract_checklist_template_mappings(catalog_item)
    return if checklist_template_mappings.blank?

    # Use TaskManagement::Service wrapper to make the API call
    # The service handles response transformation and error handling
    begin
      result = TaskManagement::Service.call(
        action: :checklist_template_mappings,
        workspace_id: workspace_id,
        checklist_template_mappings: checklist_template_mappings
      )
      if result.success?
        Rails.logger.info("Successfully called task-service checklist-template-mappings API for catalog item #{catalog_item.display_id}")
      else
        Rails.logger.warn("Task-service checklist-template-mappings API failed for catalog item #{catalog_item.display_id}: #{result.error_message}")
        # Return errors so caller can surface them to the client
        return result.data&.dig('errors').presence
      end
    rescue ArgumentError => e
      Rails.logger.warn("Task-service checklist-template-mappings validation failed for catalog item #{catalog_item.display_id}: #{e.message}")
      return [{ 'message' => e.message }]
    rescue => e
      Rails.logger.error("Error calling task-service checklist-template-mappings API: #{e.message}")
      return [{ 'message' => e.message }]
    end

    nil
  end

  private

  def extract_checklist_template_mappings(catalog_item)
    template_mappings = params.dig(:catalog_item, :checklist_template_mappings)
    return if template_mappings.blank?
    mappings = JSON.parse(template_mappings) || []

    normalized = mappings.map do |mapping|
      mapping[:checklistable_type] ||= 'catalog_item'
      mapping[:checklistable_id] ||= catalog_item.id
      mapping.symbolize_keys
    end

    normalized
  end

  def search_or_load_all_items
    search_args = {visibility: params[:item_visibility]}
    if WorkspaceStrategies::Helpers::ServiceCatalog.fetch('workspace_id_from_param?')
      search_args[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      search_args[:applicable_to_workspace_id] = construct_applicable_to_workspace_id(params[:applicable_to_workspace_id]) if params[:applicable_to_workspace_id].present? && params[:applicable_to_workspace_id].to_i != Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      params[:aurora_search] = true
    else
      search_args[:workspace_id] = current_workspace.display_id
    end
    search_args[:item_type] = params[:item_type] if params[:item_type].present?
    if params[:search_term]
      @all_items = Catalog::Item.search_item(
        current_account,
        @category,
        params[:search_term],
        search_args,
        params[:page],
        30,
        params[:aurora_search]
      )
    # listing all items based on selected category
    else
      load_all_items
    end
  end

  def load_all_items
    options = {}
    options.merge!(visibility: params[:item_visibility]) if params[:item_visibility].present?
    options.merge!(item_type: params[:item_type]) if params[:item_type].present?
    @all_items = @requester ? visible_items : visible_items.where(options).includes(:category)
    @all_items = @all_items.accessible_to_client(construct_applicable_to_workspace_id(params[:applicable_to_workspace_id])) if params[:applicable_to_workspace_id].present? && params[:applicable_to_workspace_id].to_i != Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    @all_items = @all_items.order(:name).paginate(page: params[:page], per_page: 30)
  end

  # This method is responsible for pre-setting the applicable to workspace id for the catalog items
  #   based on cookie value of applicable_to_workspace_id
  #   it will preset only if the cookie value is present and applicable_to_workspace_id is not present in the params
  # it will delete the cookie
  #   if invalid/deactivated workspace id is present in the cookie
  #   and set applicable_to_workspace_id to global workspace id
  # it will set skip_setting_cookie in RequestStore if presetting from cookie
  def preset_applicable_to_workspace_id
    return if params[:applicable_to_workspace_id].present?
    cookie_value = cookies['si_applicable_to_workspace_id'].to_i
    if cookie_value.zero? || !(cookie_value.eql?(-1) || Account.current.workspaces_from_cache_by_display_ids.key?(cookie_value))
      params[:applicable_to_workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    else
      params[:applicable_to_workspace_id] = cookie_value
      RequestStore[:skip_setting_cookie] = true
    end
  end

  def set_selected_workspace(workspace_id)
    return if workspace_id.zero?
    @selected_workspace = { id: workspace_id, name: get_workspace_name(workspace_id) }
  end

  def get_workspace_name(workspace_id)
    case workspace_id
    when Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      I18n.t('catalog.category.all_clients')
    when -1
      I18n.t('catalog.category.none')
    else
      Account.current.workspaces_from_cache_by_display_ids[workspace_id].name
    end
  end

  def success_flash_message(path, message)
    redir_path = params['intermediate_save'] ? resource_locator(:catalog_item, :edit, id: @item.display_id, intermediate_save: params['intermediate_save']) : resource_locator(:catalog_item, :edit, id: @item.display_id, preview: true)
    respond_to do |format|
        format.html do
          if params[:preview] || params['intermediate_save']
            redirect_to redir_path
          else
            redirect_to path, notice: "#{t("catalog.category.item.#{message}", name: CGI.unescapeHTML(@item.name.strip))}", name: @item.name, flash: {preview: params["preview"]}
          end
        end
        format.js { redirect_to redir_path }
    end
  end

  def failed_flash_message(action, err_str, item_id = nil)
    load_fields
    err_str = I18n.t('company_field.form_error')
    form_error = @item.errors.messages
    Rails.logger.error "Error from Formserv: #{form_error}"
    if form_error[:name].present?
      err_str = I18n.t('automations.duplicate_title')
    elsif form_error[:base].present?
      err_str = form_error[:base].join(',')
    elsif form_error[:version_mimsatch].present?
      err_str = I18n.t('catalog.category.item.version_mismatch')
    elsif form_error[:invalid_category].present?
      err_str = I18n.t('catalog.category.item.invalid_category')
    elsif form_error[:rte_field_unarchive_blocked].present?
      err_str = I18n.t('catalog.category.item.rte_field_unarchive_blocked')
    elsif form_error[:invalid_field_type].present?
      err_str = I18n.t('catalog.category.item.invalid_field_type')
    elsif form_error[:invalid_max_attachment_limit].present?
      err_str = I18n.t('catalog.category.item.invalid_max_attachment_limit')
    elsif form_error[:modified_archived_field].present?
      err_str = I18n.t('catalog.category.item.modified_archived_field')
    elsif form_error[:custom_validation_not_supported].present?
      err_str = form_error[:custom_validation_not_supported].first
    elsif form_error[:validation_error_message_length_exceeded].present?
      err_str = form_error[:validation_error_message_length_exceeded].first
    elsif form_error[:'icon.base'].present?
      err_str = I18n.t('multifile_attachments.invalid_attachment_extension')
    elsif found_key = Catalog::ItemConstants::DIRECT_VALUE_ERROR_KEYS.find { |key| form_error[key].present? }
      err_str = form_error[found_key].first
    elsif found_key = %i[validation_constraint_references_fields validation_constraint_references_fields_with_count custom_validation_invalid_placeholders].find { |key| form_error[key].present? }
      err_str = form_error[found_key].first
    elsif form_error[:fields].present?
      error_messages = form_error[:fields].first.is_a?(String) ? JSON.parse(form_error[:fields].first) : [form_error[:fields].first]
      error_messages.each do |error_message|
        if error_message.to_s =~ /'name'.*already exists/
          error_message = error_message.key?(:developerMessage) ? error_message : JSON.parse(error_message['errors'].first).symbolize_keys
          field_name = error_message[:developerMessage].split(/'/)[-2]
          error_field = @item.fields.detect { |field| field.id.blank? && field.name == field_name }
          error_field ||= @item.fields.map(&:fields).flatten.detect { |field| field.parent_id.blank? && field.name == field_name }
          field_name = (error_field.content_field? ? error_field.field_options['content_name'] : error_field.try(:label)) if error_field
          err_str = I18n.t('catalog.category.item.custom_fields.name_taken', field_name: field_name)
        elsif error_message.to_s.include?("Max custom fields reached".freeze)
          field_key = error_message['fields'].present? ? error_message['fields'].first.keys.first : error_message.keys.first
          err_str = I18n.t('catalog.category.item.custom_fields.max_limit_reached', field_name: field_key.to_s.sub('cf_', ''))
        elsif error_message.to_s.include?("content_desc_limit")
          field_value = error_message.values.first.first
          err_str = I18n.t('catalog.category.item.custom_fields.desc_content_limit', field_name: field_value)
        elsif error_message.to_s.include?('exceeded_choice_length')
          fld_name = error_message.keys.first
          err_str = "#{fld_name} : #{I18n.t('catalog.category.item.custom_fields.dropdown_choice_length_exceeded', length: Catalog::ItemFormField::DROPDOWN_CHOICE_LIMIT)}"
        end
      end
    end
    #@form_field_json = Catalog::CustomFields.group_fields(@item) #Need to be removed--discuss with abhi
      flash[:warning] = err_str.html_safe
      respond_to do |format|
        if !params["clone_page"] && (params[:parent_ID]) && item_id
          format.html { redirect_to resource_locator(:catalog_item, action, id: item_id) }
        else
          load_product_and_asset_type
          load_applicable_clients_data
          format.html { render action: action }
        end
        format.js do
          redirect_to resource_locator(:catalog_item, :edit, id: @item.display_id || item_id)
        end
      end
  end

  # :nocov:
  def error_message(invalid_fields, err_str = "")
    Rails.logger.info "Dead Code validation check -  Catalog::ItemsController error message method"
    invalid_fields.each do |tf|
      tf.errors.each do |attr,msg|
        err_str << " #{tf.label} : #{msg} <br />"  unless (err_str.include? "#{tf.label} : #{msg}")
      end
    end
    err_str
  end
  # :nocov:

  def load_categories
    @sort_order = get_catalog_category_sort_order(current_account)
    @new_categories_count = new_categories_count
    @categories = category_eval_scoper.select("id, name, global_position, workspace_id")
    return unless Account.current.itsm_category_hierarchy?
    @hierarchy_max_level = catalog_hierarchy_max_level
    @category_update_in_progress = ServiceObjects::Catalog::CategoryMoveInProgressChecker.new.call
    @category_portal_customization_enabled = !!Account.current.portal_category_customization_enabled?
    @support_portal_v1 = !Account.current.support_v2?
  end

  def load_category
    @category = category_eval_scoper.select("id, name, description, workspace_id").find(params[:category_id]) if params[:category_id].present?
    @accessible_ws_array = [@category.workspace_id] if @category
  end

  # getting category model name
  def category_eval_scoper
    # for multi workspace sort local workspace service category by name A - Z
    order_by_name = Catalog::Category::CATEGORY_SORT_ORDER[:az] == @sort_order
    (current_account.multi_workspace_mode? || order_by_name) ? current_workspace.catalog_categories_ordered_by_name : current_workspace.global_catalog_categories.order(catalog_categories_order_sql)
  end

  def scoper
    current_workspace.catalog_items.active
  end

  def load_item
    @item = @requester ? scoper.visible.find_by_param(params[:id]) : scoper.find_by_param(params[:id])
  end

  def load_product_and_asset_type
    return unless current_account.ham_enabled?
    if @item and @item.loaned?
      @asset_types = current_account.ci_types.hardware.visible_subtree
      @products = get_products(@item.ci_type_id || @asset_types.map(&:id))
    else
      @asset_types = Cmdb::CiType.service_item_ci_types
      @products = get_products(@item ? @item.ci_type_id : @asset_types.map(&:id))
    end
  end

  def get_products(ci_type_ids = nil)
    conditions = "itil_products.status != ?"
    values = [Itil::Product::STATUS_KEYS_BY_TOKEN[:retired]]
    if ci_type_ids.present?
      conditions << " and itil_products.ci_type_id in (?)"
      values << ci_type_ids
    end
    current_account.itil_products.select("itil_products.name,itil_products.id,itil_products.ci_type_id")
      .where(values.unshift(conditions))
  end

  def load_form_fields
    @item.include_fields
  end

  def parse_params
    @modified_field_ids = []
    form_params = @catalog_item_json_data
    form_params = form_params.delete_if { |field| field["id".freeze].nil? && field["deleted".freeze] == true }
    form_params.each do |field|
      parse_fields(field)
      parse_dep_fields(field) if field["field_options"]["dependent"] == "true".freeze
      if field["fields"].present? && (field["field_options"]["isSection"] == "true".freeze || field['field_options']['dependent'].nil?)
        field["fields"].delete_if { |field| field["parent_id".freeze].nil? && field["deleted".freeze] == true }
        field["fields"].each do |fld|
          parse_fields(fld, field)
          fld["name"] = fld["column_name"] = nil if fld["parent_id"].nil?
          parse_dep_fields(fld) if fld["field_options"]["dependent"] == "true".freeze
        end
      end
    end
    @item&.modified_fields = @modified_field_ids
    outdate_translation_key = params[:catalog_item].delete(:outdate_translation).to_s.to_bool
    @item&.custom_fields_modified = outdate_translation_key
    params[:catalog_item][:fields] = form_params
  end

  def parse_dep_fields(field)
    level_2_field = field["fields"].first
    parse_fields(level_2_field, nil, true)
    parse_fields(level_2_field["fields"][0], nil, true) if level_2_field["fields"][0]
    populate_choice_ids(field)
  end

  def populate_choice_ids(field)
    level3_uid_hash = {}
    level_2_field = field["fields"].first
    level3_uid_hash = populate_dep_choice_ids(level_2_field["fields"][0]["choices"]) if level_2_field["fields"][0]
    level2_uid_hash = populate_dep_choice_ids(level_2_field["choices"], level3_uid_hash)
    populate_dep_choice_ids(field["choices"], level2_uid_hash)
  end

  def populate_dep_choice_ids(choices, nested_uid_hash = {})
    choices.each_with_object({}) do |choice_hash, uid_hash|
      set_dep_ids(choice_hash, nested_uid_hash) if choice_hash["dependent_ids"].present?
      next if choice_hash['dataTempId'].nil?
      uid_hash[choice_hash["dataTempId"]] = choice_hash["id"] = SecureRandom.uuid
    end
  end

  def set_dep_ids(choice_hash, uid_hash)
    choice_hash["dependent_ids"]["choice"] = choice_hash["dependent_ids"]["choice"].map { |dep| uid_hash.key?(dep) ? uid_hash[dep] : dep }
  end

  def parse_fields(field, parent_field = nil, nested_level_field = false)
    @modified_field_ids << modified_field_hash(field) if field.delete('modified')
    field["name"] = nil if field["id"].nil?
    # Reset ID, parent_id to nil for cloned fields / save as action
    if params[:parent_ID].present?
      field["column_name"] = nil
      Catalog::CleanupClonedItemParams.new(field: field, parent_field: parent_field, nested_level_field: nested_level_field).perform
    end
    # TODO: XSS handling should be removed for custom fields and stick to Rails basics
    if content_field?(field)
       field['label'] = field['label'].html_safe if field['label'].present?
       field['field_options']['content_name'] = RailsFullSanitizer.sanitize field['field_options']['content_name']
    else
      sanitize_label_placeholder(field)
    end
    sanitize_attachment_types(field) if attachment_field?(field)
    field['label'] = CGI.escape_html(Helpdesk::HtmlSanitizer.clean(CGI.unescape_html(field['label']))).strip if content_field?(field) && field['label'].present?
    field["nodegroup_skip"] = field["field_options"]["visible_in_portal"].blank? ? false : !field["field_options"]["visible_in_portal"].to_bool

    decorate_lookup_field(field)
  end

  def modified_field_hash(field)
    field_hash = {
      id: field['id'],
      name: field['name'],
      type: field['type'],
      label: content_field?(field) ? [field.dig('field_options', 'content_name')] : [field['label']]
    }
    new_archived = field.dig('field_options', 'archived')
    unless new_archived.nil?
      old_archived = @item&.flat_fields&.find { |f| f.id.to_s == field['id'].to_s }&.field_options&.dig('archived')
      field_hash[:archived] = new_archived if (old_archived.to_s == 'true') != (new_archived.to_s == 'true')
    end
    field_hash
  end

  def content_field?(field)
    field['type'] == Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text]
  end

  def sanitize_label_placeholder(field)
    %w[label placeholder].each do |attribute|
      field[attribute] = RailsFullSanitizer.sanitize field[attribute]
    end
    sanitize_help_text(field)
  end

  def validate_cost_and_delivery
    catalog_item_validator = Catalog::ItemsValidation.new(params[:catalog_item])
    return if catalog_item_validator.valid?
    field_names_mapping = {cost: 'cost', delivery_time: 'estimated_delivery'}
    invalid_fields = catalog_item_validator.errors.attribute_names.each_with_object([]) do |key, arr|
      arr.push(I18n.t("catalog.category.item.#{field_names_mapping[key]}"))
    end
    flash[:warning] = "#{I18n.t('validation.invalid_value')} - #{invalid_fields.join(', ')}"
    redir_path = resource_locator(:catalog_item, renderer_action, id: @item&.display_id)
      respond_to do |format|
        format.html { redirect_to redir_path }
      end
  end

  def accessible_edit_service_catalog_workspace_ids(active_workspaces = true)
      @accessible_edit_service_catalog_workspace_ids ||= User.current.user_workspaces_exclude_global(:edit_service_catalog, {only_active_workspaces: active_workspaces}).map(&:display_id)
  end

  def validate_template_id
      return if params[:catalog_item][:template_id].blank?
      return if accessible_edit_service_catalog_workspace_ids(false).include?(template_workspace_id) && current_workspace.display_id == template_workspace_id
      redir_path = resource_locator(:catalog_item, renderer_action, id: @item&.display_id)
      flash[:error] = I18n.t(:'flash.general.access_denied')
      respond_to do |format|
        format.html { redirect_to redir_path }
        format.js { redirect_to redir_path }
      end
  end

  def template_workspace_id
      @template_workspace_id ||= account.document_templates.active.find_by(id: params[:catalog_item][:template_id])&.workspace_id
  end

  def renderer_action
      @renderer_action ||= (params[:action] == 'update') ? 'edit' : 'new'
  end

  def reorder_scoper
    @item.item_mappings #for Additional Items Reorder
  end

  def reorder_redirect_url
    return resource_locator(:catalog_item, :edit, id: @item.display_id, preview: true) if params[:preview].eql?('true')
    resource_locator(:catalog_items, :index)
  end

  def handle_auto_save_item(action, edit_path, index_path)
    if params['intermediate_save']
      save_item(@item, action, edit_path, params['action'])
    else
      save_item(@item, action, index_path, params['action'])
    end
  end

  def sanitize_params
    params[:catalog_item][:delivery_time] = params[:catalog_item][:delivery_time].to_i if params[:catalog_item][:delivery_time].present? # to avoid decimal values in estimated delivery.
    params[:catalog_item][:requester_group_visibilities] = {} if params[:catalog_item][:group_visibility] == Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:all_requesters].to_s

    case params[:catalog_item][:agent_group_visibility]
    when WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:all_agents].to_s
      params[:catalog_item][:agent_group_visibilities] = {}
      params[:catalog_item][:agent_workspace_visibilities] = {}
    when WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level].to_s
      params[:catalog_item][:agent_workspace_visibilities] = {}
    when WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:workspace_level].to_s
      params[:catalog_item][:agent_group_visibilities] = {}
    end

    # Sanitize formula field expressions
    sanitize_formula_field_expressions(params[:catalog_item][:fields])
  end

  def validate_fields
    set_formula_reference_field_names
    set_custom_validation_field_references
    params[:catalog_item][:fields].each do |field|
      return if field_invalid?(field)
      if section_field?(field)
        field['fields'].each do |sec_field|
          return if field_invalid?(sec_field)
        end
      end
    end
  end

  def set_custom_validation_field_references
    return unless Account.current.service_catalog_custom_validation?
    @custom_validation_field_reference_hash ||= {}
    @custom_validation_counts = { non_derived: 0, derived: 0 }
    process_fields_for_custom_validation(params[:catalog_item][:fields])
  end

  def process_fields_for_custom_validation(fields)
    return unless fields.is_a?(Array)

    fields.each do |field|
      next if field['deleted'] == true

      if field_validation_enabled?(field)
        key = (field['derived'] == true) ? :derived : :non_derived
        @custom_validation_counts[key] += 1
        @custom_validation_field_reference_hash[field['label']] = extract_field_names_from_validation_constraint(field) unless field_being_archived?(field)
      end
      process_fields_for_custom_validation(field['fields']) if field['fields'].present? && field['fields'].is_a?(Array)
    end
  end

  def set_formula_reference_field_names
    return unless formula_or_attachment_field_supported?

    # Pre-compute referenced field names once for this request
    @formula_referenced_field_names = @item.present? ? compute_referenced_field_names_for_item(@item) : Set.new
  end

  def validate_custom_validation_limit
    return if @custom_validation_counts[:non_derived] <= Catalog::CustomValidationFieldValidator::MAX_CUSTOM_VALIDATION_FIELDS_LIMIT &&
            @custom_validation_counts[:derived] <= Catalog::CustomValidationFieldValidator::MAX_SHARED_FIELD_CUSTOM_VALIDATION_FIELDS_LIMIT

    handle_item_errors({
      type: :max_custom_validation_fields_limit_exceeded,
      params: { limit: Catalog::CustomValidationFieldValidator::MAX_CUSTOM_VALIDATION_FIELDS_LIMIT }
    })
  end

  def validate_catalog_category
    category_id = params.dig(:catalog_item, :category_id)
    return if category_id.blank? || category_eval_scoper.find_by(id: category_id.to_i)
    handle_item_errors(:invalid_category)
  end

  def handle_item_errors(error_info)
    # Handle both simple symbols and hash with interpolation params
    if error_info.is_a?(Hash)
      error_type = error_info[:type]
      params_hash = error_info[:params] || {}
      message = I18n.t("catalog.category.item.#{error_type}", **params_hash)
    else
      error_type = error_info
      message = I18n.t("catalog.category.item.#{error_type}")
    end

    if params[:action] == 'update'.freeze
      @item.errors.add(error_type, message)
      failed_flash_message(:edit, @item.errors.full_messages[0])
    else
      flash[:warning] = message
      redir_path = resource_locator(:catalog_items, :index)
      respond_to do |format|
        format.html { redirect_to redir_path }
        format.js { redirect_to redir_path }
      end
    end
  end

  def validate_softwares
    sw_id = params.dig(:catalog_item, :product_id)
    return if !params[:fullfill_type]&.eql?('1') || sw_id.blank?
    accessible_ws = current_user.user_workspaces_exclude_global(:view_ci).map(&:display_id)
    return if accessible_ws.include?(account.cmdb_applications.find(sw_id.to_i).workspace_id)
    flash[:warning] = I18n.t(:'flash.general.access_denied')
    redirect_to resource_locator(:catalog_item, :new)
  end

  def validate_additional_items
    params[:catalog_item][:short_description] = "#{params[:catalog_item][:short_description]} " if Account.current.v2_prod?
    return if params[:catalog_item][:item_mappings_attributes].nil?
    action =  params[:action].eql?('update') ? 'edit' : 'new'
    deleted_items_count = 0
    params[:catalog_item][:item_mappings_attributes].values.each { |item| deleted_items_count += 1 if item['_destroy']&.eql?('1') }
    return unless params[:catalog_item][:item_mappings_attributes].size - deleted_items_count > Catalog::ItemConstants.max_bundle_size
    flash[:error] = I18n.t('catalog.category.item.max_limit_reached')
    redir_path = resource_locator(:catalog_item, action, id: @item&.display_id || params[:parent_ID])
    respond_to do |format|
      format.html { redirect_to redir_path }
      format.js { redirect_to redir_path }
    end
  end

  def validate_item_version
    return if @item.version == params[:catalog_item][:version].to_i
    @item.errors.add(:version_mimsatch, I18n.t('catalog.category.item.version_mismatch'))
    failed_flash_message(:edit, @item.errors.full_messages[0])
  end

  # Helper method to filter out protected attributes (like attr_protected behavior)
  # Returns filtered parameters without modifying the original params object
  def catalog_item_params
    return {} if params[:catalog_item].blank?

    # Remove protected attributes that should not be mass-assigned
    protected_attributes = [:account_id, :version, :serialized_form, :service_form_id, :checklist_template_mappings]
    params[:catalog_item].except(*protected_attributes).permit!
  end

  def validate_esign_emails
    return if params.dig(:catalog_item, :signature_list).blank?

    action = (params[:action] == 'update') ? 'edit' : 'new'
    email_addresses = extract_email_addresses(params[:catalog_item][:signature_list])
    filtered_email_addresses = email_addresses.reject { |element| element.match?(/\A\{\{.*\}\}\z/) }
    invalid_emails = find_invalid_emails(filtered_email_addresses)
    duplicate_email = find_duplicate_emails(filtered_email_addresses)

    if invalid_emails.any?(&:present?)
      flash[:error] = I18n.t("js_translations.error_heading.esign_invalid_email")
    elsif duplicate_email.any?(&:present?)
      flash[:error] = I18n.t("activerecord.errors.messages.email_not_unique", emails: duplicate_email.join(', '))
    end
    return unless invalid_emails.any?(&:present?) || duplicate_email.any?(&:present?)

    redirect_to_path(action)
  end

  def extract_email_addresses(signature_list)
    # Handle both JSON string and array of parameters
    parsed_list = if signature_list.is_a?(String)
      JSON.parse(signature_list)
    elsif signature_list.is_a?(Array)
      signature_list
    else
      []
    end

    parsed_list.map { |signee_detail| signee_detail['signeeEmail'] }
  rescue JSON::ParserError
    []
  end

  def find_invalid_emails(email_addresses)
    email_addresses.select { |email| email !~ AccountConstants::EMAIL_VALIDATOR }
  end

  def find_duplicate_emails(email_addresses)
    email_addresses.group_by(&:itself).select { |_, emails| emails.size > 1 }.keys
  end

  def redirect_to_path(action)
    redir_path = resource_locator(:catalog_item, action, id: @item&.display_id || params[:parent_ID])
    respond_to do |format|
      format.html { redirect_to redir_path }
      format.js { redirect_to redir_path }
    end
  end

  def verify_delete_field_permission
    return unless find_deleted_fields(@catalog_item_json_data) && !privilege?(:delete_service_item_fields)
    flash[:error] = I18n.t('catalog.category.item.no_delete_field_priv')
    redirect_to resource_locator(:catalog_item, :edit, id: @item.display_id)
  end

  def find_deleted_fields(field_data)
    return true if field_data.is_a?(Hash) && (field_data['deleted'].eql?(true) || find_deleted_fields(field_data['fields']))
    field_data.each { |field| return true if find_deleted_fields(field) } if field_data.is_a?(Array)
    false
  end

  def load_json_data
    @catalog_item_json_data = JSON.parse(params.delete(:jsonData))
  end

  def item_scoper
    (@category || current_workspace).catalog_items.active
  end

  def active_fields_json
    JSON.parse(current_account.catalog_items.find(@item.id).active_fields.to_json)
  end

  def validate_user_fields_placeholders
    return if params[:catalog_item][:doc_template].blank?

    if params[:action] == 'update'
      placeholders = @item.get_all_placeholder_values_from_mapping
      existing_restricted_fields = []
      existing_restricted_fields = extract_restricted_field_group_placeholders(placeholders.to_json) if placeholders.present?
      action = :edit
      render_restricted_fields_error(action, 'js_translations.document_template.private_placeholder_usage_warning', existing_restricted_fields, @item.display_id) and return if existing_restricted_fields.present?
    else
      if params[:catalog_item][:icon_attributes]
        params[:catalog_item][:icon_attributes].extract!('id', '_destroy')
        params[:catalog_item].extract!(:icon_attributes) if params[:catalog_item][:icon_attributes].blank?
      end
      @item = scoper.new(catalog_item_params)
      action = :new
    end

    mapping = JSON.parse(params[:catalog_item][:doc_template].to_s).values
    placeholders = mapping.map(&:first)

    restricted_fields = extract_restricted_field_group_placeholders(placeholders.to_json)
    return if restricted_fields.blank?
    render_restricted_fields_error(action, 'js_translations.document_template.private_placeholder_error_info', restricted_fields, @item.display_id)
  end

  def validate_applicable_placeholders
    return if params[:catalog_item][:doc_template].blank?

    if params[:action] == 'update'
      diff_placeholders = get_placeholder_diff
      restricted_fields = extract_restricted_document_placeholders(diff_placeholders.to_json) if diff_placeholders.present?
      action = :edit
      return if restricted_fields.blank?
      render_restricted_fields_error(action, 'js_translations.document_template.restricted_placeholder_error', truncate_placeholders(restricted_fields), @item.display_id)
      return
    else
      @item = scoper.new(catalog_item_params)
      action = :new
    end

    mapping = JSON.parse(params[:catalog_item][:doc_template].to_s).values
    placeholders = mapping.map(&:first)
    restricted_fields = extract_restricted_document_placeholders(placeholders.to_json)
    return if restricted_fields.blank?
    render_restricted_fields_error(action, 'js_translations.document_template.restricted_placeholder_error', truncate_placeholders(restricted_fields), @item.display_id)
  end

  def get_placeholder_diff
    existing_placeholders = @item.get_all_placeholder_values_from_mapping
    mapping = JSON.parse(params[:catalog_item][:doc_template].to_s).values
    updated_placeholders = mapping.map(&:first)

    updated_placeholders.zip(existing_placeholders).select { |new_val, old_val| new_val != old_val }.map(&:first)
  end

  def truncate_placeholders(restricted_fields)
    (restricted_fields.length > 2) ? restricted_fields[0..1] + ['...'] : restricted_fields
  end

  def render_restricted_fields_error(action, key, restricted_fields, item_id)
    @item.errors.add(:restricted_fields_present, I18n.t(key,  field_placeholders: restricted_fields.join(', ') ))
    failed_flash_message(action, @item.errors.full_messages[0], item_id)
  end

  def validate_doc_template_field_types
    return if params[:catalog_item][:doc_template].blank?
    @item = scoper.new(params[:catalog_item]) if params[:action] == 'create' && @item.blank?
    return if @item.blank?

    doc_template_param = params[:catalog_item].dig(:doc_template)
    validator = Catalog::DocumentTemplateFieldTypesValidation.new(@item, doc_template_param: doc_template_param)
    return if validator.validate

    action = (params[:action] == 'update') ? :edit : :new
    failed_flash_message(action, validator.errors.first, @item.display_id)
  end

  def load_applicable_clients_data
    # Load client names for autocomplete initialization
    @selected_clients = []
    @applicable_action_type = 'none' # Default to "None"

    # above two instance variables are used in the view to render the applicable to clients dropdown
    # so returning here after setting the instance variables if @item is not present
    return unless @item && @item.id

    applicable_workspace_ids = @item.applicable_to_workspace_ids || []

    return if applicable_workspace_ids.blank?

    if applicable_workspace_ids.include?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      # All clients mode
      @applicable_action_type = 'all_clients'
    else
      # Specific clients mode - load client details only if there are specific clients
      @applicable_action_type = 'specific_clients'
      @selected_clients = applicable_workspace_ids.filter_map do |ws_display_id|
        workspace_obj = current_account.workspaces_from_cache_by_display_ids[ws_display_id]
        {
          id: ws_display_id,
          name: workspace_obj.name,
          state: workspace_obj.state_name
        }
      end
    end
  end

  def get_catalog_item_field_count_by_type
    @field_types_count = calculate_catalog_item_field_limits(@item)
  end
end
