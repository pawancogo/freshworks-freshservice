class Support::ChangesController < SupportController
  include Support::ChangesHelper
  include SupportCisMethods
  include CloudFilesHelper
  include PlanningControllerMethods
  include Helpdesk::Permission::Util
  include Support::V2::ResponseRenderer
  include Admin::BusinessRulesHelper
  include BusinessRules::ExecControllerMethods
  include StrongParams::Change
  include FormatDates
  include Support::Itam::CiValidationChecks

  helper Admin::BusinessRulesHelper
  # before_action { |c| c.requires_feature :request_for_change }
  alias :init_change :build_item
  before_action :sanitize_params, only: [:create]
  before_action :clean_params, only: [:update]
  before_action :require_user, :can_access_change, only: [:index, :show, :new, :create, :update, :build_and_save_note, :filter, :add_people]
  before_action :load_changes, only: [:index, :filter]
  before_action :load_change, only: [:show, :build_and_save_note, :add_people, :update]
  before_action :whitelist_change_params, only: [:update]
  before_action :fetch_plan_attachments, :verify_ci, only: [:create]
  before_action :run_ci_validation_checks , only: [:create], if: :ci_validation_required?
  before_action :init_change, only: [:new, :create, :apply_workspace]
  after_action  :associate_planning_attachments, only: [:create]
  before_action(only: [:create]) do |c|
    c.validate_business_rules :requester, :new_form, params, :itil_change, @change
  end
  before_action(only: [:update]) do |c|
    c.validate_business_rules :requester, :edit_form, params, :itil_change, @change
  end
  before_action(only: [:new, :apply_workspace], if: -> { !Account.current.multiple_portals_itsm_enabled? || ::Portal.current_or_main.atleast_one_accessible_it_like_ws_mapped? }) do |c|
    c.init_change_business_rules :new_form, :requester
  end
  before_action(only: [:show]) do |c|
    c.init_change_business_rules :edit_form, :requester
  end

  def index
    # status of each change shown in list page should be handled based on admin config
    return render_response(payload: changes_json) if current_account.support_v2_enabled?
    respond_to do |format|
      format.html { set_portal_page :change_list }
    end
  end

  def show
    @change_hash = @change.as_json({ tailored_json: true, methods: [:human_display_id, :freshness, :status_name, :active?, :requester, :description_html, :responder, :closed?, :public_notes]})
    @page_title = "[##{@change.display_id}] #{@change.subject}"
    respond_to do |format|
      format.html { set_portal_page :change_view }
    end
  end

  def new
    @page_title = t('support.changes.submit_change')
    @item.build_change_body
    respond_to do |format|
      format.html { set_portal_page :change_create }
    end
  end

  def create
    associate_attachments(@change, params)
    begin
      @item.save_itil_module!
      post_persist
    rescue
      append_errors_for_flash
      redirect_back(fallback_location: root_path)
    end
  end

  def build_and_save_note
    @note = @change.notes.build({
      private: 0,
      user_id: current_user.try(&:id)
    }.merge!(params[:itil_note][:note_body]))
    associate_attachments(@note, params)
    build_attachments
    begin
      @note.save!
    rescue => e
      NewRelic::Agent.notice_error(e)
    end
    redirect_to support_change_path({id: @change.display_id})
  end

  def get_requester_cis
    render_requester_cis(:change)
  end

  def get_all_cis
    render_all_cis_with_fields(:change)
  end

  def filter
    respond_to do |format|
      format.js
    end
  end

  def update
    if @change.update_itil_module_attributes(params[:itil_change])
      respond_to do |format|
          format.html do
            post_persist
          end
      end
    else
      append_errors_for_flash
      redirect_back(fallback_location: root_path)
    end
  rescue
    redirect_back(fallback_location: root_path)
  end

  def clean_params
    params[:itil_change] && params[:itil_change].keep_if { |k , _v| Itil::ChangeField::SUPPORT_PROTECTED_ATTRIBUTES.exclude? k }
  end

  def add_people
    result_hash = add_cc
    if result_hash[:success] == true
      flash[:notice] = result_hash[:messages].join('<br/>')
    else
      flash[:error] = result_hash[:messages].join('<br/>')
    end
    redirect_to support_change_path({id: @change.display_id})
  end

  def apply_workspace
    nscname = 'itil_change'
    @item.build_custom_field if @item.custom_field.nil?
    @item.build_change_body if @item.change_body.nil?
    @item.planned_start_date = parse_date(params[nscname][:planned_start_date_date], params[nscname][:planned_start_date_time])
    @item.planned_end_date = parse_date(params[nscname][:planned_end_date_date], params[nscname][:planned_end_date_time])
    if Account.current.support_v2_enabled?
      respond_to do |format|
        format.any { set_portal_page :change_create }
      end
    else
      respond_to do |format|
        format.js do
          locals_param = { partial_locals: { params: params } }
          render partial: '/support/changes/v1_apply_workspace', locals: locals_param, formats: [:rjs]
        end
      end
    end
  end

  private

  def allowed_permit_action?
    [:create, :update, :apply_workspace].include?(action_name.to_sym)
  end

  def permit_cname
    :itil_change
  end

  def accessible_permit_keys
    fields = itil_change_planning_permit_keys
    default_custom_fields = itil_change_fields_permit_keys
    fields |= default_custom_fields[:default]
    fields |= [custom_field_attributes: default_custom_fields[:custom]] if default_custom_fields[:custom].present?
    fields
  end

  def itil_change_fields_permit_keys
    result = { default: [:subject], custom: [] }
    itil_change_fields.each do |field|
      field_type = get_field_type(field)
      result[field_type] << get_field_name(field)
      field.nested_fields.each { |nf| result[field_type] << nf.name } if nested_field?(field)
    end
    result
  end

  def get_field_type(field)
    field.is_default_field? ? :default : :custom
  end

  def nested_field?(field)
    field.nested_field? || field.field_type.eql?('default_category')
  end

  def get_field_name(field)
    return "#{field.name}_id" if field.field_type.eql?('default_group') || field.field_type.eql?('default_department')
    return :owner_id if field.field_type.eql?('default_agent')
    return [change_body_attributes: [:description_html, :description]] if field.field_type.eql?('default_description')
    return multiselect_field_permit_keys(field) if field.all_multi_select_field?
    return [field.field_name, "#{field.field_name}_date", "#{field.field_name}_time"] if date_field?(field.field_type)
    field.name
  end

  def date_field?(field_type)
    field_type.eql?('custom_date') || field_type.eql?('default_planned_start_date') || field_type.eql?('default_planned_end_date')
  end

  def itil_change_fields
    current_account.safe_send("#{parent_module_name}_fields_from_cache").select { |field| !field.field_type.eql?('default_requester') && itil_change_requester_edit_field?(field) }
  end

  def itil_change_requester_edit_field?(field)
    field.field_options && field.field_options[:meta] && field.field_options[:meta][:visible_in_portal].eql?(true) && field.field_options[:meta][:editable_in_portal].eql?(true)
  end

  def render_business_rule_error
      init_change_business_rules(:new_form, :requester) if @_action_name == "create"
      respond_to do |format|
        format.html do
          if @_action_name == "create"
            @page_title = t('support.changes.submit_change')
            flash[:error] = @change.errors[:business_rules].first
            @change.errors.delete(:business_rules)
            set_portal_page :change_create
            render :new
          else
            flash[:error] = @br_err_msg
            redirect_to support_change_path({id: @change.display_id})
          end
        end
        format.nmobile { render json: { failure: true, errors: @change.errors.full_messages, business_rules_errors: @br_err_msg }.to_json }
        format.json { render json: { failure: true, errors: @change.errors.full_messages, business_rules_errors: @br_err_msg }.to_json }
      end
  end

  def build_attachments
    attachment_builder(@note, params[:itil_note][:attachments], nil )
  end

  def public_request?
    current_user.nil?
  end

  def verify_auth_token?
    !public_request?
  end

  def can_access_change
    access_denied unless current_account.portal_config?(:request_for_change) && current_user.user_allowed_req_groups?
  end

  def load_changes
    page = params[:page] || 1
    per_page = per_page_checker(params[:per_page].to_i)
    filter_current_user_departments
    changes = Change::Filter.filter_records(current_change_filter, current_user.id, department_filter )
    @changes = changes.from_non_archived_workspaces.from_portal_workspaces.includes(:owner, :itil_module_status, :responder).order(current_sort_order).paginate(page: page, per_page: per_page)
    @changes_hash = @changes.as_json(tailored_json: :true, methods: [:human_display_id, :freshness, :status_name, :active?, :responder_name], root: false, only: [:subject, :owner_id, :created_at, :display_id])
    @page_title = t("support.changes.filter_fields.#{@current_change_filter}")
  end

  def changes_json
    @changes.as_blueprint(view: :support, meta: page_meta_v2(@changes))
  end

  def per_page_checker(per_page_count = 10)
    per_page_count.between?(1, 10) ? params[:per_page] : 10
  end

  def current_change_filter
    @current_change_filter ||= set_cookie :wf_change_filter, DEFAULT_PORTAL_CHANGE_FILTER
  end

  def current_change_order
    @current_change_order ||= set_cookie :wf_change_order, Change::Filter::DEFAULT_SORT.to_s
  end

  def current_change_order_type
    @current_change_order_type ||= set_cookie :wf_change_order_type, Change::Filter::DEFAULT_SORT_ORDER.to_s
  end

  def current_sort_order
    (valid_sort_field?(current_change_order) && valid_order_type?(current_change_order_type)) ? "#{@current_change_order} #{@current_change_order_type}" : "#{Change::Filter::DEFAULT_SORT} #{Change::Filter::DEFAULT_SORT_ORDER}"
  end

  def current_department_filter
    dept_filter = params[:wf_change_dept_filter].presence || session[:wf_change_dept_filter].presence || Support::ChangesHelper::REQUESTED_BY_ME
    @current_dept_filter = session[:wf_change_dept_filter] = dept_filter.to_i
  end

  def filter_current_user_departments
    return unless filter_changes_by_department?
    current_department_filter
    user_departments_as_hash
  end

  def department_filter
    return [] unless filter_changes_by_department?
    dept_ids = []
    if  @current_dept_filter.eql?(Support::ChangesHelper::REQUESTED_BY_ALL)
      dept_ids = @user_associated_depts.keys
    elsif @user_associated_depts.key?(@current_dept_filter)
      dept_ids.push(@current_dept_filter)
    end
    dept_ids
  end

  def filter_changes_by_department?
    current_user.view_department_changes_in_portal?
  end

  def valid_sort_field?(field)
    Change::Filter::PORTAL_SORT_FIELDS_BY_KEY[field].present?
  end

  def valid_order_type?(order)
    Change::Filter::SORT_ORDER_FIELDS_BY_KEY[order].present?
  end

  def init_change
    build_item
    return unless action.eql?(:new)
    workspace_field = Account.current.change_fields_from_cache.detect { |f| f.name == 'workspace_id' }
    return @item unless workspace_field
    @item.workspace_id = default_ws_id(workspace_field)
  end

  def load_change
    @item = @change = current_account.itil_changes.from_non_archived_workspaces.from_portal_workspaces.find_by!(display_id: params[:id])
    access_denied and return unless change_permission?
    load_change_plan_fields
    load_change_assets
    load_change_attachments
  end

  def change_permission?
    @change.requester_id == current_user.id || can_view_change_assoc_with_department?
  end

  def can_view_change_assoc_with_department?
    current_user.view_department_changes_in_portal? && current_user.departments.map(&:id).include?(@change.department_id)
  end
  # rubocop:disable Layout/IndentationConsistency
  def load_change_plan_fields
    @planning_items = @change.workspace.change_planning_fields_from_cache.each_with_object([]) do |field, result_arr|
      plan_field = @change.safe_send(field.name)
      plan_attachments = plan_field.try(&:attachments) || []
      result_arr << {
        id: field.id, name: field.name, label: field.label, value: plan_field.description_html, attachments: plan_attachments
      } if plan_field.try(&:description).present? || plan_attachments.present?
    end
    # @maintenance_change_window = @change.change_window || [] # will be used later
  end
  # rubocop:enable Layout/IndentationConsistency

  def load_change_assets
    @change_assets = @change.config_items.exclude_archived_ws.select(:name).pluck(:name).compact if current_account.features_included?(:cmdb)
  end

  def load_change_attachments
    @change_attachments = @change.attachments
  end

  def verify_ci
    return if Account.current.itam_powered_from_device42?
    return if !( !Itil::ChangeField.attach_all?(current_account.id) && params.dig(:itil_change, :cmdb_requests_attributes, :item_ids).present? )
    item_ids = params[:itil_change][:cmdb_requests_attributes][:item_ids].split(',')
    config_items = current_account.config_items.where(id: item_ids, user: current_user.id).pluck(:id)
    params[:itil_change][:cmdb_requests_attributes][:item_ids] = (item_ids & config_items.map(&:to_s)).join(',')
  end

  def add_cc
    messages = []
    cc_emails = @change.cc_email;
    cc_emails = { cc_emails: [], fwd_emails: [] } if cc_emails.blank?
    prev_size = cc_emails[:cc_emails].size rescue 0
    return {success: false, messages: messages << I18n.t('change_cc_max_limit', size: Itil::ChangeConstants::MAX_EMAIL_COUNT)} if prev_size >= Itil::ChangeConstants::MAX_EMAIL_COUNT
    params_cc_emails = params['itil_change']['cc_email']['cc_emails'].split(/,/)
    new_emails = process_user_emails(params_cc_emails, cc_emails[:cc_emails])
    messages << I18n.t('emails_dropped_message', emails: h(@dropped_emails)) if @dropped_emails.present?
    member_emails = (params_cc_emails - @dropped_emails.to_s.split(',')).delete_if { |x| !valid_email?(x) }
    member_emails.uniq!
    return {success: false, messages: messages << I18n.t('change_cc_max_limit', size: Itil::ChangeConstants::MAX_EMAIL_COUNT)} if member_emails.size > Itil::ChangeConstants::MAX_EMAIL_COUNT
    @change.cc_email[:cc_emails] = member_emails
    @change.update_columns(cc_email: @change.cc_email)
    Itil::Notifier.send_with_sidekiq(:notify_cc_when_added_to_change, @change, new_emails) unless new_emails.empty?
    return {success: true, messages: messages << I18n.t('emails_added_to_cc')}
  end

  def process_user_emails(cc_emails, old_emails)
    cc_emails = cc_emails - old_emails rescue cc_emails
    cc_params_emails = valid_emails(current_account, cc_emails)
    @dropped_emails = cc_params_emails[:dropped_emails]
    permitted = cc_params_emails[:valid_emails]
    valid_new_emails = (permitted.is_a?(String) ? permitted.split(',') : Array(permitted).flatten).map(&:to_s)
    return valid_new_emails
  end

  #  update with respect to change
  def whitelist_change_params
    editable_fields = []
    fetch_editable_nested_field_names(editable_fields)
    params.delete(:cloud_file_attachments) if !current_account.installed_apps_hash[:dropbox] && !current_account.installed_apps_hash[:box]
    screen_non_editable_fields_recursively(params[:itil_change], editable_fields)
  end

  def fetch_editable_nested_field_names(editable_fields)
    current_portal.change_fields_from_cache.each do |field|
      next if !field.editable_in_portal? || Itil::ChangeField::SUPPORT_PROTECTED_ATTRIBUTES.include?(field)
      editable_fields.concat(field.nested_fields.map(&:name)) if field.like_nested_field?
      if field.field_type.eql?("custom_date".freeze) || field.field_name.start_with?("planned_")
        editable_fields.push(field.field_name + "_date".freeze)
        editable_fields.push(field.field_name + "_time".freeze)
      else
        editable_fields.push(field.field_name)
      end
    end
    editable_fields.push('name'.freeze, "attachments".freeze)
    editable_fields.push("cmdb_requests_attributes".freeze) if Helpdesk::TicketField.is_attach_ci_visible? Account.current
  end

  def screen_non_editable_fields_recursively(param_hash, editable_fields)
    return false if param_hash.nil?
    param_hash.delete_if do |key, val|
      if editable_fields.exclude? key
        if "custom_field_attributes".eql?(key)
          screen_non_editable_fields_recursively val, editable_fields
          false
        else
          true
        end
      end
    end
  end

  def default_ws_id(workspace_field)
    meta_opts = workspace_field.field_options[:meta]
    show_ws_field = meta_opts && meta_opts[:visible_in_portal] && meta_opts[:editable_in_portal]
    unless Account.current.multiple_portals_itsm_enabled?
      return show_ws_field ? Workspace.mode_based_workspace_id : Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
    end

    if !show_ws_field || (show_ws_field && Portal.current_or_main.it_like_workspaces_count == 1)
      Portal.current_or_main.first_mapped_it_like_ws&.display_id
    else
      Workspace.mode_based_workspace_id
    end
  end

  def sanitize_params
    unless Account.current.multiple_portals_itsm_enabled?
      return if params[:itil_change][:workspace_id].present?
      params[:itil_change][:workspace_id] = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
      return
    end

    workspace_field = Account.current.change_fields_from_cache.detect { |f| f.name == 'workspace_id' }
    params[:itil_change][:workspace_id] = default_ws_id(workspace_field)
  end

  def append_errors_for_flash
    return if @change.errors.blank?
    flash[:error] = @change.errors.full_messages.each_with_object([]) do |error_msg, result|
      result << '<li>' + error_msg + '</li>'
    end
  end
end
