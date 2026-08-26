class Admin::ScenarioExecution < BaseWorker
  sidekiq_options queue: :scenario_execution

  def perform args
    return unless args[:async_actions]
    init_counters
    va_rule = Account.current.scn_automations.find(args[:scenario_id])
    ticket = Account.current.tickets.find(args[:ticket_id])
    current_user = Account.current.users.find(args[:user_id]).make_current
    va_rule.async_actions_set = args[:async_actions].to_set
    va_rule.trigger_scenario(ticket, current_user, :async)
    ticket.schema_less_ticket.update_report_hash
    ticket.save!
    ticket.manual_publish_to_rmq("update".freeze, RabbitMq::Constants::RMQ_REPORTS_TICKET_KEY, {manual_publish: true, skip_comparison: true})

  ensure
    reset_counters
  end

  private

    def init_counters
      Helpdesk::SchemaLessTicket::REPORT_COUNT_LIST.each {|item|  Thread.current[item] = 0 }
    end

    def reset_counters
      Helpdesk::SchemaLessTicket::REPORT_COUNT_LIST.each { |item|  Thread.current[item] = nil }
    end

  end
