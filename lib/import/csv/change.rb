class Import::Csv::Change

	include Import::Csv::CommonFunctions

	def perform
		ActsAsTenant.current_tenant = @current_account
		change_id = find_value(:change_id)
		unless change_id
			FsLogger.import("Change Import Failed due to absence of ID in #{@csv_row}")
			return
		end
		unless value_present?(:subject)
			FsLogger.import("Change Import Failed due to absence of Subject for change ID: #{change_id}")
			return
		end
		unless value_present?(:description)
			FsLogger.import("Change Import Failed due to absence of Description for change ID: #{change_id}")
			return
		end
		unless value_present?(:requester_email)
			FsLogger.import("Change Import Failed due to absence of requester_email for change ID: #{change_id}")
			return
		end
		@existing_change = find_item(change_id)
	  	if @existing_change.present?
	    	if delta_migration_enabled?(@current_account.id)
	    		FsLogger.import("Change already exists with import_id: #{change_id} & updated as part of this CSV Import")
	    	else
	    		FsLogger.import("Change skipped as it already exists with import_id: #{change_id}")
	    		return
	    	end
	  	end

		responder = find_responder(:responder_email) # Responder has to be within the Group for building associations
		requester = find_person(:requester_email)
		group = find_group
		department = find_department

		props = {   :import_id => change_id,
					:subject => find_value(:subject),
					:change_body_attributes => {:description_html => format_content(find_value(:description))},
					:status  => find_status,
					:priority => find_priority,
					:impact   => find_field_value(:impact),
					:risk => find_field_value(:risk),
					:change_type => find_field_value(:type),
					:planned_start_date => set_time_or_nil(find_value(:planned_start_date)),
					:planned_end_date => set_time_or_nil(find_value(:planned_end_date)),
					:created_at => set_time(find_value(:created_at)),
					:email 	=> find_value(:requester_email)
				}				
	    props.merge!({ :category => find_picklist(:category),:sub_category => find_picklist(:sub_category),:item_category => find_picklist(:item_category)}) if @current_account.features_included?(:default_category)  
	    props.store(:owner_id,responder.id) if responder
	   	props.store(:requester_id,requester.id) if requester
	    props.store(:group_id,group.id) if group
	    props.store(:department_id, department.id) if department
	    props.store(:workspace_id, @workspace_id) if @workspace_id
	    begin
	    	if @existing_change
	    		change = @existing_change
	    		change.update(props)
	    	else
	    		change = build_item(@current_account.itil_changes.new(props), change_id)
	    	end
		    build_associations(change)
		    if change.save_itil_module! # since associations has been built, @existing_change needs to be saved as well
				BaseRedis::SpamWatcher.incr_value_of_hash_key(Import::Constants.import_status_hash,"completed_changes")
				save_state(change)
				begin
					custom_fields = {}
					unless custom_field.blank?
						custom_field.each_key { |key| custom_fields[key.to_s] = find_value(key, custom_field, change) }
						change.update_attribute(:custom_field_attributes,custom_fields)
					end
				rescue => e
					if e.message.include?("Mysql2::Error: Data too long")
						char_field_names = @current_account.change_fields.custom_text_fields.map(&:name)
						custom_fields.each do |field_name,field_value|
							custom_fields[field_name] = field_value.truncate(255) if char_field_names.include?(field_name.to_s) && field_value.length > 255
						end
						change.update_attribute(:custom_field_attributes,custom_fields)
						FsLogger.import("Limit(255 chars) for custom text fields in change #{change_id} was exceeded.So they are trimed to 255 chars")
					else
						FsLogger.import("Change Failed due to #{e.message} for change #{change_id} when saving custom fields")
					end
				end	
		    end
		rescue => e
			FsLogger.import("Error in importing change #{change_id}. Error is #{e.inspect}")
		end 	
	end

end
