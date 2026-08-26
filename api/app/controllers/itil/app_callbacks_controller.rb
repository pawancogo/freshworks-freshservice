# frozen_string_literal: true

class Itil::AppCallbacksController < ApiApplicationController
  include Redis::OthersRedis
  include Metering::Helper
  include Va::OrchestrationConstants

  skip_before_action :check_privilege, :load_object, only: [:handle_orchestration, :handle_webrequest, :preview, :preview_webrequest]
  before_action :validate_event_context, :validate_context_data, only: [:handle_orchestration, :handle_webrequest]
  before_action :validate_header, only: [:handle_orchestration, :preview, :handle_webrequest, :preview_webrequest]
  before_action :validate_callback, only: [:handle_orchestration, :handle_webrequest]

  NEW_CALLBACK_CHECKER = 'API_CALL_%{request_id}'
  WEBHOOK_SPAN_VERSION = 'FLINT_WEBHOOK'.freeze

  def handle_orchestration
    begin
      handle_callback(:orchestration)
    rescue Exception => ex
      Rails.logger.error("Exception occurred in Orchestration callback #{ex.message}")
      NewRelic::Agent.notice_error(ex)
      @response_data = {status: 'failure'}
      render '/response', status: 422
    end
  end

  def preview
    begin
      data = params.dig(:data, :data)
      preview_code = data[:metadata][:preview_code]
      data.delete(:metadata)
      BaseRedis.set_key(preview_code, data.to_json)
      BaseRedis.set_expiry(preview_code, 600)
      @response_data = {status: 'success'}
      render '/response', status: 200
    rescue => ex
      node_type = (action_name == 'preview_webrequest') ? 'webrequest' : 'orchestration'
      Rails.logger.error("Exception occurred in #{node_type} callback #{ex.message}")
      NewRelic::Agent.notice_error(ex)
      @response_data = {status: 'failure'}
      render '/response', status: 422
    end
  end
  alias_method :preview_webrequest, :preview

  def handle_webrequest
    begin
      handle_callback(:webrequest)
    rescue Exception => ex
      Rails.logger.error("Exception occurred in web request callback #{ex.message}")
      NewRelic::Agent.notice_error(ex)
      @response_data = {status: 'failure'}
      render '/response', status: 422
    end
  end

  private

  def handle_callback(callback_type)
    data = params[:data]
    set_others_redis_key(@redis_key, true, 90)
    Rails.logger.info("API is called for callback for params #{params} :: #{callback_type} :: time: #{Time.now.to_f}")
    file_name = SecureRandom.uuid
    data[:exec_type] = callback_type
    CloudAdapter::Storage.store(file_name, data.to_json, S3_CONFIG[:bucket])
    worker_name = "Workflow::#{callback_type.capitalize}Execution"
    SidekiqWorker.enqueue(ActiveRecord::Base.const_get(worker_name), {file_key: file_name, account_id: Account.current.id, acts_as_tenant: true, wf_event_trigger_ids: Current.wf_event_trigger_ids, wf_process_id: data.dig(:data, :metadata, :wf_process_id), wf_jid: data.dig(:data, :metadata, :wf_jid), ev_jid: data.dig(:data, :metadata, :ev_jid), wf_path: data.dig(:data, :metadata, :wf_path), exec_wf_count: data.dig(:data, :metadata, :exec_wf_count)})
    if callback_type == :orchestration && Account.current.workflow_orchestration? && !data.dig(:data, :metadata, :non_metered).present?
      output_status = data.dig(:data, :output, :meta, :status)
      metering_method(:orchestration, :increment_usage_count, output_status)
    elsif callback_type == :webrequest
      output_status = Workflow::Log.new.status_message(params.dig(:data, :data, :response_status))
      metering_method(:webrequest, :increment_usage_count, output_status)
      record_webhook_result_span_tracing(data.dig(:data, :metadata), data.dig(:data, :response_status), output_status)
    end
    @response_data = {status: 'success'}
    render '/response', status: 202
  end

  def record_webhook_result_span_tracing(metadata, response_status, output_status)
    Tracing::SpanAttributes.record_webhook_result_span(
      workflow_id: metadata&.dig(:workflow_id),
      status_code: response_status,
      entity_id: metadata&.dig(:source),
      result: output_status,
      version: WEBHOOK_SPAN_VERSION
    )
  end

  def validate_callback
    begin
      data = params[:data]
      meta_data = data[:data][:metadata]
      mod = meta_data[:source_type]
      mod_id = meta_data[:source]
      workflow_id = meta_data[:workflow_id]
      node_id = meta_data[:node_id]
      @redis_key = NEW_CALLBACK_CHECKER % {request_id: meta_data[:request_id]}
      duplicate_callback = get_others_redis_key(@redis_key)
      render_request_error :duplicate_callback, 202 and return if duplicate_callback
    rescue Exception => ex
      Rails.logger.error("Exception occurred in validating callback #{ex.message}")
      NewRelic::Agent.notice_error(ex)
      @response_data = {status: 'failure'}
      render '/response', status: 422
    end
  end

  def validate_header
    begin
      auth = AuthHelper.check_jwt_format(request.headers['Authorization'])
      action_type = (action_name == 'preview' || action_name == 'handle_orchestration') ? ISSUER : WEBREQUEST_ISSUER
      JWT.decode(auth, AuthHelper.get_service_secret(action_type))[0]
    rescue JWT::DecodeError => dx
      NewRelic::Agent.notice_error(dx)
      @response_data = {status: 'failure'}
      render '/response', status: 401
    end
  end

  def validate_context_data
    workflow_id = resolve_workflow_id(params.dig(:data, :data, :metadata, :workflow_id))
    redis_key = Itil::RedisKeys::WF_CONTEXT_VALIDATION % { wf_jid: params.dig(:data, :data, :metadata, :wf_jid), workflow_id: workflow_id }
    redis_key_v2 = Itil::RedisKeys::WF_CONTEXT_VALIDATION_V2 % { wf_jid: params.dig(:data, :data, :metadata, :wf_jid), mod_id: params.dig(:data, :data, :metadata, :source), workflow_id: workflow_id }
    redis_key_v3 = Itil::RedisKeys::WF_CONTEXT_VALIDATION_V3 % { wf_jid: params.dig(:data, :data, :metadata, :wf_jid), mod_id: params.dig(:data, :data, :metadata, :source), workflow_id: workflow_id, current_iteration: params.dig(:data, :data, :metadata, :current_iteration).to_i }
    redis_key_exists = BaseRedis.get_key(redis_key) || BaseRedis.get_key(redis_key_v2) || BaseRedis.get_key(redis_key_v3)
    if redis_key_exists
      Rails.logger.info("[RACE_CONDITION_CHECK] Account: #{Account.current.id}, Flag enabled: #{Account.current.wf_context_read_log?} , redis_key_exists: true - No race condition detected, context was written before callback arrived")
    else
      Rails.logger.info("[RACE_CONDITION_DETECTED] Account: #{Account.current.id}, Flag enabled: #{Account.current.wf_context_read_log?} , redis_key_exists: false - Callback arrived before S3 context write completed (Redis key not set), customer may experience empty placeholders")
    end
    return unless params.dig(:data, :data, :metadata, :wf_context_write) # to handle blue green dependency
    # ensure the previous context is written to S3 - ref store_context_data method
    log_and_render_422 and return unless redis_key_exists
    BaseRedis.remove_key(redis_key)
    BaseRedis.remove_key(redis_key_v2)
    BaseRedis.remove_key(redis_key_v3)
  end

  def validate_event_context
    return unless Account.current.wf_seamless_exe? && params.dig(:data, :data, :metadata, :event_context_request)

    workflow_id = resolve_workflow_id(params.dig(:data, :data, :metadata, :workflow_id))
    event_write_redis = Itil::RedisKeys::WF_EVENT_CONTEXT % { wf_jid: params.dig(:data, :data, :metadata, :wf_jid), workflow_id: workflow_id }
    render_request_error :not_implemented, 422 and return unless BaseRedis.get_key(event_write_redis)
  end

  def log_and_render_422
    FsLogger.workflow({ message: 'REDIS_KEY_NOT_PRESENT_S3_WRITE_VALIDATION', a: Account.current.id }.to_json)
    render_request_error :not_implemented, 422
  end

  def resolve_workflow_id(workflow_id)
    workflow = Account.current.workflows.find_by(id: workflow_id)
    if Account.current.er_subflows? && workflow.subflow?
      workflow = Workflow::WorkflowNode.find_by(id: params.dig(:data, :data, :metadata, :subflow_node_id)).workflow
      workflow.loop_block? ? Workflow::WorkflowNodeMapping.find_by(account_id: Account.current.id, subflow_id: workflow.id)&.node&.workflow_id : workflow.id
    elsif Account.current.er_wf_loop_node? && workflow.loop_block?
      Workflow::WorkflowNode.find_by(id: params.dig(:data, :data, :metadata, :loop_node_id)).workflow_id
    else
      workflow_id
    end
  end
end
