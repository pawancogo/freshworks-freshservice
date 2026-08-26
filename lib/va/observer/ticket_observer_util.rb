module Va::Observer::TicketObserverUtil

	include Va::Observer::Util

	def set_current_user
        return User.find(Thread.current[:observer_doer_id]) if self.class.name == "Helpdesk::Ticket" && self.changed_by_observer
        return Itil::Approval.is_rejected_or_approved.include?(self.approval_status) if (self.class.name == "Itil::Ticket" && @model_changes.present? && @model_changes.key?(:approval_status)) #for public approval page
        nil   #other module
	end

	def filter_event filtered, change_key, change_value
			  ( TICKET_EVENTS.include?( change_key ) ||
				current_context.event_flexifields_with_ticket_fields_from_cache(exclude_archived: true).map(&:flexifield_name).map(&:to_sym).include?(change_key) ||
				current_context.active_ticket_fields_from_cache.map(&:prefered_ff_col).compact.map(&:to_sym).include?(change_key)
			  ) ? filtered.merge!({change_key => change_value}) : filtered
			 				
	end

	def send_events observer_changes
		    observer_changes.merge! ticket_event observer_changes
			doer_id = (self.class == Helpdesk::Ticket) ? (
		    	Thread.current[:observer_doer_id] || User.current.id): self.send(FETCH_DOER_ID[self.class.name])
			evaluate_on_id = self.send FETCH_EVALUATE_ON_ID[self.class.name]
			Rails.logger.debug "Enqueueing observer_worker for evaluate_on #{evaluate_on_id}, doer #{doer_id}, event #{observer_changes.inspect}"
			SidekiqWorker.enqueue(Admin::Observer::TicketWorker,
								{ :doer_id => doer_id, :module_id => evaluate_on_id, 
									:current_events => observer_changes})
    end

    def ticket_event current_events
    	t_type = self.is_a?(Helpdesk::Ticket) ? self.ticket_type : self.send(FETCH_EVALUATE_ON_TYPE[self.class.name]).ticket_type
    	type_key = t_type.parameterize('_')
			CHECK_FOR_EVENT_SPECIAL_CASES.each do |key|
				unless current_events[key].nil?
					bool = current_events[key][1]
					if bool
						if key.eql? :deleted
							return { :ticket_action => :delete, type_key.to_sym => :delete }
						elsif key.eql?(:spam)
							return { :ticket_action => :marked_spam, type_key.to_sym => :marked_spam}
						end
					end
				end
			end
			return Va::Observer::Constants.const_get("#{type_key.upcase}_UPDATED")
    end
end
