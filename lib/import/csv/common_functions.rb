module Import::Csv::CommonFunctions
	include Import::DeltaMigrationMethods

	def self.included(base)
		base.send :attr_reader, :model_field, :custom_field, :csv_row, :type_of_import, :attachment_limit, :username, :password
	end

	def initialize(params)
		@model_field = params[:model_field]
		@custom_field = params[:custom_field]
		@csv_row = params[:csv_row]
		@type_of_import = params[:type_of_import]
		@current_account = Account.current
		@attachment_limit = params[:attachment_limit]
		@workspace_id = params[:workspace_id]
		@username = params[:username]
		@password = params[:password]
	end

	TICKETS_STATUS = ["2","3","4","5"]
	ITIL_CHANGES_STATUS = ["1","2","3","4","5","6"]
	PROBLEMS_STATUS = ["1","2","3"]
	RELEASES_STATUS = ["1","2","3","4","5"]
	RISK_VALUES = ["1","2","3","4"]
	TYPE_VALUES = ["1","2","3","4"]
	IMPACT_VALUES = ["1","2","3"]

	def value_present? field,type=model_field
		# if the value present in the column is empty, this returns false
		csv_row[type[field]].blank? ? (return false) : (return true)
	end

	def find_value(field, type = model_field, model_obj = nil)
		return nil unless value_present?(field, type)
		if custom_field && custom_field[field].present? && field.to_s.start_with?(*Import::CustomField::PREFIX_KEY_FIELDS.values)
			field_params = { field.to_s => csv_row[type[field]] }
			ParamsHelper.convert_values_to_ids(model_obj, field_params)
			ParamsHelper.convert_lookup_values_to_ids(model_obj, field_params)
			field_params[field.to_s]
		else
			csv_row[type[field]].strip
		end
	end

	def model_name
		return "tickets" if ["ticket","note"].include? type_of_import
		return "itil_changes" if type_of_import.eql?("change")
		return "#{type_of_import.pluralize}" if ["problem","release"].include? type_of_import
	end

    #Saving Attachments for ticket,notes
	def save_attachments(attachments, item, import_type, filenames = nil, attach_username = nil, attach_password = nil)
		return if attachments.blank?
		 filenames = filenames.split(',') if filenames
		 attachments.split(',').each_with_index do |attachment, index|
		 	url = URI::DEFAULT_PARSER.escape(attachment.strip).gsub('%25', '%').gsub('%22', '') # https://example.com/files/my%20file.txt
		 	filename = filenames.nil? ? nil : filenames[index]
		 	if filename.present? && item.attachments.find_by(content_file_name: filename)
				FsLogger.import("Attachment skipped as already exists with filename: #{filename} for #{import_type} with import-ID: #{item.import_id}")
				next
			else
		 		SidekiqWorker.enqueue( Import::Zen::ZendeskAttachmentImport, {item_id: item.id,
		                                                          attachment_url: url,
		                                                          attachment_limit: @attachment_limit,
		                                                          model: import_type,
		                                                          account_id: @current_account.id,
		                                                          username: attach_username || @username,
		                                                          password: attach_password || @password,
		                                                          filename: filename,
                                                                          workspace_name: get_workspace_name,
		                                                          source: 'csv'.freeze })
		 	end
		 end
	end

        def get_workspace_name
                workspace = Workspace.find_by(display_id: @workspace_id)
		workspace.name if workspace
	end

	def find_item import_id
		@current_account.send(model_name).find_by(import_id: import_id)
	end

	def format_content content
         content.gsub(/(?:\n\r?|\r\n?)/, '<br>') rescue nil
	end

	def find_person field
		return @current_account.user_emails.user_for_email(find_value(field)) if value_present? field
	end

	def find_responder field
		user = find_person field
		return user if (user and user.helpdesk_agent)
	end

	def find_priority
		priority = find_value(:priority)
		if TicketConstants::PRIORITY_KEYS_BY_TOKEN.values.map(&:to_s).include? priority
			priority = priority.to_i
		else
		priority = TicketConstants::PRIORITY_KEYS_BY_NAME[priority.downcase] unless priority.nil?
		end
		priority ||= 1
	end

	def find_urgency
		urgency = find_value(:urgency)
		if TicketConstants::URGENCY_KEYS_BY_TOKEN.values.map(&:to_s).include? urgency
			urgency = urgency.to_i
		else
		urgency = TicketConstants::URGENCY_KEYS_BY_NAME[urgency.downcase] unless urgency.nil?
		end
		urgency ||= 1
	end

	def find_impact
		impact = find_value(:impact)
		if TicketConstants::IMPACT_KEYS_BY_TOKEN.values.map(&:to_s).include? impact
			impact = impact.to_i
		else
		impact = TicketConstants::IMPACT_KEYS_BY_NAME[impact.downcase] unless impact.nil?
		end
		impact ||= 1
	end

	def find_status
		status = find_value(:status)
		if "Import::Csv::CommonFunctions::#{model_name.upcase}_STATUS".constantize.include? status
				status = status.to_i
		elsif !model_name.eql?("tickets")
			status = 1
		else
			status = 2
		end
		status
	end

	def find_department
		department_name = find_value(:department_name)
		department_name.nil? ? nil : @current_account.departments.find_by(name: department_name)
	end

	def find_asset
		#need to insert in cmdb_requests
		#find asset in cmdb_config_items
		available_assets = []
		asset_name = find_value(:asset_name)
		unless asset_name.nil?
			available_assets = asset_name.index(",") ? fetch_assets(asset_name.split(",")) : fetch_assets(asset_name)
		end
		available_assets
	end

	def fetch_assets asset_name
		@current_account.config_items.where("name in (?) AND deleted=0 AND disabled=0",asset_name).pluck(:id)
	end

	def find_group
		@current_account.groups.find_by(name: find_value(:group_name))
	end

	def set_time_or_nil time
		 Time.parse(time).utc.to_datetime rescue nil
	end

	def set_time time,offset=0
		 Time.parse(time).utc.to_datetime rescue (Time.now.utc.to_datetime + offset)
	end

	def find_field_value field_name
		value = find_value(field_name)
		field_name = field_name.to_s.upcase
		if "Import::Csv::CommonFunctions::#{field_name}_VALUES".constantize.include? value
			value = value.to_i
		else
		value = "Itil::ChangeConstants::#{field_name}_KEYS_BY_NAME".constantize[value.downcase] unless value.nil?
		end
		value ||= 1
	end

	def find_picklist type
		val = find_value(type)
		CGI.escapeHTML(val) unless val.nil?
	end

	def set_bool value
		value.to_bool rescue false
	end

	def build_item item,nice_display_id
		display_id_exist = @current_account.send(model_name).find_by(display_id: nice_display_id)
		item.display_id = nice_display_id   unless display_id_exist
		item
	end

	def associations
		associations = [:change_plan,:change_reason,:change_impact,:backout_plan] if model_name.eql?("itil_changes")
		associations = [:problem_cause,:problem_impact,:problem_symptom] if model_name.eql?("problems")
		associations = [:build_plan,:test_plan] if model_name.eql?("releases")
		associations
	end
	def build_associations item
		if item.owner_id
			associations.each do |association|
				item.send("build_#{association.to_s}",{:description_html => find_value(association), :user_id => item.owner_id}) if value_present?(association)
			end
		end
	end

	def state_name
		"#{type_of_import}_state"
	end

	def state_attributes
		state_attributes = { :assigned_at => :owner_id, :closed_at => :closed? } if state_name.eql?("problem_state")
		state_attributes = { :assigned_at => :owner_id, :closed_at => :closed? } if state_name.eql?("change_state")
		state_attributes = { :assigned_at => :owner_id, 
							 :onhold_at => :onhold?,
							 :inprogress_at => :inprogress?, 
							 :incomplete_at => :incomplete?,
							 :completed_at => :completed? 
						   } if state_name.eql?("release_state")
		state_attributes
	end

	def save_state item
		state_attributes.each do |attribute,condition|
			item.send(state_name).send("#{attribute.to_s}=", set_time(find_value(attribute))) if item.send(condition)
	    end
	    item.send(state_name).save
	end

	def save_item item
		begin
			return true if item.save!
		rescue ActiveRecord::StatementInvalid => error
		    save_retry_count =  (save_retry_count || 5)
		    retry if( (save_retry_count -= 1) > 0 )
		    raise error
		end
	end

	def associate_parent_ticket(parent_ticket_id,ticket)
		parent_ticket_id = (parent_ticket_id.to_i == 0) ? (parent_ticket_id.gsub!(/[^0-9]/, '')) : parent_ticket_id
		parent_ticket = find_item parent_ticket_id
		return unless parent_ticket
		association = parent_ticket.minor_tickets_association.build(minor_ticket_id: ticket.id)
		association.save!
	end
end
