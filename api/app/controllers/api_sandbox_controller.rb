# frozen_string_literal: true

class ApiSandboxController < ApiApplicationController
  include Sandbox::HelperMethods
  include Sandbox::Handler::DiffDecorator
  include Sandbox::Helper::AccountHelper
  include Sandbox::Helper::DestroyHelper

  skip_before_action :build_object
  skip_before_action :load_object, only: [:diff, :system_diff, :sync, :regenerate_diff,
                                          :status, :destroy, :sync_logs, :sync_diff, :resync, :validate_sync, :resolve_conflict]
  before_action :verify_diff_access, only: [:diff, :system_diff,:regenerate_diff, :sync]
  before_action :block_legacy_sandbox_creation, only: [:create]
  before_action :verify_create_access, only: [:create]
  before_action :verify_create_access_esm, only: [:create]
  before_action :verify_destroy_access, only: [:destroy,:sync_logs, :sync_diff]
  before_action :verify_destroy_access_esm, only: [:destroy]
  before_action :validate_status_param, only: [:status]
  before_action :verify_duplicate_sync, only:[:sync, :regenerate_diff]
  before_action :verify_valid_operation, only:[:regenerate_diff]
  before_action :verify_valid_diff_presence, only: %i[sync validate_sync]
  before_action :diff_timeout, only:[:diff, :status]
  before_action :validate_migration_status

  def index
    key = Account.current.is_sandbox? ? "prod" : "sandbox"
    @response_data = {"#{key}_url": Account.current.send("#{key}_url")}
    render "/response"
  end

  def create
    create_sandbox_esm
    render '/response'
  end

  def create_sandbox_esm
    sb_acc_available = current_account.has_sandbox?
    ws_display_id = Workspace.current.display_id
    sb_account_id = sb_acc_available ? current_account.sandbox_account_id : nil
    sandbox_job = create_sandbox_job(current_account.id, sb_account_id , SandboxJob::JOB_TYPES[:account_creation], ws_display_id)
    sub_domain = "#{current_account.domain}-fs-sandbox"
    if sb_acc_available || validate_domain?(sub_domain)
      enqueue_create_sandbox(sub_domain, ws_display_id, sb_acc_available)
    else
      raise_create_error(sandbox_job)
    end
  end

  def enqueue_create_sandbox(sub_domain, ws_display_id = nil, sb_acc_available = false)
    SidekiqWorker.enqueue(Sandbox::CreateSandboxWorker, {
      current_user_id: api_current_user.id,
      domain_name: sub_domain,
      ws_display_id: ws_display_id,
      sb_acc_available: sb_acc_available
    })
    @response_data = { success: true, message: I18n.t('sandbox.email_message.create') }
  end

  def diff
    process_diff
  end

  # Adding this method to get system diff for debuging purpose , we can remove this once sandbox is stable
  def system_diff
    prod_account_id = current_account.prod_account_id
    @response_data  = get_diff_content(prod_account_id,current_account.id)
    render "/response"
  end

  def regenerate_diff
    process_diff(true)
  end

  def destroy
    sandbox_account_id = current_account.sandbox_account_id
    ws_display_id = Workspace.current.display_id
    if sandbox_account_id.present? && current_account.ws_sandbox?
      wf_user_ids = get_requesters_from_sandbox if current_account.freshid_v2_restricted_requester? || (current_account.freshid_phase3_enabled? && (current_account.msp_enabled? || current_account.multi_account_msp_enabled?))
      create_sandbox_job(current_account.id, sandbox_account_id, SandboxJob::JOB_TYPES[:destroy_sandbox], ws_display_id)
      SidekiqWorker.enqueue(Sandbox::DestroyWorker, {
        account_id: current_account.id,
        current_user_email: api_current_user.email,
        new_user_ids: wf_user_ids,
        create_tag: false,
        sandbox_account_id: sandbox_account_id,
        workspace_id: ws_display_id,
        single_workspace_destroy: any_other_active_sandbox_available?(current_account, sandbox_account_id)
      })
      @response_data = {success: true, message: I18n.t('sandbox.destroy_success') }
    else
      @response_data = {success: true, message: I18n.t('sandbox.sandbox_not_present') }
    end
    render '/response'
  end

  def sync
    prod_account_id = current_account.prod_account_id
    create_sandbox_job(prod_account_id, current_account.id, SandboxJob::JOB_TYPES[:sync_sandbox], Workspace.current.display_id)
    SidekiqWorker.enqueue(Sandbox::SyncWorker, { account_id: prod_account_id, current_user_email: api_current_user.email, workspace_id: Workspace.current.display_id})
    @response_data = { success: true, message: I18n.t('sandbox.email_message.sync') }
    render "/response"
  end

  def resync
    prod_account_id = current_account.prod_account_id
    SidekiqWorker.enqueue(Sandbox::SyncWorker, { account_id: prod_account_id, current_user_email: api_current_user.email, retry_sync: true, workspace_id: Workspace.current.display_id })
    @response_data = { success: true, message: I18n.t('sandbox.email_message.sync') }
    render "/response"
  end

  def validate_sync
    prod_account_id = current_account.prod_account_id
    create_sandbox_job(prod_account_id, current_account.id, SandboxJob::JOB_TYPES[:validate_sandbox], Workspace.current.display_id)
    SidekiqWorker.enqueue(Sandbox::SyncWorker, { account_id: prod_account_id, current_user_email: api_current_user.email, validate_sync: true, workspace_id: Workspace.current.display_id })
    @response_data = { success: true }
        render "/response"
  end

  def resolve_conflict
    conflict_data = {}
    prod_account_id = current_account.prod_account_id
    conflict_data["production"] = JSON.parse(params.dig("api_sandbox", "production"))
    conflict_data["sandbox"] = JSON.parse(params.dig("api_sandbox", "sandbox"))
    create_sandbox_job(prod_account_id, current_account.id, SandboxJob::JOB_TYPES[:resolve_conflict], Workspace.current.display_id)
    change_diff_sandbox_job_status(prod_account_id, current_account.id, SandboxJob::STATUSES[:completed], SandboxJob::STATUSES[:in_progress])
    SidekiqWorker.enqueue(Sandbox::ConflictWorker, {
      prod_account_id: prod_account_id,
      current_user_email: api_current_user.email,
      conflict_data: conflict_data,
      workspace_id: Workspace.current.display_id
    })
    @response_data = diff_queued_status
    render "/response"
  end

  def status
    render_job_status
  end

  def sync_logs
    items = SandboxJob.where({account_id: current_account.id, sandbox_account_id: nil, job_type: SandboxJob::JOB_TYPES[:sync_sandbox], workspace_id: Workspace.current.display_id})
    render_view(SandboxBluePrint, items, 200, {view: :history_view, root: :sandbox_job})
  end

  def sync_diff
    diff_path = sync_diff_path(params[:id], current_account.id, Workspace.current.display_id)
    begin
      diff_data = CloudAdapter::Storage.read(diff_path, S3_CONFIG[:bucket])
      @response_data = YAML.load(diff_data)
    rescue => e
      @response_data = {diff_content: {}}
    end
    @response_data[:sync_time] = SandboxJob.find(params[:id]).updated_at.strftime(Account.current.date_type(:short_day))
    render "/response"
  end

  def validate_filter_params(additional_fields = [])
    additional_fields = [:workspace_id]
    super(additional_fields)
  end

  private

		def feature_name
			:sandbox
		end

    def diff_timeout
      sandbox_account_id = current_account.id
      prod_account_id = current_account.prod_account_id
      conflict_args = {job_type: SandboxJob::JOB_TYPES[:resolve_conflict], sandbox_account_id: sandbox_account_id, account_id: prod_account_id, status: SandboxJob::STATUSES[:in_progress], workspace_id: Workspace.current.display_id}
      conflict_job = SandboxJob.where(conflict_args).last
      diff_args = {job_type: SandboxJob::JOB_TYPES[:diff_calculation], sandbox_account_id: sandbox_account_id, account_id: prod_account_id, workspace_id: Workspace.current.display_id}
      diff_job = SandboxJob.where(diff_args).last
      # Diff job will be timed out after 15 mins of diff process initiation. 30 mins for Legacy sandbox
      timeout_time = Account.current.v2_prod? ? 15 : 30
      diff_job.mark_as_error!({error: "diff_timeout"}.to_json) if diff_job &&
          diff_job.status == SandboxJob::STATUSES[:in_progress] && ((Time.now.utc - diff_job.created_at.utc) / 60) >= timeout_time && conflict_job.blank?
    end

    def process_diff(forceful=false)
      prod_account_id = current_account.prod_account_id
      diff_data = get_diff_content(prod_account_id, current_account.id, Sandbox::Constants::UI_DIFF, forceful)
      unless diff_data.key?(:status)
        sync_error = search_sandbox_job(prod_account_id, current_account.id, SandboxJob::JOB_TYPES[:sync_sandbox], SandboxJob::STATUSES[:validation_error], Workspace.current.display_id).last
        # TODO - To be removed after Validate Sync completely onboarded.
        diff_data[:validation_data] = sync_error.additional_data if sync_error
        sync_validation = search_sandbox_job(prod_account_id, current_account.id, SandboxJob::JOB_TYPES[:validate_sandbox], [SandboxJob::STATUSES[:in_progress], SandboxJob::STATUSES[:completed]], Workspace.current.display_id).last
        if sync_validation
          diff_data[:validation_data] = sync_validation.additional_data
          diff_data[:test_sync_status] = SandboxJob::STATUSES.invert[sync_validation.status]
        end
      end
      @response_data = diff_data
      render "/response"
    end

  def block_legacy_sandbox_creation
    return if Rails.env.test? || Rails.env.staging?

    latest_expiry_date = Account.current.get_esm_final_expiry_date(context_tags: ['WorkspaceSandboxCreationValidation'])
    is_sandbox_creation_allowed = Sandbox::Helper::AccountHelper.legacy_sandbox_creation_allowed_for_datetime?(Account.current.id)
    return if latest_expiry_date.present? && (latest_expiry_date.utc > DateTime.now.utc) && is_sandbox_creation_allowed

    message = "message = Legacy sandbox creation blocked | latest_expiry_date = #{latest_expiry_date.inspect} "\
      "| is_sandbox_creation_allowed = #{is_sandbox_creation_allowed.inspect}"
    ::Utils::TaggedLogger.info(message, 'LegacySandboxExpiry', 'WorkspaceSandboxCreationValidation', 'Blocked')

    @response_data = {
      success: false,
      is_sandbox_creation_cutoff_exceeded: true
    }
    render '/response'
  end

    def verify_valid_operation
      invalid_statuses = [SandboxJob::STATUSES[:error], SandboxJob::STATUSES[:in_progress], SandboxJob::STATUSES[:completed]]
      sync_err_job = search_sandbox_job(current_account.prod_account_id, current_account.id, SandboxJob::JOB_TYPES[:sync_sandbox], invalid_statuses, Workspace.current.display_id).any?
      diff_in_progress = search_sandbox_job(current_account.prod_account_id, current_account.id, SandboxJob::JOB_TYPES[:diff_calculation], SandboxJob::STATUSES[:in_progress], Workspace.current.display_id).any?
      render_errors({message: I18n.t("sandbox.operation_error")}, {code: "operation_not_allowed"}) if sync_err_job || diff_in_progress
    end

    def verify_valid_diff_presence
      diff_job = search_sandbox_job(current_account.prod_account_id, current_account.id, SandboxJob::JOB_TYPES[:diff_calculation], SandboxJob::STATUSES[:completed], Workspace.current.display_id)
      render_errors({message: I18n.t('sandbox.diff_not_generated_error')}, {code: 'diff_not_generated_error'}) if diff_job.blank?
    end

    def verify_diff_access
      render_errors({message: I18n.t("sandbox.operation_not_allowed")}, {code: "operation_not_allowed"}) and return unless current_account.is_sandbox?
      render_errors({message: I18n.t("sandbox.create_msg")}, {code: "operation_not_allowed"}) and return if !current_account.ws_prod?
    end

    def verify_destroy_access
      render_errors({message: I18n.t("sandbox.operation_error")}, {code: "operation_not_allowed"}) and return if current_account.is_sandbox?
    end

    def verify_destroy_access_esm
      # Allow workspace destroy only for users having access to that workspace
      render_errors({message: I18n.t('sandbox.unauthorized.destroy', name: Workspace.current.name)}, {code: 'unauthorized'}) and return unless permissible_ws?
      render_errors({message: I18n.t('sandbox.creation_inprogress')}, {code: 'unauthorized'}) and return if other_ws_create_inprogress?
      render_errors({message: I18n.t('sandbox.destroy_inprogress')}, {code: 'unauthorized'}) if last_ws_destroy_inprogress?
    end

    def verify_create_access
      return if verify_ws_access
      render_errors({message: I18n.t("sandbox.operation_error")}, {code: "operation_not_allowed"}) and return if current_account.is_sandbox?
      Rails.logger.info "Before clearing cache - Current account has sandbox : #{current_account.ws_sandbox?}"
      clear_sandbox_config
      Rails.logger.info "After clearing cache - Current account has sandbox : #{current_account.ws_sandbox?}"
      render_errors({message: I18n.t("sandbox.has_sandbox_account")}, {code: "operation_not_allowed"}) and return if current_account.ws_sandbox?
      render_errors({message: I18n.t("sandbox.sandbox_creation_in_progress")}, {code: "operation_not_allowed"}) if check_creation_status?(SandboxJob::STATUSES[:in_progress])
    end

    def verify_ws_access
      return if permissible_ws?
      error_hash = current_account.is_sandbox? ? {message: I18n.t('sandbox.operation_error')} : {message: I18n.t('sandbox.unauthorized.create', name: Workspace.current.name)}
      render_errors(error_hash, {code: 'operation_not_allowed'}) and return true
    end

    def verify_create_access_esm
      render_errors({message: I18n.t("sandbox.restrict_create.creation_inprogress")}, {code: "operation_not_allowed"}) and return if first_ws_create_inprogress?
      render_errors({message: I18n.t("sandbox.restrict_create.destroy_inprogress")}, {code: "operation_not_allowed"}) and return if last_ws_destroy_inprogress?
    end

    def validate_migration_status
      return true unless BaseRedis.get_key(Redis::RedisKeys::WORKSPACE_MIGRATION_STATUS % {account_id: Account.current.id})
      render_errors({message: I18n.t('common.something_went_wrong')}, {code: "operation_not_allowed"})
    end

    def render_job_status
      condition = {job_type: SandboxJob::JOB_TYPES[@operation], workspace_id: Workspace.current.display_id}
      current_account.is_sandbox? ? condition[:sandbox_account_id] = current_account.id : condition[:account_id] = current_account.id
      sandbox_job = SandboxJob.where(condition).last
      status = sandbox_job ? SandboxJob::STATUSES_BY_TOKEN[sandbox_job.status] : "not queued"
      @response_data = { status: status }
      @response_data.merge!({progress: sandbox_job.additional_data[:progress]}) if sandbox_job.present? && sandbox_job.additional_data.present? && @operation.in?(SandboxJob::JOBS_WITH_PROGRESS)
      render "/response"
    end

    def validate_status_param
      @operation = params[:operation].to_sym
      job_list = SandboxJob::READABLE_JOBS
      unless @operation.in?(job_list)
        @response_data = { :invalid_operation => "Operation should be either of these - #{job_list.join(',')}"}
        render "/response"
      end
    end

    def check_creation_status?(expected_status)
      create_args = {job_type: SandboxJob::JOB_TYPES[:account_creation], account_id: current_account.id, workspace_id: Workspace.current.display_id}
      SandboxJob.where(create_args).pluck(:status).last.eql?(expected_status)
    end

    def verify_duplicate_sync
      condition = { sandbox_account_id: current_account.id, job_type: SandboxJob::JOB_TYPES[:sync_sandbox], status: SandboxJob::STATUSES[:in_progress] }
      sync_job = SandboxJob.where(condition)
      render_errors({:message => I18n.t("sandbox.duplicate_sync_message")}, {:code => "operation_not_allowed"}) if sync_job.present?
    end

    def validate_domain?(sub_domain)
      new_domain = "#{sub_domain}.#{AppConfig['base_domain'][Rails.env]}"
      valid_domain = DomainGenerator.valid_domain?(new_domain)
      valid_domain
    end

    def raise_create_error(sandbox_job)
      raise_ticket(SB_CREATE_ERROR_EMAIL, I18n.t('sandbox.create_sandbox_failure'), current_account, current_user.email)
      sandbox_job.mark_as_error!('Sandbox Domain not available')
      @response_data = { success: false }
    end

    def admin_module
      true
    end
end
