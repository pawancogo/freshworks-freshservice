class Import::Csv::Problem

	include Import::Csv::CommonFunctions

	def perform
		problem_id = find_value(:problem_id)
		unless problem_id
			FsLogger.import("Problem Import Failed due to absence of ID in #{@csv_row}")
			return
		end
		unless value_present?(:subject)
			FsLogger.import("Problem Import Failed due to absence of Subject for problem ID: #{problem_id}")
			return
		end
		unless value_present?(:description)
			FsLogger.import("Problem Import Failed due to absence of Description for problem ID: #{problem_id}")
			return
		end
		unless value_present?(:requester_email)
			FsLogger.import("Problem Import Failed due to absence of requester_email for problem ID: #{problem_id}")
			return
		end
		@existing_problem = find_item(problem_id)
	  	if @existing_problem.present?
	    	if delta_migration_enabled?(@current_account.id)
	    		FsLogger.import("Problem already exists with import_id: #{problem_id} & updated as part of this CSV Import")
	    	else
	    		FsLogger.import("Problem skipped as it already exists with import_id: #{problem_id}")
	    		return
	    	end
	  	end

		responder = find_responder(:responder_email) # Responder has to be within the Group for building associations
		requester = find_person(:requester_email)
		group = find_group
		department = find_department

		props = {   :import_id => problem_id,
					:subject => find_value(:subject),
					:problem_body_attributes => {:description_html => format_content(find_value(:description))},
					:status  => find_status,
					:priority => find_priority,
					:impact   => find_field_value(:impact),
					:due_by => set_time(find_value(:due_by),2.days),
					:created_at => set_time(find_value(:created_at)),
					:known_error => set_bool(find_value(:known_error)),
					:email 	=> find_value(:requester_email)
				}
	    
	    props.merge!({ :category => find_picklist(:category),:sub_category => find_picklist(:sub_category),:item_category => find_picklist(:item_category)}) if @current_account.features_included?(:default_category)  

	    props.store(:owner_id,responder.id) if responder
	   	props.store(:requester_id,requester.id) if requester
	    props.store(:group_id,group.id) if group
	    props.store(:department_id, department.id) if department
	    props.store(:workspace_id, @workspace_id) if @workspace_id
	    begin
	    	if @existing_problem
	    		problem = @existing_problem
	    		problem.update(props)
	    	else
	    		problem = build_item(@current_account.problems.new(props), problem_id)
	    	end
		    build_associations(problem)
		    if problem.save_itil_module! # since associations has been built, @existing_problem needs to be saved as well
				BaseRedis::SpamWatcher.incr_value_of_hash_key(Import::Constants.import_status_hash,"completed_problems")
				save_state(problem)
				begin
					custom_fields = {}
					unless custom_field.blank?
						custom_field.each_key {|key| custom_fields[key.to_s] = find_value(key,custom_field)}
						problem.update_attribute(:custom_field_attributes,custom_fields)
					end
				rescue => e
					if e.message.include?("Mysql2::Error: Data too long")
						char_field_names = @current_account.problem_fields.custom_text_fields.map(&:name)
						custom_fields.each do |field_name,field_value|
							custom_fields[field_name] = field_value.truncate(255) if char_field_names.include?(field_name.to_s) && field_value.length > 255
						end
						problem.update_attribute(:custom_field_attributes,custom_fields)
						FsLogger.import("Limit(255 chars) for custom text fields in problem #{problem_id} was exceeded.So they are trimed to 255 chars")
					else
						FsLogger.import("Problem Failed due to #{e.message} for problem #{problem_id} when saving custom fields")
					end
				end	
		    end
		  rescue => e
		  	FsLogger.import("Error in importing problem #{problem_id}. Error is #{e.inspect}")
		  end
	end
end