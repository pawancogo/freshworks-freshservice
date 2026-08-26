class Import::Csv::Release

	include Import::Csv::CommonFunctions

	def perform
		release_id = find_value(:release_id)
		unless release_id
			FsLogger.import("Release Import Failed due to absence of ID in #{@csv_row}")
			return
		end
		unless value_present?(:subject)
			FsLogger.import("Release Import Failed due to absence of Subject for release ID: #{release_id}")
			return
		end
		unless value_present?(:description)
			FsLogger.import("Release Import Failed due to absence of Description for release ID: #{release_id}")
			return
		end
		unless value_present?(:requester_email)
			FsLogger.import("Release Import Failed due to absence of requester_email for release ID: #{release_id}")
			return
		end
		@existing_release = find_item(release_id)
	  	if @existing_release.present?
	    	if delta_migration_enabled?(@current_account.id)
	    		FsLogger.import("Release already exists with import_id: #{release_id} & updated as part of this CSV Import")
	    	else
	    		FsLogger.import("Release skipped as it already exists with import_id: #{release_id}")
	    		return
	    	end
	  	end

		responder = find_responder(:responder_email) # Responder has to be within the Group for building associations
		requester = find_person(:requester_email)
		group = find_group
		department = find_department
		props = {   :import_id => find_value(:release_id),
					:subject => find_value(:subject),
					:release_body_attributes => {:description_html => format_content(find_value(:description))},
					:status  => find_status,
					:priority => find_priority,
					:release_type  => find_release_type(:release_type),
					:created_at => set_time(find_value(:created_at)),
					:planned_start_date => set_time_or_nil(find_value(:planned_start_date)),
					:planned_end_date => set_time_or_nil(find_value(:planned_end_date)),
					:work_start_date => set_time_or_nil(find_value(:work_start_date)),
					:work_end_date => set_time_or_nil(find_value(:work_end_date)),
					:email 	=> find_value(:requester_email)
				}
	    props.merge!({ :category => find_picklist(:category),:sub_category => find_picklist(:sub_category),:item_category => find_picklist(:item_category)}) if @current_account.features_included?(:default_category)  
	    props.store(:owner_id,responder.id) if responder
	   	props.store(:requester_id,requester.id) if requester
	    props.store(:group_id,group.id) if group
	    props.store(:department_id, department.id) if department
	    props.store(:workspace_id, @workspace_id) if @workspace_id
	    begin
	    	if @existing_release
	    		release = @existing_release
	    		release.update(props)
	    	else
	    		release = build_item(@current_account.releases.new(props), release_id)
	    	end
		    build_associations(release)
		    if release.save_itil_module! # since associations has been built, @existing_change needs to be saved as well
		    	BaseRedis::SpamWatcher.incr_value_of_hash_key(Import::Constants.import_status_hash,"completed_releases")
				save_state(release)
				begin
					custom_fields = {}
					unless custom_field.blank?
						custom_field.each_key {|key| custom_fields[key.to_s] = find_value(key,custom_field)}
						release.update_attribute(:custom_field_attributes,custom_fields)
					end
				rescue => e
					if e.message.include?("Mysql2::Error: Data too long")
						char_field_names = @current_account.release_fields.custom_text_fields.map(&:name)
						custom_fields.each do |field_name,field_value|
							custom_fields[field_name] = field_value.truncate(255) if char_field_names.include?(field_name.to_s) && field_value.length > 255
						end
						release.update_attribute(:custom_field_attributes,custom_fields)
						FsLogger.import("Limit(255 chars) for custom text fields in release #{release_id} was exceeded.So they are trimed to 255 chars")
					else
						FsLogger.import("Release Failed due to #{e.message} for release #{release_id} when saving custom fields")
					end
				end	
		    end
		  rescue => e
		  	FsLogger.import("Error in importing release #{release_id}. Error is #{e.inspect}")
		  end
	end

	private

	def find_release_type value
		value = find_value(:release_type)
		if ["1","2","3","4"].include? value
			value = value.to_i
		else
			value = 1
		end
		value
	end
end
