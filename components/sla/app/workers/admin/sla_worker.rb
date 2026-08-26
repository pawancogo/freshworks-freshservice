module Admin
  class SlaWorker < BaseWorker

    sidekiq_options queue: :sla, dead: false

    def perform(args)
      args.deep_symbolize_keys!
      RecurringJobsStatus.update_running(account_id: Account.current.id, job_type: :sla, job_id: args[:parent_jid]) rescue nil
      # Need to reconsider this logic, when we process more workspaces - We are processing 20 workspaces now.
      Account.current.workspaces.visible.each do |workspace| # should add cache here - excluding global
        call_executor(workspace, args)
      end

      return unless Account.current.er_system_events_computation? || Account.current.er_system_events?

      Account.current.workspaces.visible.each do |workspace|
        call_sla_violation_executor(workspace, args)
      end
    end

    private

    def call_executor(current_tenant, args)
      args[:module_type]&.to_sym.in?([:change, :problem]) ? Sla::Executor.new(current_tenant: current_tenant, options: args).perform : process_sla_notifications(current_tenant)
    end

    def call_sla_violation_executor(current_tenant, args)
      args[:module_type]&.to_sym.in?([:change, :problem]) ? Sla::Executor.new(current_tenant: current_tenant, options: args).update_sla_violation_flags : update_ticket_sla_violation_flags(current_tenant)
    end

    def process_sla_notifications(workspace)
      # unaccessible outside the execute_on_db block :(
      n_hash = sla_default = sla_rule_based = nil
      execute_on_db {
        n_hash = workspace.email_notifications.where(notification_type: [
          EmailNotification::RESOLUTION_TIME_SLA_VIOLATION,
          EmailNotification::FIRST_RESPONSE_SLA_VIOLATION,
          EmailNotification::TICKET_UNATTENDED_IN_GROUP
        ]).each_with_object({}) { |notification, hash|
          hash[notification.notification_type] = notification
        }
        @notified_agents_from_groups = {} # notifying observers from groups only if observer notification is set true
        if n_hash[EmailNotification::RESOLUTION_TIME_SLA_VIOLATION]&.agent_notification? || n_hash[EmailNotification::FIRST_RESPONSE_SLA_VIOLATION]&.agent_notification?
          sla_default = default_sla_policy
          sla_rule_based = fetch_sla_policies(workspace).each_with_object({}) do |sla, hash|
            hash[sla.id] = sla
            notified_agents_from_groups(workspace, sla) if sla.present?
          end
        end
        notified_agents_from_groups(workspace, sla_default) if sla_default.present?
      }
      Current.agent_group_list = @notified_agents_from_groups
      handling_resolution_time_escalation(workspace, sla_default, sla_rule_based) if n_hash[EmailNotification::RESOLUTION_TIME_SLA_VIOLATION]&.agent_notification?
      handling_first_response_escalation(workspace, sla_default, sla_rule_based) if n_hash[EmailNotification::FIRST_RESPONSE_SLA_VIOLATION]&.agent_notification?
      handling_tickets_unpicked_escalation(workspace, n_hash[EmailNotification::TICKET_UNATTENDED_IN_GROUP]) if n_hash[EmailNotification::TICKET_UNATTENDED_IN_GROUP]&.agent_notification?
    end

    def default_sla_policy
      @default_sla ||= Account.current.sla_policies.ticket_default
    end

    def fetch_sla_policies(workspace)
      workspace.ws_sla_policies.ticket.rule_based.active + global_sla_policies
    end

    def global_sla_policies
      @global_sla_policies ||= Account.current.global_workspace_from_cache.sla_policies.ticket.rule_based.active
    end

    def notified_agents_from_groups(workspace, sla)
      return @notified_agents_from_groups unless sla.escalations.present?
      sla.escalations.each do |_type, esc_details|
        return @notified_agents_from_groups unless esc_details.present?
        esc_details.each do |_level, details|
          next if details["ag_list"].blank?
          ag_list = details["ag_list"] - @notified_agents_from_groups.keys
          if ag_list.present?
            condition = "`groups`.id IN (#{ag_list.join(',')})"
            condition += " AND (`groups`.observer_notification = true OR (`groups`.observer_notification = false AND agent_groups.observer = false))"
            agents_data = workspace.agent_groups.joins("LEFT JOIN `groups` ON  agent_groups.group_id = `groups`.id ").where(condition).select("`groups`.id,agent_groups.user_id")
            agents_data.compact.each { |group| ((@notified_agents_from_groups[group.id] ||= []) << group.user_id).uniq! }
          end
        end
      end
    end

    def handling_resolution_time_escalation(workspace, default_sla, rule_based_sla)
      overdue_till = Time.zone.now + Helpdesk::SlaPolicy.escalation_time_names_by_key.first[0].abs
      # current_time + MAX[before escalation_time](-605700) to consider tickets for which reminders has to be sent
      execute_on_db {
        workspace.tickets.use_index("index_status_account_id_created_and_workspace_id").visible.updated_in(2.months.ago)
        .where(['due_by <=? AND isescalated=? AND status NOT IN (?)', 
          overdue_till.to_fs(:db), false, Account.current.onhold_and_closed_statuses_from_cache])
        .readonly(false).find_in_batches(:batch_size => 300) do |tickets|
          Sharding.run_on_primary do
            tickets.each do |ticket|
              sla_policy = rule_based_sla[ticket.sla_policy_id] || default_sla
              sla_policy.escalate_resolution_overdue ticket #escalate_resolution_overdue
            end
          end
        end
      }
      # start_time = Time.now.utc
      # log_format=logging_format(account, tickets.size, start_time, :overdue)
      # FsLogger.sla(log_format)
    end

    def handling_first_response_escalation(workspace, default_sla, rule_based_sla)
      froverdue_till = Time.zone.now + Helpdesk::SlaPolicy.escalation_time_names_by_key.first[0].abs
                        #current_time + MAX[before escalation_time](-605700) to consider tickets for which reminders has to be sent
      execute_on_db {
        workspace.tickets.use_index("index_status_account_id_created_and_workspace_id").visible.unresolved.updated_in(2.months.ago)
        .joins("inner join helpdesk_ticket_states
        on helpdesk_tickets.id = helpdesk_ticket_states.ticket_id 
        and helpdesk_tickets.account_id = helpdesk_ticket_states.account_id")
        .where(['frDueBy <=? AND fr_escalated=? AND helpdesk_ticket_states.sla_timer_stopped_at IS ? AND 
        helpdesk_ticket_states.first_response_time IS ?', froverdue_till.to_fs(:db),false,nil,nil])
        .readonly(false).find_in_batches(:batch_size => 300) do |tickets|
          Sharding.run_on_primary do
            tickets.each do |fr_ticket|
              fr_sla_policy = rule_based_sla[fr_ticket.sla_policy_id] || default_sla 
              fr_sla_policy.escalate_response_overdue fr_ticket
              #If there is no email-id /agent still escalted will show as true. This is to avoid huge sending if 
              # somebody changes the config.
            end
          end
        end
      } # helpdesk_ticket_states.sla_timer_stopped_at IS NOT NULL ?
      # start_time = Time.now.utc
      # log_format = logging_format(account, tickets.size, start_time, :froverdue)
      # FsLogger.sla(log_format)
    end

    def handling_tickets_unpicked_escalation(workspace, notification)
       ##Tickets left unassigned in group
      tickets = execute_on_db {
        workspace.tickets.use_index("index_status_account_id_created_and_workspace_id").visible.unresolved.updated_in(2.months.ago)
        .includes([:group, :ticket_states])
        .joins("inner join helpdesk_ticket_states 
          on helpdesk_tickets.id = helpdesk_ticket_states.ticket_id 
          and helpdesk_tickets.account_id = helpdesk_ticket_states.account_id 
          inner join `groups` on `groups`.id = helpdesk_tickets.group_id and
          `groups`.account_id =  helpdesk_tickets.account_id")
        .where(['DATE_ADD(helpdesk_tickets.created_at, INTERVAL `groups`.assign_time SECOND) <=? AND
          group_escalated=? AND status=? AND helpdesk_tickets.responder_id IS ?',
          Time.zone.now.to_fs(:db), false, ::Ticket::TicketField::TicketStatus::OPEN, nil])
        .readonly(false)
      }
      # start_time = Time.now.utc
      tickets.each do |gr_ticket| 
        send_email(gr_ticket, gr_ticket.group.escalate, EmailNotification::TICKET_UNATTENDED_IN_GROUP, notification) unless gr_ticket.group.escalate.nil?
        gr_ticket.ticket_states.update_attribute(:group_escalated , true)
      end
      # log_format = logging_format(account, tickets.size, start_time, :unpicked)
      # FsLogger.sla(log_format)
    end

    def update_ticket_sla_violation_flags(workspace)
      Rails.logger.info("Updating Ticket SLA violation flags for account #{Account.current.id} and workspace #{workspace.id}")
      execute_on_db do
        workspace.tickets.visible.updated_in(2.months.ago)
                 .select("helpdesk_tickets.id, helpdesk_tickets.account_id, helpdesk_tickets.due_by, helpdesk_tickets.frDueBy")
                 .joins(:ticket_states)
                 .where("(helpdesk_tickets.status NOT IN (?) OR helpdesk_ticket_states.resolved_at >= helpdesk_tickets.due_by)", Account.current.onhold_and_closed_statuses_from_cache)
                 .where("helpdesk_ticket_states.sla_violated IS FALSE")
                 .preload(:ticket_states)
                 .readonly(false)
                 .find_in_batches(batch_size: 300) do |tickets|
          Sharding.run_on_primary do
            tickets.each do |ticket|
              ticket.set_sla_violation_flags(manual_workflow_trigger: Account.current.er_system_events?, current_transaction: 'update', sneaky_save: true)
            end
          end
        end
      end
    end

    def send_email(ticket, agent, n_type, notification)
      begin
        escape_liquid_attributes_prev_val = ticket.escape_liquid_attributes
        ticket.escape_liquid_attributes = true if Account.current.itsm_ticket_subject_html_sanitize?
        e_notification = notification
        agent.make_current
        agent_template = e_notification.get_agent_template(agent)
        service_desk_name = WorkspaceStrategies::Helpers::PlaceholderMethods.fetch('service_desk_name', entity: ticket, recipient: agent)
        template_metadata = WorkspaceStrategies::Helpers::PlaceholderMethods.fetch('resolve_template_metadata', agent)
        email_subject = CGI.unescapeHTML(Liquid::Template.parse(agent_template.first).render({'ticket' => ticket, 'service_desk_name' => service_desk_name}, **template_metadata))
        email_body = Liquid::Template.parse(agent_template.last).render({'agent' => agent, 'ticket' => ticket, 'service_desk_name' => service_desk_name}, **template_metadata)
        SlaNotifier.escalation(ticket, agent, email_body: email_body, subject: email_subject, notification_type: e_notification.notification_type).deliver_custom
        User.reset_current
      ensure
        ticket.escape_liquid_attributes = escape_liquid_attributes_prev_val
      end
    end

    # def time_taken(start_time)
    #   Time.now.utc - start_time
    # end

    # def logging_format(account, count, start_time, type)
    #   "account_id=#{account.id}, domain=#{account.full_domain}, #{type}_tickets=#{count}, res=#{time_taken(start_time)}"    
    # end
  end
end
