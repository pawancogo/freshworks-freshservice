# frozen_string_literal: true

module Itil::ApiTasksConcern
  extend ActiveSupport::Concern
  include ::Search::V2::AbstractController
  DEFAULT_NUMBER_OF_TASK_SEARCH = 30

  included do
    include Itil::ApiChildObjectHelper
    include Helpdesk::Utils::LocaleMethods
    include Itil::TaskBusinessRulesConcern
    include Task::ErrorHandler

    around_replica_for(actions: %i[index show])
    before_action { |c| c.requires_feature :itil_modules unless params[:type].eql?('helpdesk_tickets') }
    before_action :load_parent_meta
    before_action :load_parent_object
    before_action :set_locale, if: :private_api?
    skip_before_action :build_object, only: [:create, :update_dependency]
    before_action :validate_filter_params, only: :index
    before_action :load_object, :after_load_object, except: [:index, :create, :autocomplete, :update_dependency, :update_tasks]
    before_action :check_params, only: [:update, :update_tasks]
    before_action :set_task_action, :load_task, only: [:update_tasks]
    before_action :check_privilege
    before_action :owner_to_agent, only: [:create, :update, :update_tasks]
    before_action :permit_params, :build_task_params, only: [:create, :update, :update_tasks]
    before_action :set_view_name, only: [:index, :show, :create, :update, :update_dependency, :update_tasks]
    before_action_for_account :validate_parent_ws_for_msp, if: -> { params[cname][:workspace_id].present? && @parent.is_a?(Helpdesk::Ticket) }, mode: :msp, only: [:create, :update]
    before_action :validate_task_action_business_rules, only: [:create, :update, :destroy, :update_tasks, :update_dependency]
  end

  def index
    task_autocomplete and return if autocomplete_filter?
    super
    render_view(Itil::ItTaskBlueprint, @items, 200, get_options)
  end

  def show
    render_view(Itil::ItTaskBlueprint, @item, 200, get_options)
  end

  def check_privilege
    return if (@item && valid_assignee? && !delete_action?) || autocomplete_filter?
    render_request_error(:access_denied, 403) and return if violates_task_privileges?
    super
  end

  def create
    result = Task::TaskActionService.call(task_params: params_hash(params[cname]), parent_obj: @parent, action: :create, options: request_options)
    if result.success
      render_view(Itil::ItTaskBlueprint, result.item, 201, get_options)
    else
      handle_task_errors(result)
    end
  end

  def update
    result = Task::TaskActionService.call(item: @item, task_params: params_hash(params[cname]), parent_obj: @parent, action: :update, options: request_options)
    if result.success
      render_view(Itil::ItTaskBlueprint, result.item, 200, get_options)
    else
      handle_task_errors(result)
    end
  end

  def destroy
    Task::TaskActionService.call(item: @item, parent_obj: @parent, action: :delete, options: request_options)
    head 204
  end

  def update_tasks
    render_tasks and return if @item.blank? && @task_action != 'create'
    result = Task::TaskActionService.call(item: @item, task_params: params_hash(params[cname]), parent_obj: @parent, action: @task_action.to_sym, options: request_options, skip_validation: task_reordered?)
    result.success ? render_tasks : handle_task_errors(result)
  end

  def update_dependency
    task_dependency = save_task_dependency_setting
    result = update_dependent_tasks(task_dependency)
    if result.success
      render_tasks
    else
      handle_task_errors(result)
    end
  end

  private

  def task_form
    @task_form ||= current_account.send("#{@parent_type.demodulize.downcase}_task_form")
  end

  def request_options
    {private_api?: private_api? , request_type: :v2_api, string_request_params: string_request_params?}
  end

  def scoper
    tasks = if private_api_index?
      (params[:status] == 'closed') ? load_data.completed_tasks : load_data.non_completed_tasks
    else
      load_data
    end
    tasks = tasks.order('itil_tasks.stack_rank asc') if private_api?
    tasks
  end

  def load_data
    load_tasks.where(taskable: @parent).includes(@include_array)
  end

  def load_tasks
    current_account.itil_tasks.exclude_archived_ws.includes([:flexifield_0, :flexifield_1])
  end

  def set_view_name
    @view_name = private_api? ? (action.in?([:index, :update_dependency, :update_tasks]) ? :private_api_index : :private_api_show) : :summary
  end

  def private_api_index?
    return false unless private_api?
    @include_array = [:owner, :taskable, :group, integrated_resources: { installed_application: :application }]
    action.eql?(:index) && params.key?(:status)
  end

  def load_object
    @item = scoper.find_by(display_id: params[:id])
    log_and_render_404 unless @item
  end

  def build_custom_params
    params[cname][:custom_fields] = params_hash(params[cname][:custom_fields]).each_with_object({}) do |(name, value), custom_fields|
      custom_fields["cf_#{name}"] = value.to_s.blank? ? nil : value
    end
  end

  def compute_task_formula_values
    adapter = FormService::Formula::Adapters::TaskAdapter.new(task_form, task_params: params_hash(params[cname]))
    FormService::Formula::FieldHandler.call(adapter: adapter, attributes: params[cname][:custom_fields])
  end

  def get_options
    options = { view: @view_name }
    options[:root] = action.in?([:index, :update_dependency, :update_tasks]) ? :tasks : :task
    return options unless private_api?
    options[:meta] = { has_next: response.headers['Link'].present? } if index?
    options.merge!(include_taskable: action.eql?(:show) && params[:include]&.include?('taskable'))
    options.merge(gcalendar: google_calendar_installed?)
  end

  def autocomplete_filter?
    private_api? && Itil::ApiChildObjectConstants::Tasks::FILTER_TYPE.include?(params['filter'])
  end

  def task_autocomplete
    search_term = params[:q].to_s.strip
    if search_term.blank?
      fetch_tasks_from_db
    else
      begin
        search_tasks
      rescue
        fetch_tasks_from_db
      end
    end
    render_view(Itil::ItTaskBlueprint, @tasks, 200, { view: :autocomplete, root: :tasks })
  end

  def fetch_tasks_from_db
    @tasks = @parent.itil_tasks.exclude_archived_ws.autocomplete("%#{params[:q]}%")
    # If current_user does not have manage ticket task access, then we should filter tasks that are assigned to the user
    @tasks = @tasks.mytasks(current_user) if @parent.is_a?(Helpdesk::Ticket) && !privilege?(:manage_ticket_tasks)
  end

  def initialize_search_parameters
    super
    @klasses = ['Itil::ItTask']
    @search_context = :tasks_global_search
    @no_render = true
  end

  def search_tasks
    search(esv2_agent_models) do |results|
      @tasks = results
    end
  end

  def searchable_types
    ['task']
  end

  def esv2_agent_models
    {
      'task' => { model: 'Itil::ItTask', associations: [] }
    }
  end

  def construct_es_params
    super.tap do |es_params|
      es_params[:freshquery] = get_task_es_param
    end
  end

  def get_task_es_param
    search_term = params[:q].to_s.strip
    fq = "~title:'#{search_term}' AND taskable_type: '#{@parent.class.to_s}' AND taskable_id: #{@parent.id}"
    fq += " AND owner_id: #{current_user.id}" if @parent.is_a?(Helpdesk::Ticket) && !privilege?(:manage_ticket_tasks)
    fq
  end

  def owner_to_agent
    ParamsHelper.assign_and_clean_params({ agent_id: :owner_id }, params[cname])
  end

  def accessible_permit_keys
    @name_mapping = {}
    custom_field_names = task_form.active_custom_fields.map do |field|
      @name_mapping[field.name] = field.name[3..-1]
    end
    fields = Itil::ApiChildObjectConstants::Tasks.const_get((action.eql?(:update) ? 'UPDATE_FIELDS' : 'FIELDS'))
    fields |= ['reorder_params' => reorder_params ]
    fields |= %w(id action stack_rank) if action.eql?(:update_tasks)
    fields |= ['custom_fields' => custom_field_names]
    fields |= PlanningConcern::WLM_FIELDS if Account.current.workload_management_enabled?
    fields |= [FormService::ItTaskFields::DEFAULT_WORKSPACE_FIELD[:name]]
    fields |= ['created_at'] if action.eql?(:create) && partner_migration?
    fields
  end

  def build_task_params
    build_custom_params if params[cname][:custom_fields].present?
    if task_form.custom_fields.any?(&:formula_field?)
      params[cname][:custom_fields] ||= {}
      compute_task_formula_values
    end
    attach_workspace_id_to_params if params[cname]['workspace_id'].nil?
  end

  def validate_filter_params
    fields = [@parent_attr.to_s, Itil::ApiChildObjectConstants::TYPE, ApiConstants::DEFAULT_INDEX_FIELDS]
    fields << Itil::ApiChildObjectConstants::Tasks::INDEX_FIELDS if private_api?
    params.permit(fields.flatten)
    @filter = Itil::ApiTasksFilterValidation.new(params)
    render_errors(@filter.errors, @filter.error_options) unless @filter.valid?
  end

  def attach_workspace_id_to_params
    # Note: This function should be executed only for ESM accounts only when workspace_id is not passed
    if params[:action] == 'create'
      params[cname]['workspace_id'] = @parent.workspace_id
    elsif params[:action] == 'update'
      params[cname]['workspace_id'] = @item.workspace_id # Population for Validation purposes of group_id and owner_id
    end
  end

  def valid_assignee?
    (api_current_user.id == @item.owner_id) or (api_current_user.groups.detect { |group| group.id == @item.group_id }.present?)
  end

  # Current agent should be able to create tasks in workspaces which they don't have access to also. Validating with parent object ws instead of ws passed in params.
  def validatable_workspace_id
    @parent.workspace_id
  end

  def error_options_mappings
    ember_source? ? @name_mapping : @name_mapping.merge!(Itil::ApiChildObjectConstants::Tasks::FIELD_MAPPINGS)
  end

  def set_custom_errors(item = @item)
    ember_source? ? ErrorHelper.rename_error_fields(@name_mapping, item) : ErrorHelper.rename_error_fields(@name_mapping.merge!(Itil::ApiChildObjectConstants::Tasks::FIELD_MAPPINGS), item)
  end

  def google_calendar_installed?
    application = Integrations::Application.find_by(name: Itil::ItTask::GOOGLE_CALENDAR_APP_NAME)
    current_account.installed_applications.find_by(application_id: application).present?
  end
  
  def save_task_dependency_setting
    task_dependency = find_or_initialize_task_dependency
    task_dependency.save
    task_dependency
  end

  def find_or_initialize_task_dependency
    task_dependency = Itil::ItTaskDependency.find_or_initialize_by(taskable: @parent)
    task_dependency.dependency_type = params[cname][:dependency_type]
    task_dependency.dependency_mode = set_taskable_dependency_mode(task_dependency)
    task_dependency
  end

  def update_dependent_tasks(task_dependency)
    is_retain_completed_tasks = task_dependency.no_dependency? ? false : params[cname][:retain_completed_tasks]
    Task::TaskActionService.call(parent_obj: @parent, options: {retain_completed_tasks: is_retain_completed_tasks, dependency_toggled_off: task_dependency.no_dependency? }, skip_validation: true)
  end

  def reorder_params
    {
      'predecessor' => Itil::ApiChildObjectConstants::Tasks::REORDER_PARAMS,
      'successor' => Itil::ApiChildObjectConstants::Tasks::REORDER_PARAMS
    }
  end

  def render_tasks
    params[:per_page] = ApiConstants::DEFAULT_PAGINATE_OPTIONS[:max_per_page]
    load_objects(scoper)
    render_view(Itil::ItTaskBlueprint, @items, 200, get_options)
  end

  def task_reordered?
    # task related validations will be skipped during reorder tasks(dragdrop/input stack_rank update)
    reorder_params_present? && @task_action == 'update'
  end

  def reorder_params_present?
    params['reorder_params'].present? || params['stack_rank'].present?
  end

  def privilege_check(privilege, validatable_condition = true)
    validatable_condition && privilege?(privilege, @parent, options: { workspace_id: validatable_workspace_id })
  end

  def set_task_action
    @task_action = params[cname].delete('action')
  end

  def load_task
    return true if @task_action == 'create'
    task_preload = (@task_action == 'update') ? [:owner, :taskable, :group, :task_state, :flexifield_0, :flexifield_1, integrated_resources: { installed_application: :application }] : []
    @item = load_tasks.where(taskable: @parent, display_id: params[cname].delete(:id)).includes(task_preload).first
  end

  def set_taskable_dependency_mode(task_dependency)
    dependency_modes = Itil::ItTaskDependency::DEPENDENCY_MODES
    return dependency_modes[:no_dependency] if task_dependency.no_dependency?
    params[cname][:retain_completed_tasks] ? dependency_modes[:completed_finish_to_start] : dependency_modes[:default_finish_to_start]
  end

  def violates_task_privileges?
    privilege_present = true
    if action.in?([:create, :update, :destroy])
      privilege_present = transactional_action_privileges
    elsif action.in?([:update_dependency, :update_tasks])
      privilege_present = reordering_privileges
    end
    @parent.class.to_s.eql?(parent_module) && !privilege_present
  end

  def delete_action?
    action.eql?(:destroy) || (action.eql?(:update_tasks) && @task_action.eql?('delete'))
  end

  def validate_parent_ws_for_msp
    render_errors({ errors: CustomTranslate.by_strategy('helpdesk.tickets.invalid_task_ws') }) and return unless @parent.workspace_id.eql?(params[cname][:workspace_id].to_i)
  end

  def task_business_rules_enabled?
    ::Account.current.itsm_task_business_rule?
  end
end
