class Import::Customers::Requester < Import::Customers::Base

	def initialize(parameters={})
		super parameters
		if !Account.current.old_sandbox?
			@contact_fields = Current.original_user ? Account.current.contact_form.contact_fields : User.current.viewable_contact_fields
			@req_fields = Current.original_user ? Account.current.contact_form.contact_fields.select { |cf| cf.required_for_agent } : User.current.agent_required_contact_fields
		else
			@contact_fields = current_account.contact_form.contact_fields
			@req_fields = current_account.contact_form.agent_required_contact_fields
		end
		@custom_type = {}
		@contact_fields.each do |key|
			sym_key = key.name.to_sym
			@field_label[sym_key] = key.label
			key.default_field? ? @default_field_names.push(key.name) : @custom_type[sym_key] = key.field_type
		end
		@field_label[:email] = "Primary Email".freeze
		@field_label[:multiple] = 'Multiple'.freeze
		@field_label[:secondary_emails] = "Secondary Emails".freeze
		@field_label[:deleted] = I18n.t('itil.requester_import.deleted')
		@default_field_names.push('secondary_emails')
		@default_field_names.push('deleted')
		@locations = fetch_values("cmdb_locations") if parameters[:customers][:fields]["location_id"]
		@departments = fetch_values("departments") if parameters[:customers][:fields]["department"]
		@msp_enabled = current_account.features_included?(:msp_plugin)
		@dep_or_company = @msp_enabled ? 'company' : 'department'
		@freshid_passed_keys = (@customer_params[:fields].keys.map(&:to_sym) & User::freshid_user_attributes_const)
		@is_login_with_alias_enabled = Account.current&.login_with_alias?
	end

	def default_validations
		item_param = @params_hash[:"#{@type}"]
		load_item item_param
		if item_param[:email].blank?
			alternative = (item_param[:first_name].present? && (item_param[:phone].present? || item_param[:mobile].present?))
			set_failed_item(:multiple, "flash.import.errors.multiple") unless alternative
		else
			unless item_param[:email] =~ AccountConstants::EMAIL_VALIDATOR
				set_failed_item(:email, "activerecord.errors.messages.email_invalid")
			else
				if @is_login_with_alias_enabled
					response = Freshid::V2::Models::User.find_by_alias(item_param[:email])
					set_failed_item(:email, 'agent_import.errors.alias_passed_instead_email') if response && response.email&.downcase != item_param[:email].downcase
				end
			end
			set_failed_item(:email, "flash.import.errors.agent") and return if @item && @item.agent?
		end
		process_active_flag(item_param)
		return if @failed_items.present? # If there are any failed items, skip further validations

		validate_secondary_emails(item_param) if item_param.key?(:secondary_emails)

		[:department_head, :change_department_head].each do |key|
		  if item_param[key].present?
			  if item_param[:department].present? || @item.try(:department)
				  evaluate_check_box(key, item_param)
			  else
				  set_failed_item(key, "flash.import.errors.#{@dep_or_company}_cannot_be_specified")
			  end
		  end
		end
		if item_param.key?(:department)
			if item_param[:department].present?
				provided_dept_ids = []
				item_param[:department].to_s.strip.split(',').each do |dept|
					resultant_dept_id = @departments[html_amp_sanitize(dept.strip.downcase)]
					if resultant_dept_id.nil?
						resultant_dept = current_account.departments.new(name: dept.strip)
						resultant_dept.import = true
						set_failed_item(:department,"flash.import.errors.department") unless resultant_dept.save
						resultant_dept_id = resultant_dept.id
						@departments[resultant_dept.name.downcase] = resultant_dept_id if resultant_dept_id
					end
					provided_dept_ids.push(resultant_dept_id)
				end
				item_param[:department_users_attributes] = { department_id: provided_dept_ids.join(',') }
			else
				item_param[:department_users_attributes] = { department_id: "" }
			end
			item_param.delete(:department)
		end
		validate_reporting_manager(item_param)
		item_param[:custom_field].extract!(:domain, :login_name, :extn)
		validate_ad_user_attributes(item_param)
		if item_param[:location_id]
			item_param[:location_id] = @locations[item_param[:location_id].to_s.strip.downcase]
			set_failed_item(:location_id, "user.errors.custom_dropdown") if item_param[:location_id].nil?
		end
		validate_language_and_time(item_param)
		validate_privileges(item_param)
		validate_freshid_v2_attributes(item_param)
		validate_user_ext(item_param)
		validate_required_fields(item_param)
		validate_custom_fields(item_param)
		item_param.extract!(:reporting_manager, :secondary_emails)

	end

	def create_imported_contact
		@params_hash[:user][:helpdesk_agent] = false # To make already deleted user active
		@item = UserCreateService.new({ user_params: @params_hash[:user], options: { validatable_custom_fields: @item.validatable_custom_fields&.dig(:fields) }}).call
	end

	private

	def validate_reporting_manager(item_params)
		return unless item_params.key?(:reporting_manager)
		# A user cannot have himself as his reporting manager
		item_params[:reporting_manager] = item_params[:reporting_manager].to_s.strip
		self_reporting = (@item.present? ? item_params[:reporting_manager].in?(@item.emails) : (item_params[:email].present? && item_params[:email] == item_params[:reporting_manager]))
		unless self_reporting
			item_params[:reporting_manager_id] = find_reporting_manager_id(item_params[:reporting_manager])
		else
			set_failed_item(:reporting_manager, msp_content_change("flash.import.errors.self_reporting"))
		end
	end

	def validate_user_ext(item_param)
		user_ext = item_param.dig(:custom_field, :extn)&.to_s&.strip
		item_param[User.extn] = user_ext if user_ext.present?
		item_param[:custom_field].extract!(:extn)
	end

	def validate_privileges(item_param)
		return unless @item&.freshid_org_v2_enabled_account? && !User.current.privilege?(:manage_contacts)
			@freshid_passed_keys.each { |field| set_failed_item(field, 'agent_requesters_import.errors.freshid_field_v2') if item_param[field] != @item.send(field) }
	end

	def validate_required_fields(item_param)
		@req_fields.each do |req_field|
			field_name = req_field.name.to_sym
			next if field_name.eql?(:email)
			if field_name.eql?(:department)
				validate_department_exists(item_param[:department_users_attributes])
				next
			end
			field_param = req_field.default_field? ? item_param : item_param[:custom_field]
			field_value_exists = field_param[field_name].present? || (@item && (req_field.default_field? ? @item.send(field_name) : @item.flexifield.attributes[req_field.column_name]))
			set_failed_item(field_name, "activerecord.errors.messages.empty") unless field_value_exists
		end
	end

	def validate_custom_fields(item_param)
		item_param[:custom_field].each do |key, val|
			next if val.nil?
			field_type = @custom_type[key]

			validations = {
				custom_checkbox: -> { evaluate_check_box(key, item_param[:custom_field]) },
				custom_number:   -> { set_failed_item(key, "flash.import.errors.not_valid") unless val.to_s.match?(/\A-?\d+\z/) },
				custom_date:     -> { set_failed_item(key, "flash.import.errors.date_format") unless date_valid_iso?(val) },
				custom_url:      -> { set_failed_item(key, "user.errors.custom_url") unless val.match?(URI::DEFAULT_PARSER.make_regexp) },
				custom_dropdown: -> {
					sanitized_val = val.gsub(/[&<>]/, CGI::Util::TABLE_FOR_ESCAPE_HTML__)
					item_param[:custom_field][key] = sanitized_val
					field = @contact_fields.find { |cont_field| cont_field.name == key.to_s }
					set_failed_item(key, "user.errors.custom_dropdown") if field.choices_value.exclude?(sanitized_val)
				}
			}
			validations[field_type]&.call
		end
	end

	def validate_freshid_v2_attributes(item_param)
		return unless current_account.freshid_org_v2_enabled?

		validatable_user_fields = User::FRESHID_USER_ATTRIBUTES_V2 - [:email, :time_zone, :language]
		validatable_user_fields.each do |field|
			max_length = (field == :phone || field == :mobile) ? User::FRESHID_V2_PHONE_MAX_LENGTH : User::FRESHID_V2_FIELD_MAX_LENGTH
			set_failed_item(field, 'activerecord.errors.messages.too_long', { count: max_length }) if item_param[field].present? && item_param[field].length > max_length
		end
	end

	def process_active_flag(item_param)
		validate_active_flag(item_param)
		return if @failed_items.present?

		item_param.delete(:department) if item_param[:department].present? && (@item&.deleted? || item_param[:deleted])
	end

	def validate_active_flag(item_param)
		return unless item_param.key?(:deleted)

		item_param[:deleted] = item_param[:deleted].to_s.strip.downcase.presence || 'true'
		unless CommonConstants::CHECK_BOX_VAL.include?(item_param[:deleted])
			set_failed_item(:deleted, 'agent_import.errors.boolean_check', { true_val: 'TRUE', false_val: 'FALSE' })
			return
		end

		item_param[:deleted] = !item_param[:deleted]&.to_bool
		set_failed_item(:deleted, 'flash.import.errors.create_error', { true_val: 'TRUE' }) if @item.nil? && item_param[:deleted]
	end

	def validate_language_and_time(item_param)
		set_failed_item(:language, "user.errors.custom_dropdown") if item_param[:language].present? && LANGUAGES.exclude?(item_param[:language])
		set_failed_item(:time_zone, "user.errors.custom_dropdown") if item_param[:time_zone].present? && TIMEZONES.exclude?(item_param[:time_zone])
		set_failed_item(:time_format, 'agent_requesters_import.errors.time_format.non_existant') if item_param[:time_format].present? && TIMEFORMATS.exclude?(item_param[:time_format])
	end

	def validate_ad_user_attributes(item_param)
		domain_name = item_param.dig(:custom_field, :domain)&.to_s&.strip
		domain = current_account.domains.find_or_create_by(name: domain_name) if domain_name.present?
		login_name = item_param.dig(:custom_field, :login_name)&.to_s&.strip
		item_param[:ad_user_attributes] = { domain_id: domain.id, login_name: login_name } if domain.present? && login_name.present?
		item_param[:custom_field].extract!(:domain, :login_name)
	end

	def find_reporting_manager_id email
		return nil if email.blank?
		set_failed_item(:reporting_manager, "activerecord.errors.messages.invalid") and return unless email =~ AccountConstants::EMAIL_VALIDATOR
		reporting_manager = current_account.user_emails.user_for_email(email)
		if reporting_manager
			 return nil if reporting_manager.deleted? or reporting_manager.blocked?
			 # if deleted or blocked user, don't set him as reporting manager
			 reporting_manager.id
		else # create new user with this email and return id
			reporting_manager = UserCreateService.new({ user_params: { email: email } }).call
			reporting_manager.id
		end
	end

	def validate_department_exists(department_users_attributes)
		set_failed_item(:department, "activerecord.errors.messages.empty") if department_users_attributes && department_users_attributes[:department_id].blank?
	end

	def load_item item_param
		@item = item_param[:email].blank? ? nil : current_account.user_emails.user_for_email(item_param[:email])

		# @params_hash[:user][:deleted] = false unless @item.nil? #need to comment this as we were not updating deleted user or if user is an agent
	end

	def model_scoper(model_name)
		WorkspaceStrategies::Scoper::Base.new(mod: model_name.to_sym, workspace: Workspace.current).call
	end

	def fetch_values (model_name)
		Hash[model_scoper(model_name).map { |key| [key.name.strip.downcase, key.id] }]
	end

	def msp_content_change(key)
		@msp_enabled ? "#{key}_msp" : key
	end

	def validate_secondary_emails(item_param)
		translation_base = "activerecord.errors.messages"
		primary_email = item_param[:email]&.downcase
		secondary_emails = item_param[:secondary_emails].to_s.try(:split, ',').try(:map, &:downcase)
		secondary_emails = secondary_emails.compact.collect(&:strip).uniq unless secondary_emails.empty?
		set_failed_item(:secondary_emails, msp_content_change("#{translation_base}.emails_count_exceed_requester")) and return if secondary_emails.length >= User::MAX_USER_EMAILS
		matching_user_emails = current_account.user_emails.where("email IN (?)", secondary_emails).index_by(&:email)
		secondary_emails.each do | email |
			set_failed_item(:secondary_emails, "activerecord.errors.messages.emails_invalid", { email_id: email }) and next unless email =~ AccountConstants::EMAIL_VALIDATOR
			set_failed_item(:secondary_emails, msp_content_change("#{translation_base}.emails_exist_for_samerequester_as_primary"), { email_id: email }) and next if email.in?([primary_email, @item.try(:email)])
			if @is_login_with_alias_enabled
				response = Freshid::V2::Models::User.find_by_alias(email)
				set_failed_item(:secondary_emails, "user.errors.alias_passed_instead_email", { alias_emails: email }) and next if response && response.email != primary_email
			end

			if matching_user_emails["#{email}"].present? && matching_user_emails["#{email}"]["user_id"] != @item.try(:id)
				matching_user = matching_user_emails["#{email}"].user
				error_message = matching_user.helpdesk_agent ?  "active_agent" : (matching_user.deleted ? msp_content_change("deleted_requester") : msp_content_change("active_requester"))
				set_failed_item(:secondary_emails, "#{translation_base}.emails_exist_for_#{error_message}", { email_id: email })
			end
		end

		return if @failed_items.present?
			existing_user_emails = @item.try(:user_emails)
			new_user_emails = @item.present? ? [] : [{ email: primary_email, primary_role: true }]

			existing_user_emails.each do |user_email|
				new_user_emails << { email: user_email.email, _destroy: (primary_email != user_email.email && secondary_emails.exclude?(user_email.email)), primary_role: user_email.primary_role, id: user_email.id }
				secondary_emails.delete(user_email.email)
			end

			secondary_emails.each do |sec_email| 
			  new_user_emails << { email: "#{sec_email}", primary_role: false } 
			end

			item_param[:user_emails_attributes] = Hash[(0...new_user_emails.size).zip new_user_emails]
	end
end
