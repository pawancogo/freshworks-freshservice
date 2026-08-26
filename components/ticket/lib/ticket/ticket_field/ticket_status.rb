module Ticket::TicketField::TicketStatus
  
  OPEN = 2 # Open Status
  PENDING = 3 # Pending Status
  RESOLVED = 4 # Resolved Status
  CLOSED = 5 # Closed Status

  DEFAULT_STATUSES = {OPEN => "Open", PENDING => "Pending", RESOLVED => "Resolved", CLOSED => "Closed"}

  RESOLVED_STATUSES = [RESOLVED, CLOSED]

  STATUS_CATEGORY_MAPPING = { OPEN => :open, RESOLVED => :done, CLOSED => :done }

  BEGIN_STATUS_ID = 5

  # In order to save modified records through autosave we need to manipulate the loaded ticket_statuses array itself in the self
  def update_ticket_status(attr,position)
    attr[:position] = position+1
    attr.symbolize_keys!
    t_s = nil
    index = -1
    edit = attr[:name] != attr.delete(:default_name)
    ticket_statuses.each do |st|
      index = index+1
      if(st.status_id == attr[:status_id])
        t_s = st
        break
      elsif((st.name).casecmp(attr[:name]) == 0 and st.deleted?)
        t_s = st
        t_s.deleted = false # restore the deleted status if the user adds the status with the same name
        break
      end
    end
    
    attr.delete(:status_id)
    unless t_s.nil?
      t_s.attributes = attr
      validate_default_statuses(t_s, edit)
      ticket_statuses.to_a[index] = t_s
    else
      return if(attr[:deleted]) # no need to create deleted statuses
      t_s = ticket_statuses.build() 
      t_s.attributes = attr
      t_s.account = account
      #t_s.insert_at(t_s.position)
      t_s.save
    end
  end

  private

    def validate_default_statuses(t_s, edit = false)
      if(DEFAULT_STATUSES.keys.include?(t_s.status_id))
        t_s.name = (Account.current.ticket_field_custom_label? && edit) ? t_s.name : DEFAULT_STATUSES[t_s.status_id]
        t_s.deleted = false
        t_s.is_default = true
        if(t_s.status_id == OPEN)
          t_s.stop_sla_timer = false
        elsif(RESOLVED_STATUSES.include?(t_s.status_id))
          t_s.stop_sla_timer = true  
        end
      end  
    end
  
end