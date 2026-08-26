# frozen_string_literal: true

module Workflow::FunctionalDataUtil
  include Va::TaskWfExecutionUtil
  include HttpProxyMethods
  include Itil::ApprovalModelHelper

  CONTEXT_DATA_FILE_NAME = 'workflow_data/%{job_id}.txt'
  CONTEXT_DATA_SUBFLOW_FILE_NAME = 'subflow_data/%{evaluate_on_id}/%{subflow_node_id}/%{job_id}/%{iteration}.txt'
  CONTEXT_LOOP_DATA_FILE_NAME = 'loop_data/%{evaluate_on_id}/%{loop_node_id}/%{job_id}/%{iteration}.txt'

  def store_node_context(evaluate_on, type, label_id, node_id, data)
    data['node_label_id'] = node_label_id(label_id, type) unless type == :parser
    if Account.current.er_wf_execution_job_id?
      context_data = retrieve_node_context(evaluate_on)
    else
      context_data = load_context_data(evaluate_on)
    end
    context_data[node_id] = data
    Rails.logger.info "Context data: #{context_data}, evaluate_on: #{evaluate_on}, type: #{type}, label_id: #{label_id}, node_id: #{node_id}, data: #{data}"
    evaluate_on.instance_variable_set(context_variable_name, context_data)
  end

  def save_evaluate_on(evaluate_on)
    if evaluate_on.is_a?(Itil::ItTask)
      save_task(evaluate_on)
    else
      invoke_bulk_approval_group_creation(evaluate_on, Current.wf_jid) if evaluate_on.save && defined?(invoke_bulk_approval_group_creation)
      errors = evaluate_on.errors
      if errors.any?
        Rails.logger.error "Error at evaluate on save - #{errors.messages}"
        NewRelic::Agent.notice_error(Workflow::Exceptions::Common::CustomRollback.new("Error at evaluate on save - #{errors.messages}"))
        return false
      end
      return true
    end
  end

  def store_node_context_associated_module(target_module, evaluate_on)
    context_data = evaluate_on.instance_variable_get(context_variable_name) || {}
    target_module.instance_variable_set(context_variable_name, context_data)
  end

  def retrieve_node_context(evaluate_on, variable_name: context_variable_name)
    evaluate_on.instance_variable_get(variable_name) || {}
  end

  def load_context_data(evaluate_on, workflow_id = nil)
    if Account.current.er_wf_execution_job_id?
      workflow_run_id = execution_job_tracker(evaluate_on, workflow_id, { tracker_method: :load_context_data }).load_job_id
    else
      workflow_run_id = @execution_job_id
    end
    Rails.logger.info("LoadContextData::execution_job_id is nil") if workflow_run_id.nil?
    memory_data = evaluate_on.instance_variable_get(context_variable_name) || {}
    file_name = context_data_file_name(workflow_run_id)
    memory_data.merge!(context_data(file_name))
    Rails.logger.info("memory_data: #{memory_data&.keys.inspect}") if Account.current&.wf_context_read_log?
    evaluate_on.instance_variable_set(context_variable_name, memory_data)
  end

  def load_context_data_if_exists(evaluate_on, workflow_id = nil)
    if Account.current.er_wf_execution_job_id?
      workflow_run_id = execution_job_tracker(evaluate_on, workflow_id, { tracker_method: :load_context_data }).load_job_id
    else
      workflow_run_id = @execution_job_id
    end
    Rails.logger.info("LoadContextData::execution_job_id is nil") if workflow_run_id.nil?
    memory_data = evaluate_on.instance_variable_get(context_variable_name) || {}
    file_name = context_data_file_name(workflow_run_id)
    memory_data.merge!(context_data(file_name)) if CloudAdapter::Storage.exists?(file_name, S3_CONFIG[:bucket])
    Rails.logger.info("memory_data: #{memory_data&.keys.inspect}") if Account.current&.wf_context_read_log?
    evaluate_on.instance_variable_set(context_variable_name, memory_data)
  end

  def store_context_data(evaluate_on, workflow_id = nil)
    if Account.current.er_wf_execution_job_id?
      workflow_run_id = execution_job_tracker(evaluate_on, workflow_id, { tracker_method: :store_context_data }).load_job_id
    else
      raise Exception, 'execution_job_id is nil' if @execution_job_id.nil?
      workflow_run_id = @execution_job_id
      store_job_id(evaluate_on, workflow_id)
    end
    raise Workflow::Exceptions::Common::JidException.new('execution_job_id is nil') if workflow_run_id.nil?
    file_name = context_data_file_name(workflow_run_id)
    data = evaluate_on.instance_variable_get(context_variable_name) || {}
    begin
      CloudAdapter::Storage.store(file_name, Marshal.dump(data), S3_CONFIG[:bucket])
      # should not process the response from flint unless the context is written to S3
      unless Account.current.er_subflows? && @hidden_node_encountered
        resolved_workflow_id = resolve_sf_workflow_id(workflow_id)
        redis_key = Itil::RedisKeys::WF_CONTEXT_VALIDATION_V3 % { wf_jid: Current.wf_jid, mod_id: evaluate_on.display_id, workflow_id: resolved_workflow_id, current_iteration: evaluate_on.instance_variable_get(:@current_iteration).to_i }
        Rails.logger.info("[REDIS_KEY_BEFORE_WHILE_WRITING_TO_S3] #{redis_key}")
        BaseRedis.set_key_and_expiry(redis_key, true, 20.minutes.to_i)
      end
    rescue Exception => e
      # :nocov:
      NewRelic::Agent.notice_error(e)
      # :nocov:
      Rails.logger.info("Error while marshal dump for account: #{Account.current.id}, error: #{e.inspect} data: #{data.inspect}")
    end
  end

  def clear_context_data(evaluate_on, workflow_id = nil)
    if Account.current.er_wf_execution_job_id?
      tracker = execution_job_tracker(evaluate_on, workflow_id, { tracker_method: :clear_context_data })
      workflow_run_id = tracker.load_job_id
    else
      workflow_run_id = @execution_job_id
    end
    if workflow_run_id.nil?
      NewRelic::Agent.notice_error(Workflow::Exceptions::Common::JidException.new('execution_job_id is nil'))
      ::Utils::TaggedLogger.info('execution_job_id is nil while clearing context data', evaluate_on.id)
      return
    end
    file_name = context_data_file_name(workflow_run_id)
    retries ||= 0
    begin
      CloudAdapter::Storage.delete(file_name, S3_CONFIG[:bucket])
      evaluate_on.instance_variable_set(context_variable_name, {})
      if Account.current.er_wf_execution_job_id?
        tracker.clear_job_id
      else
        clear_job_id(evaluate_on, workflow_id)
      end
    rescue EOFError => e
      if retries < 2
        Rails.logger.info("Account: #{Account.current.id} EOFError on delete_object for #{file_name}, retrying (#{retries + 1}) - error: #{e.inspect}")
        retries += 1
        sleep(1)
        retry
      else
        Rails.logger.info("Account: #{Account.current.id} Persistent EOFError on S3 delete after 3 attempts: #{e.message}")
        raise
      end
    end
  end

  def resolve_sf_workflow_id(workflow_id)
    workflow = Account.current.workflows.find_by(id: workflow_id)
    if Account.current.er_subflows? && workflow.subflow?
      workflow = Workflow::WorkflowNode.find_by(id: evaluate_on.instance_variable_get(:@subflow_node_id)).workflow
      resolve_from_loop_wf(workflow)
    elsif Account.current.er_wf_loop_node? && workflow.loop_block?
      Workflow::WorkflowNode.find_by(id: evaluate_on.instance_variable_get(:@loop_node_id)).workflow_id
    else
      workflow_id
    end
  end

  def resolve_from_loop_wf(workflow)
    workflow.loop_block? ? Workflow::WorkflowNodeMapping.find_by(account_id: Account.current.id, subflow_id: workflow.id)&.node&.workflow_id : workflow.id
  end

  def load_job_id(evaluate_on, workflow_id = nil)
    redis_key = job_id_redis_key(evaluate_on, workflow_id)
    BaseRedis.get_key(redis_key) || SecureRandom.uuid
  end

  # rubocop:disable Metrics/AbcSize
  def resolved_node_data(evaluate_on, node_params, payload_hash = false, options = {})
    begin
      render_hash = { map_class(evaluate_on.class.name) => evaluate_on }
      content_type, filters = web_request_sanitize_params options
      if evaluate_on.is_a?(Itil::ItTask)
        parent_entity = evaluate_on.taskable
        render_hash.update({ map_class(parent_entity.class.name) => parent_entity })
      end
      if !payload_hash && (node_params.is_a?(String) && node_params =~ /ittask/)
        associated_entity = evaluate_on.instance_variable_get(:@associated_evaluate_on)
        render_hash.update({'ittask' => associated_entity }) if associated_entity.present? && associated_entity.is_a?(Itil::ItTask)
      end
      doer = Account.current.all_users.find_by(id: Thread.current[:observer_doer_id]) if Thread.current[:observer_doer_id]
      service_desk_name = WorkspaceStrategies::Helpers::PlaceholderMethods.fetch('service_desk_name', entity: evaluate_on)
      render_hash.update({'helpdesk_name' => evaluate_on.account.portal_name, 'service_desk_name' => service_desk_name, 'current_date_and_time' => Time.zone.now.strftime(Account.current.date_type(:short_day_with_time_and_zone)), 'current_date_and_time_iso' => current_date_and_time_in_iso})
      render_hash.update({'event_performer_id' => doer.id, 'event_performer_name' => doer.name, 'event_performer_email' => doer.email}) if doer.present?
      render_hash.update({'helpdesk_url' => evaluate_on.account.full_domain, 'service_desk_url' => evaluate_on.account.full_domain})
      fetch_approval_details(evaluate_on, render_hash) if evaluate_on.respond_to?(:approvals) && node_params.to_s =~ /approval/i
      resolved_placeholders(render_hash, evaluate_on)
      if payload_hash # when both key and value has placeholders in a hash. Use this.
        Liquid::TemplateInFormat.parse_hash(node_params).render_hash(render_hash)
      elsif node_params.is_a?(Hash)
        node_params.each do |key, value|
          # Resolving key and value separately, as using Liquid::TemplateInFormat.parse_hash will not resolve for empty string('')
          node_params[key] = Liquid::Template.parse(value.to_s).render(render_hash)
        end
      else
        Liquid::TemplateInFormat.parse(node_params, content_type).render(render_hash, filters)
      end
    rescue Liquid::SyntaxError, Liquid::FilterNotFound, Liquid::StandardError => ex
      ie = Workflow::Exceptions::Common::LiquidError.new("class: #{ex.class} message: #{ex.message}")
      ie.set_backtrace(ex.backtrace)
      NewRelic::Agent.notice_error(ie)
      Rails.logger.info("Exception raised while liquid parsing - resolved_node_data, error_message: #{ex.message}, error_class: #{ex.class}")
      return ''
    end
  end
  # rubocop:enable Metrics/AbcSize

  def resolve_test_params(render_hash_data, node_params, payload_hash = false, options = {})
    begin
      if payload_hash
        Liquid::TemplateInFormat.parse_hash(node_params).render_hash(render_hash_data)
      elsif ParamsHelper.hash_like?(node_params)
        node_params.each do |key, value|
          node_params[key] = Liquid::Template.parse(value.to_s).render(render_hash_data)
        end
      else
        resolve_test_params_string_liquid(render_hash_data, node_params, options)
      end
    rescue Liquid::SyntaxError, Liquid::FilterNotFound, Liquid::StandardError => ex
      Rails.logger.error("Exception raised while liquid parsing - resolve_test_params, error_message: #{ex.message}, error_class: #{ex.class}")
      return ''
    end
  end

  def request_decrypt_values(data)
    return unless data.dig(:authentication, :auth_value)
    data[:authentication][:auth_value] = decrypt(data[:authentication][:auth_value])
  end

  def mask_auth_values(data)
    # masking the password(auth_value) field for inline credentials in the workflow node.
    return unless data.dig(:authentication, :auth_value)
    data[:authentication][:auth_value] = ""
  end

  def current_date_and_time_in_iso
    BaseDrop.new({}).date_in_iso(Time.zone.now)
  end

  private

  def resolve_test_params_string_liquid(render_hash_data, node_params, options)
    content_type, filters = web_request_sanitize_params(options)

    template = if content_type
      Liquid::TemplateInFormat.parse(node_params, content_type)
    else
      Liquid::TemplateInFormat.parse(node_params)
    end

    template.render(render_hash_data, filters || {})
  end

  def store_job_id(evaluate_on, workflow_id = nil)
    redis_key = job_id_redis_key(evaluate_on, workflow_id)
    BaseRedis.set_key(redis_key, @execution_job_id)
  end

  def clear_job_id(evaluate_on, workflow_id = nil)
    redis_key = job_id_redis_key(evaluate_on, workflow_id)
    BaseRedis.remove_key(redis_key)
  end

  def execution_job_tracker(evaluate_on, workflow_id, args = {})
    Workflow::ExecutionJobTracker.new(evaluate_on, workflow_id, args)
  end

  def context_data(file_name)
    begin
      Marshal.load(CloudAdapter::Storage.read(file_name, S3_CONFIG[:bucket]))
    rescue Aws::S3::Errors::NoSuchKey => ex
      NewRelic::Agent.notice_error(ex)
      Rails.logger.info("read_context_data_NoSuchKey #{file_name} error: #{ex.inspect}")
      {}
    rescue => e
      Rails.logger.info("read_context_data_exception #{file_name} error: #{e.inspect}")
      JSON.load(CloudAdapter::Storage.read(file_name, S3_CONFIG[:bucket]))
    end
  end

  # Need to deprecate older case after confirm Itil::RedisKeys::WF_JID is not having any data
  def job_id_redis_key(object, workflow_id = nil)
    older_key = Itil::RedisKeys::WF_JID % {account_id: Account.current.id, mod: object.class.name, mod_id: object.display_id}
    return older_key if workflow_id.blank?
    new_redis_key = job_id_redis_key_new(object, workflow_id)
    migrate_older_key(older_key, new_redis_key) if BaseRedis.get_key(older_key)
    return new_redis_key if BaseRedis.get_key(new_redis_key) || Current.wf_jid.blank?
    execution_job_id_key(workflow_id)
  end

  def migrate_older_key(older_key, new_key)
    BaseRedis.set_key(new_key, BaseRedis.get_key(older_key))
    BaseRedis.remove_key(older_key)
  end

  def job_id_redis_key_new(object, workflow_id)
    Itil::RedisKeys::WF_JOB_ID % {account_id: Account.current.id, mod: object.class.name, mod_id: object.display_id, workflow_id: workflow_id}
  end

  def execution_job_id_key(workflow_id)
    Itil::RedisKeys::WORKFLOW_EXECUTION_ID % { account_id: Account.current.id, jid: Current.wf_jid, workflow_id: workflow_id}
  end

  def resolved_placeholders(render_hash, act_on)
    object_data = retrieve_node_context(act_on)
    object_data.each do |key, value|
      next if value.blank?
      node_type = Workflow::WORKFLOW_CONSTANTS.detect { |_k, v| key.to_i.in?(v) }&.first
      node_label_id = value.is_a?(JsonDrop) ? value.source[:node_label_id] : value['node_label_id']
      value['counter'] = act_on.instance_variable_get(:@current_iteration).to_s if node_type.eql?(:loop_block)
      render_hash[node_label_id] = value
    end
  end

  def push_failure_log_to_central(node, evaluate_on, meta_data, node_type, message, job_id = nil, status_code = 405)
    output_meta = {status_code: status_code, system_message: message, status: 'failure'}
    push_log_to_central(node, evaluate_on, meta_data, node_type, output_meta, job_id)
  end

  def push_log_to_central(node, evaluate_on, meta_data, node_type, output_meta, job_id = nil)
    workflow_log = Workflow::Log.new
    workflow = node.flow_root.workflow
    if Account.current.er_wf_execution_job_id?
      job_id = execution_job_tracker(evaluate_on, workflow.id, { tracker_method: :push_log_to_central }).load_job_id unless job_id
    else
      job_id = load_job_id(evaluate_on) unless job_id
    end
    additional_details = meta_data.merge({workflow_id: workflow.id, node_id: node.id , node_type: node_type.to_s, timestamp: Time.now.utc.iso8601(3)})
    additional_details['subflow_node_id'] = evaluate_on.instance_variable_get(:@subflow_node_id) if Account.current.er_subflows?
    additional_details['loop_node_id'] = evaluate_on.instance_variable_get(:@loop_node_id) if Account.current.er_subflows?
    workflow_log.set_central_properties(additional_details.deep_stringify_keys, workflow.module_type, workflow.name, node.label, node.id, output_meta.deep_stringify_keys, job_id, evaluate_on.human_display_id, node_type.to_s, workflow.workspace_id)
    workflow_log.safe_send(:push_to_central_v2)
  end

  def web_request_sanitize_params(options)
    return unless options[:node_type].eql?(:web_request)

    return Va::Webhook::Constants::JSON, { filters: [Va::Webhook::HelperMethods] }
  end

  # Determines which instance variable to use for context data
  def context_variable_name
    if respond_to?(:evaluate_on) && evaluate_on.instance_variable_defined?(:@active_context_selector)
      Rails.logger.info("active_context_selector defined, #{evaluate_on.instance_variable_get(:@active_context_selector)}")
      # For input / output placeholders resolve, we need fetch based on the defined instance variable in subflow_pass_through_manager
      return evaluate_on.instance_variable_get(:@active_context_selector)
    end

    if Account.current.er_subflows? && a_subflow?
      :@subflow_meta
    elsif Account.current.er_wf_loop_node? && loop_block?
      :@loop_block_meta
    else
      :@workflow_meta
    end
  end

  def a_subflow?
    case self.class.name
    when 'RuleEngine::Action'
      external_attr[:rule].workflow.subflow?
    else
      instance_variable_defined?(:@workflow) && @workflow.subflow?
    end
  rescue => e
    Rails.logger.info "[CONTEXT_VARIABLE_FETCH_ERROR] #{e.message}"
    false
  end

  def loop_block?
    case self.class.name
    when 'RuleEngine::Action'
      external_attr[:rule].workflow.loop_block?
    else
      instance_variable_defined?(:@workflow) && @workflow.loop_block?
    end
  rescue => e
    Rails.logger.info "[CONTEXT_VARIABLE_FETCH_ERROR] #{e.message}"
    false
  end

  def context_data_file_name(workflow_run_id)
    return fetch_for_subflow_manager(workflow_run_id) if respond_to?(:evaluate_on) && evaluate_on.instance_variable_defined?(:@active_context_selector)

    if Account.current.er_subflows? && instance_variable_defined?(:@workflow) && @workflow.subflow?
      CONTEXT_DATA_SUBFLOW_FILE_NAME % {
        evaluate_on_id: evaluate_on.id,
        job_id: workflow_run_id,
        subflow_node_id: evaluate_on.instance_variable_get(:@subflow_node_id),
        iteration: evaluate_on.instance_variable_get(:@current_iteration).to_i
      }
    elsif Account.current.er_wf_loop_node? && instance_variable_defined?(:@workflow) && @workflow.loop_block?
      CONTEXT_LOOP_DATA_FILE_NAME % {
        evaluate_on_id: evaluate_on.id,
        job_id: workflow_run_id,
        loop_node_id: evaluate_on.instance_variable_get(:@loop_node_id),
        iteration: evaluate_on.instance_variable_get(:@current_iteration).to_i
      }
    else
      CONTEXT_DATA_FILE_NAME % { job_id: workflow_run_id }
    end
  end

  def fetch_for_subflow_manager(workflow_run_id)
    case evaluate_on.instance_variable_get(:@active_context_selector)
    when :@subflow_meta
      CONTEXT_DATA_SUBFLOW_FILE_NAME % {
        evaluate_on_id: evaluate_on.id,
        job_id: workflow_run_id,
        subflow_node_id: evaluate_on.instance_variable_get(:@subflow_node_id),
        iteration: evaluate_on.instance_variable_get(:@current_iteration).to_i
      }
    when :@loop_block_meta
      CONTEXT_LOOP_DATA_FILE_NAME % {
        evaluate_on_id: evaluate_on.id,
        job_id: workflow_run_id,
        loop_node_id: evaluate_on.instance_variable_get(:@loop_node_id),
        iteration: evaluate_on.instance_variable_get(:@current_iteration).to_i
      }
    else
      CONTEXT_DATA_FILE_NAME % { job_id: workflow_run_id }
    end
  end

  def clear_context_for_deleted_parent_workflow(evaluate_on, node)
    Rails.logger.info("Clearing context for deleted parent workflow for evaluate_on: #{evaluate_on.id}, node: #{node&.id}")
    context_clean_helper = Workflow::Service::ContextCleanupHelper.new(evaluate_on)
    context_clean_helper.clear_context_data_for_workflow(node.workflow) unless node.nil?
    context_clean_helper.clear_context_data_for_subflow(evaluate_on.workflow_event.workflow)
    evaluate_on.workflow_event.clear_job_id_for_approval(evaluate_on)
    evaluate_on.wf_event_id = nil
  end
end
