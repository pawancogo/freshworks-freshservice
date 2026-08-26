module Ticket::ClosureRulesUtil

    def ticket_closure_rules_array(model_obj)
        ticket_type = (model_obj.ticket_type || TicketConstants::INCIDENT).downcase.gsub(" ", "_").to_sym
        status_name = ticket_status_key_name_mapping[model_obj.status].downcase.to_sym
        [:ticket, ticket_type, status_name]
    end

    def self.check_particular_closure_rule_is_enabled?(model_obj,status,rule_name)
        model_obj_type = model_obj.ticket_type.downcase.gsub(" ","_").to_sym
        closure_rules_configs = Config.ws_closure_rules_ticket_config(model_obj.workspace)
        return false unless closure_rules_configs.present?
        (closure_rules_configs.dig(:ticket, model_obj_type, status) || []).any? { |name| name.starts_with?(rule_name) }
    end

private
    
    #Ticket Module Methods
    def check_ticket_time_tracker(ticket)
        !ticket.time_sheets_exists?
    end

    def check_ticket_resolution(ticket)
        ticket.resolution_notes.blank? || resolution_notes.notes_html.blank?
    end

    def check_post_incident_report_is_published(ticket)
        !ticket.post_incident_report&.published?
    end

    def check_ticket_incompleted_tasks(ticket)
        ticket.itil_tasks.exclude_archived_ws.non_completed_tasks.exists?
    end

    def check_child_tickets_closed(ticket)
        ticket.minor_tickets.not_closed.exists?
    end

    def check_child_tickets_closed_or_resolved(ticket)
        ticket.minor_tickets.unresolved.exists?
    end 

    def ticket_status_key_name_mapping
        status_key_name_mapping_hash = {}
        default_statuses = Helpdesk::TicketStatus::DEFAULT_STATUSES
        Account.current.ticket_status_values_from_cache.each do |status|
            status_key_name_mapping_hash[status.status_id] = default_statuses[status.status_id]
        end
        status_key_name_mapping_hash
    end

end