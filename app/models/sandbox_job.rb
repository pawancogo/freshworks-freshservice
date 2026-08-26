class SandboxJob < ActiveRecord::Base
  not_sharded

  include ::UtilityConcerns::CentralService

  self.table_name = "sandbox_jobs"
  serialize :additional_data, Hash

  central_publishable central_target: :sandbox_job, on: [:update], blueprint: SandboxBluePrint, skip_model_tracking: :true
  belongs_to :workspace, class_name: 'Workspace', primary_key: :display_id
  has_many :sandbox_mapper_data, class_name: 'SandboxMapperData', foreign_key: :sb_job_id, inverse_of: :sandbox_job
  has_many :sandbox_mapping, class_name: 'SandboxMapping', inverse_of: :sandbox_job

  before_create :set_diff_additional_data, if: -> { job_type.eql?(JOB_TYPES[:diff_calculation]) && Account.current.freddy_addons_enabled? }
  after_commit :destroy_sandbox_mapper_data, on: :destroy

  JOB_TYPES = {
    account_creation: 1,
    data_migration:  2,
    diff_calculation: 3,
    data_to_file_prod: 4,
    data_to_file_sandbox: 5,
    merge_branch: 6,
    sync_sandbox: 7,
    destroy_sandbox: 8,
    validate_sandbox: 9,
    resolve_conflict: 10
  }

  JOBS_WITH_PROGRESS = [:account_creation, :diff_calculation, :sync_sandbox]
  READABLE_JOBS = [:account_creation, :diff_calculation, :sync_sandbox, :destroy_sandbox, :validate_sandbox]
  AUDITABLE_JOBS = [:account_creation, :sync_sandbox, :destroy_sandbox]
  JOB_TYPES_BY_TOKEN = JOB_TYPES.invert

  STATUSES = {
  	in_progress: 1,
  	completed: 2,
  	error: 3,
    validation_error: 4
  }

  STATUSES_BY_TOKEN = STATUSES.invert

  def mark_as_completed!
    update_status!(STATUSES[:completed])
  end

  def update_progress(progress)
    rand_progress = rand(progress..progress + 5)
    rand_progress += additional_data[:progress]
    additional_data[:progress] = (rand_progress > 100) ? 100 : rand_progress
    save!
  end

  def mark_as_error!(error_message)
    self.last_error_msg = error_message
    update_status!(STATUSES[:error])
  end

  def push_to_central_v2?
    previous_changes.key?("status") && status == STATUSES[:completed] && JOB_TYPES_BY_TOKEN[job_type].in?(AUDITABLE_JOBS)
  end

  def status_hash
    {
        id: self.status,
        name: STATUSES_BY_TOKEN[self.status]
    }
  end

  def collect_properties_v2(options = {})
    params = super(options)
    params[:central_properties][:workspace_id] = workspace_id.to_s
    params
  end

  def job_type_hash
    {
        id: self.job_type,
        name: JOB_TYPES_BY_TOKEN[self.job_type]
    }
  end

  private

  def update_status!(status)
    current_account = Account.current
    Sharding.select_shard_of(account_id) do
      Account.fetch_by_id(account_id).make_current
      self.status = status
      self.save!
    end
    current_account.make_current
  end

  def destroy_sandbox_mapper_data
    sandbox_mapper_data.select(:id).find_in_batches do |mapper_data_ids|
      SandboxMapperData.where(id: mapper_data_ids).delete_all
      sleep(0.1)
    end
  end

  # rubocop:disable Cop/CopDisableFinder, Style/RedundantSelf
  def set_diff_additional_data
    current_account = Account.current
    required_copilot_licenses = 0
    Sharding.select_shard_of(account_id) do
      prod_account = Account.fetch_by_id(account_id).make_current
      prod_copilot_users = prod_account.copilot_enabled_users
      begin
        Sharding.select_shard_of(sandbox_account_id) do
          sandbox_account = Account.fetch_by_id(sandbox_account_id).make_current
          sb_copilot_users = sandbox_account.copilot_enabled_users
          added_copilot_users = sb_copilot_users.reject { |user_id| prod_copilot_users.include?(user_id) }&.count.to_i
          deleted_copilot_users = prod_copilot_users.reject { |user_id| sb_copilot_users.include?(user_id) || sandbox_account.users.where(id: user_id).empty? }&.count.to_i
          required_copilot_licenses = added_copilot_users - deleted_copilot_users
          Account.reset_current_account
        end
      ensure
        Account.reset_current_account
        prod_account.make_current
      end
    end
    current_account.make_current
    self.additional_data.merge!({required_copilot_license: required_copilot_licenses})
  end
  # rubocop:enable Cop/CopDisableFinder, Style/RedundantSelf
end
