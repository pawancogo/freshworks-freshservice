class Cmdb::Client::CreateUser
	include Itil::OthersRedis
	include ApplicationHelper
	include Cmdb::Client::DiscoveryErrors

	attr_accessor :domain, :account, :fields_mapping

	def initialize(current_account,current_probe=nil)
		@account = current_account
		if current_probe
			@probe = current_probe
			@fields_mapping = current_probe.ad_user_field_mapping.fields_map
		end
	end

	def create_ad_user client_hash, reporting_manager = nil
		@manager_thread = reporting_manager
		params_hash = build_user_hash!(client_hash)
		user = account.user_emails.user_for_email(params_hash[:user][:email]) unless params_hash[:user][:email].blank?
		return user if reporting_manager && user
		ad_user = (account.ad_users.find_by(domain_id: domain.id, login_name: client_hash[:sAMAccountName]) if client_hash[:sAMAccountName]) ||
					(account.ad_users.find_by(domain_id: domain.id, guid: client_hash[:objectGuid]) if client_hash[:objectGuid])
		ad_users_user = ad_user.try(:user)
		return ad_users_user if reporting_manager && params_hash[:user][:email].blank? && ad_users_user
		params_hash[:user][:ad_user_attributes][:admin] = true if ad_user.blank? && is_ad_admin?(params_hash[:user][:ad_user_attributes][:login_name])
		if user.blank? == ad_user.blank? # (user and ad_user both present) or (user and ad_user both not present)
			if (user.present? && ad_user.present?) && user != ad_users_user #destroy ad_user only if((both user and ad_user is available) and (user and ad_user not associated to each other, which means user has different ad_user and ad_user has different user)) 
				params_hash[:user][:ad_user_attributes][:admin] = ad_user.admin
				ad_user.destroy 
			end
			perform params_hash, user #create or update user
		else # ad_user or user not present. (ad_user available and update or create user through ad_user)
			final_user = ad_user.blank? ? user : ad_users_user
			params_hash[:include_email] = true if ad_user.present? && !(account.freshid_org_v2_enabled? || final_user.freshid_enabled_agent?)
			perform params_hash, final_user # For Freshid V1 and V2 case
		end
	rescue => e
		unless e.class.eql?(DeletedUserError)
			user_name = name_for_error(params_hash,client_hash)
			record_error(e.message, user_name) if !user_name.blank? && !e.message.blank? && record_status(:failed,user_name)
		end
		raise e
	end

	def perform params_hash, user = nil
		if user
			# When the user is already deactivated/blocked in the system, skip department
			# assignment. The after_update :destroy_user_departments callback would
			# immediately undo it, producing misleading audit entries
			# ("Associated with department" followed by "Disassociated from department").
			params_hash[:user].delete(:department_users_attributes) if user.deleted? || user.blocked?

			# Making as deactivated agent if agent is deleted through AD.
			# Converting to deactivated requester when deleted or disabled from AD.
			if params_hash[:user][:deleted] || params_hash[:user][:disabled]
				result = user.helpdesk_agent? ? user.deactivate_agent! : user.deactivate_contact!
			elsif account.freshid_org_v2_enabled? || user.freshid_enabled_agent?
				freshid_attributes = account.freshid_org_v2_enabled? ? User::FRESHID_USER_ATTRIBUTES_V2 : User::FRESHID_USER_ATTRIBUTES
				non_freshid_attributes = params_hash[:user].slice!(*freshid_attributes)
				sec_emails = user.secondary_emails.split(', ').map(&:downcase)
				user_sobj = UserUpdateService.new({ user_params: non_freshid_attributes, user_id: user.id, sec_emails_param: sec_emails })
				result = user_sobj.call
				user = user_sobj.user
				if params_hash[:user].present? && result
					freshid_params = ContactConstants::TIMEZONES.include?(params_hash[:user][:time_zone]) ? params_hash[:user] : params_hash[:user].except(:time_zone)
					# same value is getting assigned to u_email and old_sec_emails because u_email represent the secondary emails that need to be set and old_sec_emails represent old sec emails which in case of probe will be same
					if account.login_with_alias?
						freshid_params.merge!({ u_emails: sec_emails,
																		old_sec_emails: sec_emails,
																		old_pri_email: user.email
																	})
					end
					# sync can be done via secondary email but when sync done via secondary email, email value should not get updated
					freshid_params[:email] = user.email if sec_emails.include?(freshid_params[:email])
					result = user.update_freshid_user(freshid_params)
					user.errors.add(:base, I18n.t("freshid.ad_sync_update_error")) unless result
				end
			else
				#Removing email from params because, when secondary email is provided, it tries to change the primary email
				user_attr = params_hash.delete(:include_email) ? params_hash[:user] : params_hash[:user].except(:email)
				user_sobj = UserUpdateService.new({ user_params: user_attr, user_id: user.id })
				result = user_sobj.call
				user = user_sobj.user
			end
			@user = user.reload
			result ? record_status(:updated) : (raise UserValidationError.new(user.errors.full_messages.uniq.join(",")))
		elsif params_hash[:user][:deleted] || params_hash[:user][:disabled]
			raise DeletedUserError.new("cannot add the deleted/disabled user")
		elsif params_hash[:user][:email].present?
			# the similar set code is in the probe_settings_controller.rb file also, for creating admin user without email.
			user_sobj = UserCreateService.new({user_params: params_hash[:user].deep_stringify_keys})
			result = user_sobj.call
			@user = user_sobj.user
		  result ? record_status(:added) : (raise UserValidationError.new(user_sobj.user.errors.full_messages.uniq.join(",")))
		end
		@user
	end

	private

		def build_user_hash!(client_hash)
			user_hash = {}
			user_fields = account.contact_form.contact_fields
			user_hash[:deleted] = client_hash[:deleted] if client_hash[:deleted].present? && account.features_included?(:ad_user_delete_sync)
			user_hash[:disabled] = ActiveRecord::Type::Boolean.new.cast(client_hash[:disabled].downcase) if client_hash[:disabled].present? && account.features_included?(:ad_user_disable_sync)
			record_find_method_name = (user_hash[:deleted] || user_hash[:disabled]) ? :find_by : :find_or_create_by
			user_fields.each do |field|
				attribute_name = fields_mapping[field.field_name]
				matcher = /Address\s+\(.+\)/.match(attribute_name) if attribute_name
				client_hash[attribute_name] = user_address(client_hash) if matcher
				next if attribute_name.blank? || client_hash[attribute_name].blank? || (attribute_name.eql?('manager') && !field.field_name.eql?('reporting_manager'))
				next unless valid_data?(field, client_hash[attribute_name], attribute_name)
				client_hash[attribute_name] = format_data(field, client_hash[attribute_name])
				unless field.default_field?
					(user_hash[:custom_field] ||= {})[field.name] = client_hash[attribute_name]
				else
					case(field.name.to_sym)
					when :department
						department = account.departments.safe_send(record_find_method_name, name: client_hash[attribute_name])
						user_hash[:department_users_attributes] = {:department_id => department.id} if department
					when :location_id
						location = account.cmdb_locations.safe_send(record_find_method_name, name: client_hash[attribute_name])
						user_hash[:location_id] = location.id if location
					when :reporting_manager
						if attribute_name.eql?("manager") && !client_hash[attribute_name].blank? && @manager_thread.nil?
							reporting_manager = add_manager client_hash[:manager]
							user_hash[:reporting_manager_id] = reporting_manager.id if(!reporting_manager.blank? && !reporting_manager.deleted? && !reporting_manager.blocked?)
						end
					when :language
						lang = Language.by_name(client_hash[attribute_name])
						user_hash[:language] = lang.code.dup if lang
					else
						user_hash[field.name.to_sym] =  client_hash[attribute_name]
					end
				end
			end
			if @manager_thread
				raise DataTypeError.new("Manager: #{@manager_data_type_errors.join(',')}") unless @manager_data_type_errors.blank?
			else
				raise DataTypeError.new(@data_type_errors.join(",")) unless @data_type_errors.blank?
			end

			client_hash['domain'].present? ? (self.domain = account.domains.find_or_create_by(name: client_hash['domain'])) : (raise DomainNotFoundError.new("Domain info not found. Cannot create user")) if self.domain.blank?

			user_hash[:ad_user_attributes] = { 
							:domain_id => self.domain.id, 
							:login_name => client_hash['sAMAccountName'], 
							:guid => client_hash['objectGuid']} if (self.domain && client_hash['sAMAccountName'])

			# to support probe which does not have the ad field map with requeter field enhancement - bug#8875
			user_hash[:name] = client_hash[:name] if user_hash[:first_name].blank? && user_hash[:last_name].blank?
			{:user => user_hash}
		end

		def user_address(client_hash)
			Cmdb::Constants::AD_USER_ADDRESS_ATTRIBUTES.each_with_object(address="") {|attr| address = (address.blank?) ?  client_hash[attr] : "#{address}, #{client_hash[attr]}" unless client_hash[attr].blank? }
			address
		end

		def is_ad_admin? login_name
			%W(admin administrator).include?(login_name.downcase)
		end

		def record_status?
			!@probe.blank? && @probe.ad_field_map_supported? && $redis_others.get(Itil::RedisKeys::NOTIFY_AD_USER_SYNC % {:account_id => @account.id, :probe_id => @probe.id})
		end

		def record_users(name)
			get_others_redis_sadd(Itil::RedisKeys::AD_USERS % {:account_id => @account.id, :probe_id => @probe.id}, name ? name : @user.id, 7.days.seconds.to_i)
		end

		def already_updated?(name)
			is_others_redis_sismember?(Itil::RedisKeys::AD_USERS % {:account_id => @account.id, :probe_id => @probe.id}, name ? name : @user.id)
		end

		def record_status(hash_key,user_name=nil)
			return false if !record_status? || ([:updated,:failed].include?(hash_key) && already_updated?(user_name))
			record_users(user_name)
			increment_others_hash_key(Itil::RedisKeys::AD_USER_SYNC_STATUS % {:account_id => account.id, :probe_id => @probe.id}, hash_key)
			$redis_others.expire(Itil::RedisKeys::AD_USER_SYNC_STATUS % {:account_id => account.id, :probe_id => @probe.id},7.days.seconds.to_i)
		end

		def record_error(error_msg, user_name)
			cached_data = $redis_others.get(Itil::RedisKeys::AD_USER_SYNC_ERRORS % {:account_id => @account.id, :probe_id => @probe.id})
			if cached_data
				cached_data = JSON.parse(cached_data)
				if (cached_data[error_msg].blank?)
					cached_data[error_msg] = [user_name]
				else
					cached_data[error_msg] << user_name unless cached_data[error_msg].include?(user_name)
				end
			else
				cached_data = {error_msg => [user_name]} 
			end
			$redis_others.set(Itil::RedisKeys::AD_USER_SYNC_ERRORS % {:account_id => @account.id, :probe_id => @probe.id},cached_data.to_json)
			$redis_others.expire(Itil::RedisKeys::AD_USER_SYNC_ERRORS % {:account_id => account.id, :probe_id => @probe.id},7.days.seconds.to_i)
		end

		def name_for_error(params_hash,client_hash)
			name = (params_hash && params_hash[:user]) ? (params_hash[:user][:name] || "#{params_hash[:user][:first_name]} #{params_hash[:user][:last_name]}".strip) : client_hash[:name]
			email = (params_hash && params_hash[:user]) ? params_hash[:user][:email] : client_hash[:mail]
			login_name = client_hash[:sAMAccountName] #login_name is always present irrespective of this attibute used for import or not
			name = login_name if name.blank?
			name << " (#{email})" unless email.blank?
			name.strip
		end

		def format_data(field, value)
			case field.dom_type
				when :date
					formated_date Date.parse(value), {:format => :short_day_separated,:include_year => true}
				when :checkbox
					"#{value.to_bool}" rescue "false"
				when :text, :paragraph
					truncate_text(field, value)
				else
					value&.strip
			end
		end

		def truncate_text(field, value)
			return value if field.field_name.eql?('reporting_manager')
			# special handling for address field, since it is a paragraph field, but in DB it is actually a VARCHAR(255) field.
			if field.dom_type == :text || (field.default_field? && field.field_name.eql?('address'))
				value.truncate(Cmdb::Discovery::Constants::TEXT_FIELD_MAX_LENGTH, omission: '')&.strip
			else
				value&.strip
			end
		end

		def valid_data?(field,data,attribute)
			# if location not availble,we will create new
			# for unsupported language and invalid time zone, account language and account time zone will be set
			return true if [:location_id, :language,:time_zone].include?(field.name.to_sym)
			field_type = field.dom_type
			case field_type
				when :date
					Date.parse(data)
				when :number
					Float(data)
				when :url
					raise "invalid url" unless (data =~ /\A#{URI::regexp(%w(http https ftp sftp))}\z/)
				when :dropdown, :dropdown_blank
					field_type = :drop_down
					return field.custom_field_choices.map(&:value).include?(data)
			end
			true
		rescue => e
			# raise e if @manager_thread
			error_msg = "Error while updating the #{field_type} field #{field.label} with '#{attribute}' data"
			if @manager_thread
				(@manager_data_type_errors ||= []) << error_msg
			else
				(@data_type_errors ||= []) << error_msg unless @manager_thread
			end
			false
		end

		def add_manager(client_hash)
			begin
				reporting_manager = self.create_ad_user client_hash, true
			rescue => e
				Rails.logger.error("Error while creating manager #{account.full_domain} - #{e.message}")
			ensure
				@manager_thread = false
			end
			reporting_manager
		end
end
