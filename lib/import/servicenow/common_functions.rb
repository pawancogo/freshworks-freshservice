module Import::Servicenow::CommonFunctions

	include Import::Constants
	include Import::CommonFunctions

	def handle_unauthorized_error(account_id)
		clear_servicenow_queues(account_id)
		enable_notification(account_id)
	end

	def clear_servicenow_queues(account_id)
		BaseRedis::SpamWatcher.hdel(Import::Constants::IMPORT_SET, account_id)
		clear_account_jobs(IMPORT_QUEUES, account_id.to_i)
		delete_fiter_params account_id
	end

	def remove_servicenow_keys(account_id)
		snow_import_keys = [ 
			Redis::RedisKeys.key(:snow_fs_groups_mapping,account_id),
			Redis::RedisKeys.key(:snow_fs_users_name_mapping,account_id),
			Redis::RedisKeys.key(:snow_fs_users_mapping,account_id),
			Redis::RedisKeys.key(:snow_fs_change_field_mapping,account_id),
			Redis::RedisKeys.key(:snow_fs_release_field_mapping,account_id),
			Redis::RedisKeys.key(:snow_fs_ticket_field_mapping,account_id),
			Redis::RedisKeys.key(:snow_fs_problem_field_mapping,account_id),
			Redis::RedisKeys.key(:zendesk_import_status,account_id)
		]
		spam_watcher = BaseRedis::SpamWatcher
		spam_watcher.connection.pipelined do 
			snow_import_keys.each { |key| spam_watcher.remove_key(key) }
		end
	end

	def handle_error(account_id,message)
		enable_notification(account_id)
		email_params = {:user => @current_user, :domain => params[:fs_domain], :status => :Failed, :message => message,:source => :Servicenow}
		Admin::DataImportMailer.freshservice_import_summary(email_params).deliver_custom
	end

	def send_mail(message)
		email_params = {:user => @current_user, :domain => params[:fs_domain], :status => :Failed, :message => message,:source => :Servicenow}
		Admin::DataImportMailer.freshservice_import_summary(email_params).deliver_custom  
	end

	def stop_import(account_id,message)
		clear_servicenow_queues(account_id)
		remove_servicenow_keys(account_id)
		send_mail(message)
	end
   
	def get_encoded_binary_data sys_attachment_id
		decoded_attachment_content =  ""
		(@snow_object.encoded_binary_data(sys_attachment_id)).each do |attachment_doc|
		decoded_attachment_content = decoded_attachment_content + Base64.decode64(attachment_doc["data"])
		end
		attachment_content = Import::Servicenow::StringIoPatch.new(Zlib::GzipReader.new(StringIO.new(decoded_attachment_content)).read)
	end

	def save_attachment item,model_sys_id	       
		(@snow_object.attachments(model_sys_id)).each do |attachment|
			attachment_content = get_encoded_binary_data attachment["sys_id"]
			attachment_content.original_filename = attachment["file_name"]
			attachment_content.content_type = attachment["content_type"] 
			item.attachments.build(:content => attachment_content)
			item.update_es_index if item.save!
		end
	end


	def disable_notification(account_id)        
		Thread.current["notifications_#{account_id}"] = EmailNotification::DISABLE_NOTIFICATION  
		Thread.current["zenimport_#{account_id}"] = true  
    end
  
    def enable_notification(account_id)
		Thread.current["notifications_#{account_id}"] = nil
		Thread.current["zenimport_#{account_id}"] = false  
	end
	
	def set_time time,offset=0
		Time.parse(time).utc.to_datetime rescue (Time.now.utc.to_datetime + offset)
   	end

	def set_time_or_nil time
			Time.parse(time).utc.to_datetime rescue nil
	end 

	def get_other_mapping_fields mapping_hash,snow_value
		return snow_value.blank? ? nil : mapping_hash.key(snow_value.to_s.downcase)
	end

	# get all the mapping values from the redis, which has been stored during the import process provided by the admin user.
	def set_snow_fs_mapping
		spam_watcher = BaseRedis::SpamWatcher
		@users_hash, @user_name_hash, @group_hash, @snow_fs_field_mapping = spam_watcher.connection.pipelined do 
			spam_watcher.get_full_hash(Redis::RedisKeys.key(:snow_fs_users_mapping,@current_account.id))
			spam_watcher.get_full_hash(Redis::RedisKeys.key(:snow_fs_users_name_mapping,@current_account.id))
			spam_watcher.get_full_hash(Redis::RedisKeys.key(:snow_fs_groups_mapping,@current_account.id))
			spam_watcher.get_key(Redis::RedisKeys.key("snow_fs_#{@module_name}_field_mapping".to_sym,@current_account.id))
		end
		@snow_fs_field_mapping = JSON.parse(@snow_fs_field_mapping).deep_symbolize_keys
		@snow_fs_field_value_mapping = @snow_fs_field_mapping[:mapping_fields]
		@snow_fs_field_mapping.delete(:mapping_fields)
		SERVICENOW_MAPPING_FIELD_HASH[@module_name].each do |field_name|
			@snow_fs_field_value_mapping[field_name] = Hash[@snow_fs_field_value_mapping[field_name].map {|k,v| [k.to_s.to_i,v.downcase]}]
		end
	end

	def find_snow_field_value fs_column
		snow_column =  @snow_fs_field_mapping[:model_fields][fs_column]
		return nil unless snow_column 
		return nil if @module_hash[snow_column].blank? 
		#if it is a reference field, then that field value will be a hash. so need to take only value from the hash.
		if @module_hash[snow_column].is_a?(Hash)
		return @module_hash[snow_column]["value"].strip
		end
		@module_hash[snow_column].strip
	end

	def check_notes_present? sys_id	    
		begin
			@snow_object.notes_present?(sys_id)
			true
		rescue RestClient::ResourceNotFound
			false
		rescue RestClient::Forbidden,Import::Servicenow::RestClientWrapper::SnowAPIError,Timeout::Error => e
			FsLogger.import("Notes check itself failed for account_id::#{@current_account.id}, #{@module_name} - #{@module_obj.display_id} due to #{e.message}")
			false
		end
	end

	def check_attachment_present? sys_id
		begin
			@snow_object.attachments_present? sys_id
			true
		rescue RestClient::ResourceNotFound
			false
		rescue RestClient::Forbidden,Import::Servicenow::RestClientWrapper::SnowAPIError,Timeout::Error => e
			FsLogger.import("Attachment check itself failed for account_id::#{@current_account.id}, #{@module_name} - #{@module_obj.display_id} due to #{e.message}")
			false
		end
	end

	def find_picklist type
		val = find_snow_field_value(type)
		CGI.escapeHTML(val) unless val.nil?
	end

	def start_note_creation
		sys_id = @module_hash["sys_id"]
		begin
			(@snow_object.notes(sys_id)).each do |notes_hash|			     
				caller_id = @user_name_hash[notes_hash["sys_created_by"]]  
				caller_id = @user_name_hash["system_user"] unless caller_id
				note_hash = {}
				note_hash[:user_id] = caller_id
				note_hash[:created_at] = notes_hash["sys_created_on"]
				note_body = ("<html>" + notes_hash["value"].to_s.strip + "</html>").gsub(/(?:\n\r?|\r\n?)/, '<br>')
				note_hash.merge!({:body_html => note_body})
				Import::Services::ItilNote.new({:note_params => note_hash,:itil_obj => @module_obj}).create_note
			end
		rescue RestClient::Forbidden,Import::Servicenow::RestClientWrapper::SnowAPIError,Timeout::Error,RestClient::ResourceNotFound => e
			FsLogger.import("Note creation Failed for account_id::#{@current_account.id}, #{@module_name} - #{@module_obj.display_id} due to #{e.message}")
			return
		end
	end

	def create_custom_fields_hash
		custom_hash = {}
		@snow_fs_field_mapping[:custom_fields].each do |key,value|
			# the module field value can be hash also if it is reference field in servicenow,so that validation
			#is handled here.						    
			if @module_hash[value].is_a?(Hash)
				custom_hash[key.to_s] = @module_hash[value]["value"]
			elsif @module_hash[value].present?
				custom_hash[key.to_s] = @module_hash[value]
			end
		end
		custom_hash
	end

end