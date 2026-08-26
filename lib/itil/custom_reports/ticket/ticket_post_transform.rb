module Itil::CustomReports::Ticket::TicketPostTransform

  include Itil::CustomReports::Constants::TicketConstants

   #USAGE 1) Custom Report Show page - Display Filters
   #      2) Custom Reports Table Post Transform
   #      3) Custom Reports Chart Post Transform for Group by
  def fetch_equivalents key,value,item_obj=nil
      case key
         when :ticket_type
            ticket_types = Account.current.ticket_types_from_cache.collect { |c| [c.id, c.value] }
            ticket_types.insert(0,[0,I18n.t('custom_reports.ticket.filter.all_tickets')])
            hash_map = ticket_types.to_h
         when :priority
            hash_map = TicketConstants.priority_list
         when :impact
            hash_map = TicketConstants.impact_list
         when :urgency
            hash_map = TicketConstants.urgency_list
         when :source
            hash_map = Helpdesk::TicketSource.sources_key_by_name
         when :status
            hash_map = @properties_map[:status_map] || mapped_status_hash
         when :group_id
            hash_map = @properties_map[:group_map] || mapped_group_hash(value)
         when :department_id
            hash_map = @properties_map[:department_map] || mapped_department_hash(value)
         when :requester_id,:requested_for
            hash_map = @properties_map[:requester_map] || mapped_requester_hash(value).to_h
         when :req_email 
            hash_map = @properties_map[:requester_email_map] || {}
         when :req_location_id 
            hash_map = @properties_map[:req_location_map] || Hash[Account.current.cmdb_locations.collect {|i| [i.id,i.name]}]
         when :agent_id
            hash_map = @properties_map[:agent_map] || mapped_agent_hash(value)
            value = nil if hash_map.blank?
         when :approval_status
            value = item_obj.approval_status || Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:not_requested] if item_obj.present? and TicketConstants.request_ticket_type?(item_obj.ticket_type)
            hash_map = Itil::Approval::translate_approval_name_by_token(Itil::Approval::APPROVAL_NAMES_BY_KEY)
         when :fr_escalated,:is_escalated
            escalation_map = Itil::CustomReports::Constants::TicketConstants.escalated_options.to_h
            value = (value.is_a?(TrueClass) || value.eql?('t') || value.eql?("1")) ?  escalation_map[1] : escalation_map[0]
         when :first_response_status,:resolution_status
            if !item_obj.present?
              sla_map = Itil::CustomReports::Constants::TicketConstants.sla_violated_options.to_h
              value = (value.is_a?(TrueClass) || value.eql?('t') || value.eql?("1")) ?  sla_map[1] : sla_map[0]
            end
         when :created_at_date,:assigned_at_date,:resolved_at_date,:closed_at_date,:due_by_time,:first_response_time,:last_updated_time
            value = formated_date(value,{:include_year=>true,:format => :short_day_with_time}) if value
         when :first_resp_time_bhrs,:resolution_time_bhrs,:avg_response_time
            value = item_obj.hhmm(value) if item_obj.present?
         when :associated_problem
            hash_map = @properties_map[:problem_map]
         when :associated_change,:change_cause
            hash_map = @properties_map[:change_map]
         when :parent_ticket_id
            hash_map = @properties_map[:parent_ticket_map] 
         when :survey_result
            hash_map = @properties_map[:survey_result_map] || mapped_survey_result_hash
         when :service_category
            hash_map = @properties_map[:service_category] || Hash[Account.current.catalog_categories.collect { |c| [c.id, c.name]}]
         when :service_item
            hash_map = @properties_map[:service_item] || Hash[Account.current.catalog_items.collect { |i| [i.id, i.name]}]
         when :item_stage
            hash_map = @properties_map[:item_stage] || Catalog::RequestedItem.requested_item_stage_names_by_key
      end
      #Value can get resut to nil(say :approval_status)
      return unless value
      hash_map.present? ?  (value.is_a?(Array) ? filter_display_values(hash_map,value) : hash_map[value.to_i]) : value
  end

  def filter_display_values hash_map,val_arr,result=[]
      val_arr.each{|value| result << hash_map[value.to_i] if hash_map.has_key?(value.to_i)}
      result
  end

  def fetch_color attribute,key # TO BE DEFINED - Ramya
  end

  def display_date_filters filter
      case filter[:name].to_sym
        when :created_at_date,:assigned_at_date,:resolved_at_date,:closed_at_date
          value =  filter[:value]
        when :due_by_time
          if filter[:operator].eql?("timer_text")
            value = formulate_timer_type(filter)
          else
            value =  filter[:value]
          end
        when :first_resp_time_bhrs,:resolution_time_bhrs,:avg_response_time,:ticket_age,:elapsed_time
          value = formulate_timer_type(filter)
      end
      value
  end

  def formulate_timer_type filter
    t_text = timer_text_label(filter[:timer_type])
    "#{filter[:value]} #{t_text}"
  end

  def formulate_virtual_field item_obj, filter
    start_col= VIRTUAL_FIELD_START_DATE[filter[:name].to_sym]
    start_time = item_obj.send(start_col)
    end_time = (item_obj.resolved_at || item_obj.closed_at || Time.zone.now)
    time_diff(start_time,end_time)
  end

  def time_diff(start_time, end_time)
    return nil if start_time > end_time
    seconds_diff = (end_time - start_time).to_i.abs

    days = seconds_diff / 86400 
    seconds_diff -= days * 86400

    hours = seconds_diff / 3600  
    seconds_diff -= hours * 3600

    minutes = seconds_diff / 60
    seconds_diff -= minutes * 60
    
    # "#{days}:#{hours.to_s.rjust(2, '0')}:#{minutes.to_s.rjust(2, '0')}:#{seconds.to_s.rjust(2, '0')}"
    result = ""
    result.concat("#{days} Day(s)") if days != 0
    result.concat(" #{hours} Hr(s)") if hours != 0
    result.concat(" #{minutes} Min(s)") if minutes != 0
    result
  end

  def mapped_parent_ticket_hash(major_ticket_ids)
    Account.current.tickets.select(:display_id, :ticket_type, :id).where(id: major_ticket_ids).collect { |ticket| [ticket.id, ticket.human_display_id] }
  end
end

