class Itil::ItTasksController < ApplicationController

  include HelpdeskControllerMethods
  include Mobile::Controllers::Itil::ItTask  
  include Itil::Permissions
  include Itil::OthersRedis
  include ::FreshreleaseConfig
  include Freshrelease::FreshreleaseUtil
  include Itil::ItTasksHelper
  include PagySupportMethods
  include ArchivalConcern


  skip_before_action :load_item
  alias :load_task :load_item
  skip_before_action :build_item
  alias :build_task :build_item

  before_action :load_params_for_api, only: [:create, :update, :index, :show, :destroy, :mark_as_completed], if: :api_call?
  before_action :load_parent, only: [:create, :index, :destroy]

  before_action :verify_manage_tasks, only:  [:create, :destroy]
  before_action :load_task_for_module, only: [ :show, :update, :destroy, :mark_as_completed, :edit_task,
                                                 :get_task_agent]
  before_action :set_task_parent_mod, only: [:index, :show, :update, :destroy, :create, :mark_as_completed]
  before_action :set_add_to_google, only: [:create, :update]
  before_action :permit_params, :assign_and_clean_params, only: [:create, :update]
  before_action :verify_scope_permission, only: [:index]
  
  before_action :verify_update_permission, only: [:update, :mark_as_completed], unless: :allowed_to_edit_tasks?

  before_action :verify_show_permission, only: [:show], unless: :allowed_to_edit_tasks?
  before_action :complete_task, only: [:my_task_completed, :complete_dialog_task]
  before_action :load_my_tasks, only: [:my_tasks]
  before_action :set_native_mobile, only: [:index, :show, :my_tasks, :new, :edit, :create, :update, :destroy, :mark_as_completed]
  before_action :allow_filters, only: [:filter, :task_dashboard]
  before_action :set_manual_ola, only: [:update], if: -> { does_manual_ola_needs_to_be_active? }
  before_action :restrict_user_id_from_params, only: [:update]
  
  TASK_MODULE_TYPES = %w(tickets problems changes releases itil_changes).freeze

  MANAGE_TASKS_ROLES = %w(project_member project_admin account_admin).freeze

  def index
    respond_to do |format|
        format.html {}
        format.js {}
        format.json {
          @tasks = @item.nil? ? current_account.itil_tasks.exclude_archived_ws.my_tasks(current_user) : @item.itil_tasks.exclude_archived_ws
          array = []
          @tasks = @tasks.order('itil_tasks.stack_rank asc')
          @tasks.each { |task| 
            #Removing the root node, so that it conforms to JSON REST API standards
            array << task.as_json['it_task']
          }
          render :json => array
        }
        format.nmobile {          
          array = []          
          @tasks = @item.itil_tasks.exclude_archived_ws.latest.includes([:owner , :user]) if @item
          @tasks = @tasks.unscope(:order).order('itil_tasks.stack_rank asc') if @tasks
          @tasks.each { |task| 
            array << task.to_mob_json_index['it_task']
          }
          render :json => { :tasks => array }
        }
    end
  end

  def filtered_index
    head :not_found and return unless current_account.workload_management_enabled?
    tasks = current_account.safe_send(table_name).excluded_tasks.permissible(current_user).includes(:owner, :group)
    items = fetch_matching_tasks(tasks, filter_type)
    if private_api? && count_only?
      @response_data = { count: items.count }
      render "/response" and return
    end
    @pagy, @items = pagy_countless(items, page: page, items: per_page)
    @response_data = { data: Itil::ItTaskBlueprint.render_as_hash(@items, view: :private_api_show) }
    @response_data[:has_next] = @pagy.next.present?
    render "/response"
  end

  def filter
    filter = params[:filter_name].to_sym
    filter_on = params[:on]
    loaded_fr_tasks = params[:loaded_fr_tasks].to_i
    loaded_fs_tasks = params[:loaded_fs_tasks].to_i
    current_page = (params[:page] || 1).to_i
    page_size = 10
    fetch_size = page_size * 2 # we fetch twice the page size to know in advance that there are more pages.

    local_scope = current_account.itil_tasks.exclude_archived_ws
    if !current_account.features_included?(:project) || sorted_key_exists(Itil::RedisKeys::PROJECT_DATA_DROP, current_account.id) || sorted_key_exists(Itil::RedisKeys::ITIL_MODULES_DATA_DROP, current_account.id)
      permissible_modules = Itil::ItTask.permissible_taskable_types(current_account)
      permissible_modules << TicketConstants::ARCHIVED_TICKET_MODEL if current_account.ticket_archival?
      local_scope = local_scope.by_module(permissible_modules)
    end

    params[:applied_filters] = cleanse_filters(params[:applied_filters]) unless params[:applied_filters].blank?
    if filter == :completed
      local_scope = local_scope.completed_tasks.where(params_hash(params[:applied_filters]))
    else
      local_scope = local_scope.non_completed_tasks.send(filter).where(params_hash(params[:applied_filters]))
    end
    case filter_on
      when :myticketstasks
        tickets_not_closed = current_account.tickets.visible.not_closed.where(responder_id: current_user.id).pluck(:id)
        local_scope = local_scope.where(taskable_id: tickets_not_closed, taskable_type: 'Helpdesk::Ticket'.freeze)
      when :mytasks
        local_scope = local_scope.mytasks(current_user)
      when :mygrouptasks
        unless params[:applied_filters].include?("group_id")
          local_scope = local_scope.where(group_id: agent_group_ids)
        end
      when :alltickettasks
        local_scope = get_scope_for_tickets(local_scope, 'helpdesk_tickets', 'id', 'Helpdesk::Ticket')
      when :allarchivedticketstasks
        local_scope = get_scope_for_tickets(local_scope, 'ticket_archived_data', 'ticket_id', TicketConstants::ARCHIVED_TICKET_MODEL)
      when :allchangetasks
        local_scope = local_scope.joins("INNER join itil_changes on itil_changes.id=itil_tasks.taskable_id AND itil_tasks.taskable_type = 'Itil::Change'").where(Workspace::PermissibleQuery::Tasks.build(current_user, :itil_changes, :view_changes))
    end

    order_string = (filter == :upcoming) ? "due_date ASC" : "due_date DESC"
    local_scope = local_scope.order(order_string).limit(fetch_size).offset(loaded_fs_tasks)

    # convert the tasks from freshservice and freshrelease into a common format to be consumed by the UI
    fs_tasks = []
    local_scope.includes(:group, :owner).each do |itil_task|
      fs_tasks << transform_fs_task(itil_task)
    end

    # handle freshrelease tasks
    # tasks should be visible in task dashboard for both freshrelease V2 and new gen project mgmt.
    freshrelease_app = (current_account.features_included?(:freshrelease) || current_account.features_included?(:fr_project)) && current_account.fr_app.present?

    filters_eligible_for_fr = params[:applied_filters].blank? || params[:applied_filters]['group_id']&.include?(nil)
    fr_tasks = {with_due_by: [], without_due_by: []}

    if freshrelease_app && (filter_on == :mytasks && filters_eligible_for_fr)
      fr_domain = freshrelease_domain
      fr_base_url = "https://#{fr_domain}/"
      # -1 id signifies the current user in Freshrelease
      fr_tasks = freshrelease_tasks(fetch_size, filter, fr_domain, FRESHRELEASE_FILTER_CONSTANTS[:current_user], loaded_fr_tasks)
      fr_tasks[:with_due_by].map! do |fr_task|
        transform_fr_task(fr_task, fr_base_url)
      end
      fr_tasks[:without_due_by].map! do |fr_task|
          transform_fr_task(fr_task, fr_base_url)
      end
    end

    adapted_tasks_list = merge_tasks(fs_tasks, fr_tasks[:with_due_by], filter == :upcoming)
    adapted_tasks_list.concat(fr_tasks[:without_due_by])

    @tasks = adapted_tasks_list.paginate(per_page: page_size, page: 1)

    delta_fr = @tasks.select { |task| task[:taskable_type].eql?('Freshrelease'.freeze) }.length
    delta_fs = @tasks.length - delta_fr

    @pagination = {
      total_pages: (@tasks.total_pages > 1) ? current_page + 1 : current_page,
      per_page: page_size,
      current_page: current_page,
      loaded_fs_tasks: loaded_fs_tasks + delta_fs,
      loaded_fr_tasks: loaded_fr_tasks + delta_fr
    }

    render(partial: "/itil/it_tasks/dashboard/tasks_dashboard_list", object: @tasks, as: "tasks")
  end

  def new
    respond_to do |format|      
      format.nmobile {
        render :json => { :task_properties => task_form_properties }
      }
    end
  end

  def edit 
    @task = current_account.itil_tasks.find(params[:id])
    respond_to do |format|      
      format.nmobile {
        render json: { task_properties: task_form_properties(workspace: @task.workspace) }
      }
    end
  end

  def destroy
    result = Task::TaskActionService.call(item: @task, parent_obj: @item, action: :delete, options: request_options)
    respond_to do |format|
      format.js {}
      format.json do
        if result.success
          render json: :deleted
        else
          render json: {failure: true, errors: result.item.errors.full_messages.to_sentence}
        end
      end
      format.nmobile do
        if result.success
          render json: {success: true}
        else 
          render json: {success: false}
        end
      end
    end
  end

  def update
    result = Task::TaskActionService.call(item: @task, task_params: params_hash(params[cname]), parent_obj: @item, action: :update, options: request_options)
    set_task_object_from_result(result)
    respond_to do |format|
      format.js do
        if result.success
          if params[:my_task].present?
            render json: result.item.as_json
            # render :partial => "/itil/it_tasks/update_my_task", :locals => { :item => @task }
          else
            render partial: '/itil/it_tasks/update_task', locals: { item: @task }
          end
        else
          error_options_for_v1(@task, result.item)
        end
      end
      format.json do
        if result.success
          render json: { success: true, item: @task }.to_json
        else
          error_options_for_v1(@task, result.item)
        end
      end
      format.nmobile do
        if result.success
          render json: { success: true, item: @task.to_mob_json }
        else
          render json: { success: false, errors: result.item.errors }
        end
      end
    end
  end

  def view_my_tasks
    render :partial => "dialog_index"
  end

  def my_tasks
    respond_to do |format| 
      format.any(:js,:html){
       render :partial => "dialog_list", :locals => { :tasks => @tasks, :status => params[:task_type].to_s }
      }
      format.nmobile {
        array = []
          @tasks.each { |task| 
            array << task.to_mob_json_index['it_task']
        }
        render :json => {:tasks => array}
      }
    end
  end

  def group_agents
    group_id = params[:id]
    unless group_id.nil?
      group = current_account.groups.find(group_id)
      @agents = group.assignable_agent_groups.sort_by{ |agent_group| agent_group.user.name.downcase }
    else  
      @agents = current_account.agents_from_cache
    end
    render :partial => "itil/it_tasks/task_group_agents", :locals => { agents: @agents }
  end

  def edit_my_task
    task = current_account.itil_tasks.find(params[:id])

    installed_app = current_account.installed_app_data(:google_calendar)
    if installed_app
      integrated_resource = task.integrated_resources.find_by(installed_application_id: installed_app.id).nil? if task.id
      gc_enabled_for_task = task.id ? !integrated_resource : true
    end
    taskable = task.taskable
    set_task_parent_mod(taskable)
    task_json = task.as_json['it_task']
    render partial: "itil/it_tasks/#{params['my_task'] ? 'edit_mytask_form' : 'task_content'}", locals: { task_json: task_json, task: task, taskable: taskable, gc_enabled_for_task: gc_enabled_for_task, has_gc: installed_app }
  end

  def edit_task
    taskable = @task.taskable
    set_task_parent_mod(taskable)
    render partial: "itil/it_tasks/edit_form", locals: { task: @task, type: @task.taskable_type.demodulize.downcase.pluralize }
  end

  def create
    result = Task::TaskActionService.call(task_params: params_hash(params[cname]), parent_obj: @item, action: :create, options: request_options)
    set_task_object_from_result(result)
    respond_to do |format|
      format.js do
        if result.success
          render partial: '/itil/it_tasks/new_task', locals: { item: result.item }
        else
          error_options_for_v1(@task, result.item)
        end
      end
      format.json do
        if result.success
          render json: { success: true, item: result.item }.to_json
        else
          error_options_for_v1(@task, result.item)
        end
      end
      format.nmobile do
        if result.success
          render json: { success: true, item: result.item.to_mob_json }
        else
          render json: { success: false, errors: result.item.errors }
        end
      end
    end
  end

  def show
    respond_to do |format|
      format.html{ 
        if @item && @task
          render :partial => 'view_task', :layout => "print", :locals => { :task => @task }
        else
          redirect_to home_index_path #to avoid 404 error while using api_url for html
        end
         }
      format.js{}
      format.json {render :json => @task.to_json}
      format.nmobile {render :json => @task.to_mob_json}
    end
  end

  def get_task_agent
    valid_owner = @task.owner && !@task.owner.deactivated_agent?
    task_agents = valid_owner ? [@task.owner] : current_account.technicians
    render :partial => "/itil/integrations/freshbooks_agent", :locals => {:agent_list => task_agents, :task_owner => valid_owner ? @task.owner.id : ""}
  end

  def task_dashboard
    render(:template => "/itil/it_tasks/dashboard/_tasks_dashboard")
  end

  def mark_as_completed
    result = complete_task
    set_task_object_from_result(result)
    respond_to do |format|
      format.js do
        if result.success
          render :mark_as_completed
        else
          error_options_for_v1(@task, result.item)
        end
      end
      format.json do
        render json: result.success ? {"status": "success"} : {"status": "failure", "error": result.item.errors.full_messages.to_sentence}
      end
      format.nmobile do
        render json: {success: result.success}
      end
    end
  end

  private

  def accessible_permit_keys
    fields = [:title, :description, :user_id, :group_id, :owner_id, :status, :notify_before, :due_by_date, :due_by_time, :planned_effort, :manual_ola, :addtogoogle]
    [:due_date, :planned_start_date, :planned_end_date].each do |date_field|
      fields << date_field
      fields << "#{date_field}_date".to_sym
      fields << "#{date_field}_time".to_sym
    end
    custom_fields = current_account.send("#{get_module_name}_task_form").active_custom_fields
    custom_field_permit_keys = custom_fields.each_with_object([]) do |field, result|
      result << [field.field_name, "#{field.field_name}_date", "#{field.field_name}_time"] and next if field.field_type.to_s.eql?('custom_date')
      result << field.name
    end
    fields |= [custom_field: custom_field_permit_keys] if custom_fields.present?
    fields |= [FormService::ItTaskFields::DEFAULT_WORKSPACE_FIELD[:name]]
    fields
  end

  def permit_cname
    :it_task
  end

  def set_add_to_google
    params[cname][:addtogoogle] = params.key?(:addtogoogle) if params.key?(cname)
  end

  def freshrelease_tasks(fetch_size, filter, fr_domain, freshrelease_user_id, offset)
    fr_tasks = {with_due_by: [], without_due_by: []}

    # prepare the params for the filter api call
    api_params = {}
    api_params['setting'] = freshrelease_filter_api_params(filter, freshrelease_user_id)
    api_params['setting']['per_page'] = fetch_size
    api_params['setting']['offset'] = offset

    response = make_api(:filter_issues, fr_domain, api_params, {user_email: current_user.email})
    project_privileges = make_api(:project_memberships, fr_domain, {}, {user_email: current_user.email})
    quick_close_privileges = {}
    # break out if the api was unsuccessful
    return fr_tasks unless response[:status] == 200

    # mapping of project id and role to enable quick close for logged in user
    if project_privileges[:status] == 200
      roles_mapping = {}
      project_privileges[:body].dig("roles").each { |role| roles_mapping[role["id"]] = role["name"] if MANAGE_TASKS_ROLES.include?(role["name"]) }
      project_privileges[:body].dig("project_memberships").each { |project| quick_close_privileges[project["project_id"]] = roles_mapping[project["role_id"]] }
    end

    fr_issues = response[:body]['issues']
    # projects mapping with id's
    fr_projects = {}
    response[:body].dig("projects").each { |project| fr_projects[project["id"]] = project }
    fr_issues.each do |issue|
      issue['owner_email'] = current_user.email
      issue['owner_name'] = current_user.name_with_suffix # directly using freshservice user name as the current agent is definitely present is freshrelease
      issue['created_at'] = Time.zone.parse(issue['created_at'])
      issue['due_by'] = issue['due_by'] && Time.zone.parse(issue['due_by'])
      issue['start_date'] = issue['start_date'] && Time.zone.parse(issue['start_date'])
      issue['resolved_at'] = issue['resolved_at'] && Time.zone.parse(issue['resolved_at'])
      workflow_enabled = fr_projects.dig(issue["project_id"], "workflow_enabled").present?
      issue['workflow_enabled'] = workflow_enabled
      issue['enable_quick_close'] = !workflow_enabled && current_account.fr_pm_enabled? && quick_close_privileges[issue["project_id"]].present?

      with_due_by = issue['due_by'].present?

      fr_tasks[:with_due_by] << issue if with_due_by
      fr_tasks[:without_due_by] << issue if !with_due_by
    end
    fr_tasks
  end

  def get_scope_for_tickets(local_scope, table_name, column_name, table_class_name)
    scope = local_scope
    scope = local_scope.joins("INNER join #{table_name} on #{table_name}.#{column_name}=itil_tasks.taskable_id AND
            itil_tasks.taskable_type = '#{table_class_name}'").where(Workspace::PermissibleQuery::Tasks.build(current_user, table_name.to_sym, :manage_tickets))
    scope
  end

  def scoper
    # eval "Itil::#{cname.classify}"
    current_account.itil_tasks.exclude_archived_ws
  end

  def load_params_for_api
    params[:task_id] = params.delete(:id) if params[:id]
    params[:module] = params[:ticket_id] ? "tickets" : (params[:problem_id] ? "problems" : (params[:change_id] ? "changes" : (params[:release_id] ? "releases" : params[:module] )))
    params[:id] = params["#{params[:module].singularize}_id".to_sym] if params[:module]
  end

  def build_task
    task_params = parent_entity_params
    task_params.merge!(params[:it_task])
    @task = @item.itil_tasks.build(task_params)
    set_item_user
    @task
  end

  def parent_entity_params
    {
      taskable_type: @item.class.name,
      taskable_id: @item.id,
      parent_owner_id: @item.owner_id,
      parent_group_id: @item.group_id,
      parent_status_id: @item.status,
      parent_workspace_id: @item.workspace_id
    }
  end

  def load_parent
    # memoizing since load_parent could be called twice for destroy action.
    @item ||= current_account.send(module_type).find_by_param(params[:id], current_account) || fetch_archived_entity(params[:id], true, true) || (raise ActiveRecord::RecordNotFound) if params[:module] && params[:id]
  end

  def load_task
    @task = @item.itil_tasks.find(params[:task_id])
  end

  def load_task_for_module
    load_parent 
    @task = @item.itil_tasks.find(params[:task_id]) if params[:task_id]
  end

  def module_type
    ((params[:module] == "changes")? "itil_changes" : params[:module]) if TASK_MODULE_TYPES.include?(params[:module])
  end

  #Used by Mobile
  def load_my_tasks
    local_scope = scoper.by_module(CommonConstants::ATTACH_MODULES)
    
    @tasks = (case params[:task_type]
      when "completed"
        local_scope.my_completed_tasks(current_user)
      when "inprogress"
        local_scope.my_inprogress_tasks(current_user)
      when "open"
        local_scope.my_open_tasks(current_user)
      else
        local_scope.my_tasks(current_user)
      end).includes(:owner, :user).paginate(:per_page => 20, :page => params[:page] || 1)              
  end

  def complete_task
    status_to_update = @task.completed? ? Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open] : Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed]
    Task::TaskActionService.call(item: @task, task_params: {status: status_to_update}, parent_obj: @item, action: :update, options: request_options)
  end

  def load_users
    user_hash = @current_account.technicians.active(true).includes(:avatar)
    @users = user_hash.inject({}) do |result, elem|
      result[elem.id] = elem
      result
    end
  end

  def verify_manage_tasks
     verify_scope_permission
     return if performed? # if verify_scope_permission already rendered/redirected, we dont need to execute further 
     module_name = get_module_name
    if params[:module].eql?("tickets")
      handle_responses(get_redirect_url(module_name)) unless current_user.privilege?(:manage_ticket_tasks)
    else
      handle_responses(get_redirect_url(module_name)) unless view_context.verify_itil_tasks_permission?(@item)
    end
  end

  def verify_update_permission
     verify_manage_tasks 
  end

  def verify_show_permission
     verify_scope_permission
  end

  def get_module_name
      return @module_name if @module_name
      @module_name = params[:module].eql?("itil_changes") ? "change" : params[:module]
      @module_name = @module_name.singularize
  end

  def verify_scope_permission
    # scope is currently not needed for index action and params[:module} will not be available for index action
    verify_itil_permission(@item,get_module_name ) if params[:module]
  end

  def allowed_to_edit_tasks?
    # current behaviour -> if the user tries to access the invalid task, it should be redirected to home_index_path  
    has_access = @task && ( @task.owner_id.eql?(current_user.id) || @task.group_id.in?(current_user.agent_groups.pluck(:group_id)) )
    if current_account.secret_groups_enabled? && !has_access && @task&.group_id.present? && current_user.can_view_all_tickets?
      has_access = !@task.group_id.in?(current_user.unaccessible_group_ids_to_user)
    end
    has_access
  end

  def allow_filters
    params[:on] = params[:on].try(:to_sym)
    if ((params[:on].eql?(:mygrouptasks) && agent_group_ids.length == 0) || 
      (params[:on].eql?(:allchangetasks) && !(current_account.features_included?(:itil_modules) && current_user.privilege?(:view_changes))))
      params[:on] = nil
      params[:filter_name] = nil
    end
    params[:on] = :mytasks unless Itil::ItTask::TASK_FILTERS.include?(params[:on])
    if params[:filter_name].blank?
      params[:filter_name] = "duetoday"
    elsif params[:filter_name].integer?
      params[:filter_name] = Dashboard::Constants::TASK_TYPE_VS_NAME[params[:filter_name].to_i]
    end
    render body: I18n.t('helpdesk.task_dashboard.unauthorised_filter') unless Dashboard::Constants::TASK_DUE_BY_TYPES_KEYS_BY_TOKEN.key?(params[:filter_name].try(:to_sym))
  end

  def cleanse_filters filters
    filters = JSON.parse(filters)
    filters.slice("group_id", "owner_id").each do |k,v|
      filters[k] = v.map { |el| el == '' ? nil : el }
    end
    filters
  end

  def get_redirect_url(mod)
     mod.downcase.eql?('ticket') ? helpdesk_tickets_url : safe_send("itil_#{mod}s_url")
  end

  def agent_group_ids
    @agent_group_ids ||= current_user.agent.group_ids
  end

  def valid_date_time_hash(attr, date_fields = nil)
    attr.keys.grep(/(_date$)/).each_with_object(attr) do |datefield, result|
      key = datefield.match(/(.+)_date$/)[1]
      next if date_fields.present? && !date_fields.include?(key)
      result[key] = parse_date(result.delete(datefield), result.delete("#{key}_time"))
    end
  end

  # current_user_id is passed as param in legacy UI.
  def restrict_user_id_from_params
    params[cname].delete(:user_id)
  end

  def format_date_time_fields
    date_fields = current_account.send("#{@item.class.name.demodulize.downcase}_task_form").active_custom_fields.select { |field| field.field_type.eql?(:custom_date) }.index_by(&:name)
    default_date_fields = [:due_date, :planned_start_date, :planned_end_date]
    default_date_fields.each do |date_field|
      date_attr, date_time_attr = "#{date_field}_date".to_sym, "#{date_field}_time".to_sym
      params[:it_task][date_field] = valid_date_time_hash(params[:it_task].slice(date_attr, date_time_attr))[date_field] if params[:it_task][date_attr].present?
      params[:it_task] = params[:it_task].except(date_attr, date_time_attr)
      if params[:it_task][date_field].present?
        params[:it_task][date_field] = Time.zone.parse(params[:it_task][date_field]).utc.iso8601
      else
        params[:it_task][date_field] = nil
      end
    end
    return if params.dig(:it_task, :custom_field).blank? || date_fields.blank?
    params[:it_task][:custom_field] = valid_date_time_hash(params[:it_task][:custom_field])
    date_fields.each do |field_name, _field|
      next unless params[:it_task][:custom_field].key?(field_name)
      if params.dig(:it_task, :custom_field, field_name).present?
        params[:it_task][:custom_field][field_name] = Time.zone.parse(params.dig(:it_task, :custom_field, field_name)).utc.iso8601
      else
        params[:it_task][:custom_field][field_name] = nil
      end
    end
  end

  def does_manual_ola_needs_to_be_active?
    return params[:it_task].key?(:due_date) if params[:it_task][:due_date].nil?
    unknown_time_zone_due_date_string_from_request = params[:it_task][:due_date]
    @task.due_date_getting_changed_overriding_ola?(unknown_time_zone_due_date_string_from_request)
  end

  def set_manual_ola
    params[:it_task][:manual_ola] = true
  end

  def set_task_parent_mod(item = @item)
    task_module_name = "#{item.class.name.demodulize.downcase}_task"
    @parent_mod = FormService::Constants::FORM_MODULES[task_module_name.to_sym]
  end

  def error_options_for_v1(item, validation_obj)
    add_missing_fields_errors(item, validation_obj)
    if params['action'].eql?('mark_as_completed')
      render :mark_as_completed
    else
      error_obj = @task ? @task.errors : validation_obj.errors
      render json: { failure: true, errors: error_obj }.to_json
    end
  end

  def add_missing_fields_errors(item, validation_obj)
    missing_fields = get_missing_fields(validation_obj)
    return if missing_fields.blank?
    message, key = missing_fields_error_message(missing_fields)
    error_obj = item.presence || validation_obj
    missing_fields.each do |field|
      error_obj.errors.delete(field)
      error_obj.errors.delete("cf_#{field}".to_sym)
    end
    error_obj.errors.add(key, message)
  end

  def get_missing_fields(validation_obj)
    error_options_mappings = {}
    Account.current.send("#{FormService::Constants::FORM_MODULES.key(@parent_mod)}_form").active_fields.map do |field|
      error_options_mappings[field.name] = field.custom? ? field.name[3..-1] : field.name
    end
    options = ErrorHelper.rename_error_fields(error_options_mappings, validation_obj)
    ErrorHelper.rename_keys(error_options_mappings, validation_obj.error_options)
    options.merge!(validation_obj.error_options)
    res = ErrorHelper.format_error(validation_obj.errors, options)
    errors = ErrorHelper.build_error_response(res)
    custom_fields = error_options_mappings.values.map(&:to_sym)
    errors.select { |error| error[:field].in?(custom_fields) }.map { |error| error[:field] }
  end

  def missing_fields_error_message(missing_fields)
    fields_str = missing_fields.join(', ')
    key = ((missing_fields.size == 1) ? :mandatory_field : :mandatory_fields)
    [I18n.t('itil.it_tasks.mandatory_fields', field: fields_str, count: missing_fields.size), key]
  end

  def set_task_object_from_result(result)
    if result.success
      @task = result.item
    else
      # getting the task from validator object
      return if result.item.blank?
      @task = result.item.class.to_s.in?(['Itil::ItTask', 'Task::ApiTasksDelegator']) ? result.item : result.item.item
      @task.errors.copy!(result.item.errors) if @task
    end
  end

  def request_options
    {api_call?: api_call?, is_native_mobile?: is_native_mobile?, request_type: :v1_api, string_request_params: true}
  end

  def assign_and_clean_params
    ParamsHelper.assign_and_clean_params({ itil_it_task: :it_task }, params)
    ParamsHelper.assign_and_clean_params({ due_by_date: :due_date_date, due_by_time: :due_date_time, addtogoogle: :add_to_google }, params[cname])
    set_notify_before if params[:it_task][:notify_before]
    params[:it_task][:user_id] ||= current_user.id
    transform_custom_fields
    attach_workspace_id_to_params if params[cname][:workspace_id].nil?
    format_date_time_fields
    compute_formula_field_values
    ParamsHelper.assign_and_clean_params({ custom_field: :custom_fields }, params[cname])
  end

  def transform_custom_fields
    fields = [:status, :owner_id, :group_id]
    fields.each do |field|
      params[:it_task][field] = params[:it_task][field].to_i if params[:it_task][field].present?
    end
    custom_fields = current_account.task_fields_from_cache(@item.class.name.demodulize.downcase).select { |field| field.custom }.index_by(&:name)
    return if params.dig(:it_task, :custom_field).blank? || custom_fields.blank?
    custom_fields.each do |field_name, field|
      next unless params[:it_task][:custom_field].key?(field_name)
      if params.dig(:it_task, :custom_field, field_name).to_s.present?
        transform_field_value(field)
      else
        params[:it_task][:custom_field][field_name] = nil
      end
    end
  end

  def transform_field_value(field)
    if field.field_type.eql?(:custom_checkbox)
      params[:it_task][:custom_field][field.name] = params.dig(:it_task, :custom_field, field.name).to_s.to_bool
    elsif field.field_type.in?([:custom_dropdown, :custom_number])
      params[:it_task][:custom_field][field.name] = params.dig(:it_task, :custom_field, field.name).to_i
    end
  end

  # Compute formula field values using evalserv and merge into custom_field params.
  # Mirrors catalog's RequestedItemsController which calls FieldHandler before saving.
  def compute_formula_field_values
    return if params.dig(:it_task, :custom_field).blank?

    task_form = current_account.send("#{get_module_name}_task_form")
    adapter = FormService::Formula::Adapters::TaskAdapter.new(task_form, task_params: params[:it_task])
    FormService::Formula::FieldHandler.call(adapter: adapter, attributes: params[:it_task][:custom_field])
  end

  def attach_workspace_id_to_params
    # Note: This function should be executed only for ESM accounts only when workspace_id is not passed
    params[cname][:workspace_id] = @item.workspace_id if params[:action].in?(%w(create update))
  end

  def set_notify_before
    if api_call?
      params[:it_task][:notify_before] = Itil::ItTask::NOTIFY_TIME_KEY_BY_TOKEN[params[:it_task][:notify_before].to_sym]
    else
      params[:it_task][:notify_before] = params[:it_task][:notify_before].to_i
    end
  end

  def fetch_matching_tasks(items, filter)
    items.filter_records(params: params, filter: filter)
  end

  def table_name
    'itil_tasks'
  end

  def filter_type
    Itil::Filters::CustomItTaskFilter
  end

  def page
    page = (params[:page] || ApiConstants::DEFAULT_PAGINATE_OPTIONS[:page]).to_i
    (page < 1) ? 1 : page
  end

  def per_page
    page_limit = 100
    per_page = (params[:per_page] || ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page]).to_i
    (per_page > page_limit) ? page_limit : per_page
  end

  def count_only?
    params[:only].eql?('count')
  end
end
