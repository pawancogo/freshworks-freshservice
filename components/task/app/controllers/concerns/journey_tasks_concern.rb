# frozen_string_literal: true
module JourneyTasksConcern
  extend ActiveSupport::Concern

  included do
    include PagySupportMethods
    include JourneyFormHelper
    include Journeys::JourneyPermission
    include BusinessRules::ExecControllerMethods
    before_action :require_feature
    before_action :load_tasks, only: [:index]
    before_action :load_task, only: [:show, :update, :form]
    before_action :set_journey_taskable_for_display, only: [:index, :show, :form]
    before_action :permit_params, :validate_params, only: [:create]
    before_action :check_task_view_permission, only: [:show]
    before_action :check_permission, only: [:update]
    before_action(only: [:update]) do |c|
      c.validate_business_rules(:requester, :new_form, business_rules_params, nil, new_sr_for_br, false, nil, context: :catalog_item) if service_item_task?
    end
  end
  include Itil::ItTasksHelper
  include Journeys::JourneyEmailHelper

  JOURNEY = 'Journey'.freeze

  PERMITTED_PARAMS = {
    it_task: [:title, :description, :group_id, :user_id, :owner_id, :due_date, :status, :stack_rank, :taskable_type, :taskable_id, :taskable_display_id, :source, :manual_override, { additional_data: {} }],
    form: %i[id version],
    entity: %i[owner_id status workspace_id display_id]
  }.freeze

  MANDATORY_PARAMS = {
    it_task: %i[title taskable_type taskable_id],
    form: [],
    entity: []
  }.freeze

  ALLOWED_TASKABLE_TYPES = [JOURNEY].freeze

  DEFAULT_ORDER_BY = 'created_at'.freeze
  DEFAULT_ORDER_TYPE = :desc

  def show
    render_success(Itil::ItTaskBlueprint.render_as_hash(@task, view: show_blueprint_view, task_custom_fields: @task_custom_fields,
      view_type: view_type, root: :it_task))
  end

  def index
    response = Itil::ItTaskBlueprint.render_as_hash(
      @tasks,
      view: show_blueprint_view,
      task_custom_fields: @task_custom_fields,
      view_type: view_type,
      root: :it_tasks
    )
    response[:meta] = get_meta if include_meta?
    render_success(response)
  end

  def create
    task = Task::EntityTaskActionService.new(params).call
    if task.errors.blank?
      render_success(Itil::ItTaskBlueprint.render_as_hash(task, view: :journey_api_show, view_type: view_type, root: :it_task), :created)
    else
      render_error( task.errors.full_messages.join(', '), :bad_request)
    end
  end

  def update
    fields_needing_override = check_manual_override_required
    if fields_needing_override.present?
      render_manual_override_error(fields_needing_override)
      return
    end

    task = Task::EntityTaskActionService.new(update_params, :update, @task).call
    if task.errors.blank?
      custom_fields([task]) if expand_field_data?
      render_success(Itil::ItTaskBlueprint.render_as_hash(task, view: show_blueprint_view, task_custom_fields: @task_custom_fields,
        view_type: view_type, root: :it_task))
    else
      render_error( task.errors.full_messages.join(', '), :bad_request)
    end
  end

  def form
    render_success(@task.custom_form.fetch_task_form_fields)
  end

  def get_meta
    total_pages = (@total_tasks.to_i.to_f / per_page.to_i).ceil
    meta_page = default_count(page)
    meta_per_page = default_count(per_page)
    {
          page: meta_page,
          per_page: meta_per_page,
          total_items: @total_tasks,
          total_pages: total_pages
        }
  end

  private

  # This needs to be refactored to use permit_params
  def update_params
    p = params['task'] || params
    p.merge(it_task: p[:it_task].except(:redactor_image_field))
  end

  def check_manual_override_required
    source = update_params.dig(:it_task, :source) || :none
    return nil unless source.to_sym == :manual

    return nil if handle_manual_override_confirmation

    collect_fields_requiring_override
  end

  def handle_manual_override_confirmation
    manual_override = update_params.dig(:it_task, :manual_override)
    return false unless manual_override == true

    # Set manual_ola to true if due_date is being updated
    @task.manual_ola = true if update_params.dig(:it_task).key?(:due_date)
    true
  end

  def collect_fields_requiring_override
    fields_requiring_override = []
    tracked_columns = [:owner_id, :due_date]
    tracking_data = @task.get_tracking_data

    tracked_columns.each do |column|
      next unless update_params.dig(:it_task).key?(column)

      fields_requiring_override << column.to_s if column_requires_override?(column, tracking_data)
    end

    fields_requiring_override.presence
  end

  def column_requires_override?(column, tracking_data)
    case column
    when :owner_id
      check_owner_id_requires_override(tracking_data)
    when :due_date
      check_due_date_requires_override
    else
      false
    end
  end

  def check_owner_id_requires_override(tracking_data)
    tracking_key = 'tracking_owner_id'
    current_state = tracking_data[tracking_key]
    current_state != 'manual'
  end

  def check_due_date_requires_override
    @task.manual_ola.nil? || @task.manual_ola == false
  end

  def render_manual_override_error(fields)
    error_response = {
      error_code: 'manual_override_required',
      error_message: 'Manual override confirmation required for the following fields',
      manual_overridden_fields: fields
    }
    render_error(error_response, :conflict)
  end

  def require_feature
    render_error( 'Feature not enabled' , :forbidden ) unless Account.current.features_included?(:journeys)
  end

  def show_blueprint_view
    :journey_api_show
  end

  # will be used in index and task actions
  def user_scoped?
    # in channel api user_scoped? is overridden to false
    index_action? ? true : current_user && !current_user.privilege?(:view_journey_requests)
  end

  def default_count(page_attribute)
    (@total_tasks.to_i > 0) ? page_attribute : 0
  end

  def build_condition(id_param)
    conditions = {}

    # Existing display_id condition
    conditions[:display_id] = id_param.split(',').map(&:to_i) if id_param.present?
    # channel api user_scoped? should be false
    conditions[:owner_id] = current_user.id if user_scoped?

    # Additional condition based on filter view
    if filter_applicable?
      status_keys = journey_status
      conditions[:status] = status_keys if status_keys.present?
    end

    conditions
  end

  def journey_status
    case params[:filter_view]
    when 'pending'
      [
        Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
        Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress]
      ]
    when 'past'
      Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed]
    else
      nil
    end
  end

  def determine_includes
    includes_preload_action? ? [:owner, :group, :task_state] : []
  end

  def determine_preload
    # rubocop:disable Cop/CopDisableFinder, Naming/VariableNumber
    includes_preload_action? ? [:task_form, :flexifield_0, :flexifield_1] : []
    # rubocop:enable Cop/CopDisableFinder, Naming/VariableNumber
  end

  def scoper
    id = params[:ids]
    query_condition = build_condition(id)
    includes = determine_includes
    preload = determine_preload
    tasks = Account.current.itil_tasks.by_module(JOURNEY).preload(preload).where(query_condition).includes(includes)
    tasks = tasks.order(DEFAULT_ORDER_BY => DEFAULT_ORDER_TYPE) if filter_applicable?
    tasks
  end

  def load_task
    condition = { display_id: params[:id] }
    condition[:owner_id] = current_user.id if user_scoped?
    includes = determine_includes
    preload = determine_preload
    @task = Account.current.itil_tasks.by_module(JOURNEY).preload(preload).where(condition).includes(includes).first
    render_error('Task not found', 404) if @task.blank?
  end

  # Journey is tableless; polymorphic taskable is never loaded from DB. Set it explicitly before
  # rendering so blueprint/editable? (taskable_privileges -> parent_esm_privilege? -> task.taskable.workspace_id) does not see nil.
  def set_journey_taskable_for_display
    if @tasks.present?
      @tasks.each { |task| Task::Service::JourneyTaskableLoader.call(task) }
    elsif @task.present?
      Task::Service::JourneyTaskableLoader.call(@task)
    end
  end

  def load_tasks
    Rails.logger.info 'Loading Tasks..'
    tasks = scoper
    @total_tasks = tasks.present? ? tasks.count : 0
    @tasks = [] and return if tasks.blank?
    tasks = paginate_items_raw(tasks) if paginate_action?
    Rails.logger.info 'Post Paginate Items called in Concern'
    @task_custom_fields = custom_fields(tasks) if expand_field_data?
    @tasks = tasks
  end

  def paginate_action?
    index_action?
  end

  def expand_field_data?
    # can be overridden in controller if needed
  end

  def includes_preload_action?
    show_action? || index_action?
  end

  def show_action?
    action_name == 'show'
  end

  def index_action?
    action_name == 'index'
  end

  def update_action?
    action_name == 'update'
  end

  def permit_params
    PERMITTED_PARAMS.each do |section, keys|
      params[section] = params.require(section).permit(*keys) if params[section].present?
    end
  end

  def paginate_items_raw(items)
    Rails.logger.info 'Paginating items..'
    result = items.is_a?(Array) ? pagy_array(items, items: per_page, page: page) :
                                                 pagy_countless(items, items: per_page, page: page)
    result.second
  end

  def validate_params
    payload = params

    if payload[:it_task].blank?
      render_error( 'Invalid payload: it_task is required' , :bad_request)
      return
    end

    unless ALLOWED_TASKABLE_TYPES.include?(payload[:it_task][:taskable_type])
      render_error( "Invalid taskable_type: must be one of #{ALLOWED_TASKABLE_TYPES.join(', ')}" , :bad_request)
      return
    end

    missing_keys = compute_missing_keys(payload)
    return unless missing_keys.any?
    render_error( "Missing keys: #{missing_keys.join(', ')}", :bad_request)
  end

  def compute_missing_keys(payload)
    missing_keys = []

    # Check mandatory sections
    %i[it_task form entity].each do |section|
      missing_keys.concat(MANDATORY_PARAMS[section] - payload[section].keys.map(&:to_sym)) if payload[section].present?
    end

    missing_keys
  end

  def view_type
    :ui
  end

  def include_meta?
    false
  end

  def filter_applicable?
    false
  end

  def check_permission
    error_handler = method(:render_request_error)
    check_journey_task_update_permission(@task, current_user, error_handler)
  end

  def check_task_view_permission
    error_handler = method(:render_request_error)
    check_journey_task_view_permission(@task, current_user, error_handler)
  end

  def service_item_task?
    # Flag check need to be removed while flag cleanup
    params.dig(:it_task, :additional_data, :service_items).present? && Account.current.esm_jnys_br_for_sr_items?
  end

  def new_sr_for_br
    Account.current.service_requests.new
  end

  def business_rules_params
    business_rules_params = HashWithIndifferentAccess.new
    business_rules_params['requested_item_values'] = transform_service_items(params)
    journey_request = fetch_journey_request
    return business_rules_params if journey_request.blank?
    business_rules_params['requester_email'] = fetch_requester_and_requested_for_email(journey_request, 'requester')
    business_rules_params['requested_for'] = fetch_requester_and_requested_for_email(journey_request)
    business_rules_params
  end

  def transform_service_items(params)
    service_items = params.dig(:it_task, :additional_data, :service_items) || {}
    requested_item_values = {}
    display_ids = service_items.values.flatten.map { |i| i[:item_id].to_s }
    catalog_items_by_display_id = fetch_catalog_items_and_set_si_br_present(display_ids)
    service_items.each_value do |items|
      items.each do |item|
        catalog_item = catalog_items_by_display_id[item[:item_id].to_i]
        next unless catalog_item
        requested_item_values[item[:item_id].to_s] = {
          'item_id' => catalog_item.id.to_s,
          'selected' => 'true',
          'requested_item_value_attributes' => item[:custom_fields] || {},
          'quantity' => item[:quantity].to_s
        }
      end
    end
    requested_item_values
  end

  def fetch_catalog_items_and_set_si_br_present(display_ids)
    catalog_items = Account.current.catalog_items.where(display_id: display_ids)
    catalog_items_by_display_id = catalog_items.index_by(&:display_id)
    catalog_item_ids = catalog_items_by_display_id.values.map(&:id)
    si_br_present = Account.current.business_rules.by_module(:service_request).by_status(:active).where(item_id: catalog_item_ids).exists?
    RequestStore.store[:si_br_present] = si_br_present
    catalog_items_by_display_id
  end

  def fetch_journey_request
    response = Journeys::JourneyService.new.get_journey_request_by_id(@task.taskable_id)
    (response.presence || {})
  end
end
