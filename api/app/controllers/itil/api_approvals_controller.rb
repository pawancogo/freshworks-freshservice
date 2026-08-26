# frozen_string_literal: true
class Itil::ApiApprovalsController < ApiApplicationController
  include Ticket::TicketConcern
  include Itil::ApprovalHelperMethods
  include Helpdesk::Utils::LocaleMethods
  include ArchivalConcern
  include Itil::ApiApprovalsConstants

  APPROVAL_FIELDS = %w(approval_view approval_filter approval_status count remark)
  FILTER_APPROVAL_SERVICE_ENDPOINT = '/api/_/approvals-platform/approvals/filter-approvals'

  around_replica_for(actions: %i[index approval_content])
  before_action :api_set_locale, only: [:approval_list]
  before_action :check_valid_ticket, only: [:create, :update, :resend], unless: :private_api?
  before_action :set_notified_to, only: [:create], unless: :private_api?
  before_action :validate_params, only: [:create, :update, :approval_list]
  before_action :validate_filter_params, only: [:index, :filter_approval, :cab_members]
  before_action :check_cancellation_privilege, only: [:update, :cancel]
  before_action :sanitize_params, only: [:create, :resend, :update, :filter_approval]
  skip_before_action :load_object, only: [:approval_template, :create, :approval_list, :query_approval, :filter_approval, :cab_members, :service_owners, :group_members, :requester_group_members]
  skip_before_action :build_object, only: [:create]
  before_action :before_build_object, only: [:create]
  before_action :validate_workspace, only: [:create, :update]
  before_action :restrict_approval_content_access, only: [:approval_content]
  before_action :can_view_approval_content?, only: [:approval_content]
  before_action :approvable_item?, :load_query_approval, only: [:query_approval]
  before_action :validate_group_params, only: [:group_members, :requester_group_members]
  before_action :load_group_object, only: [:group_members]
  before_action :load_requester_group_object, only: [:requester_group_members]

  def approval_template
    @response_data = current_context.email_notifications.find_by(notification_type: Itil::EmailNotification::SERVICE_REQUEST_APPROVAL).get_agent_template(current_user).last.to_s
    render '/response', status: 200
  end

  def get_filter_param_value(key)
    case key
    when :status
      Itil::Approval::APPROVAL_KEYS_BY_TOKEN[params[key].to_sym]
    when :parent_id
      params[:parent].eql?('ticket') ? current_account.tickets.find_by(display_id: params[:parent_id]).id : current_account.itil_changes.find_by(display_id: params[:parent_id]).id
    else
      params[key]
    end
  end

  def filter_approval
    if Account.current.approvals_writes_to_service?
      response = fetch_filtered_approvals_from_service
      status_code, response_body = response.status, response.body
    else
      status_code, response_body = 200, fetch_filtered_approvals
    end
    render_data(response_body, status: status_code)
  end

  def index
    Account.current.approvals_writes_to_service? ? new_index_response : old_index_response
  end

  def filter_conditions
    (module_permission? || retrieve_approvals_for_mobile?) ? [] : approval_list_filter
  end

  def show
    Account.current.approvals_writes_to_service? ? new_show_response : old_show_response
  end

  def update
    Account.current.approvals_writes_to_service? ? new_update_response : old_cancel_response
  end

  def cancel
    Account.current.approvals_writes_to_service? ? new_cancel_response : old_cancel_response
  end

  def resend
    Account.current.approvals_writes_to_service? ? new_resend_response : old_resend_response
  end

  def approval_content
    @response_data = get_approval_content
    status = @response_data[:status] ? @response_data[:status] : 200
    render '/response', status: status
  end

  def create
    Account.current.approvals_writes_to_service? ? new_create_response : old_create_response
  end

  def query_approval
    Account.current.approvals_writes_to_service? ? render_view(blue_print, @cur_user_approval, 200, { view: :current_user_approval, root: :approvals }) : render_view(blue_print, @cur_user_approval, 200, { view: :current_user_approval, root: :approval })
  end

  # To list approvals from agent dashboard widget
  def approval_list
    items = approvals_json
    paginated_items = paginate_items(items)
    load_nested_associations(paginated_items)
    meta_info = { count: items.count } if params[:count]
    render_blueprint(paginated_items, { view: :agent_approval_widget, root: :approvals, meta: meta_info || {}, mobile_request: is_native_mobile? } )
  end

  def group_members
    agents = @group_item.agents.paginate(page: (params[:page] || 1).to_i, per_page: (params[:per_page] || 30).to_i)
    transform_members(approval_members: agents, total_count: agents.total_entries)
  end

  def requester_group_members
    requesters = @requester_group_item.requesters.visible.paginate(page: (params[:page] || 1).to_i, per_page: (params[:per_page] || 30).to_i)
    transform_members(approval_members: requesters, total_count: requesters.total_entries)
  end

  private

  def old_index_response
    view_options, include_mods, order_by = {}, [], :id
    if private_api?
      view_options = { view: :private_index, root: :approvals, meta: { triggerable_level: @item.triggerable_approval_level(@item), approval_type: @item.approval_type } }
      include_mods = [:approvable, :delegatee, user: [:avatar], member: [:avatar]]
    else
      view_options = { view: :public_api_show, root: :approvals }
      include_mods = [:delegatee, :user, :member]
      order_by = :created_at
    end
    approvals = @item.approvals.where(filter_conditions).includes(include_mods).order(order_by)
    render_view(blue_print, approvals, 200, view_options)
  end

  def new_index_response
    view_type = private_api? ? :private_index : :public_index
    result = ::Approval::ApprovalActionService.call(parent_obj: @item, options: {client_type: client_type, view: view_type}, action: :list_approvals)
    render_data(result.response, status: result.code)
  end

  def fetch_filtered_approvals
    approvals = get_public_filter_api_approval(params)
    filter_approvals, total_count = [paginate_items(approvals), approvals.count]
    response_hash = blue_print.render_as_hash(filter_approvals, { view: :approval_filter_view, root: :approvals })
    response_hash['total'] = total_count
    response_hash
  end

  def fetch_filtered_approvals_from_service
    response = ApprovalServiceProxy.new(
      request_method: :get,
      endpoint: FILTER_APPROVAL_SERVICE_ENDPOINT,
      params: params.dup.except('format', 'controller', 'action', 'version'),
      handler_type: :freshservice_approvals
    ).call
  end

  def client_type
    private_api? ? :private : :public
  end

  def old_create_response
    if !private_api? && @item.approval_status.eql?(::Approval::Record::Base::APPROVAL_STATUS_ID_BY_KEY[:requested])
      Rails.logger.tagged('public_request_approval_action') { Rails.logger.info("account_id=#{Account.current.id},approvable_id=#{@item.id},approvable_type=#{@item.class},approvable_approval_status=#{@item.approval_status},request_uid=#{Thread.current[:message_uuid]}") }
      redis_key = Itil::RedisKeys::API_V2_CREATE_APPROVAL_FOR_REQUESTED_APPROVABLE
      BaseRedis.sadd(redis_key, Account.current.id) unless BaseRedis.smembers(redis_key).include?(Account.current.id.to_s)
      Rails.logger.info("accounts using public api to merge approvals: #{BaseRedis.smembers(redis_key)}")
    end
    sr_approval(params)
    if private_api?
      approvals = @item.approvals.includes(:approvable, :delegatee, user: [:avatar], member: [:avatar]).nth_level(@next_approval_level)
      blueprint_opts = { view: :private_index, root: :approvals, meta: { triggerable_level: @item.triggerable_approval_level(@item), approval_status: @item.approval_status } }
    else
      approvals = @item.approvals.nth_level(@next_approval_level).find_by(member_id: params['approver_id'])
      blueprint_opts = { view: :public_api_show, root: :approval }
    end
    render_view(blue_print, approvals, 200, blueprint_opts)
  end

  def new_create_response
    approvers_present = restrict_self_approval
    if approvers_present
      view_type = private_api? ? :private_index : :public_show
      result = ::Approval::ApprovalActionService.call(params: params, parent_obj: @item, options: {client_type: client_type, view: view_type}, action: :create_approval)
      render_data(result.response, status: result.code)
    else
      render_request_error(:self_approval_error, 400)
    end
  end

  def old_cancel_response
    if @approval.cancel!
      view_opts = private_api? ? {view: :private_index, root: :approval, meta: {approval_status: @approval.approvable.try(:approval_status)}} : {view: :public_api_show, root: :approval}
      render_view(blue_print, @approval, 200, view_opts)
    else
      render_custom_errors(@approval)
    end
  end

  def new_update_response
    view_type = private_api? ? :private_index_v2 : :public_show
    action = private_api? ? :update_approval : :cancel_approval
    result = ::Approval::ApprovalActionService.call(params: params, parent_obj: @item, options: { client_type: client_type, view: view_type, private: private_api? }, action: action)
    render_data(result.response, status: result.code)
  end

  def new_cancel_response
    result = ::Approval::ApprovalActionService.call(params: params, parent_obj: @item, options: { client_type: client_type, view: private_view_type, private: private_api? }, action: :cancel_approval)
    render_data(result.response, status: result.code)
  end

  def old_show_response
    content = load_approval_content rescue {}
    @approval.email_content = content['content']
    render_view(blue_print, @approval, 200, { view: :public_api_show, root: :approval , action: action })
  end

  def new_show_response
    result = ::Approval::ApprovalActionService.call(params: params, parent_obj: @item, options: {client_type: client_type, view: :public_show}, action: :show_approval)
    render_data(result.response, status: result.code)
  end

  def old_resend_response
    content = load_approval_content rescue {}
    @approval.email_content = (content['content'].nil? ? content['content'] : (content['content'] + content['dynamic_placeholder'].to_s))
    render_custom_errors(@approval) and return unless @approval.send_reminder
    head :ok and return unless private_api?
    render_view(Itil::ApprovalBlueprint, @approval, 200, {view: :private_index, root: :approval})
  end

  def new_resend_response
    view_type = :private_show if private_api?
    result = ::Approval::ApprovalActionService.call(params: params, parent_obj: @item,
                                                  options: {client_type: client_type, view: view_type},
                                                  action: :send_reminder)
    head :ok and return unless private_api?
    render_data(result.response, status: result.code)
  end

  def approval_list_filter
    @approval_list_filter ||= "delegatee_id = #{current_user.id} OR member_id = #{current_user.id}"
  end

  def sanitize_params
    return if private_api? || action.eql?(:filter_approval) && Account.current.approvals_writes_to_service?
    # Cannot sanitize params[:approval][:email_content] because it's got html content. However, it must be sanitized when coming from public_api in future.
    approval = Itil::ApprovalDelegator.new(params)
    render_custom_errors(approval, true) and return unless approval.valid?
  end

  def check_privilege
    # query_approval approve/reject action in SLA donot require check_privilege.
    unless private_update_api? || query_approval? || public_fetch_api? || mobile_request_for_index? || mobile_request_for_approval_list?
      return false unless super # break if there is no enough privilege.
    end
    return true if skip_load_parent?
    return false if !load_parent
  end

  def check_cancellation_privilege
    return if Account.current.approvals_writes_to_service?
    render_request_error :access_denied, 403 and return unless cancel_permission?
  end

  def cancel_permission?
    current_user.is_admin? || current_user.is_account_admin? || privilege?(:cancel_ticket_approvals, @item) || @approval.user_id.eql?(current_user.id)
  end

  # Public endpoint supported only for tickets module
  def public_fetch_api?
    !private_api? && [:index, :show, :filter_approval].include?(action)
  end

  def check_valid_ticket
    render_request_error(:cannot_perform_action_on_deleted_ticket, 403) and return if @item.deleted?
  end

  def validate_workspace
    return if private_update_api?

    edit_privilege = module_name.eql?('ticket') ? :edit_ticket_properties : :edit_changes
    render_request_error :access_denied, 403 unless api_current_user.privilege?(edit_privilege, @item, options: { workspace_id: @item.workspace_id })
  end

  def restrict_approval_content_access
    render_data({ message: 'Refresh the page to access approval content' }, status: 403) if Account.current.approvals_writes_to_service?
  end

  def can_view_approval_content?
    @approval.can_be_approved_by?(current_user) || (load_parent && owned_by_parent)
  end

  def owned_by_parent
    log_and_render_404 if @item.approvals.by_service_id_or_id(id: @approval.id_with_fallback).first.blank?
  end

  def validate_filter_params
    return if action.eql?(:filter_approval) && Account.current.approvals_writes_to_service?
    super(filter_params)
    return unless action.eql?(:filter_approval) || action.eql?(:cab_members)
    return render_request_error(:missing_filter_params, 400, fields: PUBLIC_FILTER_API_MANDATORY_FIELDS) if action.eql?(:filter_approval) && params.slice(*PUBLIC_FILTER_API_MANDATORY_FIELDS).blank?
    approval_filter = Itil::ApprovalValidation.new(params)
    return render_custom_errors(approval_filter, true) if !approval_filter.valid?
    true
  end

  def validate_group_params
    approval_filter = Itil::ApprovalValidation.new(params)
    render_custom_errors(approval_filter, true) unless approval_filter.valid?
  end

  def filter_params
    action.eql?(:filter_approval) ? PUBLIC_FILTER_API_FILEDS : INDEX_FIELDS
  end

  def load_object
    return if Account.current.approvals_writes_to_service?
    @approval = scoper.by_service_id_or_id(id: params[:id]).first
    raise ActiveRecord::RecordNotFound if @approval.blank?
    render_request_error :access_denied, 403 if !private_api? && !module_permission? && (action.eql?(:update) || action.eql?(:resend) || (!@approval.member_id.eql?(current_user.id) && !@approval.delegatee_id.eql?(current_user.id)))
  end

  # load_object is currently invoked for :cancel, :resend, :approval_content, (:update, :show - public api alone). Ideally load object call should be scoped through the parent entity. We need to implement the same for private ember member end points too.
  def scoper
    (@item.present? && !private_api?) ? @item.approvals : current_account.approvals
  end

  def load_parent
    @item = fetch_parent_object
    log_and_render_404 and return unless @item
    permission = check_permission?
    render_request_error :access_denied, 403 unless permission
    permission
  end

  def fetch_parent_object
    fetch_parent_ticket || fetch_archived_entity(params[:ticket_id], true, true)
  end

  def check_permission?
    if query_approval? || action.eql?(:approval_content)
      safe_send("view_#{module_name}_permission?")
    else
      user_can_view_approval_list? || private_update_api?
    end
  end

  def module_permission?
    instance_variable_get("@has_#{module_name}_permission")
  end

  def view_ticket_permission?
    verify_ticket_permission(api_current_user, @item, false)
  end

  def user_can_view_approval_list?
    # When flag is enabled, permission check is evaluated in microservice end for public_or_mobile_index
    return true if Account.current.approvals_writes_to_service? && public_or_mobile_index?
    @has_ticket_permission = view_ticket_permission?
    @has_ticket_permission || (public_or_mobile_index? && user_in_approval_list?)
  end

  def public_or_mobile_index?
    (action_name == 'index') && (!private_api? || is_native_mobile?)
  end

  def retrieve_approvals_for_mobile?
    mobile_request_for_index? && user_can_view_approval_list?
  end

  def mobile_request_for_index?
    return @mobile_request_for_index if defined? @mobile_request_for_index
    @mobile_request_for_index = (action_name == 'index' && is_native_mobile?)
  end

  def mobile_request_for_approval_list?
    return @mobile_request_for_approval_list if defined?(@mobile_request_for_approval_list)
    @mobile_request_for_approval_list = (action_name == 'approval_list' && is_native_mobile?)
  end

  def user_in_approval_list?
    @user_in_approval_list ||= @item.approvals.where(approval_list_filter).exists?
  end

  def load_archive_supported_actions
    [:index, :show]
  end

  def archival_scoper
    current_account.archived_tickets.request_type_tickets
  end

  def fetch_parent_ticket
    return nil if !params.key?(:ticket_id)
    current_account.tickets.request_type_tickets.find_by(display_id: params[:ticket_id])
  end

  def blue_print
    Itil::ApprovalBlueprint
  end

  def skip_load_parent?
    private_api? ? [:approval_template, :approval_list, :approval_content].include?(action) : [:filter_approval].include?(action)
  end

  def validate_params
    permitted_fields = (private_api? && %i(create update).include?(action)) ? "PRIVATE_API_#{action.to_s.upcase}_FIELDS" : "#{action.to_s.upcase}_FIELDS"
    action.eql?(:approval_list) ? params.permit(*ApiConstants::DEFAULT_INDEX_FIELDS, APPROVAL_FIELDS) : params[cname].permit("Itil::ApiApprovalsConstants::#{permitted_fields}".constantize)
    params[:module_name] = module_name if private_api? && action.eql?(:create)
    approval = Itil::ApprovalValidation.new(params)
    render_custom_errors(approval, true) unless approval.valid?
  end

  def pending_approvals
    all_active_approvals(current_filter).requested_approvals
  end

  def historic_approvals
    all_active_approvals(current_filter).responded_approvals
  end

  def all_active_approvals(approvable_type)
    Itil::Approval.includes(:approvable).agent_view_approvals(current_user.id, approvable_type)
  end

  def current_filter
    approvable_types = Itil::Approval::APPROVAL_FILTER_BY_KEY[params[:approval_filter] || Itil::Approval::DEFAULT_APPROVAL_FILTER_VIEW ]
    approvable_types -= Itil::Approval::APPROVAL_FILTER_BY_KEY['change'] if BaseRedis.sorted_key_exists(Itil::RedisKeys::ITIL_MODULES_DATA_DROP, current_account.id)
    approvable_types
  end

  def current_view
    params[:approval_view] || Itil::Approval::DEFAULT_APPROVAL_VIEW
  end

  def sort_order
    params[:order_type] || Itil::Approval::DEFAULT_APPROVAL_SORT_ORDER
  end

  def sort_by_field
    params[:order_by] || Itil::Approval::DEFAULT_APPROVAL_SORT_BY_FIELD
  end

  def approvals_json
    if sort_by_field.eql?(Itil::Approval::DEFAULT_APPROVAL_SORT_BY_FIELD)
      safe_send("#{current_view}_approvals").order(sort_by_field => sort_order)
    else
      join_query = []
      sort_order_param = []
      scope_name = current_view.eql?(Itil::Approval::DEFAULT_APPROVAL_VIEW) ? :requested_approvals : :responded_approvals
      current_filter.each do |approvable_type|
        join_query << "LEFT JOIN #{Itil::Approval::TABLE_NAMES_BY_CLASS[approvable_type]} on itil_approvals.approvable_id = #{Itil::Approval::TABLE_NAMES_BY_CLASS[approvable_type]}.id AND itil_approvals.account_id = #{Itil::Approval::TABLE_NAMES_BY_CLASS[approvable_type]}.account_id AND itil_approvals.approvable_type = '#{approvable_type}'"
        sort_order_param << "#{Itil::Approval::TABLE_NAMES_BY_CLASS[approvable_type]}.#{sort_by_field}"
      end
      Itil::Approval.joins(join_query.join(' ')).agent_view_approvals(current_user.id, current_filter).safe_send(scope_name).order(Arel.sql("coalesce(#{sort_order_param.join(',')}) #{sort_order}"))
    end
  end

  def render_blueprint(item, options = {}, status = 200)
    @json_response = blue_print.render(item, view: options[:view], root: options[:root], meta: options[:meta], mobile_request: options[:mobile_request])
    render '/json_response', status: status
  end

  def load_nested_associations(approvals)
    approvals_by_type = approvals.index_by(&:approvable_type)
    Itil::Approval::PRELOAD_APPROVAL_ASSOCIATIONS_BY_MODULE.each do |module_name, associations|
      preload_associations = associations
      preload_associations |= [:requester] if is_native_mobile?
      records = approvals_by_type[module_name]
      ActiveRecord::Associations::Preloader.new(records: Array(records), associations: { approvable: preload_associations }).call if records.present?
    end
  end

  def before_build_object
    Account.current.approvals_writes_to_service? ? params.merge!(params[cname]) : (params[:approval] = params[cname])
    params.extract!(:api_approval)
  end

  def query_approval?
    @query_approval ||= current_action?('query_approval')
  end

  def approvable_item?
    json_response and return unless @item.active? && !is_assumed_user? && !@item.spam? && !@item.closed?
  end

  def load_query_approval
    Account.current.approvals_writes_to_service? ? load_new_query_approval_response : load_old_query_approval_response
  end

  def load_old_query_approval_response
    @cur_user_approval = @item.approvals.find_by(member_id: current_user.id, level_id: @item.approval_level)
    json_response and return if @cur_user_approval.nil? || !Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested].eql?(@cur_user_approval.approval_status)
  end

  def load_new_query_approval_response
    @cur_user_approval = new_query_approval
    json_response and return if @cur_user_approval.blank?
  end

  def new_query_approval
    req_body = {
      scopes: [
        {
          name: 'approvals_in_latest_chain',
          arguments: {
            approvable_id: @item.id,
            approvable_type: @item.class.to_s
          }
        },
        {
          name: 'requested_approvals',
          arguments: {}
        },
        {
          name: 'conditions_by_and_operator',
          arguments: {
            conditions: [{ attribute_name: 'member_id', value: current_user.id, symbol: 'eq' }]
          }
        }
      ]
    }
    approvals_resp = ::Approval::ApprovalActionService.call(parent_obj: @item, params: req_body, action: :filter_multiple_approvals)
    approvals_resp.success? ? Approval::Record::List.call(response: approvals_resp.response[:approvals]) : []
  end

  def set_notified_to
    params['api_approval'].delete('email_content') if params['api_approval']['email_content'].blank?
    approver_id = params['api_approval'].delete('approver_id')
    params['api_approval']['notified_to'] = [approver_id] if approver_id
  end

  def error_options_mappings
    (!private_api?) ? Itil::ApiApprovalsConstants::FIELD_MAPPINGS : {}
  end

  def set_custom_errors(item = @item)
    ErrorHelper.rename_error_fields(Itil::ApiApprovalsConstants::FIELD_MAPPINGS, item) if !private_api?
  end

  def json_response(resp_hash = {}, status = 200)
    resp_hash ||= {}
    @json_response = resp_hash.to_json
    render '/json_response', status: status
  end

  def module_name
    'ticket'
  end

  def restrict_self_approval
    notified_approvers = params[:notified_to]
    notified_approvers.delete(current_user.id) if !(current_user.privilege?(:view_admin) && current_user.privilege?(:admin_tasks)) && notified_approvers.include?(current_user.id) && current_account.block_self_approvals?
    notified_approvers.present?
  end

  def transform_members(approval_members:, total_count:)
    selected_members = selected_approval_members(approval_group_id: params[:approval_group_id])
    members = approval_members.each_with_object([]) do |agent, members|
      members << { name: agent.name, id: agent.id, selected: selected_members.include?(agent.id), email: agent.email }
    end
    meta_info = { count: total_count, page: (params[:page] || 1).to_i, per_page: (params[:per_page] || 30).to_i }
    render_data({ approval_users: members, meta: meta_info })
  end

  def selected_approval_members(approval_group_id:)
    return [] unless approval_group_id.present? && current_account.parallel_approvals?
    ::Approval::Group::MembersList.new(approval_group_id: approval_group_id, page: 1, per_page: 100).call
  end

  def load_group_object
    @group_item = current_account.groups.find_by(id: params[:group_id])
    render_errors({ group_id: :invalid_group_id }) if @group_item.blank?
  end

  def load_requester_group_object
    @requester_group_item = current_account.requester_groups.find_by(id: params[:requester_group_id])
    render_errors({ requester_group_id: :invalid_requester_group_id }) if @requester_group_item.blank?
  end

  def private_view_type
    Account.current.parallel_approvals? ? :private_index_v2 : :private_show
  end

  def private_update_api?
    private_api? && action.eql?(:update)
  end
end
