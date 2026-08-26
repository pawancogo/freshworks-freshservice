# frozen_string_literal: true
class Central::SyncController < ApiApplicationController
  skip_before_action :check_privilege, :load_object
  before_action :validate_params, only: [:sync]

  def sync
    job_id = SidekiqWorker.enqueue(Central::SyncWorker, @sync_params)
    Rails.logger.info("Enqueue central sync for account: #{Account.current.id}, job_id: [#{job_id}], params: [#{@sync_params}]")
    @json_response = {job_id: job_id}.to_json
    Central::SyncStatus.new({job_id: job_id, account_id: Account.current.id, entity: @sync_params['model']}).persist
    render '/json_response', status: :accepted
  end

  def sync_status
    status = Central::SyncStatus.fetch(params[:job_id])
    log_and_render_404 and return unless status
    @json_response = status.to_json
    render '/json_response'
  end

  protected

  def current_account
    @current_account ||= Account.fetch_by_id(params[:account_id])
    raise ActiveRecord::RecordNotFound unless @current_account
    @current_account
  end

  private

  # Fetch shard based on account id passed in params
  def fetch_shard
    env['SHARD'] ||= ShardMapping.lookup_with_account_id(params[:account_id])
  end

  def validate_params
    central_sync = Central::SyncCommand.new(params)
    render_errors central_sync.errors unless central_sync.valid?
    @sync_params = central_sync.instance_values.except('errors', 'validation_context')
  end
end
