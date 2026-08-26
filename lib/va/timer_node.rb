# frozen_string_literal: true
module Va::TimerNode
  include Va::Util
  include Workflow::FunctionalNodesUtil
  include TimeZone
  include Concerns::WorkflowNodeLogging
  BASED_ON = {calendar_hours: '1', business_hours: '2'}
  BASED_ON_TYPE = {manual_bh: '2', auto_bh: '1'}
  TIME_FORMAT = {seconds: '1', minutes: '2', hours: '3', days: '4'}
  TIME_FORMAT_INVERT = TIME_FORMAT.invert
  # Limit for timer execution is 10K per day per account
  TIMER_LIMIT = 10000

  def eval_timer(node, evaluate_on)
    begin
      fetch_meta_data
      data = node.data&.deep_symbolize_keys
      time = data[:time]
      if time.blank?
        @meta_data = @meta_data.merge({time_delay_format: I18n.t('js_translations.timer_node.execution_logs.not_found'), based_on: populate_based_on(node, evaluate_on)})
        push_failure_log_to_central(node, evaluate_on, @meta_data, :timer, I18n.t('js_translations.timer_node.execution_logs.time_not_found'))
        return false
      end
      @meta_data = @meta_data.merge!({time_delay: time[:value], time_delay_format: TIME_FORMAT.key(time[:format])})
      bhr = (data.dig(:based_on, :value) == BASED_ON[:calendar_hours]) ? nil : fetch_bh(data[:based_on], evaluate_on, node)
      @meta_data = @meta_data.merge!({based_on: populate_based_on(node, evaluate_on, bhr)})
      push_failure_log_to_central(node, evaluate_on, @meta_data, :timer, I18n.t('js_translations.timer_node.execution_logs.limit_exceeded')) and return unless check_timer_limit
      status, enqueue_time = enqueue_workflow(time[:value], time[:format], evaluate_on, bhr, node)
      increment_timer_limit if status
      log_node_execution(node_type: :timer, evaluate_on: evaluate_on, workflow: workflow, wf_node: node.wf_node, event_id: id)
      log_result(node, status, enqueue_time)
    rescue => e
      log_node_error(:timer, evaluate_on, workflow, node.wf_node, event_id: id)
      NewRelic::Agent.notice_error(Workflow::Exceptions::Timer::UnexpectedError.new("Error at evaluate on timer node | act_em: - #{e.message} | act_ec: - #{e.class}"))
      log_result(node, status, nil, e&.message)
    end
  end

  def fetch_meta_data
    @meta_data = {}
  end

  def timer_meta_data(args)
    node = args[:node]
    evaluate_on = args[:evaluate_on]
    meta_data = {}
    data = node.data&.deep_symbolize_keys
    time = data&.dig(:time)
    return {time_delay_format: I18n.t('js_translations.timer_node.execution_logs.not_found'), based_on: populate_based_on(node, evaluate_on)} if time.blank?
    meta_data = meta_data.merge!({time_delay: time[:value], time_delay_format: TIME_FORMAT.key(time[:format])})
    bhr = (data.dig(:based_on, :value) == BASED_ON[:calendar_hours]) ? nil : fetch_bh(data[:based_on], evaluate_on, node)
    meta_data = meta_data.merge!({based_on: populate_based_on(node, evaluate_on, bhr)})
    return meta_data
  end

  def timer_output_meta(status, response_body)
    return {status_code: status, system_message: response_body[:system_message], status: 'completed_with_errors'}
  end

  def generate_timer_logs(output_meta, meta_data) # contains Workflow::Log object
    self.node_context_data = {}
    self.node_details = I18n.t('js_translations.timer_node.execution_logs.timer_node_details', interval: meta_data['time_delay'], interval_format: I18n.t("js_translations.timer_node.execution_logs.#{meta_data['time_delay_format']}"), based_on: meta_data['based_on'])
    self.message = output_meta['system_message']
    self.status = output_meta['status']
  end

  def append_time_to_central(message)
    begin
      message_arr = message.split(' at ')
      time = message_arr[1]
      return message if time.blank?
      "#{message_arr[0]} at #{covert_to_user_time_zone(time)}"
    rescue => e
      NewRelic::Agent.notice_error(Workflow::Exceptions::Timer::UnexpectedError.new("Error while converting time to user timezone | act_em: - #{e.message} | act_ec: - #{e.class}"))
      return message
    end
  end

  def populate_based_on(node, evaluate_on, bhr = nil)
    data = node.data&.deep_symbolize_keys
    return I18n.t('js_translations.timer_node.calendar_hours') if data.dig(:based_on, :value) == BASED_ON[:calendar_hours]
    based_on = I18n.t('js_translations.timer_node.business_hours')
    bhr = fetch_bh(data[:based_on], evaluate_on, node, false) unless bhr
    based_on = "#{based_on} (#{bhr.name})" if bhr
    based_on
  end

  private

  def fetch_bh(based_on, evaluate_on, node, raise_ex = true)
    return nil unless based_on.present? && based_on[:type].present?
    if based_on[:type] == BASED_ON_TYPE[:manual_bh] && based_on[:type_id].present?
      bh = Account.current.business_calendar.active.find_by(id: based_on[:type_id])
      bh.present? ? bh : (raise I18n.t('js_translations.timer_node.execution_logs.bh_not_found'))
    elsif based_on[:type] == BASED_ON_TYPE[:auto_bh] && evaluate_on.is_a?(Helpdesk::Ticket)
      evaluate_on.business_hour
    end
  end

  def in_bhrs(bhrs)
    zone = bhrs.nil? ? (User.current&.time_zone || Time.zone) : bhrs.time_zone
    Time.use_zone(zone) { yield }
  end

  def enqueue_time(interval, time_format, evaluate_on, bhrs)
    enqueue_time = in_bhrs(bhrs) { next_occurance(interval, time_format, bhrs) }
    next_event_id = next_event_id(workflow)
    return enqueue_time, next_event_id, get_enqueue_id(evaluate_on)
  end

  def get_enqueue_id(evaluate_on)
    # to prevent job collisions when the same subflow is used across multiple workflows.
    if Account.current.er_subflows? && workflow.subflow?
      "#{evaluate_on.id}_#{id}_#{evaluate_on.instance_variable_get(:@subflow_node_id)}"
    elsif Account.current.er_wf_loop_node? && workflow.loop_block?
      "#{evaluate_on.id}_#{id}_#{evaluate_on.instance_variable_get(:@loop_node_id)}_#{evaluate_on.instance_variable_get(:@current_iteration)}"
    else
      return "#{evaluate_on.id}_#{id}"
    end
  end

  def enqueue_workflow(interval, time_format, evaluate_on, bhrs, node)
    begin
      enqueue_time, next_event_id, enqueue_id = enqueue_time(interval, time_format, evaluate_on, bhrs)
      return false unless enqueue_time.present? && next_event_id.present?
      populate_central_job_id(evaluate_on)
      args = {
        method: 'enque_job',
        id: enqueue_id,
        scheduled_time: enqueue_time.utc.iso8601,
        partition: KairosWrapper::LOW_RPM,
        webhook_params: {
          account_id: Account.current.id,
          mod_id: evaluate_on.id,
          mod_human_display_id: evaluate_on.human_display_id,
          mod_class: evaluate_on.class.name.freeze,
          workflow_id: workflow_id,
          workflow_ws_id: workflow.workspace_id,
          workflow_mod_type: workflow.module_type,
          event_id: next_event_id,
          node_type: :timer,
          wf_event_trigger_ids: Current.wf_event_trigger_ids&.to_json,
          observer_doer_id: Thread.current[:observer_doer_id],
          observer_type: Thread.current[:observer_type],
          to_invoke: 'execute_timer_workflow',
          wf_process_id: Current.wf_process_id,
          wf_jid: Current.wf_jid,
          ev_jid: Thread.current[:ev_jid],
          wf_path: Thread.current[:wf_path],
          subflow_node_id: evaluate_on.instance_variable_get(:@subflow_node_id),
          loop_node_id: evaluate_on.instance_variable_get(:@loop_node_id),
          current_iteration: evaluate_on.instance_variable_get(:@current_iteration),
          total_iteration: evaluate_on.instance_variable_get(:@total_iteration),
          exec_wf_count: Current.exec_wf_count,
          node_id: node.id,
          time_delay: @meta_data[:time_delay],
          time_delay_format: @meta_data[:time_delay_format],
          central_log_job_id: @meta_data[:central_log_job_id]
        }
      }
      status = enqueue_to_kairos(args.deep_symbolize_keys)
      Rails.logger.error "Error while scheduling timer node at karios end: #{workflow_id} id: #{enqueue_id} scheduled_time: #{enqueue_time.utc.iso8601} UTC" unless status
      log_status_to_central(status, node, evaluate_on, enqueue_time)
      return status, enqueue_time
    rescue => e
      NewRelic::Agent.notice_error(Workflow::Exceptions::Timer::UnexpectedError.new("Error while enqueueing timer workflow | act_em: - #{e.message} | act_ec: - #{e.class}"))
      Rails.logger.error "Error while scheduling timer node: #{workflow_id}_#{evaluate_on.id}. Message: #{e&.message}, Backtrace: #{e&.backtrace}"
      push_failure_log_to_central(node, evaluate_on, @meta_data, :timer, I18n.t('js_translations.timer_node.execution_logs.timer_node_failure'))
      raise e&.message
    end
  end

  def next_occurance(interval, time_format, bhrs)
    case time_format
    when TIME_FORMAT[:seconds]
      business_seconds(interval, bhrs)
    when TIME_FORMAT[:minutes], TIME_FORMAT[:hours], TIME_FORMAT[:days]
      business_time(interval, bhrs, TIME_FORMAT_INVERT[time_format])
    end
  end

  def log_result(node, status, enqueue_time, reason = nil)
    @action_failed = true unless status
    node_name = status ? enqueue_time.utc.iso8601 : node.label
    activity_data = { name: :timer, value: { status: status || false, node_name: node_name, reason: reason } }
    @actions_performed.push(activity_data)
  end

  def business_time(interval, bhrs, time_format)
    return interval.safe_send(time_format).since(Time.now.getlocal) if bhrs.blank?
    business_time = interval.safe_send("business_#{time_format}")
    business_time.business_calendar_config = bhrs
    business_time.from_now
  end

  def business_seconds(interval, bhrs)
    return interval.seconds.since(Time.now.getlocal) if bhrs.blank?
    d_v = interval.divmod 60
    d_v0_business_minutes = d_v[0].business_minutes
    d_v0_business_minutes.business_calendar_config = bhrs
    time = Time.zone.parse(Time.zone.now.to_s)
    after_time = d_v[1].seconds.since(d_v0_business_minutes.after(time))
    after_time = adjust_out_of_business_hour(after_time, bhrs)
    after_time
  end

  def adjust_out_of_business_hour(after_time, bhrs)
    return after_time unless after_time > Time.end_of_workday(after_time, bhrs)
    overflow = (after_time - Time.end_of_workday(after_time, bhrs))
    one_business_hour = 1.business_hour
    one_business_hour.business_calendar_config = bhrs
    (3600 - overflow).round.seconds.ago(one_business_hour.after after_time)
  end

  def enqueue_to_kairos(args)
    begin
      retries ||= 0
      KairosWrapper.enque_job(args)
    rescue => e
      retry if (retries += 1) < 3
      raise e
    end
  end

  def populate_central_job_id(evaluate_on)
    central_log_job_id = SecureRandom.uuid
    @meta_data = @meta_data.merge!({central_log_job_id: central_log_job_id})
  end

  def log_status_to_central(status, node, evaluate_on, enqueue_time)
    if status
      push_log_to_central(node, evaluate_on, @meta_data, :timer, {status_code: 200, system_message: I18n.t('js_translations.timer_node.execution_logs.enqueue_success', schedule_time: enqueue_time.utc.iso8601), status: 'success'}, @meta_data[:central_log_job_id])
    else
      push_failure_log_to_central(node, evaluate_on, @meta_data, :timer, I18n.t('js_translations.timer_node.execution_logs.timer_node_failure'))
    end
  end

  def covert_to_user_time_zone(time)
    time.in_time_zone(TimeZone.find_time_zone).strftime(Account.current.date_type(:short_day_with_long_time_separated))
  end

  def check_timer_limit
    timer_limit_key = Itil::RedisKeys::WF_TIMER_LIMIT % {account_id: Account.current.id}
    timer_limit = $redis_others.get(timer_limit_key)
    Rails.logger.info "Account ID: #{Account.current.id} - check_timer_limit: Timer limit key expiry #{BaseRedis.get_expiry(timer_limit_key)}"
    BaseRedis.set_key_and_expiry(timer_limit_key, 0) unless timer_limit
    execution_limit = $redis_others.get(Itil::RedisKeys::TIMER_EXE_LIMIT % {account_id: Account.current.id})&.to_i || TIMER_LIMIT
    return false if timer_limit.to_i >= execution_limit
    return true
  end

  def increment_timer_limit
    timer_limit_key = Itil::RedisKeys::WF_TIMER_LIMIT % {account_id: Account.current.id}

    Rails.logger.info "Account ID: #{Account.current.id} - increment_timer_limit: Timer limit key expiry #{BaseRedis.get_expiry(timer_limit_key)}"
    if BaseRedis.key_exists?(timer_limit_key)
      $redis_others.incr(timer_limit_key)
    else
      BaseRedis.set_key_and_expiry(timer_limit_key, 1)
    end
  end
end
