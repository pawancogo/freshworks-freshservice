# frozen_string_literal: true
module Itil
  module ModelMethods
	include FormatDates
	include MspContentChange
	include ParserUtil

	def self.included(base)
		base.send :include, InstanceMethods
	end

	def reply_email_config
		return email_config if email_config
		context = try(:workspace)
		context ||= account
		context.primary_email_config
	end

	def itil_comment_path_hash(parent_type, parent_id, comment_type, comment_id = nil)
		{ 
			'eval_args' => { "itil_comment_path" => ["itil_comment_path", {'parent_id' => parent_id, 'comment_id' => comment_id,
				'parent_type' => parent_type.demodulize.chomp('Cause'), 'comment_type' => comment_type.demodulize.chomp('Cause')}] }
		}
	end

	def requester_details
		"#{requester.name} #{requester.email}"
	end

	def account_association_name
		assoc_name = module_type.pluralize
		assoc_name=="changes" ? "itil_changes" : assoc_name
	end

	def note_indexed_attribute_changed?
	    note_indexed_attributes = [ :owner_id, :group_id, :requester_id, :deleted ]
	    (note_indexed_attributes & model_changes.keys).any?
	end

	def not_editable?
		requester and !requester_has_email?
	end

	def is_closed_or_deleted?
		self.closed? or self.deleted
	end

	def module_type
		@module_type ||= self.class.name.demodulize.chomp('Cause').downcase # .chomp('Cause') is for Itil::ChangeCause
	end
	
	def set_task_as_completed
		self.itil_tasks.non_completed_tasks.each do |task|
			Task::TaskActionService.call(item: task, task_params: {status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed]}, parent_obj: self, action: :update, skip_validation: true)
		end
	end

		def as_json(options = {}, deep=true)
    	return super(options) unless options[:tailored_json].blank?
    	class_name = module_type
    	options[:methods] = get_methods unless options.has_key?(:methods)
    	options[:methods] = options[:methods] - options[:except].to_a if options[:methods]
	    if class_name.eql?("configitem")
		   options[:except] = options[:except].to_a + [:account_id, :author_id, :author_type, :alias_name, :roots_ref_id, :deleted, :disabled, :expiry_notified, :trashed]
		   json_hsh = super options.merge(:root => 'config_item')
	    else
		   unless options[:basic].blank? # basic prop is made sure to be set to true from controllers always.
		     options[:only] = [:display_id,:subject,:deleted]
		     json_hsh = super options
		     return json_hsh
		   end
		   if deep
		   	 # this will call as_json on the associated object directly 
		     options[:methods].push(:attachments)
		     options[:methods].push(:notes)
		   end
		   options[:except] = options[:except].to_a + [:account_id]
		   class_name.eql?("problem") ? options[:except].push(:change_id) : (class_name.eql?("change") ? options[:except].push(:release_id) : nil)
		   options[:except].push(:category, :sub_category, :item_category) unless account.features_included?(:default_category)
		   json_hash = super options.merge(:root => "itil_#{class_name}")
		   json_hash["itil_#{class_name}"]['custom_field_values'] = custom_field_values_for_api
		   json_hash
		end
	end

	def get_methods
		msp_enabled? ? (methods_for_as_json << :department_name) : methods_for_as_json
	end

  def custom_field_values(fetch_type = :value, table_view = false, central_data = false)
    values = custom_field.customfield_values
    return values unless is_a?(Itil::Change)
    values.merge!(multi_select_data(fetch_type, table_view, central_data))
	values.merge!(lookup_field_data(fetch_type))
    values
  end

  def all_lookup_field_values(fetch_type = nil)
  	return unless module_type.eql?('change')
  	values = multi_select_data(fetch_type)
    values.merge!(lookup_field_data(fetch_type))
    values
  end

  def custom_field_values_for_api(ms_value: :value, lookup_value: :id, unescape_ms_field_choice: true)
    values = custom_field.customfield_values
    return values unless is_a?(Itil::Change)
    values.merge!(multi_select_data(ms_value, false, false, unescape_ms_field_choice))
	values.merge!(lookup_field_data(lookup_value))
    values
  end

	def set_department_params
		begin
			user = self.requester
			if self.department_id_changed? && !self.department_id.nil? && self.department.nil?
				self.department_id = self.department_id_was #allow only the departments that are present(api case).
			else
				self.department_id ||= user.department_users.first.department_id if user&.department_users.present?
	  		end
  		rescue ActiveRecord::RecordInvalid
  			#While adding a user to the department, validation fails if he is already present
  		end
	end

	def assign_email_config_and_group
		if self.department && self.department.primary_email_config
			self.email_config = self.department.primary_email_config
		end
		self.group_id ||= self.email_config.group_id if self.email_config
	end

	def assign_email_config
		if self.department && self.department.primary_email_config
			self.email_config = self.department.primary_email_config
		elsif self.email_config
			self.email_config = nil
		end
	end

	module InstanceMethods

		def category_activity_hash mod_type = module_type
		 {
		 	:category => {:owner => User.current, :description => "itil.activities.#{mod_type}.category_change.long",
		    :short_desc => "itil.activities.#{mod_type}.category_change.short",
		    :activity_data => {'category_name' => category}},
		  :sub_category => {:owner => User.current, :description => "itil.activities.#{mod_type}.sub_category_change.long",
		    :short_desc => "itil.activities.#{mod_type}.sub_category_change.short",
		    :activity_data => {'sub_category_name' => sub_category}},
		  :item_category => {:owner => User.current, :description => "itil.activities.#{mod_type}.item_category_change.long",
		    :short_desc => "itil.activities.#{mod_type}.item_category_change.short",
		    :activity_data => {'item_category_name' => item_category}} 
		 }
		end

		[:category, :sub_category, :item_category].each do |element|
		    define_method("#{element}=") { |val| write_attribute(element, RailsFullSanitizer.sanitize(val.blank? ? nil : val)) }
		end
		
		def populate_requester
			# check email for new change/problem and edit email only.
			if email
				parsed_email = parse_email(email)
				if parsed_email[:email].nil?
					errors.add(:base, I18n.t('widgets.feedback_widgets.new.invalid_email_error'))
					throw(:abort)
				end
			end
			user = User.get_user_with_email(email) unless (email.blank? and requester)
			self.requester = user if user
		end

		def time_tracked
			time_spent = 0
    	time_sheets.each do |entry|
      	time_spent += entry.running_time
    	end
    	time_spent
		end

	end

	private

	def fire_update_event
	    fire_event(:update, @model_changes) if !disable_observer && self.integrated_resources.present?
	end

	def module_status_changed?
		@model_changes.key?(:status)
	end
  end
end