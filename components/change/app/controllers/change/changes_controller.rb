# frozen_string_literal: true

class Change::ChangesController < Change::ApplicationController
    include Itil::ApiControllerConcern

  include Itil::RedisKeys
  include Redis::TicketsRedis
  include Change::ChangesHelper
  include BusinessRules::ExecControllerMethods
  include Itil::FilterIndexHelperMethods
  include DataVersion::ETag
  include DataVersion::ControllerCaching
  include Itil::ItilQuickActionHelper
  include GettingStarted::AccountOnboardingConcern
  include Itil::AdvancedFilterMethods
  include FreshmarketerConcern
  include Change::CollisionDetectionConcern
  include AdjacentItemsHelperMethods

  before_action(only: [:create]) do |c|
    c.validate_business_rules :agent, :new_form, params, cname, @item, false, nil, { render: true, api_layer: ember_view? && create? }.merge(br_options)
  end
  before_action(only: [:update, :move_workspace]) do |c|
    c.validate_business_rules :agent, :edit_form, params, cname, @item, false, nil, { render: true, api_layer: ember_view? && update?, current_action: action_name.to_sym }
  end
  before_action(only: [:quick_assign]) do |c|
    c.validate_business_rules :agent, :edit_form, convert_quick_assign_params, nil
  end
  before_action(only: [:quick_action]) do |c|
    c.validate_business_rules :agent, :edit_form, convert_quick_assign_params, nil, @item, false, nil, { render: true, api_layer: private_api? }
  end
  before_action :api_set_locale, only: [:index, :api_form_fields, :show, :update, :activities, :quick_action, :api_association_fields]
  before_action :map_api_v2_sorting_params, only: [:index], unless: :private_api?
  before_action :handle_validation_errors, :required_plan_end_cal, only: [:create, :update]
  before_action :verify_change_freeze, only: :update
  before_action :load_ticket, if: :associate_ticket?, only: [:index, :create]
  before_action :restrict_change_fld_index_request, only: [:form_fields], unless: -> { private_api? }
  before_action :set_current_workspace, :check_user_workspace, only: [:form_fields]
  before_action :validate_detect_collision_params, only: [:detect_collision]
  before_action :validate_business_rules_for_bulk_action, only: [:move_ws]
  before_action :load_adjacent_changes, :verify_adjacent_change_id, only: [:get_adjacent_items]
  after_action :save_onboarding_progress, only: [:create], if: -> { can_save_progress? } # this code will be removed soon while we are making the Onboarding Guide as a separate PLG service
  after_action :set_adjacent_items, only: [:index], if: -> { set_adjacent_items? }

  # render_etag should only be after api_set_locale filter, since ETag is constructed using locale
  render_etag(action_entity_map: { api_form_fields: Itil::ChangeField.name })
  # let other filtes run, this should always be the last filter.
  cached_response(action_entity_map: { api_form_fields: Itil::ChangeField.name })

  def fetch_change_status_values
    #for change lifecycle possible statuses in table ui quick actions.
    @response_data = fetch_change_statuses
    render "/response"
  end

  def detect_collision
    if current_account.itam_powered_from_device42?
      collision_hash = d42_collision_detection(@collision_delegator.items_hash, @collision_delegator.ci_name_id_mapping) # collision_hash = { '<CI name>': [change_id, change_id], '<CI name>': [change_id, change_id] }
    else
      change_conditions = [' ( planned_end_date > ? ) and ( planned_start_date < ? ) and itil_changes.id != ? and item_id in (?) ',
        @current_start_date, @current_end_date, @collision_delegator.change_id, @collision_delegator.item_ids]

      conflicts = current_account.itil_changes.active.where(change_conditions)
        .joins(:cmdb_requests).select(:item_id, :display_id)

      collision_hash = conflicts.each_with_object({}) do |conflict, result_hash|
        asset_name = @collision_delegator.asset_hash[conflict.item_id]
        result_hash[asset_name] = [] if result_hash[asset_name].nil?
        result_hash[asset_name] << conflict.display_id
      end
    end

    @response_data = { collision: collision_hash.any?, result: collision_hash }
    render '/response'
  end

  def itil_current_filter
    current_filter
  end

  def refresh_impacted_services
    Account.current.itam_powered_from_device42? ? Itam::Change::ImpactedServicesAnalyzerService.call(args: { id: @item.id, refresh: true }) : SidekiqWorker.enqueue(Change::ImpactedServiceAnalyser, { id: @item.id, refresh: true })
    head :accepted
  end

  def risk_analysis
    record = @item.schema_less_data
    return render_data({}) unless record

    render_view(Change::SchemaLessDataBlueprint, record, 200, { view: :risk_analysis })
  end

  def refresh_risk_analysis
    SidekiqWorker.enqueue(Change::RiskAssessmentWorker, { change_id: @item.id, account_id: Account.current.id, enqueued_at: @item.updated_at.to_f, manually_triggered: true})
    head :accepted
  end

  def worker_enqueue_enabled
    @worker_enqueue_enabled ||= true
  end

  def show
    build_show_response
    return if @response_data.blank?

    populate_initiating_change_meta if include_initiating_change_meta?
    render_show_response
  end

  def get_adjacent_items
    # Align with Itil::ApiControllerMethods#adjacent_items (previous_item / next_item)
    @response_data = { previous_item: @previous_change, next_item: @next_change }
    render '/response'
  end

  private

  def load_adjacent_changes
    return access_denied if @item.deleted
    @previous_change = find_adjacent_item(:prev)
    @next_change = find_adjacent_item(:next)
  end

  def verify_adjacent_change_id
    @previous_change = update_change_id(@previous_change)
    @next_change = update_change_id(@next_change)
  end

  def update_change_id(change_id)
    (change_id.present? && change_id.to_s != '-1') ? change_id.to_i : nil
  end

  def include_initiating_change_meta?
    @include_validation.include_array&.include?('initiating_change_meta') &&
      Account.current.initiating_change_suggester_enabled?
  end

  def populate_initiating_change_meta
    @response_data[:meta] = Ticket::SuggestInitiatingClosedChange.new.initiating_change_meta(change_display_id: @item.display_id)
  end

  def ember_view?
    return @ember_enabled if defined?(@ember_enabled)
    @ember_enabled = (ember_source? || is_native_mobile?) && !action.eql?(:filtered_index)
  end

  def filters_v2?
    return @filters_v2 if defined?(@filters_v2)
    @filters_v2 = (ember_source? || is_native_mobile?) && action.eql?(:index)
  end

  def advanced_public_index?
    return @advanced_public_index if defined?(@advanced_public_index)
    @advanced_public_index = (action == :index) && !private_api?
  end

  def query_hash_class
    Change::ChangeFilterQueryHash
  end

  def br_options
    # Skipping Planning Fields BR validations for side Modal change creation
    @skip_planning_fields_br ? { skip_field_type: [:planning_fields] } : {}
  end

  def associate_ticket
    Itil::MultiAssociationService.call(base_item: @item, associated_items: @ticket.id, associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:ticket], action: :link) if @ticket.present?
  end

  def redis_key
    session_id = session[:session_id]
    ITIL_CHANGE_FILTERS % { account_id: current_account.id, user_id: current_user.id, session_id: session_id }
  end

  def cname
    params[:type].downcase
  end

  def fetch_change_statuses
    @item.get_possible_status_list("change").map{|key,value| {id: key, name: value}}
  end

  def blue_print
    Change::ChangeBlueprint
  end

  def filter_type
    Itil::Filters::CustomChangeFilter
  end

  def table_name
    "itil_changes"
  end

  def customized_columns
    non_custom_columns
  end

  def default_columns
    ember_view? ? Itil::ApiChangeConstants.default_selected_columns : Itil::ApiItilConstants::CHANGE_SELECTED_TABLE_UI_COLUMNS_AND_ASSOC
  end

  def default_includes
    private_api? ? %i(itil_module_status change_window) : [:custom_field, :additional_data]
  end

  def load_public_search_preload
    [:change_body, :custom_field, :additional_data, :multi_select_values, :attachments, :change_window, :task_dependency, :config_items_from_non_archived_ws, :config_service_items_from_non_archived_ws]
  end

  def change_associations_count
    fetch_ticket_association_count
    count = @item.list_problems.visible.size
    @assoc_modules << 'problem' if count > 0
    @associations_count += count
    fetch_ticket_archival_association_count if current_account.ticket_archival?
    if @item.release&.from_non_archived_ws.present?
      @associations_count += 1
      @assoc_modules << 'release'
    end
    if current_account.features_included?(:project) && @item.project_id
      @assoc_modules << 'project'
      @associations_count += 1
    end
    return unless is_freshrelease_enabled
    count = associated_freshrelease_item_count(@item.display_id, @item.class.name)
    @associations_count += count
  end

  def fetch_ticket_association_count
    @associations_count += @item.list_incidents.visible.size
    @assoc_modules << 'ticket' if @associations_count > 0
    count = @item.list_incidents_caused.visible.size
    @associations_count += count
    @assoc_modules << 'ticket_caused' if count > 0
  end

  def fetch_ticket_archival_association_count
    count = @item.archived_tickets.exclude_archived_ws.size
    @associations_count += count
    @assoc_modules << 'archived_ticket' if count > 0
    count = @item.archived_tickets_caused.exclude_archived_ws.size
    @associations_count += count
    @assoc_modules << 'archived_ticket_caused' if count > 0
  end

  def fetch_assets_count
    @item.cmdb_requests.exclude_archived_ws({ join_table: :item, association_name: 'cmdb_config_items' }).size
  end

  def fetch_impacted_services_count
    @item.cmdb_impacted_service_requests.exclude_archived_ws({ join_table: :item, association_name: 'cmdb_config_items'}).size
  end

  def initialize_search_parameters
    super
    @klasses            = ['Itil::Change']
    @search_context     = :changes_for_incidents
    @no_render          = true
  end

  def esv2_agent_models
    {
      'change' => { model: 'Itil::Change', associations: [:change_window, :change_body, :itil_module_status] }
    }
  end

  def exclude_change_display_id
    return unless @ticket
    @exclude_change_display_id ||= begin
      Helpdesk::Ticket.changes_for_incident(@ticket.id).pluck(:display_id)
    end
  end

  def render_business_rule_error
    if action == :create || action == :update
      handle_validation_errors
    elsif action == :quick_action
      @response_data = populate_private_api_br_errors(@item.errors.to_hash[:business_rules])
      render '/response', status: @response_data.delete(:status)
    else
      render_errors(@item.errors)
    end
  end

  def sanitize_view_pref_params
    return super unless ember_view?
    @view_preference = params.delete(:view_preference)&.to_sym
    render_request_error(:bad_request, 400) unless Itil::ApiItilConstants::VIEW_PREFERENCES_EMBER.include? @view_preference
  end

  def render_view_params(changes_meta = {})
    return super unless ember_source?
    blueprint_options = { include: (default_include_params + (changes_meta[:include] || [])).uniq }
    blueprint_options[:force_auth] = !check_force_authenticated_redis_key?(@item) if private_show_api?
    blueprint_options[:meta] = redirection_meta_for_ember if private_update_api?
    super(blueprint_options)
  end

  def admin_module
    Workspace.multi_workspace_mode? && (current_action?('api_form_fields'))
  end

  def log_v2_requests_from_mkp?
    return false unless Account.current&.log_v2_calls_from_mkp? && current_action?('form_fields')
    Thread.current[:api_v1_blk] = !allowlist_mkp_header?(request.headers['x-mkp-source'])
    true
  end

  def permissible(workspace_id, permissible_workspace_ids)
    return super unless [:api_form_fields].include?(action)
    (workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) ? permissible_workspace_ids.present? : permissible_workspace_ids.include?(workspace_id)
  end

  def restrict_change_fld_index_request
    return if Account.current.log_v2_calls_from_mkp? || allowlist_mkp_header?(request.headers['x-mkp-source'])
    log_and_render_404
  end

  def self.wrap_params
    Itil::ApiItilConstants::CHANGE_WRAP_PARAMS
  end

  def preload_lookup_data
    workspace_id = current_context.display_id
    @selected_columns ||= Workspace.current_workspace(workspace_id).all_ws_change_lookup_fields(workspace_id: workspace_id).keys.map(&:to_sym)
    load_lookup_data
  end

  def validate_detect_collision_params
    collision_fields =
    if Account.current.itam_powered_from_device42?
      (Itil::ChangeConstants::ALLOWED_AGENT_COLLISION_FIELDS - ['item_ids']) +
        Itil::ChangeConstants::D42_ALLOWED_AGENT_COLLISION_FIELDS
    else
      Itil::ChangeConstants::ALLOWED_AGENT_COLLISION_FIELDS
    end
    params.permit(*Itil::ApiItilConstants::SEARCH_FIELDS, *collision_fields)
    params[:item_ids] = params[:item_ids].split(',').map(&:to_i) if params[:item_ids] && !params[:item_ids].is_a?(Array)
    filter_ci_ids if Account.current.itam_powered_from_device42?
    collision_validation = Change::AssetCollisionValidation.new(params, nil, false)
    render_errors(collision_validation.errors, collision_validation.error_options) and return unless collision_validation.valid?

    @collision_delegator = Change::AssetCollisionDelegator.new(params)
    render_errors(@collision_delegator.errors, @collision_delegator.error_options) and return unless @collision_delegator.valid?

    @current_start_date = params[:planned_start_date]
    @current_end_date = params[:planned_end_date]
  end

  def filter_ci_ids
    Itam::Constants::CONFIG_ITEM_TYPE_NAMES.each do |item_type|
      next if !params.key?(item_type)
      params[item_type] = params[item_type].split(',').map(&:to_i)
    end
  end

  # Maps API v2 sorting parameters for public API calls
  def map_api_v2_sorting_params
    ParamsHelper.assign_and_clean_params(SORT_PARAMS_HASH, params)
  end

  wrap_parameters(*wrap_params)
end
