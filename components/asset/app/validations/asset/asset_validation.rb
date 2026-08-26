#frozen_string_literal: true
class Asset::AssetValidation < ApiValidation
	include Itil::AttachmentValidation
	include LookupFields::HandlerMethods

	attr_accessor :id, :name, :description, :ci_type_id, :impact, :usage_type, :asset_tag,
  							:group_id, :user_id, :user_email, :department_id, :location_id, :agent_id,
								:assigned_on, :depreciation_id, :salvage, :attachments, :item,
								:cloud_attachments, :end_of_life, :workspace_id, :device42_id, :department_name, :product, :created_at

	validates :ci_type_id, required: true, if: -> { @action == "create" }
	validates :user_email, data_type: { rules: String }, custom_format: { with: ApiConstants::EMAIL_VALIDATOR, accepted: :'valid email address', allow_blank: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
	validates :ci_type_id, custom_numericality: { allow_nil: false, only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
	validates :user_id, :department_id, :location_id, :group_id, :depreciation_id, :agent_id, custom_numericality: { allow_nil: true, only_integer: true, ignore_string: :allow_string_param }
	validates :name, required: true, if: -> { @action == "create" }
	validates :name, data_type: { rules: String, allow_nil: false }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short }
	validates :impact, custom_inclusion: { in: Asset::AssetConstants::BUSINESS_IMPACT_OPTIONS }
	validates :usage_type, custom_inclusion: { in: Asset::AssetConstants::USAGE_TYPE_OPTIONS }
	validates :assigned_on, :created_at, date_time: { allow_nil: true }
	validates :asset_tag, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
	validates :description, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_TEXT }
	validates :end_of_life, date_time: { allow_nil: true, only_date: true, message: :invalid_date_format}
	validates :salvage, custom_numericality: { only_integer: false, ignore_string: :allow_string_param }
	validates :device42_id, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
	validates :department_name, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
	validates :product, data_type: { rules: Hash }, hash: { name: { data_type: { rules: String, allow_nil: false, required: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short } }, manufacturer: { data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING,  minimum: 1, message: :too_long_too_short } } }, if: -> { RequestStore.read(:channel_api) }
	validate :validate_user_identifiers
	validate :validate_required_default_fields, unless: -> { RequestStore.read(:channel_api) }
	validate :check_for_empty_mandatory_fields, if: -> { @action == "update" && !RequestStore.read(:channel_api) }
	validate :validate_attachments_size, if: -> { private_api? && attachments.present? && errors[:attachments].blank? }
	validate :validate_ws_id, if: -> { @action.to_sym.eql?(:update) && workspace_id.present? && self.class.eql?(Asset::AssetValidation) }
	validate :validate_source_asset_ids
	validate :validate_created_at, if: -> { validation_params[:created_at] }

  def initialize(request_params, item = nil, allow_string_param = false)
    @current_account = Account.current
    @item = item
    @ci_type = request_params[:ci_type]
    ci_type_id = @ci_type.id
    @ci_type_fields = @ci_type.path_field_objs
    @level_field_values = @item.level_field_values(Cmdb::CiType.level_fields_mapping(ci_type_id)[ci_type_id]) if @item.present?
    super(request_params, nil, allow_string_param)
    @asset = request_params if @action == 'bulk_update'
    set_custom_field_types_validations
  end

  def validation_module
    :asset
  end

  def validation_params
    @asset
  end

  def required_default_fields
    @required_default_fields ||= Cmdb::CiTypeField.required_default_fields
  end

  def set_custom_field_types_validations
    @ci_type_fields.each do |field|
      singleton_class.send(:attr_accessor, field.name)
      add_health_validation(field) and next if field.health_field?
      col_type = Asset::AssetConstants::EXCLUDED_FIELD_TYPES_FOR_VALIDATIONS.include?(field.field_type) ? :text : field.col_type.to_sym
      col_type = :bigint if field.lookup_field?
      validation_hash = Marshal.load(Marshal.dump(Asset::AssetConstants::COLTYPE_VS_DATATYPE[col_type]))
      validation_hash[:required] = (@action == 'create' && field.required && !RequestStore.read(:channel_api))
      allow_nil_for_services(validation_hash) if @ci_type.is_services? && @current_account.features_included?(:service_awareness)
      singleton_class.public_send(:validates, field.name.to_sym, validation_hash)
      validation_for_nested_field(field, validation_hash[:required]) if field.nested_field?
    end
    singleton_class.public_send(:validate, :validate_type_field_dropdowns, {if: -> { validation_params[:level_field_attributes] }})
  end

  	def get_subfield_choices(field_value, choices)
		# check if the key is not nil and choices is available from prev iteration and if it's part of the choices hash, if not then set it as :not_found,
		# if the choices is an array it'll have no more choices so defaulting it to :not_found
		return choices[field_value] if field_value.present? && choices != :not_found && !choices.is_a?(Array) && choices.key?(field_value)
		:not_found
	end

	def validation_for_nested_field(field, required = false)
		# base cond to check if type_fields are present in payload
		return unless validation_params[:level_field_attributes]
		field_value = validation_params[:level_field_attributes][field.name]
		# field.nested_choices_hash - {"category": { "subcategory 1" => ["item 1", "item 2"] } }
		choices = (field_value.present? && field.nested_choices_hash.key?(field_value)) ? field.nested_choices_hash[field_value] : :not_found
		field.nested_fields.each do |sub_field|
			singleton_class.send(:attr_accessor, sub_field.name)
			validation_hash = Marshal.load(Marshal.dump(Asset::AssetConstants::COLTYPE_VS_DATATYPE[:dropdown]))
			sub_field_value = validation_params[:level_field_attributes][sub_field.name]
			# If the choices are :not_found then we are updaing the required value
			validation_hash[:required] = (choices == :not_found) ? required : (required && !choices.empty?)
			allow_nil_for_services(validation_hash) if @ci_type.is_services? && @current_account.features_included?(:service_awareness)
			singleton_class.public_send(:validates, sub_field.name.to_sym, validation_hash)
			# Below updation is for the next iteration
			# if there are no choices in the subsequent nested fields, marking the required value as false
			required = false if !validation_hash[:required]
			choices = get_subfield_choices(sub_field_value, choices)
		end
	end

	def validate_required_default_fields
			required_default_fields.each do |field|
				field_value = validation_params[field.column_name]
				existing_value = @item[field.column_name] if @action == "update"
				next if existing_value.present? && !(field.column_name.eql?(:user_id) ? (validation_params.key?(:user_id) || validation_params.key?(:user_email)) : validation_params.key?(field.column_name))
				if field_value.blank?
				  if field.column_name == :user_id && validation_params.key?(:user_email) && validation_params[:user_email].blank?
				  	errors.add(:user_email, :missing_field)
				  else
				    errors.add(field.column_name.to_sym, :missing_field)
				  end
				end
			end
		end

		def check_for_empty_mandatory_fields
	    root_ci_type = @ci_type.root
			@ci_type_fields.each do |field|
				field_value = validation_params[:level_field_attributes][field.name] if validation_params[:level_field_attributes]
	      existing_value = @level_field_values[field.name] if @action == "update" && @item.roots_ref_id == root_ci_type.ref_id # Existing value should be fetched only if update is within the same root.
				check_for_empty_nested_mandatory_field(field) if field.nested_field?
				next if existing_value.present? && field.required && (validation_params[:level_field_attributes].nil? || !validation_params[:level_field_attributes].key?(field.name))
				errors.add(field.name.to_sym, :missing_field) if field.required && field_value.blank?
			end
		end

		def check_for_empty_nested_mandatory_field(field)
			field.nested_fields.each do |sub_field|
				field_value = validation_params[:level_field_attributes][sub_field.name] if validation_params[:level_field_attributes]
				existing_value = @level_field_values[sub_field.name] if @action == "update"
				next if existing_value.present? && field.required && (validation_params[:level_field_attributes].nil? || !validation_params[:level_field_attributes].key?(sub_field.name))
				errors.add(sub_field.name.to_sym, :missing_field) if field.required && field_value.blank?
			end
		end

		def validate_type_field_dropdowns
			@ci_type_fields.where("col_type = 'dropdown' and field_type != 'default_os'").each do |field|
        value = validation_params[:level_field_attributes][field.name.downcase.to_sym]
        if Account.current.itam_asset_custom_lookup? && field.lookup_field? && value.present?
					valid = field.bo_lookup? ? validate_bo_lookup_record_id(field, value) : validate_lookup_field_value(field, value)
          errors.add(field.name.to_sym,  message: :invalid_value) unless valid
        elsif value.present?
          value = sanitize_and_assign_custom_dropdown(field, value) # This is only for custom dropdowns
          if (field.field_options.class.eql?(Hash) || field.field_options.class.eql?(HashWithIndifferentAccess)) && (field.field_options.key?('static_choices') || field.field_options.key?(:static_choices)) && (field.field_options['static_choices'].eql?(true) || field.field_options[:static_choices].eql?(true))
            errors.add(field.name.to_sym,  message: :"Value not present in dropdown") unless valid_choice_value?(field)
          elsif validation_params[:level_field_attributes] && RequestStore.read(:channel_api) && field.field_options.to_s.exclude?('static_choices') && Account.current.itam_dynamic_dropdown?
            next # If the dropdown choice is updated via channel API, existing validation of choices will not apply and dybamic dropdown logic will be applicable in the ci_level_fields.rb
          elsif field.picklist_values.map(&:value).exclude?(value)
            errors.add(field.name.to_sym,  message: :"Value not present in dropdown")
          end
        end
				validate_nested_field_dropdowns(field) if field.nested_field?
			end
		end

  def sanitize_and_assign_custom_dropdown(field, value)
    validation_params[:level_field_attributes][field.name.downcase.to_sym] = value = CGI.escapeHTML(value) if field.field_type.eql?('custom_dropdown') && value.is_a?(String)
    value
  end

		def validate_bo_lookup_record_id(field, value)
			fetch_co_choices(field.field_options, nil, nil, nil, nil).map { |hash| hash[:id] }.include?(value.to_i) rescue true
		end

		def validate_nested_field_dropdowns(field)
			if errors[field.name].blank?
				nested_dropdowns = field.nested_choices_hash
				nested_fields_hash = field.nested_fields.each_with_object({}){ |field, hsh| hsh[field.level] = field.name }
				nested_fields_hash[1] = field.name
				nested_fields_values = (1..3).each_with_object({}) do |i, hsh|
					hsh[i] = validation_params[:level_field_attributes][nested_fields_hash[i]] || (@level_field_values && @level_field_values[nested_fields_hash[i]])
				end
				if nested_fields_values[2].present?
					errors.add(nested_fields_hash[2], :nested_field_required) && return if nested_fields_values[1].blank?
					errors.add(nested_fields_hash[2], message: :"Value not present in dropdown") unless nested_dropdowns[nested_fields_values[1]].keys.include?(nested_fields_values[2])
				end

				if nested_fields_values[3].present? && errors[nested_fields_hash[2]].blank?
					errors.add(nested_fields_hash[3], :nested_field_required) && return if nested_fields_values[2].blank?
					errors.add(nested_fields_hash[3], message: :"Value not present in dropdown") unless nested_dropdowns[nested_fields_values[1]][nested_fields_values[2]].include?(nested_fields_values[3])
				end
			end
		end

	  def validate_user_identifiers
	    return unless validation_params.key?(:user_id) && validation_params.key?(:user_email)
	    errors.add(:user_email, :too_many_contact_identifiers, code: :too_many_contact_identifiers)
		end

  def validate_ws_id
    errors.add(:workspace_id, 'The workspace of an Asset cannot be changed through the Update action. Use the Move action instead.') unless item.workspace_id == workspace_id
	end
	def validate_source_asset_ids
		return unless validation_params.key?(:mkp_app_ids)
		validation_params[:mkp_app_ids].each do |id, val|
			next if val.blank? # allowing nullification/emptying the value from D42
			errors.add(id.to_sym, 'Value is too long' ) if val.length > ApiConstants::MAX_LENGTH_STRING
		end
	end

	def validate_created_at
		return unless validation_params.key?(:created_at)
		errors.add(:created_at, :invalid_date_format) unless validation_params[:created_at].is_a?(String) && DateTime.parse(validation_params[:created_at]) rescue false
		errors.add(:created_at, :gt_now) if validation_params[:created_at].to_datetime > Time.zone.now
	rescue Date::Error
		errors.add(:created_at, :invalid_date_format)
	end

	# Return true if constant dropdown validation fails
	def valid_choice_value?(field)
		valid = false
		if validation_params[:level_field_attributes][field.name.downcase.to_sym].present?
			valid = drop_down_choices(field.field_type).include?(validation_params[:level_field_attributes][field.name.downcase.to_sym]) if Cmdb::StaticDropDownField::STATIC_DROPDOWN_FIELDS.include? field.field_type
			if RequestStore.read(:channel_api) && Cmdb::StaticDropDownField::VALIDATION_BYPASSED_STATIC_DROPDOWN_FIELDS.include?(field.field_type) && !valid
				valid = true
				validation_params[:level_field_attributes].delete(field.name.downcase.to_sym)
			end
		end
		valid
	end

	def drop_down_choices(field_name)
		Cmdb::StaticDropDownField.const_get(field_name.upcase)
	end

	def attributes_to_be_stripped
		Asset::AssetConstants::ATTRIBUTES_TO_BE_STRIPPED
	end

  private

  def allow_nil_for_services(validation_hash)
    if validation_hash.key?(:data_type)
      validation_hash[:data_type][:allow_nil] = true
    elsif validation_hash.key?(:custom_numericality)
      validation_hash[:custom_numericality][:allow_nil] = true
    end
  end

  def add_health_validation(field)
    validation_hash = { custom_inclusion: { in: Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS_BY_KEY.values.map(&:titleize) } }
    singleton_class.public_send(:validates, field.name.to_sym, validation_hash)
  end
end
