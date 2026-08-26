module Ticket::TicketsHelperMethods

  include ::Ticket::TicketField::TicketStatus  
  
  def subject_style(ticket,onhold_and_closed_statuses)
    unresolved_status = onhold_and_closed_statuses.exclude?(ticket.ticket_status.status_id)
    cust_responded = customer_responded_to_ticket?(ticket)
    overdue = ticket_overdue?(ticket) && unresolved_status
    ticket_active = ticket.active?
    type = "customer_responded" if cust_responded and ticket_active
    type = "new" if new_ticket?(ticket) and unresolved_status
    type = "elapsed" if ticket_elapsed?(ticket) and unresolved_status and ticket_active
    type = "overdue" if overdue and ticket_active
    type = "customer_responded_overdue" if cust_responded and overdue and ticket_active
    type
  end

  def ticket_elapsed?(ticket)
    ticket.ticket_states.agent_responded_at.blank? && ticket.frDueBy < Time.zone.now && ticket.due_by >= Time.zone.now
  end

  def new_ticket?(ticket)
    ticket.ticket_states.is_new?
  end

  def customer_responded_to_ticket?(ticket)
    ticket.ticket_states.customer_responded?
  end

  def ticket_overdue?(ticket)
   ticket.due_by < Time.zone.now
  end

  def sla_status(ticket,onhold_and_closed_statuses)
    if( ticket.active? )
      unless (onhold_and_closed_statuses.include?(ticket.ticket_status.status_id) or ticket.ticket_status.deleted?)
        if(Time.now > ticket.due_by )
          t('already_overdue',:time_words => distance_of_time_in_words(Time.now, ticket.due_by))
        else
          t('due_in',:time_words => distance_of_time_in_words(Time.now, ticket.due_by))
        end
      else
        ret_str = " #{h(status_changed_time_value_hash(ticket)[:title])}"
        value = ticket.ticket_states.send(status_changed_time_value_hash(ticket)[:method])
        value ? ret_str.concat(" #{t('for')} #{distance_of_time_in_words(Time.now,value)} ") : ret_str
      end
 
    else
      if( ticket.ticket_states.resolved_at_dirty < ticket.due_by )
        t('resolved_on_time', Resolved: Helpdesk::TicketStatus.default_statuses_custom_name[:Resolved])
      else
        t('resolved_late', Resolved: Helpdesk::TicketStatus.default_statuses_custom_name[:Resolved])
      end
    end
  end

  def supported_languages
    @supported_languages ||= I18n.available_locales_with_name.select { |language| current_account.supported_languages.include?(language[1].to_s) || language[1] == current_account.language.to_sym }
  end

  def selected_language
    @selected_language ||= begin
      requester_language = @ticket.requester.language
      current_account.supported_languages.include?(requester_language) ? requester_language.to_sym : Language.current_language
    end
  end

  def atleast_one_agent_public_note_reply?
    notes.public_notes.where(incoming: 0).count > 0
  end

  def status_changed_time_value_hash (ticket)
    status_name = ticket.status_name
    status = ticket.status
    case status
      when RESOLVED
        return {:title => "#{status_name}", :method => "resolved_at_dirty"}
      when PENDING
        return {:title =>  "#{status_name}", :method => "pending_since"}
      when CLOSED
        return {:title => "#{status_name}", :method => "closed_at_dirty"}
      else
        return {:title => "#{status_name}", :method => "status_updated_at"}
    end
  end

  def parse_date_info(date)
    date.present? ? Time.zone.parse(date) : nil
  end
end
