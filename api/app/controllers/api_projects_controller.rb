class ApiProjectsController < ApiApplicationController

  include ServiceHelpers::ServiceHandler

  MIGRATION_ACTIONS = %w[update_migration_data export].deep_freeze

  skip_before_action :check_privilege, :check_account_state, :check_day_pass_usage_with_user_time_zone, only: [:update_migration_data]
  before_action :validate_filter_params, only: [:index]
  before_action :check_delete_privilege, only: [:destroy, :archive, :restore]
  before_action :check_update_privilege, only: [:update]
  before_action :validate_owner, only: [:update]
  before_action :validate_migration_params, only: [:update_migration_data]

  skip_before_action :load_objects, :load_object, :build_object, raise: false
  before_action :forward_request, unless: -> { MIGRATION_ACTIONS.include?(params[:action]) }

  def index
    handle_ms_response(200,400,{paginate:true})
  end

  def show
    handle_ms_response(200,404)
  end

  def create
    handle_ms_response(201,400)
  end

  def update
    handle_ms_response(200,400)
  end

  def destroy
    handle_ms_response(204, 400)
  end

  def archive
    handle_ms_response(200,400)
  end

  def restore
    handle_ms_response(200,400)
  end

  def update_migration_data
    unless migration_in_progress?
      @json_response = {error: true, message: "Invalid sync request, migration not initiated for this account"}.to_json
      render '/json_response', status: 404
      return
    end
    options = {
        acc_id: current_account.id,
        is_post_migration: true,
        projects: params[cname]['project_keys'],
        migration_version: params[cname]['cohort'],
        fr_account_id: params[cname]['fr_account_id'],
        fr_domain: params[cname]['fr_domain'],
        s3_fr_users_path: params[cname]['s3_fr_users_path'],
        was_fr_migration_success: params[cname]['success'].to_s.to_bool
    }
    SidekiqWorker.enqueue(NewGenPmMigrationWorker, options)
    @json_response = {}.to_json
    render '/json_response', status: 202
  end

  def export
    if migration_in_progress?
      @json_response = {error: true, message: "migration is in progress"}.to_json
      render '/json_response', status: 429
      return
    end
    SidekiqWorker.enqueue(NewGenPmMigrationWorker, { acc_id: current_account.id, migration_with_project_data: true,
                                                     skip_fs_pm_data_export: params[:skip_fs_pm_data_export].to_s.to_bool })
    @json_response = {}.to_json
    render '/json_response', status: 202
  end

  private

    def validate_filter_params
      params.permit(*ApiProjectConstants::INDEX_FIELDS)
      @filter = ProjectFilterValidation.new(params, nil, true)
      render_errors(@filter.errors, @filter.error_options) unless @filter.valid?
    end

    def feature_name
      params[:action].eql?(MIGRATION_ACTIONS.first) ? :fr_project : :project
    end

    def validate_params
      params[cname].permit(*(ApiProjectConstants::CREATE_FIELDS)) if create?
      params[cname].permit(*(ApiProjectConstants::UPDATE_FIELDS)) if update?
      ParamsHelper.assign_and_clean_params({description: :description_html},params[cname]) 
    end

    def check_delete_privilege
      if @current_user.privilege?(:delete_all_projects)
        params[:delete_all_privilege] = true
      end
    end

    def validate_owner
      project_delegator = ProjectDelegator.new(params[cname].slice(:owner_id))
      render_custom_errors(project_delegator, true) if project_delegator.invalid?
    end

    def check_update_privilege
      if @current_user.privilege?(:manage_all_projects)
        params[:manage_all_privilege] = true
      end
    end

    def validate_migration_params
      return if params[cname]['project_keys'].present? || params[cname]['success'].present?
      @json_response = {error: true, message: 'Invalid parameters, project mapping missing'}.to_json
      render '/json_response' , status: 422 # Unprocessable Entity
    end

    def migration_in_progress?
      BaseRedis.get_key(Export::Project::Constants::MIGRATION_FLAG % {account_id: current_account.id}).to_s.to_bool
    end
end