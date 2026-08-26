# frozen_string_literal: false
class DataMigrationController < ApiApplicationController
  include BusinessRules::FilterComponentHelper
  include Itil::BlueprintHelpers::LookupField  
  include DataMigrationConstants
  include DataMigrationHelper

  skip_before_action :load_object, only: [:trigger_migration, :migration_status, :validate, :filter_condition, :fetch_filter_redis_key, :filter_module_fields]
  before_action :validate_params, only: [:trigger_migration, :validate, :filter_condition, :filter_module_fields]
  before_action :delegator_validation, only: [:filter_condition, :validate, :trigger_migration]
  before_action :permit_params, only: [:trigger_migration]
  before_action :load_workspaces, only: [:trigger_migration, :validate]
  before_action :validate_filter_status, only: [:trigger_migration, :validate], if: -> { Account.current.restrict_open_mig? }
  before_action :sanitize_params, only: [:trigger_migration, :validate]
  before_action :validate_migration_redis_key, :persist_data, only: [:trigger_migration]
  before_action :filter_params_field, only:[:filter_condition]

  def trigger_migration
    job_id = SidekiqWorker.enqueue(WorkspaceDataMigrationWorker, worker_params)
    DataMigrationStatus.new({ 'total': params[cname][:count], 'completed': 0, 'failed': 0, 'job_id': job_id, 'status': MIGRATION_STATUS[:scheduled], module: params[cname][:module],
                              target_workspace: Account.current.workspaces_from_cache.find_by(display_id: @target_workspace.display_id)&.name }).persist
    head :accepted
  end

  def migration_status
    key_value = DataMigrationStatus.fetch
    percentage = key_value.nil? ? 0 : key_value.percentage
    @json_response = { status: key_value&.status || MIGRATION_STATUS[:not_triggered], progress_percentage: percentage, module: key_value&.module, target_workspace: key_value&.target_workspace }.to_json
    render '/json_response', status: :ok
  end

  def index
    load_objects(scoper)
    render_blueprint(@items, :data_migrations)
  end

  def save_set_redis_key
    Itil::RedisKeys::SAVE_CONDITION_REDIS_KEY % { account_id: Account.current.id, module: params[:module] }
  end

  def filter_condition
    BaseRedis.set_key_and_expiry(save_set_redis_key, params[cname].except(:filter).to_json, 6.months.to_i)
    @json_response = params[cname].to_json
    render '/json_response', status: :created
  end

  def fetch_filter_redis_key
    @json_response = BaseRedis.get_key(save_set_redis_key)
    render '/json_response', status: :ok
  end

  def filter_module_fields
    if params[:module] == 'ticket'
      params[:modules] = params[:module].split
      initialize_mod
      filter_component_source_data
    elsif params[:module] == 'task'
      task_filter_fields
    end
  end

  def task_filter_fields
    task_common_filter_fields = task_common_ff(TASK_COMMON_FILTER_FIELD_NAMES)
    @json_response = [{ name: params[:module], label: I18n.t('tools_migration.task.module'), choices: task_common_filter_fields }].to_json
    render '/json_response', status: :ok
  end

  def validate
    validation_result = {}
    validation_result.merge!(validate_ticket_fields, validate_sr_fields, misc_data_fields)
    @json_response = validation_result.to_json
    render '/json_response', status: :ok
  end

  private

  def admin_module
    true
  end

  def validate_filter_params
    super(%w(module))
  end

  def scoper
    current_account.data_migrations.visible
  end

  def permit_params
    params[cname] = params[cname].permit(*PERMITTED_PARAMS)
  end

  def filter_params_field
    params[cname] = params[cname].permit(*FILTER_PARAMS_FIELDS)
  end

  def validate_params
    data_migration_validator = DataMigrationValidation.call(params)
    render_custom_errors(data_migration_validator, true) unless data_migration_validator.valid?
  end

  def initialize_mod
    @modules = params[:modules]
    @label_hash = {}
    @modules.each do |mod|
      @label_hash[mod] = mod
    end
  end

  def load_basic_field_data(field, module_name, is_current_module_type_task)
    field_data = super(field, module_name, is_current_module_type_task)
    field_data[:name] = field_name(field)
    field_data[:dom_type] = 'dropdown' if field_data[:name] == 'ticket_type'
    field_data.merge!({lookup_config: lookup_config(field, {module: module_name})}) if field.all_lookup_field?
    field_data
  end

  def populate_nested_data(field)
    nested_array = super(field)
    nested_array.each do |nested_field|
      nested_field[:name] = nested_field[:name].split('_')[0..-2].join('_') unless field.is_default_field?
      nested_field[:field_type] = "default_#{nested_field[:name]}" if field.is_default_field?
    end
    nested_array
  end

  def load_field_choices(field, module_name, _t_flag)
    return super if !Account.current.restrict_open_mig? || field.field_type != 'default_status'
    field.choices_hash.slice(*Ticket::TicketField::TicketStatus::RESOLVED_STATUSES)
  end

  def field_name(field)
    if field.is_default_field?
      DEFAULT_FIELD_NAME_CHANGE[field.name.to_sym] || field.name
    else
      field.field_display_name
    end
  end

  def validate_migration_redis_key
    account_id = Account.current.id
    redis_key = Itil::RedisKeys::WS_DATA_MIGRATION % { account_id: account_id }
    failure_counter_key = Itil::RedisKeys::WS_DATA_MIGRATION_FAILURE_COUNTER % { account_id: account_id }
    return render_request_error(:workspace_data_migration_in_progress, 400) if BaseRedis.key_exists?(redis_key)
    failure_count = BaseRedis.get_key(failure_counter_key).to_i
    render_request_error(:workspace_data_migration_blocked, 400, support_email: Freshservice::Support.email) if failure_count > DATA_MIGRATION_BLOCK_THRESHOLD
  end

  def persist_data
    args = {account_id: Account.current.id, migration_type: MIGRATION_TYPE[params[cname][:module].to_sym], created_by: User.current, status: MIGRATION_STATUS[:scheduled], total_count: params[cname][:count],
            triggered_at: params[cname][:triggered_at], source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id, filter_hash: params[cname][:filter]}
    @migration_history = DataMigration.new(args)
    @migration_history.save!
  end

  def validate_filter_status
    resolved_status = FETCH_RESOLVED_STATUS_BY_MODULE[params[:module].to_sym]
    render_request_error(:invalid_filter_status, 400) unless params[cname][:filter].any? do |filter_hash|
      filter_hash[:condition] == 'status' && filter_hash[:type] == 'default' && Array(filter_hash[:value]).all? { |val| resolved_status.include?(val.to_i) }
    end
  end

  def sanitize_params
    params[cname][:filter] = params[cname][:filter].map(&:with_indifferent_access)
    params[cname][:filter] = FETCH_QUERY_FILTER_BY_MODULE[params[:module].to_sym].new(params[cname][:filter], current_context).to_system_format
  end

  def worker_params
    worker_params = params[cname]
    worker_params[:current_user_id] = User.current.id
    worker_params[:data_migration_id] = @migration_history.id
    worker_params[:validate_response] = {**validate_ticket_fields, **validate_sr_fields}
    worker_params
  end

  def render_blueprint(item, root)
    @json_response = DataMigrationBlueprint.render(item, view: :public_api, root: root)
    render "/json_response"
  end

  def load_workspaces
    @source_workspace = get_workspace(params[cname][:source_workspace_id])
    @target_workspace = get_workspace(params[cname][:target_workspace_id])
  end

  def get_workspace(workspace_id)
    ws = Account.current.workspaces.visible.find_by(display_id: workspace_id)
    ws.presence || log_and_render_404(workspace_id)
  end

  def delegator_validation
    delegator_params = params[cname].slice(:module, :filter, :target_workspace_id)
    delegator = DataMigrationDelegator.new(delegator_params)
    render_errors(delegator.errors, delegator.error_options) unless delegator.valid?
  end
end
