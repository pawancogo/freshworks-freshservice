module Admin
  class SupervisorWorker < BaseWorker
    include Filter::SupervisorFilterHelpers
    include VaRulesWsConditionEvaluator

    sidekiq_options queue: :supervisor, dead: false

    attr_reader :job_id, :args

    def perform(args)
      RequestStore.store[:supervisor_execution] = true
      @args = args
      @job_id = args[:job_id] || jid
      RecurringJobsStatus.update_running(account_id: Account.current.id, workspace_id: args[:workspace_id], job_type: :supervisor, job_id: args[:parent_jid]) rescue nil
      workspace = Account.current.workspaces.find_by(display_id: args[:workspace_id])
      workspace.make_current
      RequestStore.store[:supervisor_last_processed_ticket_hash] = {}
      run
    rescue Sidekiq::Shutdown => e
      preserve_context(e)
      raise e
    ensure
      RequestStore.store[:supervisor_last_processed_ticket_hash] = {}
      RequestStore.delete(:supervisor_execution)
    end

    private

    def run
      RequestStore.store[:bulk_tag_update] = true
      fetch_supervisor_rules.each do |rule|
        process_rule_if_conditions_met(rule)
      end
      process_tag_callbacks
    ensure
      RequestStore.store[:supervisor_can_skip_processing] = true
      RequestStore.store[:bulk_tag_update] = false
      remove_idempotency_key(job_id)
    end

    def process_rule_if_conditions_met(rule)
      newrelic_begin_rescue do
        if workspace_conditions_met?(rule)
          RequestStore.store[:supervisor_can_skip_processing] = true
          process_rule(rule, job_id)
          RequestStore.store[:supervisor_can_skip_processing] = true
        else
          log_skipped_workspace(rule)
        end
      end
    end

    def workspace_conditions_met?(rule)
      return true unless WorkspaceStrategies::Helpers::SupervisorRules.fetch('evaluate_ws_conditions?', rule)
      evaluate_workspace_conditions!(rule)
    end

    def log_skipped_workspace(rule)
      FsLogger.supervisor("jid=#{job_id}, aid=#{Account.current&.id}, wid=#{Workspace.current&.id}, srid=#{rule.id} (skipping the workspace tickets)")
    end

    def update_ticket_hash(rule_id, ticket_id)
      RequestStore.store[:supervisor_last_processed_ticket_hash] ||= {}
      RequestStore.store[:supervisor_last_processed_ticket_hash][rule_id.to_s] = ticket_id
    end

    def fetch_last_processed_ticket_id(rule_id, jid)
      return nil unless BaseRedis.key_exists?(fetch_redis_key(:supervisor_last_processed_ticket_id))
      ticket_hash = BaseRedis.get_key(fetch_redis_key(:supervisor_last_processed_ticket_id))
      parsed_ticket_hash = JSON.parse(ticket_hash)
      parsed_ticket_hash.dig(jid, rule_id.to_s)
    rescue => e
      Rails.logger.error("[SUPERVISOR] Unable to fetch the last processed ticket id from redis : #{Account.current.id}")
      NewRelic::Agent.notice_error(e)
      nil
    end

    def fetch_time_based_filters(rule, exec_on_bhrs)
      rule.filter_conditions(:time_filters) if exec_on_bhrs
    end

    def skip_processing?(conditions, exec_on_bhrs, time_based_filters)
      RequestStore.store[:supervisor_can_skip_processing] && (conditions.empty? && !exec_on_bhrs || exec_on_bhrs && conditions.empty? && time_based_filters.empty?)
    end

    def fetch_negate_conditions(rule)
      supervisor_negation_enabled? ? rule.negation_query : ['']
    end

    def remove_idempotency_key(job_id)
      idempotency_key = fetch_redis_key(:supervisor_last_processed_ticket_id)
      return unless BaseRedis.key_exists?(idempotency_key)
      idempotency_hash = JSON.parse(BaseRedis.get_key(idempotency_key))
      idempotency_hash.except!(job_id)
      BaseRedis.set_key(idempotency_key, idempotency_hash.to_json)
    end

    def process_rule(rule, job_id)
      exec_on_bhrs = rule.based_on_bhrs
      conditions = rule.filter_query
      time_based_filters = fetch_time_based_filters(rule, exec_on_bhrs)
      return if skip_processing?(conditions, exec_on_bhrs, time_based_filters)
      negate_conditions = fetch_negate_conditions(rule)
      joins = build_joins(rule, conditions, negate_conditions, exec_on_bhrs, time_based_filters)
      execute_on_db do
        ticket_count = process_tickets(rule, conditions, negate_conditions, joins, fetch_last_processed_ticket_id(rule.id, job_id), exec_on_bhrs, time_based_filters)
        send_metrics(rule.id, ticket_count, job_id)
        update_tags(rule) if ticket_count.positive?
      end
    end

    def build_joins(rule, conditions, negate_conditions, exec_on_bhrs, time_based_filters)
      if exec_on_bhrs
        rule.get_joins(["#{conditions[0]} #{negate_conditions[0]}"], time_based_filters)
      else
        rule.get_joins(["#{conditions[0]} #{negate_conditions[0]}"])
      end
    end

    def process_tickets(rule, conditions, negate_conditions, joins, supervisor_last_processed_ticket_id, exec_on_bhrs, time_based_filters)
      ticket_count = 0
      rule_match_type = rule.match_type.to_sym
      # supervisor execution in business hour only for rule match type ALL
      if exec_on_bhrs && time_based_filters.present?
        @bhrs_cal = {}
        fetch_tickets(negate_conditions, conditions, joins, supervisor_last_processed_ticket_id, true) do |bcal, tickets|
          tickets_processed = process_bhrs_condition(rule, bcal, tickets, time_based_filters, rule_match_type)
          ticket_count += tickets_processed
        end
      # supervisor execution in calendar hour and match type ANY
      else
        fetch_tickets(negate_conditions, conditions, joins, supervisor_last_processed_ticket_id) do |ticket_batch|
          ticket_batch.each do |ticket|
            perform_action(rule, ticket)
            ticket_count += 1
            update_ticket_hash(rule.id, ticket.id)
          end
        end
      end
      ticket_count
    end

    def send_metrics(rule_id, ticket_count, job_id)
      FsLogger.supervisor("jid=#{job_id}, aid=#{Account.current&.id}, wid=#{Workspace.current&.id}, srid=#{rule_id}, tc=#{ticket_count}")
    end

    def update_tags(rule)
      tag_names = rule.action_data.filter_map { |action| action[:value] if action[:name] == 'add_tag' }
      return if tag_names.blank?
      tag_ids = Account.current.tags.where(name: tag_names).ids
      BaseRedis.sadd(fetch_redis_key(:supervisor_tags), tag_ids)
    end

    def supervisor_negation_enabled?
      MemoizeUntil.hour(:supervisor_negation) { $redis_others.get(:supervisor_negation) }
    end

    def perform_action(rule, ticket)
      Sharding.run_on_primary do
        newrelic_begin_rescue do
          rule.trigger_actions(ticket)
          if ticket_changed?(ticket)
            ticket.save_ticket!
          elsif action_changes_present?(rule)
            ticket.just_push_to_central
            ticket.update_es_index(true)
          end
        end
      end
    end

    def ticket_changed?(ticket)
      ticket.changed? || ticket.schema_less_ticket.changed? || ticket.flexifield.changed? || ticket.multi_select_values&.changed? || ticket.additional_data&.changed? || ticket.non_filterable_data&.changed?
    end

    def action_changes_present?(rule)
      rule.instance_variable_defined?(:@action_changes) && rule.instance_variable_get(:@action_changes).present?
    end

    def process_bhrs_condition(rule, bcal, tickets, time_based_filters, rule_match_type)
      time_filters = time_based_filters.deep_dup
      condition_filters = prepare_condition_filters(time_filters, bcal)
      tickets_processed = 0
      tickets.each do |evaluate_on|
        match_found = RuleEngine::NestedCondition.new(evaluate_on, rule_match_type).process_block(condition_filters)
        Rails.logger.info("Bhrs calculation for supervisor ticket_id = #{evaluate_on.id} condition matched = #{match_found}")
        next unless match_found
        perform_action(rule, evaluate_on)
        update_ticket_hash(rule.id, evaluate_on.id)
        tickets_processed += 1
      end
      tickets_processed
    rescue Exception => e
      Rails.logger.info("Error while calculating bhrs for supervisor rule:#{rule.id} - error trace: #{e.inspect}")
    end

    def process_tag_callbacks
      tag_ids = BaseRedis.smembers(fetch_redis_key(:supervisor_tags))
      return if tag_ids.blank?
      SidekiqWorker.enqueue(UpdateTagUsesCount, { tag_ids: tag_ids })
    ensure
      BaseRedis.del(fetch_redis_key(:supervisor_tags))
    end

    def in_bhrs(bhrs)
      zone = bhrs.nil? ? Time.zone : bhrs.time_zone
      Time.use_zone(zone) { yield }
    end

    def associated_business_hour(ticket, default_bcal)
      return ticket.business_hour if ticket.business_hour.present?
      ticket.group&.business_calendar || default_bcal
    end

    def fetch_supervisor_rules
      workspace = Workspace.current
      global_workspace = Account.current.global_workspace_from_cache
      execute_on_db { global_workspace.ws_supervisor_rules.active + workspace.ws_supervisor_rules.active }
    end

    def fetch_tickets(negate_conditions, conditions, joins, supervisor_last_processed_ticket_id = nil, bhrs = false)
      current_tickets = initialize_tickets(bhrs)
      current_tickets = filter_tickets(current_tickets, negate_conditions, conditions, joins, supervisor_last_processed_ticket_id)
      current_tickets = current_tickets.includes(
        :multi_select_values, :ticket_additional_data, :non_filterable_data, :email_config,
        :resolution_notes, :tags, :ticket_states, :group, :ticket_status, :integrated_resources,
        :department, :requester, :tag_uses, :running_time_sheets, :requested_catalog_items,
        :onboarding_request, :offboarding_request, responder: [:location, :user_emails],
        itil_ticket: { requested_for_user: [:location, :user_emails], ticket: [] },
        schema_less_ticket: [:sla_policy, :business_hour], account: [:contact_form, :workspaces],
        flexifield: [:flexifield_def], ticket_responders: { user: [:location, :user_emails] }
      )
      current_tickets.find_in_batches(batch_size: 300) do |ticket_batch|
        if bhrs
          ticket_batch.group_by { |ticket| associated_business_hour(ticket, BusinessCalendar.config) }.each do |bcal, tickets|
            yield bcal, tickets
          end
        else
          yield ticket_batch
        end
      end
    end

    def initialize_tickets(bhrs)
      bhrs ? Workspace.current.tickets.includes(group: [:business_calendar]) : Workspace.current.tickets
    end

    def filter_tickets(current_tickets, negate_conditions, conditions, joins, supervisor_last_processed_ticket_id)
      current_tickets = current_tickets.where('helpdesk_tickets.id > ?', supervisor_last_processed_ticket_id) if supervisor_last_processed_ticket_id.present?
      current_tickets.where(negate_conditions).where(conditions).updated_in(1.month.ago).visible.joins(joins).select('helpdesk_tickets.*').order('helpdesk_tickets.id ASC')
    end

    def preserve_context(error)
      Rails.logger.info("Moving the thread context to persistent storage for account : #{Account.current.id}")
      idempotency_redis_val = BaseRedis.get_key(fetch_redis_key(:supervisor_last_processed_ticket_id))
      idempotency_hash = idempotency_redis_val.present? ? JSON.parse(idempotency_redis_val) : {}
      idempotency_hash[job_id] = RequestStore.store[:supervisor_last_processed_ticket_hash] || {}
      BaseRedis.set_key(fetch_redis_key(:supervisor_last_processed_ticket_id), idempotency_hash.to_json)
      Rails.logger.error "[SUPERVISOR] Sidekiq shutdown event triggered: #{error.message}"
      NewRelic::Agent.notice_error(error, { failed_jid: job_id, account_id: Account.current.id, processed_status: idempotency_hash.to_json })
    rescue => e
      Rails.logger.error("[SUPERVISOR] Unable to save context on sidekiq shutdown for account : #{Account.current.id}")
      NewRelic::Agent.notice_error(e, { failed_jid: job_id, account_id: Account.current.id })
    end
  end
end
