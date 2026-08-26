module Itil::StateTransitionUtils

  PLANNING_FIELDS_OPTIONS = Hash[Itil::ChangeConstants::ANALYSIS_OPTIONS]
  TRANSLATION_KEY_MAPPING = {
    requester_id: :requester,
    owner_id: :agent,
    group_id: :group,
	department_id: :department,
	change_window_id: :change_window
  }

	# This has is used to disable the elements in Change Sidebar
	SIDE_BAR_FIELDS = {
			requester: :itil_change_email,
			subject: :side_panel_subject,
			description: :desc_wrapper
	}

	RICH_TEXT_FIELDS = {
		'description' => 'description_html'
	}.freeze

	INLINE_IMG_HTML_TAG = /<img.*src[^<]*>/.freeze

	TRANSLATION_KEY_MAPPING_BY_KEY = TRANSLATION_KEY_MAPPING.invert

	def get_status_list(mod)
		if self.state_flow_id.nil?
			Itil::Status.fetch_itil_statuses(Account.current, mod, self)
		else
	    	state_list = possible_states
			status_id_map = Itil::Status.status_id_by_key(Account.current,mod)
			state_list.each_with_object([]) { |state,array| array << [CGI.unescapeHTML(status_id_map[state]), state] }
	    end
	end

	def get_possible_status_list(mod)
		if self.state_flow_id.nil?
			Itil::Status.status_id_by_key(Account.current,mod)
		else
			state_list = possible_states
			status_id_map = Itil::Status.status_id_by_key(Account.current,mod)
			state_list.each_with_object({}) { |state,hash| hash[state] = status_id_map[state] }
		end
	end

	def freeze_enabled?
		return @freeze_enabled unless @freeze_enabled.nil?
		return false if self.state_flow_id.nil?
		ActsAsTenant.with_tenant Account.current do
			state_properties = self.life_cycle.state_properties
			return false if state_properties.nil?
			field_lock_config = state_properties["field_lock_config"]
			return false if field_lock_config.nil?
			# During status update, we have to verify the freeze config of old status
			status_id = self.changes.key?("status") ? self.changes["status"][0] : self.status
			@curr_state_freeze_fields = field_lock_config[status_id.to_s]
			@freeze_enabled = @curr_state_freeze_fields.present?
		end
	end

	def get_frozen_fields
		freeze_enabled? ? @curr_state_freeze_fields : []
	end

	def validate_locked_fields
		return unless freeze_enabled?
		curr_state_freeze = self.instance_variable_get("@curr_state_freeze_fields")
		field_hash = {}
		change_fields = Account.current.change_fields_from_cache
		modified_fields = self.changes.keys
		modified_fields += self.change_body.changes.keys
		custom_field_changes = self.custom_field.changes
		custom_field_changes.merge!(multi_select_values.model_changes) if multi_select_values
		custom_field_changes.merge!(additional_data&.changes) if additional_data&.changes.present?
		change_fields.each do |f|
			if curr_state_freeze.include?(f.id)
				field_hash[f.name] = f.label
				modified_fields << f.name if custom_field_changes.key?(f.column_name)
				if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(f.field_type)
					f.nested_fields.each do |nest|
						field_hash[nest.name] = nest.label
						modified_fields << nest.name if custom_field_changes.key?(nest.column_name)
					end
				end
			end
		end

		frozen_fields = field_hash.keys
		internal_fields = TRANSLATION_KEY_MAPPING_BY_KEY
		frozen_fields = frozen_fields.map { |x| internal_fields.key?(x.to_sym) ? internal_fields[x.to_sym].to_s : x }
		frozen_modifications = modified_fields & frozen_fields

		unless frozen_modifications.empty?
			frozen_info = frozen_modifications.map { |x| TRANSLATION_KEY_MAPPING.key?(x.to_sym) ? TRANSLATION_KEY_MAPPING[x.to_sym].to_s : x }
			frozen_info.each do  |field_name|
				message = I18n.t("change_lifecycle.frozen_field_error", field: field_hash[field_name])
				add_lifecycle_error(field_name, message)
			end
		end
		return false if frozen_modifications.any?
	end

	def validate_criteria(criteria_list)
	  	criteria_list.each do |criteria|
	  		if criteria.key?("fields".freeze)
	  			criteria["fields".freeze].values.each do |mandatory_criteria|
	  				validate(mandatory_criteria)
	  			end
	  		else
	  			validate(criteria)
	  		end
			end
	  	return !self.errors.any?
  	end	

	def deleted_custom_field(criteria)
		planning_fields = Itil::ChangeConstants.analysis_names_hash
		name = criteria["name"]
		if criteria.key?("custom_field".freeze)
			@change_fields ||= account.change_fields_from_cache
			field = @change_fields.detect { |field| field.name == name }
			return true if field.nil?
		elsif name.start_with?('cfp_')
			return true unless planning_fields.key?(name)
		end
		false
	end

	def validate(criteria)
		return nil if deleted_custom_field(criteria)
		name = criteria["name"]
		operator = criteria["operator"]
		expected_value = criteria["value"]
		attribute_field = name.split('::')
		attribute = attribute_field[0]
		sub_object = attribute_field[1]
		if sub_object.nil?
			if self.respond_to?(operator) # will call the handler created below
				value = field_value(name)
				# Inline images in the change description can cause the description column to be empty. It was resulting to the error "empty description".
				# So now we are checking both the text and presence of an '<img' tag in the HTML to fix this.
				if RICH_TEXT_FIELDS.key?(name) && value.blank?
					value = field_value(RICH_TEXT_FIELDS[name])
					value = value.match(INLINE_IMG_HTML_TAG).present? ? value : ''
				end
				value = (value.is_a?(Array) && value&.empty?) ? nil : value
				resp = send(operator,value ,expected_value)
        		handle_errors(criteria) unless resp
			else
				rule = {:name => name, :value => expected_value, :operator => operator}
				condition = RuleEngine::Condition.new(rule)
				if criteria.key?("type".freeze) && criteria["type".freeze].to_sym == :boolean
					condition.handler = RuleEngine::Handlers::Rules::Boolean.new(condition,rule)
				end
				resp = condition.matches(self)
        		handle_errors(criteria) unless resp
			end
		else
			object = self.send(attribute)
			if object.is_a? ActiveRecord::Relation
				value_list = object.map{|task| task.send(sub_object)}
				resp = send(operator, value_list, expected_value)
        		handle_errors(criteria) unless resp
			else
				condition = RuleEngine::Condition.new({:name => sub_object, :value => expected_value, :operator => operator})
				resp = condition.matches(object)
        		handle_errors(criteria) unless resp
			end
    	end
	end

	def trigger_entry_action(action_data)
		# This will be implemented when action is needed for state flow	
	end	
	
	#Compare fucntions for arrays - Need to check this can be moved as a handler	
	def is(available_value, expected_value)
		if available_value.is_a?(Array)
			available_value.uniq!
			(available_value - [expected_value]).empty?
		else
			available_value == expected_value
		end
	end	

	def contains(available_value, expected_values)
		expected_values.include?(available_value)
	end

	# Adding this as planned_start_date and end_date are changed as date fields in virtual_agent.yml
	def is_not(available_value, expected_value)
		available_value.to_s != expected_value
	end

	def not_contains(available_value, expected_values)	
		!contains(available_value, expected_values)	
	end

  private
  
  def handle_errors (criteria)
    planning_fields = Itil::ChangeConstants.analysis_names_hash
    name = criteria["name"]
    if criteria.key?("custom_field".freeze)
      @change_fields ||= self.account.change_fields_from_cache
      field = @change_fields.detect { |field| field.name == name }
      key = I18n.t('change_lifecycle.validation_error_message', field_label: field.label) if field
    elsif name == "approval_status".freeze
      if approval_status.eql?(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:not_requested])
        key = I18n.t('js_translations.change_lifecycle.create_approvals')
      else
        key = I18n.t('js_translations.change_lifecycle.pending_approvals')
      end
    elsif name == "itil_tasks::status".freeze
      key = I18n.t('js_translations.change_lifecycle.complete_pending_tasks')
    else
      if planning_fields.key?(name)
        key = planning_fields[name]
      else
        if name == 'department_id'.freeze
          name = Account.current.try(:features_included?, :msp_plugin) ? :department_msp : :department
        else
          name = TRANSLATION_KEY_MAPPING[name.to_sym] if TRANSLATION_KEY_MAPPING.key?(name.to_sym)
        end
        if Account.current.change_fields_rename? && Itil::ChangeConstants::DEFAULT_EDITABLE_FIELDS.include?(name.to_sym)
          key = Itil::ChangeField.change_fields_custom_labels[name.to_sym]
        else
          key = I18n.t('change_fields.fields.' + name.to_s)
        end
      end
      key = I18n.t('change_lifecycle.validation_error_message', field_label: key)
    end
    add_lifecycle_error(name, key) if key
  end

  def add_lifecycle_error(field_name, key)
    Current.private_api? ? errors.add(:lifecycle_rules, { field_name.to_s => key }) : errors.add(key, '')
  end
end
