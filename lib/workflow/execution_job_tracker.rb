# frozen_string_literal: true

module Workflow
  class ExecutionJobTracker
    attr_reader :evaluate_on, :workflow_id, :tracker_method

    def initialize(evaluate_on, workflow_id, args)
      @evaluate_on = evaluate_on
      @workflow_id = workflow_id
      @tracker_method = args[:tracker_method]
      @workflow = Account.current.workflows.find_by(id: workflow_id) if Account.current.er_subflows?
    end

    def store_job_id(execution_job_id = nil)
      # For subflows, use the parent workflow's job_id instead of generating a new one
      execution_job_id ||= SecureRandom.uuid
      workflow_job_id_redis_key = job_id_redis_key
      BaseRedis.set_key(workflow_job_id_redis_key, execution_job_id)
      ::Utils::TaggedLogger.info("Job ID Redis key formed during store_job_id is #{workflow_job_id_redis_key}", evaluate_on&.id)
    end

    def load_job_id
      workflow_job_id_redis_key = job_id_redis_key
      execution_job_id = BaseRedis.get_key(workflow_job_id_redis_key)
      ::Utils::TaggedLogger.info("Job ID Redis key formed during load_job_id is #{workflow_job_id_redis_key}", evaluate_on&.id)
      Rails.logger.info("load_job_id is nil for #{tracker_method}") if execution_job_id.nil?
      execution_job_id
    end

    def clear_job_id
      workflow_job_id_redis_key = job_id_redis_key
      ::Utils::TaggedLogger.info("Job ID Redis key formed during clear_job_id is #{workflow_job_id_redis_key}", evaluate_on&.id)
      BaseRedis.remove_key(workflow_job_id_redis_key)
    end

    private

    # Need to deprecate older cases after confirming.
    def job_id_redis_key
      older_key = Itil::RedisKeys::WF_JID % {account_id: Account.current.id, mod: evaluate_on.class.name, mod_id: evaluate_on.display_id}
      if workflow_id.blank?
        Rails.logger.info("[OLD_JID_DEPRECATION] Using older key #version1: #{older_key}")
        return older_key
      end
      new_redis_key = job_id_redis_key_new
      migrate_older_key(older_key, new_redis_key) if BaseRedis.get_key(older_key)
      if (key_exists = BaseRedis.get_key(new_redis_key)) || (wf_jid_blank = Current.wf_jid.blank?)
        Rails.logger.info("[OLD_JID_DEPRECATION] Using older key #version2: #{new_redis_key}") if key_exists
        Rails.logger.info("[OLD_JID_DEPRECATION] Using older key as wf_jid is blank") if wf_jid_blank
        return new_redis_key
      end
      execution_job_id_key
    end

    def migrate_older_key(older_key, new_key)
      BaseRedis.set_key(new_key, BaseRedis.get_key(older_key))
      BaseRedis.remove_key(older_key)
    end

    def job_id_redis_key_new
      Itil::RedisKeys::WF_JOB_ID % {account_id: Account.current.id, mod: evaluate_on.class.name, mod_id: evaluate_on.display_id, workflow_id: workflow_id}
    end

    def execution_job_id_key
      if Account.current.er_subflows? && instance_variable_defined?(:@workflow) && @workflow.subflow?
        Itil::RedisKeys::SUBFLOW_EXECUTION_ID % {
          account_id: Account.current.id,
          jid: Current.wf_jid,
          evaluate_on_id: evaluate_on.id,
          subflow_node_id: evaluate_on.instance_variable_get(:@subflow_node_id)
        }
      elsif Account.current.er_wf_loop_node? && instance_variable_defined?(:@workflow) && @workflow.loop_block?
        Itil::RedisKeys::WF_LOOP_EXECUTION_ID % {
          account_id: Account.current.id,
          jid: Current.wf_jid,
          evaluate_on_id: evaluate_on.id,
          loop_node_id: evaluate_on.instance_variable_get(:@loop_node_id),
          iteration: evaluate_on.instance_variable_get(:@current_iteration)
        }
      else
        Itil::RedisKeys::WORKFLOW_EXECUTION_ID % { account_id: Account.current.id, jid: Current.wf_jid, workflow_id: workflow_id }
      end
    end
  end
end
