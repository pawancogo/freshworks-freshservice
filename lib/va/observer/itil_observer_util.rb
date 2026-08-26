module Va::Observer::ItilObserverUtil

	include Va::Observer::Util

	PROBLEM_EVENTS = [:status, :priority, :group_id, :owner_id, :impact, :problem_article, :category, :sub_category, :item_category, :note, :workspace_id, :sla_violated].freeze
	CHANGE_EVENTS = [:status, :priority, :group_id, :owner_id, :impact, :change_type, :risk, :approval_status, :category, :sub_category, :item_category, :note, :planned_start_date, :planned_end_date, :department_id, :requester_id, :change_window_id, :workspace_id, :sla_violated].freeze
	RELEASE_EVENTS = [:status, :priority, :group_id, :owner_id, :release_type, :category, :sub_category, :item_category, :note, :workspace_id]

	MODULE_UPDATED = { "Itil::Change": {itil_action: :update, change: :update} }

	PROBLEM_ARTICLE_EVENTS = 
	{
		1 => {:problem_solution => :Added},
		2 => {:problem_workaround => :Added}
	}

	EVENT_MODULE =
	{
		ProblemCause: :Problem,
		ProblemArticle: :Problem,
        Note: :Notable,
        Request: :requestable
	}
    
     def set_current_user  # for problem,change,release
    	current_module = self.class.name.demodulize.downcase.to_sym
    	return User.find(Thread.current[:observer_doer_id]) if [:problem, :change, :release].include?(current_module) && changed_by_observer
        return nil if current_module == :release
    	return Itil::Approval.is_rejected_or_approved.include?(self.approval_status) if (current_module == :change && @model_changes.present? && @model_changes.key?(:approval_status)) #for public approval page
    	nil
     end

    def custom_events(module_name)
        module_fields_from_cache = "#{module_name}_fields_from_cache"
        @cust_events = []
        current_context.safe_send(module_fields_from_cache).each do |md|
            unless md.column_name == nil
              @cust_events << md.column_name.to_sym
              @cust_events.concat(md.nested_fields.map(&:column_name).map(&:to_sym)) if md.field_type == "nested_field"
            end
        end
        return @cust_events if @cust_events
    end

	def filter_event filtered, change_key, change_value
		class_name = self.class.name.demodulize.to_sym
		module_name = find_module_name(class_name)
	    module_events = "Va::Observer::ItilObserverUtil::#{module_name.upcase}_EVENTS".constantize
        (module_events.include?(change_key) || custom_events(module_name.downcase).include?(change_key) || Account.current.change_multi_select_fields_from_cache.values.map { |msf| msf.column_name.to_sym }.include?(change_key)) ? filtered.merge!({change_key => change_value}) : filtered
	end

	def send_events observer_changes
		    class_name = self.class.name.demodulize.to_sym
            module_name = find_module_name(class_name)
            #observer_changes.merge! special_events(observer_changes,module_name)
            observer_changes.merge! PROBLEM_ARTICLE_EVENTS[self.article.art_type] if class_name == :ProblemArticle
            user_current = User.current
			doer_id = (user_current && user_current.id) || Thread.current[:observer_doer_id] || self.status_approval.member_id
			evaluate_on_id = EVENT_MODULE.key?(class_name) ? self.send((EVENT_MODULE[class_name].downcase.to_s + "_id").to_sym) : self.send(:id)		
			SidekiqWorker.enqueue(Admin::Observer.const_get("#{module_name}Worker"),
								{ :doer_id => doer_id, :module_id => evaluate_on_id, 
									:current_events => observer_changes})
			  	                                 
    end

    def find_module_name class_name    
        if class_name == :Note 
            self.notable_type.demodulize.to_sym
        elsif class_name == :Request
            requestable_type.demodulize.to_sym
        elsif EVENT_MODULE.key?(class_name)
            EVENT_MODULE[class_name]        
        else
            class_name
        end
    end

    def itil_update_events
      return MODULE_UPDATED[self.class.name.to_sym]
    end
end