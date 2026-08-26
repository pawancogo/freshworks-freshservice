class Webhook < BaseWorker
  include Va::Webhook::ThrottlerUtil
  include Redis::OthersRedis

  RETRY_LIMIT = Rails.env.test? ? 0 : 4
  SUCCESS     = 200..299
  REDIRECTION = 300..399
  RESULT_SUCCESS = 'success'.freeze
  RESULT_REDIRECT = 'redirect'.freeze
  RESULT_FAILURE = 'failure'.freeze
  ACTIVITY_MODULES = ["Helpdesk::Ticket", "Itil::Change", "Cmdb::ConfigItem"]
  WEBHOOK_SPAN_VERSION = 'FS_DEFAULT_WEBHOOK'.freeze

  sidekiq_options queue: :webhook
  
  def perform args
    begin
      response = HttpRequestProxyForWf.new.fetch_using_req_params( args[:params].symbolize_keys,
                                                              args[:auth_header].symbolize_keys )
      Rails.logger.info("trigger_webhook account_id-#{account_id}, action_name- #{args[:action_name]}, Domain- #{args.dig(:params, "domain")}, parent_jid- #{args[:parent_jid] || jid}, retry_count- #{args[:retry_count]}, act_on_id-#{args.dig(:activity_data, 'act_on_id')}, node_id- #{args[:node_id]}")
      case response[:status]
      when SUCCESS
        webhook_result = RESULT_SUCCESS
        retry_interval = -1
        remove_others_redis_key(failure_count_key(args[:node_id]))
      when REDIRECTION
        webhook_result = RESULT_REDIRECT
        retry_interval = -1
        remove_others_redis_key(failure_count_key(args[:node_id]))
        Rails.logger.debug "Redirected : Won't be re-enqueued and pursued"
      else
        if args[:retry_count] < RETRY_LIMIT
          Rails.logger.info "WEBHOOK: FAILED: RETRY-COUNT: #{args[:retry_count]} | account_id: #{account_id}, action_name: #{args[:action_name]}, domain: #{args.dig(:params, 'domain')} response_status: #{response[:status]}, response_text: #{response[:text]} , content_type: #{response[:content_type]}"
          next_retry_count = args[:retry_count] + 1
          retry_interval = ((2**next_retry_count) + 1) * 60
          new_args = { params: args[:params], auth_header: args[:auth_header],
                    retry_count: next_retry_count, rule_id: args[:rule_id], node_id: args[:node_id], action_name: args[:action_name],
                    activity_data: args[:activity_data], parent_jid: args[:parent_jid] || jid }
          throttler_args = {  :worker => "Webhook".freeze, :args => new_args, :key => args[:key], 
                              :expire_after => THROTTLE_EVERY,   :limit => THROTTLE_LIMIT, 
                              retry_after: retry_interval }
          webhook_result = RESULT_FAILURE
          SidekiqWorker.enqueue(Throttler, throttler_args)
        else
          webhook_result = RESULT_FAILURE
          retry_interval = -1
          Rails.logger.info "WEBHOOK: FAILED account_id: #{account_id}, action_name: #{args[:action_name]}, domain: #{args.dig(:params, 'domain')} response_status: #{response[:status]}, response_text: #{response[:text]} , content_type: #{response[:content_type]}"
          # notify_failure(args)
        end
      end
      record_webhook_result_span(args, response, webhook_result, webhook_span_retry_count(retry_interval, args[:retry_count]))
      add_webhook_activity(args, webhook_result, retry_interval, args[:retry_count])
    rescue => e
      NewRelic::Agent.notice_error(e, args)
    end
  end

  def record_webhook_result_span(args, response, webhook_result, retry_count = nil)
    entity_id = args.dig(:activity_data, 'act_on_id') || args.dig(:activity_data, :act_on_id)
    Tracing::SpanAttributes.record_webhook_result_span(
      workflow_id: args[:rule_id],
      status_code: response[:status],
      entity_id: entity_id,
      result: webhook_result,
      version: WEBHOOK_SPAN_VERSION,
      retry_count: retry_count
    )
  end

  def webhook_span_retry_count(retry_interval, attempt_no)
    (retry_interval == -1) ? nil : attempt_no
  end

  # rubocop:disable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
  def add_webhook_activity(args, webhook_result, retry_interval, attempt_no)
    cur_class = args.dig(:activity_data, 'act_on_class')
    return if cur_class.nil? || !cur_class.in?(ACTIVITY_MODULES)

    cur_workflow = Account.current.workflows.find_by(id: args[:rule_id])
    if tkt_mod?(cur_class)
      act_on = Account.current.tickets.find_by(id: args.dig(:activity_data, 'act_on_id'))
      wf_type = Va::Config::TICKET_WORKFLOW
      wf_type = Va::Config::TASK_WORKFLOW if cur_workflow&.module_type.eql?("ittask")
    elsif change_mod?(cur_class)
      act_on = Account.current.itil_changes.find_by(id: args.dig(:activity_data, 'act_on_id'))
      wf_type = Va::Config::CHANGE_WORKFLOW
    elsif  ci_mod?(cur_class)
      act_on = Account.current.config_items.find(args.dig(:activity_data, 'act_on_id'))
      wf_type = Va::Config::ASSET_WORKFLOW
    end
    return if cur_workflow.nil? || act_on.nil?

    retry_interval = retry_interval / 60 unless retry_interval == -1
    hsh = {
        automation: {
            type: wf_type,
        },
        rule: {
            id: cur_workflow.id,
            name: cur_workflow.name,
            workspace_id: cur_workflow.workspace_id,
            properties: {
                current_event_name: '',
            },
            webhook_v2_properties: {
              action_node_label: args.dig(:activity_data, 'action_node_label'),
              webhook_result: webhook_result,
              webhook_retry_interval: retry_interval,
              attempt_no: attempt_no
            },
            changes: { trigger_webhook: 1 }
        }
    }
    act_on.system_changes = hsh
    if tkt_mod?(cur_class) || ci_mod?(cur_class)
      act_on.just_push_to_central
    elsif change_mod?(cur_class)
      act_on.save
    end
  end
  # rubocop:enable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity

  def tkt_mod?(mod)
    mod.eql?("Helpdesk::Ticket")
  end

  def change_mod?(mod)
    mod.eql?("Itil::Change")
  end

  def ci_mod?(mod)
    mod.eql?("Cmdb::ConfigItem")
  end

  def account_id
    Account.current&.id
  end
end
