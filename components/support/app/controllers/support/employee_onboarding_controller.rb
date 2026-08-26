class Support::EmployeeOnboardingController < SupportController
  
  include Import::EmployeeOnboarding::ImportMethods
  include SupportOnboardingControllerMethods
  include OnboardingInvite
  include JwtUtil
  include ImportUtil
  include Itil::OthersRedis
  include BusinessRules::ExecControllerMethods
  include OnboardingLookupHelper
  helper SupportTicketControllerMethods
  helper Support::TicketsHelper
  helper_method :requests_created_by

  before_action :require_feature
  before_action :require_enable, only: [:new, :create, :show_import]
  before_action :load_redis_key, :fetch_import_status, only: [:status_message, :bulk_import ]
  before_action :set_default_actor, only: [:new, :show, :process_file, :download_csv, :fetch_items]
  before_action :load_request, :check_owner, only: [:show, :cancel, :send_reminder]
  before_action :load_form, only: [:new, :show, :process_file, :download_csv]
  before_action :get_status, only: [:index, :fetch_requests]
  before_action :build_onboarding_request, :parse_params, only: [:create]
  before_action :permit_params, if: :allowed_permit_action?
  before_action :load_request_details, :reminder_status, only: [:show]
  before_action :load_employee_onboarding_import, only: [ :show_import ]
  before_action :load_currency, only: [:show, :new]
  before_action :run_br_validation, only: [:create]
  before_action :filtered_fields, only: [:process_file]


  def index
    @time_zone = current_user.time_zone || Account.current.time_zone
    load_user_requests
    preload_lookup_fields(@onboarding_requests)
    respond_to do |format|
      format.html { set_portal_page :employee_onboarding }
      format.json { render json: onboarding_requests_json }
    end
  end
  
  def new
    initialize_business_rules
    set_portal_page :employee_onboarding_new
  end
  
  def show
    handle_business_rule_hidden_fields
    if @onboarding_request.awaiting? 
      set_portal_page :employee_onboarding_view
    elsif @onboarding_request.cancelled?
      redirect_to support_employee_onboarding_index_path 
    else 
      handle_other_status_path
    end
  end
  
  def create
    # handle case when unselected section field data can also be passed
    # Even when there are no fields or items, params[:actor_data_attributes] will have the form: "{\"field_data\":[],\"item_data\":{}}"
    if @onboarding_request.save
      flash[:notice] = t('support.employee_onboarding.flash_msg.req_success')
      redirect_to support_employee_onboarding_path(@onboarding_request.reload)
    else 
      flash[:notice] = t('support.employee_onboarding.flash_msg.req_failure')
      redirect_to new_support_employee_onboarding_path
    end
  end

  # Note: URLs might be revisited - Priya
  def fetch_items
    fetch_actor_items
    render json: {items: @items}
  end

  def send_reminder
    status_msg = ""
    if current_account.emp_onboarding_enabled?
      @onboarding_request.send_reminder(params[:actor].to_i) 
      status_msg = I18n.t("support.employee_onboarding.index.reminder_sent")
    end
    render :json => {message: status_msg}
  end
  
  def cancel
    @onboarding_request = scoper.find_by_param(params[:id],current_account)
    @onboarding_request.status = STATUS[:cancelled]
    if @onboarding_request.save
      flash[:notice] = t('support.employee_onboarding.flash_msg.cancel_req_success')
    else
      flash[:notice] = t('support.employee_onboarding.flash_msg.cancel_req_failure')
    end
    redirect_to support_employee_onboarding_index_path
  end

  def fetch_requests
    load_user_requests
    preload_lookup_fields(@onboarding_requests)
    respond_to do |format| 
      format.html {
        render :partial => "onboarding_tickets_page"
      }
      format.js
    end
  end

  def show_import # only bulk import per account
    template = @emp_onboarding_import ? "import_status" :  "import_new"
    render :json => {:success => true, :content => render_to_string(:partial => template)}
  end

  def bulk_import # step 2 submit action
    enqueue_job  if fields_mapped?(:employee_onboarding)
  end

  def status_message
    import_status = get_others_hash_key(@redis_key,:import_in_progress)
    render :json => { :success => true, :status => ("true".eql? import_status) , :import_status => @current_status, :failed_details => @failed_details }
  end

  def download_csv
    form = onboarding_form.actor_form(@actor_id)
    @fields = form.active_fields_with_section.to_json
    send_data build_csv_content, :disposition => "attachment; filename=employee_onboarding.csv", :content_type => 'application/octet-stream'
  end

  def process_file # step 1 submit action
    begin
      store_file(:employee_onboarding)
      read_file session[:employee_onboarding][:file_path], true, true, true
      session[:employee_onboarding][:csv_count] = @rows.size
      if @rows.size < 1
        show_error(t(:'cmdb.import.flash.empty_file'))
      elsif @rows.size > 100
        show_error(t(:'cmdb.import.flash.file_records_restriction'))
      elsif @rows[0].any? {|e| e.blank?}
        show_error(t(:'cmdb.import.flash.file_header_error'))
      else
        load_form_items(true)
        @items = (@items.present? ? @items : []).to_json
        render :json => { :success => true, :content => render_to_string(:partial => "import_map_fields", :locals => {}) }
      end
    rescue => e
      NewRelic::Agent.notice_error(e, custom_params: { error_msg: e.message })
      error_msg = (e.message == FILE_SIZE_ERROR) ? show_error(t(:'cmdb.import.flash.file_size_greater')) : show_error(t(:'cmdb.import.flash.wrong_format'))
    end
  end

  private

  def handle_other_status_path
    if @onboarding_request.ticket.present?
      redirect_to support_ticket_path(@onboarding_request.ticket)
    else
      redirect_to support_employee_onboarding_index_path
    end
  end

  def filtered_fields
    fields = JSON.parse(@fields)
    # In the following iteration, we aim to exclude content/attachment fields. At least one action will occur: either rejecting the dynamic section's content/attachment field or the content/attachment field in the form.
    fields.reject! do |field|
      field['fields'].reject! { |nested_field| static_rich_text_or_attachment?(nested_field) } # We are trying to reject content/attachment fields within the dynamic section.
      static_rich_text_or_attachment?(field) # we are trying to exclude the current field during iteration, if that is a content/attachment field.
    end
    @fields = fields.to_json
  end

  def static_rich_text_or_attachment?(field)
    field['type'] == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text] || field['type'] == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment]
  end

  def allowed_permit_action?
    [:create].include?(action_name.to_sym)
  end

  def accessible_permit_keys
    [{field_data: [:id, :name, :label, :type, :value, {field_options: {}}, {value: []}, :datasource, :text, :options, :value_date, {options_meta: [:id, :name, :label, :type, :value]}]}, {item_data: {}}]
  end

  def permit_cname
    'actor_data_attributes'
  end

  def enqueue_job
    params.merge!(file_path: @file_location)
    SidekiqWorker.enqueue(Import::EmployeeOnboarding, params)
    reset_redis_keys(@items_count-1, current_user.id)
    current_account.create_employee_onboarding_import({:status => 1})
    @current_status = {}
    render :json => {:success => true, :content => render_to_string(:partial => "import_status", :locals => {})}
  end

  def show_error(error_msg)
    session.delete(:employee_onboarding)
    render body: error_msg, status: :bad_request and return
  end

  def require_enable
    return if current_account.emp_onboarding_enabled? && onboarding_form.active_users.any?
    flash[:notice] = t('support.employee_onboarding.flash_msg.new_req')
    redirect_to support_employee_onboarding_index_path
  end

  def load_redis_key
    @redis_key = Redis::RedisKeys.key(:employee_onboarding_import, current_account.id)
    @failure_redis_key = Redis::RedisKeys.key(:employee_onboarding_import_failure, current_account.id)
  end

  def fetch_import_status
    @current_status = get_redis_keys
    @failed_details = get_others_redis_list(@failure_redis_key)
    user_id = get_others_hash_key(@redis_key,:user)
    @import_agent = current_account.all_users.find_by(id: user_id) if user_id
  end

  def reset_redis_keys(total_records, user_id)
    set_others_hash_keys(@redis_key,[:total,total_records,:added,0,:updated,0,:failed,0,:user,user_id,:import_in_progress,true])
    remove_others_redis_key(@failure_redis_key)
  end

  def get_redis_keys
    import_status = get_others_hash_keys(@redis_key)
    {
      :total => import_status["total"] || 0,
      :added => import_status["added"] || 0,
      :updated => import_status["updated"] || 0,
      :failed => import_status["failed"] || 0
    }
  end

  def load_employee_onboarding_import
    @emp_onboarding_import = current_account.employee_onboarding_import
  end

  def check_owner
    access_denied unless current_user.admin_tasks || (@onboarding_request.requester_id == current_user.id)
  end

  def onboarding_requests_json
    options = {
      view: :support,
      root: :onboarding_requests,
      meta: page_meta_v2(@onboarding_requests)
    }
    EmployeeOnboarding::RequestBlueprint.render_as_json(@onboarding_requests, options)
  end

  def run_br_validation
    return if business_rules_params[:requested_item_values].blank?

    validate_business_rules(
      :requester,
      :new_form,
      business_rules_params,
      nil,
      current_account.service_requests.new,
      false,
      nil,
      {context: :employee_onboarding}
    )
  end

  def render_business_rule_error
    respond_to do |format|
      format.html do
        if (@action || @_action_name.to_sym) == :create
          flash[:error] = @br_err_msg
          redirect_to new_support_employee_onboarding_path
        end
      end
      format.nmobile { render json: {failure: true, errors: @br_object.errors.full_messages, business_rule_errors: @br_err_msg}, status: :unprocessable_entity }
      format.js  { render json: {errors: @br_object.errors, business_rules_errors: @br_err_msg}, status: :unprocessable_entity }
      format.json { render json: {failure: true, errors: @br_object.errors.full_messages, business_rule_errors: @br_err_msg}, status: :unprocessable_entity }
    end
  end

  def initialize_business_rules
    init_service_request_business_rules(
      :new_form,
      :requester,
      context: :employee_onboarding, item_ids: item_ids_for_business_rules
    )
  end

  def item_ids_for_business_rules
    return [] unless current_account.service_catalog_enabled?
    item_ids_from_onboarding_kits
  end

  def item_ids_from_onboarding_kits
    items_from_kits(current_account.employee_onboarding_form.form_data, true).dig(:item_ids).map(&:to_s)
  end

  def handle_business_rule_hidden_fields
    return unless current_account.business_rules_enabled? && business_rules_item_data[:requested_item_values].present?
    exclude_hidden_fields_from_items
  end

  def br_hidden_item_fields
    @_br_hidden_item_fields ||= business_rules_item_data[:requested_item_values].each_with_object({}) do |(item_id, values), output|
      output[item_id] = eob_item_hidden_fields(item_id, values)
    end
  end

  def exclude_hidden_fields_from_items
    @items.each do |item|
      item_hidden_fields = br_hidden_item_fields[item[:id].to_s]

      item[:fields].select! do |field|
        field[:fields].select! do |inner_field|
          item_hidden_fields.exclude?(inner_field[:name])
        end if field.dig(:field_options, :isSection).eql?("true")

        item_hidden_fields.exclude?(field[:name])
      end
    end
  end
end
