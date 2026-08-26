class Helpdesk::TicketState <  ActiveRecord::Base

  self.primary_key = :id
  self.table_name =  :helpdesk_ticket_states

  include Reports::TicketStats
  include Redis::ReportsRedis

  # Attributes for populating data into monthly stats tables
  STATS_ATTRIBUTES = [:resolved_at, :first_assigned_at, :assigned_at, :opened_at]

  # removing resolved_at, status_updated_at, closed_at since we are sending central payload in ticket save callback
  TICKET_STATE_SEARCH_FIELDS = [:agent_responded_at, :requester_responded_at]

  belongs_to_account
  belongs_to :tickets , :class_name =>'Helpdesk::Ticket',:foreign_key =>'ticket_id', inverse_of: :ticket_states

  before_update :update_ticket_state_changes
  #https://github.com/rails/rails/issues/988#issuecomment-31621550
  # TODO: LegacyReport: Cleanup - remove dependent methods and modules also
  # after_commit :update_ticket_stats, on: :update
  # after_commit :create_ticket_stats, on: :create
  # TODO: LegacyReport: Cleanup
  after_commit :send_to_search_and_central, on: :update
  
  # Callbacks will be executed in the order in which they have been included. 
  # Included rabbitmq callbacks at the last
  include RabbitMq::Publisher

  def reset_tkt_states
    @resolved_time_was = self.resolved_at_was
    self.resolved_at = nil
    self.closed_at = nil
  end

  def resolved_time_was
    @resolved_time_was ||= resolved_at
  end
  
  # business hours calculation is handled in callbacks and ticket-status directly - resolution hrs calc fix
  def set_resolved_at_state(time = Time.zone.now)
    self.resolved_at=time
  end
  
  # business hrs calculation is to be handled where ever 
  # set_closed_at_state/set_resolved_at_state are called
  def set_closed_at_state(time = Time.zone.now)
    set_resolved_at_state(time) if resolved_at.nil?
    self.closed_at=time if closed_at.nil? #if closed_at_time is set already don't update closed_at_time to now (UseCase: zendesk to fs import,fd to fs import)
  end
  
  def need_attention
    first_response_time.blank? or (requester_responded_at && agent_responded_at && requester_responded_at > agent_responded_at)
  end
  
  def is_new?
    first_response_time.blank?
  end

  def customer_responded?
    (requester_responded_at && agent_responded_at && requester_responded_at > agent_responded_at)
  end

  def consecutive_customer_response?
    if (agent_responded_at && requester_responded_at)
      requester_responded_at > agent_responded_at
    else
      agent_responded_at.blank?
    end
  end

  def first_call_resolution?
		return (inbound_count == 1) if !::Ticket::TicketField::TicketStatus::RESOLVED_STATUSES.include?(tickets.status)
    (inbound_count == 1) ? true : Sharding.run_on_replica { !tickets.notes.visible.customer_responses.where("helpdesk_notes.created_at < ?", tickets.resolved_at).exists? }
  end

  def current_state

    if (closed_at && status_updated_at && status_updated_at > closed_at) #inapportune case
        return TICKET_LIST_VIEW_STATES[:resolved_at] if(resolved_at && resolved_at > closed_at )
        return TICKET_LIST_VIEW_STATES[:created_at] if(agent_responded_at.nil?)
        return TICKET_LIST_VIEW_STATES[:agent_responded_at] 
    end

    return TICKET_LIST_VIEW_STATES[:closed_at] if closed_at
    
    if (resolved_at && status_updated_at && status_updated_at > resolved_at) #inapportune case
      return TICKET_LIST_VIEW_STATES[:created_at] if(agent_responded_at.nil?)
      return TICKET_LIST_VIEW_STATES[:agent_responded_at] 
    end
    
    return TICKET_LIST_VIEW_STATES[:resolved_at] if resolved_at
    
    return TICKET_LIST_VIEW_STATES[:requester_responded_at] if customer_responded?
    return TICKET_LIST_VIEW_STATES[:agent_responded_at] if agent_responded_at
    return TICKET_LIST_VIEW_STATES[:created_at]
  end

  def resolved_at_dirty
    resolved_at || resolved_at_dirty_fix
  end

  def closed_at_dirty
    closed_at || closed_at_dirty_fix
  end

  # SLA fix for first response to be taken up separately
  def set_first_response_time(time)
    self.first_response_time ||= time
    BusinessCalendar.execute(tickets.group, tickets) do
      if self.first_resp_time_by_bhrs
        self.first_resp_time_by_bhrs
      else
        business_calendar_config = tickets.business_hour || Group.default_business_calendar
        recalculate_fr_dueby(business_calendar_config) if tickets.ticket_status.stop_sla_timer && Ticket::TicketField::TicketStatus::RESOLVED_STATUSES.exclude?(tickets.status)
        self.first_resp_time_by_bhrs = business_hrs_calculation(created_at, first_response_time, business_calendar_config)
      end
    end
  end

  def set_avg_response_time
    tkt_values = tickets.notes.visible.agent_public_responses.select(%(count(*) as outbounds, 
        round(avg(helpdesk_schema_less_notes.#{Helpdesk::SchemaLessNote.resp_time_column}), 3) as avg_resp_time, 
        round(avg(helpdesk_schema_less_notes.#{Helpdesk::SchemaLessNote.resp_time_by_bhrs_column}), 3) as avg_resp_time_bhrs)).first
    self.outbound_count = tkt_values.outbounds
    self.avg_response_time = tkt_values.avg_resp_time
    self.avg_response_time_by_bhrs = tkt_values.avg_resp_time_bhrs
  end

  # Recomputes from per-note int_nc04 (agent_resp_time_by_bhrs) and persists on ticket_state.
  def set_avg_agent_response_time_by_bhrs
    return unless Account.current.itsm_ticket_xla_policy?
    tkt_values = avg_agent_resp_time_aggregate_row
    self.avg_agent_response_time_by_bhrs = tkt_values&.avg_agent_resp_bhrs
  end

  def send_to_search_and_central
    tickets.send_to_esv2_and_central(true) if (@ticket_state_changes.keys & TICKET_STATE_SEARCH_FIELDS).any?
  end
  
  def business_hrs_calculation(from_time, to_time, business_calendar)
    Time.zone.parse(from_time.to_s).business_time_until(Time.zone.parse(to_time.to_s),business_calendar)
  end

private

  def avg_agent_resp_time_aggregate_row
    tickets.notes.visible.agent_public_responses.select(%(
        round(avg(helpdesk_schema_less_notes.#{Helpdesk::SchemaLessNote.agent_resp_time_by_bhrs_column}), 3) as avg_agent_resp_bhrs)).first
  end

  TICKET_LIST_VIEW_STATES = { :created_at => "created_at", :closed_at => "closed_at", 
    :resolved_at => "resolved_at", :agent_responded_at => "agent_responded_at", 
    :requester_responded_at => "requester_responded_at" }


  def resolved_at_dirty_fix
    return nil if tickets.active?
    self.update_attribute(:resolved_at , updated_at)
    NewRelic::Agent.notice_error(Exception.new("resolved_at is nil. Ticket state id is #{id}"))
    resolved_at
  end

  def recalculate_fr_dueby(business_calendar_config)
    sla_detail = tickets.sla_policy.sla_details.find_by(priority: tickets.priority)
    total_time_worked = resolution_time_by_bhrs.to_i
    frDueBy = sla_detail.calculate_frDue_by(tickets.created_at, total_time_worked, business_calendar_config)

    tickets.update_columns(frDueBy: frDueBy)
    
    tickets.trigger_central_changes_v2
  end

  def closed_at_dirty_fix
    return nil if tickets.active?
    self.update_attribute(:closed_at, updated_at)
    NewRelic::Agent.notice_error(Exception.new("closed_at is nil. Ticket state id is #{id}"))
    closed_at
  end

  def update_ticket_state_changes
    @ticket_state_changes = self.changes.symbolize_keys
  end

  # populating data in monthly stats table for created and update cases
  def create_ticket_stats
    begin
      created_at_time = get_acc_time(created_at)
      resolved_tkt, fcr_tkt, sla_tkt, created_hour, resolved_hour = 0, 0, 0, created_at_time.hour, "\\N"
      resolved_tkt, fcr_tkt, sla_tkt, resolved_hour  = 1, 1, 1, created_hour unless tickets.active?
      assign_tkt = first_assigned_at ? 1 : 0
      sql = %(INSERT INTO #{stats_table} (#{REPORT_STATS.join(",")}) VALUES(#{account_id},#{ticket_id},
            '#{created_at_time.strftime('%Y-%m-%d 00:00:00')}','#{created_hour}',
            #{resolved_hour},1,#{resolved_tkt},0,#{assign_tkt},0,#{fcr_tkt},#{sla_tkt}))
      self.class.connection.execute(sql)
    rescue Exception => e
      puts "Exception occurred while inserting data into stats table ::: #{e.message}" 
      NewRelic::Agent.notice_error(e)
    end
  end

  def update_ticket_stats
    return unless (@ticket_state_changes.keys & STATS_ATTRIBUTES).any?
    begin
      stats_table_name = stats_table
      # datetime = updated_at.in_time_zone(Account.current.time_zone).strftime('%Y-%m-%d 00:00:00')
      datetime = get_acc_time(updated_at).strftime('%Y-%m-%d 00:00:00')
      Sharding.run_on_primary do
        result = ActiveRecord::Base.execute(%(SELECT * FROM #{stats_table_name} where ticket_id = ? and account_id = ? and created_at = ? ), ticket_id, account_id, datetime)
        f_hash = result.fetch_hash
        f_hash.symbolize_keys! unless f_hash.nil?
        check_and_update_ticket_stats(stats_table_name,f_hash,datetime)
      end
    rescue Exception => e
      puts "Exception occurred while updating data into stats table - #{e.message}"
      puts e.backtrace.join("\n\t")
      NewRelic::Agent.notice_error(e)
    end
  end

  def check_and_update_ticket_stats(stats_table_name, field_hash, datetime)
    resolved_tkt, reopens, assign_tkt, reassigns, fcr_tkt, sla_tkt, resolved_hour, 
      update_cols = 0, 0, 0, 0, 0, 0, "\\N",[]
    
    reopen_stats = "resolved_tickets = 0,resolved_hour = \\N,fcr_tickets = 0,sla_tickets = 0"
    
    if @ticket_state_changes.key?(:resolved_at) && @ticket_state_changes[:resolved_at][0].nil?
      resolved_tkt, fcr_tkt, sla_tkt, resolved_hour = 1, (inbound_count == 1) ? 1 : 0, 
        (tickets.due_by >= resolved_at) ? 1 : 0, get_acc_time(resolved_at).hour 

      update_cols << %(resolved_tickets = #{resolved_tkt}, resolved_hour = #{resolved_hour}, 
        fcr_tickets = #{fcr_tkt}, sla_tickets = #{sla_tkt})
    end
    
    if @ticket_state_changes.key?(:first_assigned_at) && @ticket_state_changes[:first_assigned_at][0].nil?
      assign_tkt = 1 
      update_cols << "assigned_tickets = #{assign_tkt}"
    end
    
    if (@ticket_state_changes.key?(:assigned_at) && !@ticket_state_changes[:assigned_at][0].nil?)
      reassigns = field_hash ? field_hash[:num_of_reassigns].to_i + 1 : 1
      update_cols << "num_of_reassigns = #{reassigns}"
    end
    
    if @ticket_state_changes.key?(:opened_at) 
      reopens = field_hash ? field_hash[:num_of_reopens].to_i + 1 : 1
      update_cols << %(num_of_reopens = #{reopens},#{reopen_stats})
    end
    
    if field_hash.nil?
      sql = %(INSERT INTO #{stats_table_name} (#{REPORT_STATS.join(",")}) VALUES(#{account_id},#{ticket_id},
      '#{datetime}',NULL,#{resolved_hour},0,#{resolved_tkt},#{reopens},#{assign_tkt},#{reassigns},
      #{fcr_tkt},#{sla_tkt}))
      self.class.connection.execute(sql)
      update_resolved_date_stats(reopen_stats)
    else
      return if update_cols.empty?
      sql = %(UPDATE #{stats_table_name} SET #{update_cols.join(',')} where ticket_id = #{ticket_id} and 
        account_id = #{account_id} and created_at = '#{datetime}')
      self.class.connection.execute(sql)
      update_resolved_date_stats(reopen_stats) if (
        @resolved_time_was && get_acc_time(@resolved_time_was).strftime('%Y-%m-%d 00:00:00') != datetime)
    end
  end

  def update_resolved_date_stats(reopen_stats)
    # update the resolved action entry of the ticket on resolved_at date
    if @ticket_state_changes.key?(:opened_at) 
      stats_table_name = stats_table(@resolved_time_was)
      return unless stats_table_exists?(stats_table_name)
      update_sql = %(UPDATE #{stats_table_name} SET #{reopen_stats} where ticket_id = #{ticket_id} and 
        account_id = #{account_id} and created_at = '#{get_acc_time(@resolved_time_was).strftime('%Y-%m-%d 00:00:00')}')
      self.class.connection.execute(update_sql)
    # Add an entry in Redis to update the archived data for resolved_at date in RedShift
      set_reports_redis_key(account_id, get_acc_time(@resolved_time_was))
    end 
  end

  def get_acc_time date
    date.in_time_zone(Account.current.time_zone)
  end

end
