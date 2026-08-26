# frozen_string_literal: true
module Itil::ApiControllerMethods

  include ClosureRulesErrorsHelper
  include ChangeLifecycleErrorsHelper
  include Itil::EmberControllerMethods
  include Itil::ApiBulkActionsHelper
  include Itil::ApiSearchMethods
  include ::Search::ListErrorMethods

  def load_parent_meta
    @parent_class = params[:type].capitalize
    @parent_root = @parent_class.downcase
    @index_root = @parent_root.pluralize
    @parent_association = Itil::ApiItilConstants::PARENT_MAPPING[params[:type]]
  end

  def build_object
    params[cname][:owner_id] = params[cname][:agent_id] if params[cname][:agent_id]
    # when non-alpha content passed in subject, sanitize subject would fail, thus adding string handling here to avoid 5xx.
    params[cname][:subject] = params[cname][:subject].to_s if params[cname][:subject]
    objects_except = Itil::ApiItilConstants.const_get("#{params[:type]}_BUILD_OBJECT_EXCEPT") | attachment_fields
    if params[:type].eql?("CHANGE") && !request.content_mime_type.ref.eql?(:multipart_form)
      objects_except =  objects_except | @planning_fields.map(&:name)
    elsif params[:type].eql?("CHANGE") && request.content_mime_type.ref.eql?(:multipart_form)
      objects_except = @planning_fields.map(&:name) | objects_except | @plan_attachment | @custom_planning_fields | @custom_planning_attachments
    else
      objects_except
    end
    @item = scoper.new(params[cname].except(*objects_except))
    params[cname].delete(:owner_id)
  end

  def validate_url_params(additional_fields = ["type"])
    params.permit(*Itil::ApiItilConstants::SHOW_FIELDS, *ApiConstants::DEFAULT_PARAMS, *additional_fields)
    @include_validation = ApiIncludeValidation.new(params, allowed_include_params)
    render_errors @include_validation.errors, @include_validation.error_options unless @include_validation.valid?
  end

  def map_values_to_ids
    ParamsHelper.convert_values_to_ids(@item, params[cname][:custom_fields]) if @item.is_a?(Itil::Change)
  end

  def error_options_mappings
    @custom_form_field_hash.merge(Itil::ApiItilConstants::FIELD_MAPPINGS)
  end

  def set_custom_errors(item = @item)
    return if current_action?('assign_multiple')
    ErrorHelper.rename_error_fields(Itil::ApiItilConstants::FIELD_MAPPINGS.merge(@custom_form_field_hash), item)
  end

  def required_plan_end_cal
    return if cname == 'problem'
    # plan_end_date_time should be greater than plan_start_date_time
    end_date = params[cname][:planned_end_date]
    start_date = params[cname][:planned_start_date]
    if (action.eql?(:create) & (start_date.blank? & end_date.present?)) && !cname.eql?('change')
      render_request_error(:planning_start_end_date, 400)
      return
    end
    start_time_con = Time.zone.parse(start_date) + 59.seconds if start_date.present?
    end_time_cal = (end_date > start_time_con.iso8601) if end_date.present? && start_time_con.present?
    render_request_error(:planning_end_time_greater, 400) if end_time_cal.eql?(false)
  end

  def feature_name
    :itil_modules
  end

  def after_load_object
    return false unless verify_object_state
    no_param_route = Itil::ApiItilConstants::NO_PARAM_ROUTES
    (render_request_error :no_content_required, 400) if (no_param_route.include?(action_name) && params[cname].present?)
  end

  def verify_object_state
    # State check not needed for a deleted record for :show.
    return if private_api? && action.eql?(:show)
    value = action.eql?(:restore) if Itil::ApiItilConstants::ALLOWED_ACTIONS.include?(action)
    item_value = @item.safe_send(:deleted)
    if item_value != value
      (update? || destroy?) ? render_405_error(['GET']) : head(404)
      return false
    end
  end

  def sanitize_miscellaneous_params
    sanitize_checkbox_values
    sanitize_attachment_params
  end

  # Format: { "import_data_1"=>"import_data", "import_status_1"=>"import_status" }
  def custom_form_field_hash(cust_fields)
    {}.tap{|h| cust_fields.each {|f| h[f.name] = f.field_display_name}}
  end

  def category_fields_hash
    ApiConstants::DEFAULT_CATEGORY_FIELDS.inject({}) { |h,k| h[k] = params[cname][k] if params[cname][k] ; h }
  end

  def valid_content_type?
    return true if super
    allowed_content_types = Itil::ApiItilConstants::ALLOWED_CONTENT_TYPE_FOR_ACTION[action_name.to_sym] || [:json]
    allowed_content_types.include?(request.content_mime_type.ref)
  end

  def custom_field_list
    @cust_fields.each_with_object([]) do |field,arr|
      arr.push(field)
      field.nested_fields.each{|nm| arr.push(nm)}  if field.nested_field?
    end
  end

  def sanitize_planning_description
    planning_fields = params[:type].eql?("CHANGE") ? @planning_fields.map(&:name) : @planning_mapping.first
    planning_fields.each do |plan|
      plan = plan.first if plan.is_a?(Array)
      next if !params[cname][plan.to_sym].present?
      planning = params[cname][plan.to_sym][:description]&.to_s
      params_plan = {description: Helpdesk::HtmlSanitizer.plain(planning)&.strip&.gsub('&nbsp;', ' '), description_html: Helpdesk::HtmlSanitizer.clean(planning)}
      params[cname][plan].merge!(params_plan)
    end
  end

  def build_body_attributes
    return unless params[cname].key?(:description)
    params[cname][body_attribute] = permit_hash({ description_html: params[cname][:description] || '' })
    @item.sanitize_body_hash(params[cname], body_attribute, "description")[body_attribute]
    ParamsHelper.clean_params([:description], params[cname])
  end

  def sideload_options
    index? ? render_request_error(:sideload_not_allowed, 400) : @include_validation.include_array
  end

  def validatable_delegator_attributes
    itil_delegator_attributes = Itil::ApiItilConstants.const_get("#{params[:type]}_VALIDATABLE_DELEGATOR_ATTRIBUTES")
    itil_delegator_attributes |= PlanningConcern::WLM_FIELDS if Account.current.workload_management_enabled?
    itil_delegator_attributes |= Itil::ApiItilConstants::WORKSPACE_ID if Workspace.multi_workspace_mode?
    params[cname].select do |key, value|
      (params[cname][key]; true) if itil_delegator_attributes.include?(key)
    end
  end

  def paginate_options(is_array = false)
    options = super(is_array)
    options.delete(:total_entries)
    options
  end

  def validate_filter_params(additional_fields = [:type])
    additional_fields |= [:query_hash, :only, :cache, :filter] if ember_view?
    additional_fields |= Itil::ApiItilConstants::FILTER_V2_PARAMS if filters_v2?
    additional_fields |= Itil::ApiItilConstants::ADVANCED_PUBLIC_PARAMS if advanced_public_index?
    additional_fields |= Itil::ApiItilConstants::WORKSPACE_ID
    permitted_params = private_api? ? Itil::ApiItilConstants::INDEX_FIELDS : Itil::ApiItilConstants::PUBLIC_INDEX_FIELDS
    params.permit(*permitted_params, *ApiConstants::DEFAULT_INDEX_FIELDS, *additional_fields)
    handle_query if params[:query].present?
    @filter = ItilFilterValidation.new(params.merge(ember_source: ember_view?), nil, string_request_params?)
    render_errors(@filter.errors, @filter.error_options) unless @filter.valid?
  end

  def item_filter
    filter = Itil.const_get("#{@parent_class}").filter_conditions(@filter, api_current_user)
    filter_conditions = @filter.conditions.map(&:to_sym)
    parent = scoper.permissible(api_current_user)
    parent = parent.where('display_id NOT IN (?)', exclude_change_display_id) if params[:type].eql?('CHANGE') && exclude_change_display_id.present?
    parent_conditions = { deleted: false }
    filter_conditions.each do |key|
      clause = filter[key] || {}
      if clause[:conditions].is_a?(Hash)
        parent_conditions.merge!(clause[:conditions])
      elsif clause[:conditions].is_a?(Array)
        parent = parent.where(clause[:conditions])
      end
      parent = parent.joins(clause[:joins])
    end
    parent_conditions.merge!(add_workspace_context)
    parent.where(parent_conditions).order(order_clause)
  end

  def order_clause
    order_by =  params[:order_by] || "#{@parent_class}::Filter::DEFAULT_SORT".constantize
    order_type = params[:order_type] || "#{@parent_class}::Filter::DEFAULT_SORT_ORDER".constantize
    { order_by => order_type }
  end

  def load_objects
    include_arr = default_includes
    include_from_params(include_arr) if params[:include]
    super(item_filter.preload(include_arr))
  end

  def default_includes
    []
  end

  def include_from_params(include_arr)
    params[:include] = params[:include].split(',').map!(&:strip)
    params[:include].each { |assoc| include_arr << (::Itil::ApiItilConstants::INCLUDE_PRELOAD_MAPPING[assoc] || assoc.to_sym) }
  end

  def paginate_items(items)
    if private_api?
      paginated_items = items.paginate(page: page, per_page: per_page)
      add_link_header(page: (page + 1)) if paginated_items.total_entries > per_page * page
      paginated_items
    else
      super(items)
    end
  end

  def load_object
    @item = scoper.permissible(api_current_user).find_by(display_id: params[:id])
    log_and_render_404 unless @item
  end

  def index
    if private_api? && ember_view?
      count_only? ? fetch_count_from_es : render_private_api_index
    else
      advanced_public_index? ? render_index_with_search : render_index_with_db
    end
  end

  def show
    build_show_response
    render_show_response if @response_data.present?
  end

  def build_show_response
    if !private_api? && @include_validation.include_array.present?
      @include_validation.include_array.each { |_association| increment_api_credit_by(1) }
      if sideload_options.present? && sideload_options.include?('stats')
        blueprint = "#{@parent_class}::#{@parent_class}Blueprint".constantize
        @response_data = blueprint.render_as_hash(@item, { view: :public_api_index_stats, root: "#{@parent_root}".to_sym })
      end
    else
      blueprint = "#{@parent_class}::#{@parent_class}Blueprint".constantize
      @response_data = blueprint.render_as_hash(@item, render_view_params({ include: @include_validation.include_array }).merge(ember_source: ember_or_native_mobile?))
    end
  end

  def render_show_response
    render_data(@response_data, status: 200)
  end

  def destroy
    @item.update_attribute(:deleted, true)
    head 204
  end

  def restore
    @item.update_attribute(:deleted, false)
    head 204
  end

  def create
    begin
      if valid?
        create_attachments
        build_created_at_if_updated_at_given if backdated_fields_allowed?
        build_itil_body
        @item.save_itil_module!
        associate_changes if cname.eql?("release")
        associate_ticket if ticket_related_module?
        associate_multiple_tickets if params[:type].eql?('PROBLEM')
        if params[:type].eql?("CHANGE") || params[:type].eql?("PROBLEM")
          planning_persist
          (render_errors(@plan_errors) && return) if @plan_errors.present?
        end
        render_view("#{@parent_class}::#{@parent_class}Blueprint".constantize, @item, 201 ,render_view_params)
      end
    rescue => err
      Rails.logger.error("Error occurred during #{@parent_class} create action - Account ID: #{Account.current.try(:id)}, Error: #{err.inspect}, Backtrace: #{err.backtrace[0..5]}")
      ErrorHelper.rename_error_fields({ status: :status_stateflow }, @item) if change_lifecycle_status_error?
      @item.errors.add(:closure_rules, construct_closure_rules_error(@item, :apiv2_errors)) if !ember_source? && @item.errors[:closure_rules].present?
      render_errors(@item.errors)
    end
  end

  def update
    begin
      assign_protected
      create_attachments
      params[cname][:owner_id] = params[cname].delete(:agent_id) if params[cname].key?(:agent_id)
      @item.assign_attributes(validatable_delegator_attributes)
      if valid?
        if cname.eql?("release")
          associate_changes
          set_work_dates
        end
        planning_persist
        (render_errors(@plan_errors) && return ) if @plan_errors.present?
        build_itil_body
        @item.save_itil_module!
        render_view("#{@parent_class}::#{@parent_class}Blueprint".constantize, @item, 200, render_view_params)
      end
    rescue => err
      Rails.logger.error("Error occurred during #{@parent_class} update action - Account ID: #{Account.current.try(:id)}, Item ID: #{@item.try(:id)}, Error: #{err.inspect}, Backtrace: #{err.backtrace[0..5]}")
      render_change_lifecycle_errors and return if change_lifecycle_rules_error?
      ErrorHelper.rename_error_fields({ status: :status_stateflow }, @item) if change_lifecycle_status_error?
      @item.errors.add(:closure_rules, construct_closure_rules_error(@item, :apiv2_errors)) if !ember_source? && @item.errors[:closure_rules].present?
      render_errors(@item.errors)
    end
  end

  def build_itil_body
    return unless params[cname][body_attribute]
    @item.assign_attributes(body_attribute => params[cname][body_attribute])
  end

  def body_attribute
    @body_attr ||= "#{@parent_root}_body_attributes".to_sym
  end

  def itil_search
    search_items
    render_view("#{@parent_class}::#{@parent_class}Blueprint".constantize, @items, 200, {view: :private_api_index, root: "#{@index_root}".to_sym, unescape_html: ember_source?})
  end

  def form_fields
    fields = Workspace.current.safe_send("#{params[:type]}_fields_from_cache")
    unless private_api?
      paginated_fields = paginate_items(fields)
      view_name = :public_api
    else
      paginated_fields = fields
      view_name = :private_api
    end
    render_view(Itil::ApiFormFieldBlueprint, paginated_fields, 200, {view: view_name, root: "#{params[:type]}_fields".to_sym})
  end

  def set_view_preference
    current_user.update_columns(text_uc01: current_user.text_uc01.deep_merge(agent_preferences: { "#{@parent_root}_ui_preference".to_sym => @view_preference }))
    head 204
  end

  def move_ws
    if worker_enqueue_enabled
      SidekiqWorker.enqueue(Itil::MoveWorkspace, entity_type: entity_type, entity_ids: @items.pluck(:display_id), move_ws_params: params[cname])
      @failed_ids = [] unless @failed_ids
    else
      @failed_ids ||= []
      @failed_ids.concat(@items.each_with_object([]) { |item, failure_arr| failure_arr << item.display_id unless item.update(params[cname]) })
    end
    render_bulk_action_response
  end

  def assign_multiple
    @response_data = assign_itil_items
    head :no_content and return if @response_data[:errors].empty?
    render '/response', status: :multi_status
  end
  alias_method :pick_up, :assign_multiple

  def delete_multiple
    delete_or_restore_items(current_action?('delete_multiple'))
    render_bulk_action_response
  end
  alias_method :restore_multiple, :delete_multiple

  def delete_forever
    mark_as_trash!(display_ids: params[:ids])
    SidekiqWorker.enqueue(Workers::PcrDelete, {
      cname: cname,
      ids: params[:ids],
      account_id: current_account.id,
      current_user_id: current_user.id })
    head :accepted
  end

  def empty_trash
    mark_as_trash!
    SidekiqWorker.enqueue(Workers::PcrDelete, {
      cname: cname,
      account_id: current_account.id,
      current_user_id: current_user.id
    })
    head :accepted
  end

  def sanitize_view_pref_params
    @view_preference = params.delete(:view_preference)
    @view_preference = TicketConstants::DEFAULT_VIEW_PREFERENCE unless (TicketConstants::VIEW_PREFERENCES.include? @view_preference&.to_sym)
  end

  def tabs
    fetch_associations_count
    render_data(tabs_data)
  end

  def export_activities
    SidekiqWorker.enqueue(Itil::ActivityExport, { display_id: @item.display_id,
                                                  human_display_id: @item.human_display_id,
                                                  since: (@item.created_at.to_f * 1000).to_i,
                                                  before: (Time.now.utc.to_f * 1000).to_i,
                                                  module_name: cname.to_sym
    })
    head :accepted
  end

  def export
    params[cname][:start_date] = params[:start_date]
    params[cname][:end_date] = params[:end_date]
    params[cname][:portal_url] = fetch_portal_url
    SidekiqWorker.enqueue(::Export::Base, params[cname])
    @response_data = { success: true }
    render "/response", status: :accepted
  end

  def fetch_portal_url
    ( Portal.current && !Portal.current.main_portal ) ? Portal.current.portal_url : current_account.host
  end

  def adjacent_items
    render_data({ previous_item: find_adjacent(:prev), next_item: find_adjacent(:next) })
  end

  private

  def render_view_params(module_meta_data = {})
    if private_api?
      { view: :private_api_show, root: "#{@parent_root}".to_sym, type_cast_num_to_str: ember_source?, unescape_html: ember_source?, ember_source: ember_source? }.merge!(module_meta_data)
    else
      {view: :public_api_show, root: "#{@parent_root}".to_sym}
    end
  end

  def default_include_params(def_value = Array('requester'))
    return def_value + Itil::ApiItilConstants::ALLOWED_INCLUDE_PARAMS if update?
    def_value
  end

  def redirection_meta_for_ember
    {
      reload: !edit_privilege?(@item),
      redirect: !current_user.send("has_#{cname}_permission?", @item)
    }
  end

  def associated_assets
    cmdb_impact = Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_KEY
    @item.config_items.collect{|x| { id: x.human_display_id, impact: {id: x.impact, value: cmdb_impact[x.impact] },  used_by: x.used_by} }
  end

  def valid?
    itil_delegator = Itil::ApiItilDelegator.new(@item, fields: @form_fields, type: params[:type], custom_fields: params[cname][:custom_fields],
                                                category_fields: category_fields_hash, associate_changes: params[cname][:associated_change_ids], assets: params[cname][:assets], attachments: @attachments,
                                                ticket: @ticket, tickets: @tickets, current_context: current_context, ember_source: ember_source?)
    valid_after_ui_br_exclusion?(itil_delegator) ? true : (render_custom_errors(itil_delegator, true) and return)
  end

  def assign_protected
    @item.custom_field_attributes = params[cname][:custom_fields] if params[cname][:custom_fields]
    @item.requester_id ||= api_current_user.id if params[:type] == 'RELEASE'.freeze
    @item.account = current_account
    @item.cc_email = @cc_emails unless @cc_emails.nil?
    @item.attachments = @item.attachments if create?
  end

  def create_attachments
    if private_api?
      # private api will have attachments coming in as array of ids whereas in public api we will receive array of files.
      associate_attachments(@attachments) if @attachments
      build_attachments_from_shared_attachments(@shared_attachments) if @shared_attachments
      build_cloud_files_attachments(@item, @cloud_attachments) if @cloud_attachments
    else
      return unless @attachments
      @attachments = @attachments.map { |att| { resource: att } }
      build_normal_attachments(@item, @attachments)
    end
  end

  def attachment_fields
    if private_api?
      return Itil::ApiItilConstants::ATTACHMENTS | Itil::ApiItilConstants::CLOUD_ATTACHMENTS if params[:type].eql?('PROBLEM') || params[:type].eql?('RELEASE')
      return Itil::ApiItilConstants::ATTACHMENTS | Itil::ApiItilConstants::SHARED_ATTACHMENTS if params[:type].eql?('CHANGE')
    end
    []
  end

  def scoper
    items = current_account.send(@parent_association)
    # associations not required for adjacent items action.
    return items if action.eql?(:adjacent_items)
    items.includes(["#{@parent_root}_body".to_sym, :attachments])
  end

  def planning_persist
    mod_params = params[cname]
    @plan_errors = {}
    itil_plannings = @planning_fields if params[:type].eql?("CHANGE") 
    itil_plannings = Itil::ApiItilConstants::RELEASE_PLANNING_FIELDS_ARRAY if params[:type].eql?("RELEASE")
    itil_plannings = Itil::ApiProblemConstants::PROBLEM_PLANNING_FIELDS_ARRAY if params[:type].eql?("PROBLEM")
    itil_plannings.each do |plan|
      if params[:type].eql?("CHANGE")
        default_field = plan.is_default_field?
        plan_id = plan.id
        plan = plan.name
        if private_api?
          attach_plan = mod_params[plan].delete(:attachments) if mod_params.dig(plan, :attachments)
          shard_attach_plan = mod_params[plan].delete(:shared_attachments) if mod_params.dig(plan, :shared_attachments)
        end
      end
      if params[:type].eql?("PROBLEM") && mod_params.dig(plan, :attachments).present?
        attach_plan = mod_params[plan][:attachments].map { |att| { resource: att } }
        mod_params[plan].delete(:attachments)
      else
        attach_plan = params["#{plan}_attachments"] unless private_api?
      end
      plan_params = mod_params[plan]
      next unless plan_params.present? || attach_plan.present?
      itil_plans = (default_field || !params[:type].eql?("CHANGE")) ? Itil.const_get(plan.camelize).find_by("#{@parent_root}_id": @item.id) : @item.change_analysis_plans.find_by(change_id: @item.id, field_id: plan_id)
      if itil_plans.present? && (plan_params.present? && plan_params[:description].eql?("null"))
        itil_plans.destroy
        next
      elsif itil_plans.present? && (plan_params.present? && !plan_params[:description].eql?("null"))
        itil_plans.update(plan_params)
      elsif !itil_plans.present? && plan_params.present?
        itil_plans = (default_field || !params[:type].eql?("CHANGE")) ? Itil.const_get(plan.camelize).new(plan_params) : Itil::ChangeAnalysisPlan.new({field_id: plan_id}.merge(plan_params))
        itil_plans.user_id = api_current_user.id
        itil_plans.send("#{@parent_root}_id=", @item.id)
      end
      @plan_errors[:planning_description] = :mandatory_for_attachments if itil_plans.blank? && (attach_plan.present? || shard_attach_plan.present?)
      unless itil_plans.nil?
        private_api? ? associate_attachments(attach_plan, false, itil_plans) : build_normal_attachments(itil_plans, attach_plan) if attach_plan.present?
        build_attachments_from_shared_attachments(shard_attach_plan, itil_plans) if shard_attach_plan.present?
        itil_plans.save!
        @item.updated_at = Time.zone.now unless @item.updated_at_changed? # updated_at should be updated when there are changes to the planning fields and no change to @item
      end
    end
  end

  def sanitize_params
    if params[:type].eql?("CHANGE")
      @planning_fields = current_context.change_planning_fields_from_cache
      @default_planning_fields = @planning_fields.select{|field| field.is_default_field?}.map(&:name)
      @sanitized_fields = Itil::ApiItilConstants::CHANGE_SANITIZED_PLANNING_FIELDS
      @planning_mapping = @default_planning_fields.map{ |e| @sanitized_fields.fetch(e, e) }
      # Changing Maintenance window object into change_window_id
      params[cname][:change_window_id] = params[cname][:maintenance_window][:id] if params[cname].dig(:maintenance_window) && params[cname][:maintenance_window].key?(:id)
      params[cname].delete(:maintenance_window)
      params[cname][:manual_dueby] = true if params[cname][:due_by].present?
      planning_custom_fields = params[cname][:planning_fields][:custom_fields] if !request.content_mime_type.ref.eql?(:multipart_form) && params[cname][:planning_fields]
      if planning_custom_fields.present?
        params[cname] = params[cname].merge({}.tap{ |h| planning_custom_fields.each {|key,value| h["#{key}_#{current_account.id}"] = value}})
        params[cname][:planning_fields].delete(:custom_fields)
        params[cname].delete(:planning_fields) unless params[cname][:planning_fields].present?
      end
      @skip_planning_fields_br = params[cname].delete(:skip_planning_fields_br) if ember_source? && create? && params[cname][:skip_planning_fields_br] == true
    elsif params[:type].eql?("PROBLEM")
      params[cname][:planning_fields] = params[cname].delete(:analysis_fields) if params[cname][:analysis_fields]
      @planning_mapping  = Itil::ApiItilConstants.const_get("#{params[:type]}_PLANNING_FIELDS")
    else
      @planning_mapping  = Itil::ApiItilConstants.const_get("#{params[:type]}_PLANNING_FIELDS")
    end
    ParamsHelper.unescape_html_keys_in_request_params_for(ApiConstants::DEFAULT_CATEGORY_FIELDS, params[cname])
    params[cname][:assets] = (params[cname][:assets] || []).collect { |x| x[:display_id]&.to_i }.compact if params[cname].key?(:assets)
    sanitize_planning_fields if request.content_mime_type.ref.eql?(:multipart_form) || params[cname][:planning_fields].present?
    sanitize_planning_description if !request.content_mime_type.ref.eql?(:multipart_form) # to sanitize description and description html values
    params['br_validation_excludes'] = params[cname].delete('br_validation_excludes')
  end

  # Appending account_id to the custom fields names in request params can be done after permit_params.
  # If we do it before permit_params, API error response will have custom field name with account_id. We have done this to avoid that.
  def map_custom_field_names
    param_cust_fields = params[cname][:custom_fields]
    return unless param_cust_fields.present? && ParamsHelper.hash_like?(param_cust_fields)
    params[cname][:custom_fields] = {}.tap do |h|
      param_cust_fields.each do |key, value|
        custom_field_key = "#{key}_#{current_account.id}"
        h[custom_field_key] = custom_picklist_field?(custom_field_key) ? ParamsHelper.unescape_params_value(value) : value
      end
    end
  end

  def custom_picklist_field?(field_name)
    field = current_context.send("memoized_all_#{@parent_root}_fields_by_name")[field_name]
    field && !field.is_default_field? && Itil::ApiItilConstants::PICKLIST_FIELD_TYPES.include?(field.field_type)
  end

  def accessible_permit_keys
    @form_fields = current_context.send("#{@parent_root}_fields_from_cache")
    @cust_fields = @form_fields.select { |field| !field.deleted && !field.is_default_field? }
    @custom_form_field_hash = custom_form_field_hash(custom_field_list)
    fields = get_fields
    fields |= PlanningConcern::WLM_FIELDS if Account.current.workload_management_enabled?
    fields |= attachment_fields
    fields |= ::Itam::Constants::ALLOWED_ITAM_QUERY_FIELD_NAMES if Account.current.itam_powered_from_device42?
    fields = fields | Itil::ApiItilConstants::WORKSPACE_FIELD if action.in?([:create, :update])
    fields | ['custom_fields' => @custom_form_field_hash.values.presence]
  end

  def get_fields
    return get_change_fields if params[:type].eql?('CHANGE')
    return get_problem_fields if params[:type].eql?('PROBLEM')
    fields = Itil::ApiItilConstants.const_get((action == :create) ? 'RELEASE_CREATE_FIELDS' : 'RELEASE_UPDATE_FIELDS')
    fields |= Itil::ApiItilConstants::RELEASE_DATE_FIELDS if params[cname][:status] == Itil::ReleaseConstants::COMPLETED
    if ParamsHelper.hash_like?(params[cname][:description])
      fields |= Itil::ApiItilConstants::RELEASE_DESCRIPTION_HASH_FIELD 
    else
      fields |= Itil::ApiItilConstants::RELEASE_DESCRIPTION_STRING_FIELD 
    end
    fields |= [:created_at] if create? && partner_migration?
    fields
  end

  def get_change_fields
    @change_types = Itil::ChangeTypeUtils.enabled_type_ids
    custom_plan_fields = @planning_fields.select { |x| !x.is_default_field? }
    @custom_planning_fields = custom_plan_fields.map(&:name)
    @custom_planning_fields.each_with_index do |field, indx|
      @custom_planning_fields[indx] = allowed_planning_field_keys(field)
    end

    @default_planning_fields.each_with_index do |field, indx|
      @default_planning_fields[indx] = allowed_planning_field_keys(field)
    end
    fields = Itil::ApiItilConstants::CHANGE_FIELDS | @default_planning_fields | @custom_planning_fields
    fields |= Itil::ApiItilConstants::CHANGE_PRIVATE_FIELDS if private_api?
    fields |= backdated_fields_allowed? ? Itil::ApiItilConstants::CHANGE_FIELDS_FOR_ADMIN : []
    if request.content_mime_type.ref.eql?(:multipart_form)
      @custom_planning_attachments = @custom_planning_fields.each_with_object([]) { |x, arr| arr.push("#{x}_attachments") }
      fields = fields | Itil::ApiItilConstants::CHANGE_ATTACHMENT | @plan_description | @plan_attachment | @custom_planning_fields | @custom_planning_attachments
    end
    fields
  end

  def allowed_planning_field_keys(field)
    return { field => Itil::ApiItilConstants::PLANNING_FIELD_SUPPORTED_FIELDS } if private_api?
    { field => {} }
  end

  def get_problem_fields
    fields = Itil::ApiItilConstants.const_get('PROBLEM_FIELDS')
    fields |= backdated_fields_allowed? ? Itil::ApiItilConstants.const_get('PROBLEM_FIELDS_FOR_ADMIN') : []
    fields
  end

  def validate_params
    statuses = Itil::Status.itil_status_ids(Account.current, "#{@parent_root}")
    default_fields = @form_fields.select{|f| f.is_default_field? && !f.deleted}
    Itam::Services::Cmdb::ItilCiAttributesHelper.map_flat_entity_keys_to_itam_cmdb_requests!(params[cname]) if Account.current.itam_powered_from_device42?
    params_hash = params[cname].merge(cust_fields: @cust_fields, default_fields: default_fields, statuses: statuses, ember_source: ember_source?)
    allow_string_param_for_custom_number(params_hash)
    params_hash[:change_types] = @change_types if @change_types.present?
    # To skip validating planning field params.
    params_hash[:skip_hash_params] = @planning_fields.map(&:name) if cname.eql?('change')
    @itil_validation = "#{@parent_class}::ApiValidation".constantize.new(params_hash, @item, string_request_params?)
    @is_valid = @itil_validation.valid?(action_name.to_sym)
    skip_immediate_render = cname == 'change' || (cname == 'problem' && Account.current.itsm_problem_business_rule?)
    render_custom_errors(@itil_validation, true) unless @is_valid || skip_immediate_render
  end

  def allow_string_param_for_custom_number(params_hash)
    # Ember cannot send more than 16 digits integer to BE due to browser limitation so allowing to pass string data type instead of integer.
    params_hash[:allow_string_param_for_custom_number] = true if ember_source?
  end


  def handle_validation_errors
    unless @is_valid
      exclude_unmandated_fields
      render_custom_errors(@itil_validation, true) and return if @itil_validation.errors.any?
    end
    return unless @item.errors.include?(:business_rules)
    render_errors(@item.errors) and return unless ember_view?
    @response_data = populate_private_api_br_errors(@item.errors.to_hash[:business_rules])
    render '/response', status: @response_data.delete(:status)
  end

  def exclude_unmandated_fields
    field_exclusions = br_unmandate_list
    merge_br_exc_from_form(field_exclusions)
    return if field_exclusions.blank?
    fields_to_exclude = []
    @itil_validation.errors.each do |error|
      field_name = error.attribute
      next unless error.options && (error.options[:code] || error.options[:expected_data_type])
      fields_to_exclude << field_name.to_sym if (error.options[:code] == :missing_field || error.options[:expected_data_type]) && field_exclusions.include?(module_field_mappings.fetch(field_name, field_name).to_s)
    end
    fields_to_exclude.each do |field_name|
      @itil_validation.errors.delete(field_name)
    end
  end

  def valid_after_ui_br_exclusion?(itil_delegator)
    return true if itil_delegator.valid?(action)
    exclude_list_from_br = merge_br_exc_from_form
    itil_delegator.error_options.each do |field_name, _err|
      itil_delegator.errors.delete(field_name.to_sym) if exclude_list_from_br.include?(module_field_mappings.fetch(field_name, field_name).to_s)
    end if exclude_list_from_br.present?
    itil_delegator.errors.blank?
  end

  def module_field_mappings
    field_mappings = Itil::ApiItilConstants::FIELD_MAPPINGS.merge(description: :description_html)
    field_mappings.merge!(change_window: :change_window_id) if cname.eql?('change')
    field_mappings
  end

  def merge_br_exc_from_form(field_exclusions = [])
    token = params['br_validation_excludes']
    return field_exclusions if token.blank?
    exclude_field_hash = JWT.decode(token, '', false, { algorithm: 'HS256' })[0]
    field_list = (exclude_field_hash || {}).values.map { |field| JSON.parse(field) rescue [] }
    field_list.tap(&:flatten!)
    # Ember passing the key as description in the br_validation_excludes JWT but business rules logic based on description_html
    field_list << 'description_html' if ember_source? && cname.to_sym == :problem && field_list.include?('description')
    field_list.tap(&:uniq!)
    field_exclusions = field_exclusions.concat(field_list) if field_list.present?
    field_exclusions
  end

  def sanitize_planning_fields
    if request.content_mime_type.ref.eql?(:multipart_form)
      c_param = params[cname]
      if params[:type].eql?("CHANGE")
        sanitize_change_planning(c_param)
        change_planning_fields = @planning_fields.map(&:name).map{|e| Itil::ApiItilConstants::CHANGE_SANITIZED_PLANNING_FIELDS.fetch(e,e)}
        @plan_description = change_planning_fields.each_with_object([]) do |x, arr| arr.push("#{x}_description") end
        @plan_attachment = change_planning_fields.each_with_object([]) do |x, arr| arr.push("#{x}_attachments") end
      end
      if params[:type].eql?("PROBLEM")
        params[cname].merge!(params[cname][:planning_fields]) if params[cname][:planning_fields].present?
      end
      desc_arr = params[:type].eql?("CHANGE") ? @plan_description : Itil::ApiItilConstants.const_get("#{params[:type]}_PLANNING_DESCRIPTION")
      desc_arr.each do |element|
        c_param[element.gsub("_description", "").to_sym] = {description_html: Helpdesk::HtmlSanitizer.clean(c_param[element]), description: RailsFullSanitizer.sanitize(c_param[element])} if c_param.key?(element)
        c_param.delete(element)
      end
      attach_arr = params[:type].eql?("CHANGE") ? @plan_attachment | Itil::ApiItilConstants::CHANGE_ATTACHMENT : Itil::ApiItilConstants.const_get("#{params[:type]}_ARRAY_FIELDS") - ["cc_emails"]
      attach_arr.each do |element|
        params[element] = params[element].map { |att| { resource: att } } if params[element].present?
      end
    else
      params[cname] = params_hash(params[cname]).deep_merge(params_hash(params[cname][:planning_fields])) if params[cname][:planning_fields].present?
    end
    if params[:type].eql?("CHANGE")
      @sanitized_fields.each do |k,v|
        params[cname]["#{v}".to_sym] = params[cname].delete("#{k}".to_sym) if params[cname]["#{k}".to_sym].present?
      end
    end
    params[cname].delete(:planning_fields) if params[cname].key?(:planning_fields)
  end

  def sanitize_change_planning(c_param)
    @sanitized_fields.each do |k, v|
      params["#{v}_attachments".to_sym] =  c_param.delete("#{k}_attachments".to_sym) if params["#{k}_attachments".to_sym].present?
      params[cname]["#{v}_description".to_sym] =  c_param.delete("#{k}_description".to_sym) if params["#{k}_description".to_sym].present?
    end
    planning_sanitization = c_param.keys.select{|x| x.starts_with?("cfp_")}
    planning_sanitization.each do |x|
      if x.ends_with?("description")
        params["#{x.gsub("_description","")}_#{current_account.id}_description"] = params.delete(x)
        params[cname]["#{x.gsub("_description","")}_#{current_account.id}_description"] = params[cname].delete(x)
      end
      if x.ends_with?("attachments")
        params["#{x.gsub("_attachments","")}_#{current_account.id}_attachments"] = params.delete(x)
        params[cname]["#{x.gsub("_attachments","")}_#{current_account.id}_attachments"] = params[cname].delete(x)
      end
    end
  end

  def associate_ticket?
    private_api? && params[:ticket_id].present?
  end

  def load_ticket
    ticket_validator = Itil::MultiAssociationValidation.new(items: params[:ticket_id], item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:ticket], item_column: :display_id, current_user: current_user)
    ticket_validator.valid? ? @ticket = ticket_validator.permitted_items.first : render_errors({ticket_id: I18n.t('validation.ticket_association.permission')}, {code: :invalid_value})
  end

  def ticket_related_module?
    Itil::ApiItilConstants::TICKET_RELATED_MODULES.include?(params[:type])
  end

  def validate_search_params
    params.permit(*Itil::ApiItilConstants::SEARCH_FIELDS)
  end

  def render_index_view
    if private_api?
      { view: :private_api_index, root: "#{@index_root}".to_sym, meta: ListMetaBuilder.new(@items), unescape_html: ember_source?, include: params[:include] }
    else
      { view: :public_api_index, root: "#{@index_root}".to_sym }
    end
  end

  def validatable_workspace_id
    # changing it to nil, as ACL check need not be done for local transactional modules with global_workspace context.
    params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID if params[:workspace_id].to_s.eql?(Workspace::WORKSPACE_DISPLAY_ID_ZERO.to_s)
    # Move workspace bulk action should have null workspace ID (PCR modules)
    ((params[:workspace_id].to_s == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s) || current_action?('move_ws')) ? nil : (params[:workspace_id] || params.dig(cname, :workspace_id))
  end

  def add_workspace_context
    # for esm(essentials) to itsm(starter/growth/pro/enterprise) migrated accounts, primary workspace will not be IT
    # so if params[:workspace_id] is nil and primary workspace is not IT then we should not add workspace_id filter
    return {} if global_context_only? || (params[:workspace_id].nil? && !Workspace.primary_workspace.it_like_template?)
    { workspace_id: params[:workspace_id] || Workspace.primary_workspace_display_id }
  end

  def global_context_only?
    @global_context_only ||= Workspace.multi_workspace_mode? && (%w(my_open updated_since).include?(params[:filter_name]) || params[:workspace_id].to_s.in?([Workspace::WORKSPACE_DISPLAY_ID_ZERO.to_s, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s]))
  end

  def backdated_fields_allowed?
    create? && (current_user.is_admin? || current_user.is_account_admin?) && !private_api? && !is_native_mobile?
  end

  def workspace_context
    return super if !update?
    @item.workspace_id
  end

  private

  def sanitize_checkbox_values
    return unless params[cname][:custom_fields]
    checkbox_names = @cust_fields.select { |x| x.field_type.to_sym == :custom_checkbox }.map(&:name)
    ParamsHelper.assign_checkbox_value(params[cname][:custom_fields], checkbox_names)
  end

  def sanitize_attachment_params
    @attachments = params[cname].delete(:attachments)
    return unless private_api?
    @cloud_attachments = params[cname].delete(:cloud_attachments)
    @shared_attachments = params[cname].delete(:shared_attachments)
  end

  def tabs_data
    [].tap do |data|
      data << { name: 'devops' } if cname.eql?('change') && current_account.devops_platform_enabled?
      data << { name: 'risk' } if current_account.itsm_change_risk_mgmt? && cname.eql?('change')
      data << { name: 'notes', count: @item.conversation_count }
      data << { name: 'tasks', count: @item.itil_tasks.exclude_archived_ws.size }
      data << { name: 'assets', count: fetch_assets_count } if cmdb_feature? && !current_account.itam_powered_from_device42?
      data << { name: 'inventory_and_services', count: fetch_inventory_and_services_count } if cmdb_feature? && current_account.itam_powered_from_device42?
      data << { name: 'impacted_services', count: fetch_impacted_services_count } if show_impacted_services?
      data << { name: 'associations', count: @associations_count, associated_modules: @assoc_modules }
      data << { name: 'approvals', count: fetch_approvals_count } if cname.eql?('change')
      data << { name: 'activity' }
    end
  end

  def fetch_approvals_count
    @approvals_count = Account.current.approvals_writes_to_service? ? new_approvals_count : old_approvals_count
  end

  def old_approvals_count
    @item.approvals.size
  end

  def new_approvals_count
    req_body = {
      scopes: [
        {
          name: 'approvals_by_approvable',
          arguments: {
            approvable_id: @item.id,
            approvable_type: @item.class.to_s
          }
        }
      ]
    }
    result = ::Approval::ApprovalActionService.call(params: req_body, action: :approvals_count_by_scope)
    result.success? ? result.response[:count] : 0
  end

  def show_impacted_services?
    cname.eql?('change') && cmdb_feature? && !current_account.itam_powered_from_device42?
  end

  def cmdb_feature?
    @cmdb_feature ||= current_account.ham_enabled?
  end

  def valid_adjacent_item?
    # Deleted case will be handled by default in verify_object_state
    access_denied and return unless PersonalisedColumnsViewConcern::ADJACENT_ITEMS_SUPPORTED_MODULES.include?(cname)
  end

  def fetch_associations_count
    @associations_count = 0
    @assoc_modules = []
    safe_send("#{cname}_associations_count")
  end

  # Errors of the status field would be captured in validator and delegators.
  # Only life cycle related stateflow failures would reach here from state_machine gem.
  def change_lifecycle_status_error?
    change_private_api? && @item.errors[:status].present?
  end

  # These errors are populated in Itil::StateTransitionUtils for private_api update actions.
  def change_lifecycle_rules_error?
    change_private_api? && @item.errors[:lifecycle_rules].present?
  end

  def change_private_api?
    params[:type].eql?('CHANGE') && private_api?
  end

  def allowed_include_params
    return Itil::ApiItilConstants::ALLOWED_INCLUDE_PARAMS unless private_api?
    include_params = Itil::ApiItilConstants::ALLOWED_PRIVATE_INCLUDE_PARAMS
    return include_params + Itil::ApiItilConstants::ALLOWED_INCLUDE_PARAMS if params[:type].in?(%w[CHANGE PROBLEM])
    include_params
  end

  def private_show_api?
    private_api? && show?
  end

  def private_update_api?
    private_api? && update?
  end

  # Overrided in controllers
  def advanced_public_index?
    false
  end

  def render_index_with_db
    load_objects
    preload_lookup_data
    render_view("#{@parent_class}::#{@parent_class}Blueprint".constantize, @items, 200, render_index_view)
  end

  def render_index_with_search
    search_obj = load_search_obj
    render_search_error(search_obj.error_msg) and return if search_obj.error_msg.present?
    @items = search_obj.items
    preload_lookup_data
    render_view("#{@parent_class}::#{@parent_class}Blueprint".constantize, @items , 200, render_index_view)
  end

  def load_search_obj
    set_public_search_preload
    search_obj = Itil::PublicSearchApi.new(params, @filter, request.request_id)
    search_obj.load_objects_from_search
    search_obj
  end

  def set_public_search_preload
    params[:search_preload_models] = load_public_search_preload
  end

  # Override in module controllers
  def load_public_search_preload
  end

  def preload_lookup_data
  end
end
