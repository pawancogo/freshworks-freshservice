class ContactValidation < ApiValidation
  DEFAULT_FIELD_VALIDATIONS = {
    job_title:  { data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING } },
    language: { custom_inclusion: { in: ContactConstants::LANGUAGES } },
    time_zone: { custom_inclusion: { in: ContactConstants::TIMEZONES } },
    time_format: { data_type: { rules: String }, custom_inclusion: { in: FsTimeFormat::TIME_FORMATS.values } },
    phone: { data_type: { rules: String },  custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING } },
    mobile: { data_type: { rules: String },  custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING } },
    address: { data_type: { rules: String },  custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING } },
    description: { data_type: { rules: String } },
    external_id: {data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING } }
  }.freeze

  DEFAULT_FIELD_VALIDATIONS_V2 = {
    job_title:  { data_type: { rules: String }, custom_length: { maximum: User::FRESHID_V2_FIELD_MAX_LENGTH } },
    language: { custom_inclusion: { in: ContactConstants::LANGUAGES } },
    time_zone: { custom_inclusion: { in: ContactConstants::TIMEZONES } },
    time_format: { data_type: { rules: String }, custom_inclusion: { in: FsTimeFormat::TIME_FORMATS.values } },
    phone: { data_type: { rules: String },  custom_length: { maximum: User::FRESHID_V2_PHONE_MAX_LENGTH } },
    mobile: { data_type: { rules: String },  custom_length: { maximum: User::FRESHID_V2_PHONE_MAX_LENGTH } },
    address: { data_type: { rules: String },  custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING } },
    description: { data_type: { rules: String } },
    external_id: {data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING } }
  }.freeze

  MANDATORY_FIELD_ARRAY = [:email, :phone, :mobile].freeze
  CHECK_PARAMS_SET_FIELDS = ( MANDATORY_FIELD_ARRAY.map(&:to_s) +
                              %w(time_zone language custom_fields active)
                            ).freeze
  MANDATORY_FIELD_STRING = [:primary_email, :work_phone_number, :mobile_phone_number].join(', ').freeze

  attr_accessor :active, :department_head, :custom_fields, :email, :job_title, :language, :mobile,
                :first_name, :last_name, :secondary_emails, :phone,
                :time_zone, :time_format, :address, :description, :department_ids,
                :reporting_manager_id, :location_id, :id, :external_id, :vip_user, :skip_mandatory_fields_validation, :change_department_head, :department_names,
                :location_name, :tags

  # Default fields validation
  validates :language, custom_absence: { message: :require_feature_for_attribute, code: :inaccessible_field,  message_options: { attribute: 'language', feature: :multi_language } }, unless: :multi_language_enabled?
  validates :time_zone, custom_absence: { message: :require_feature_for_attribute, code: :inaccessible_field, message_options: { attribute: 'time_zone', feature: :multi_timezone } } ,unless: :multi_timezone_enabled?
  validates :change_department_head, custom_absence: { message: :require_feature_for_attribute, code: :inaccessible_field, message_options: { attribute: 'change_department_head', feature: :request_for_change } }, unless: :request_for_change_enabled?
  validates :phone, :mobile, :address, :job_title, :language, :time_zone, :time_format, :description, :secondary_emails, :external_id, default_field:
                              {
                                required_fields: proc { |x| x.required_default_fields },
                                field_validations: proc { |x| x.get_field_validations },
                              }
  with_options if: -> { id ? email : true} do |contact|
    contact.validates :email, { data_type: { rules: String}, custom_format: { with: ApiConstants::EMAIL_VALIDATOR, accepted: :'valid email address' }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }  }
  end
  validates :first_name, required: true, if: -> { id ? first_name : true}              
  validates :first_name, :last_name, data_type: { rules: String}, custom_length: { maximum: User::FRESHID_V2_FIELD_MAX_LENGTH }, if: -> { Account.current.freshid_org_v2_enabled? }
  validates :first_name, :last_name, data_type: { rules: String}, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }, unless: -> { Account.current.freshid_org_v2_enabled? }
  validates :department_head, :change_department_head, data_type: { rules: 'Boolean',  ignore_string: :allow_string_param }
  validates :vip_user, data_type: { rules: 'Boolean', ignore_string: :allow_string_param }
  validates :active, data_type: { rules: 'Boolean',  ignore_string: :allow_string_param }, custom_inclusion: { in: ['true', true], message: :cannot_deactivate }, if: -> { @active_set }

  # In msp first_name, primary_email both are mandatory, below validation is not required - (email, mobile, phone - any one field is mandatory)
  validate_for_account :contact_detail_missing, mode: :itsm, if: :email_mandatory?, on: [:create, :update]

  validates :secondary_emails, data_type: { rules: Array }, array: { custom_format: { with: ApiConstants::EMAIL_VALIDATOR, accepted: :'valid email address' }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING } }
  validates :secondary_emails, custom_length: { maximum: ContactConstants::MAX_OTHER_EMAILS_COUNT, message_options: { element_type: :values } }
  validate :check_contact_for_email_before_adding_secondary_emails, if: -> { secondary_emails }
  validate :check_secondary_emails_for_primary_email, if: -> { secondary_emails }, on: :update
  validates :department_ids,  data_type: { rules: Array, required: false }
  validates :department_names,  data_type: { rules: Array, allow_nil: true}
  validates :reporting_manager_id, data_type: { rules: Integer, allow_nil: true}
  validates :location_id, data_type: {rules: Integer, allow_nil: true}
  validates :location_name, data_type: {rules: String, allow_nil: true}
  validates :tags, data_type: { rules: Array }, allow_nil: true, array: { data_type: { rules: String }, custom_length: { maximum: ApiConstants::TAG_MAX_LENGTH_STRING } }
  validates_for_account :email, presence: true, mode: :msp, unless: :skip_mandatory_fields_validation?

  validates :custom_fields, data_type: { rules: Hash }
  validates :custom_fields, custom_field: { custom_fields: {
    validatable_custom_fields: proc { Account.current.contact_form.all_custom_non_dropdown_fields },
    required_attribute:  proc { |x| x.skip_mandatory_fields_validation ? false : :required_for_agent },
    ignore_string: :allow_string_param
  }
  }

  def initialize(request_params, item, allow_string_param, skip_mandatory_fields_validation)
    super(request_params, item, allow_string_param)
    @current_email = item.email if item
    @skip_mandatory_fields_validation = skip_mandatory_fields_validation
    fill_custom_fields(request_params, item.custom_field) if item && item.custom_field.present?
  end

  def required_default_fields
    return [] if skip_mandatory_fields_validation
    Account.current.contact_form.default_contact_fields.select(&:required_for_agent)
  end

  def get_field_validations
    return DEFAULT_FIELD_VALIDATIONS_V2 if Account.current.freshid_org_v2_enabled?
    DEFAULT_FIELD_VALIDATIONS
  end

  private

    def email_mandatory?
      MANDATORY_FIELD_ARRAY.all? { |x| send(x).blank? && errors[x].blank? }
    end

    def contact_detail_missing
      field = MANDATORY_FIELD_ARRAY.detect { |x| instance_variable_defined?("@#{x}_set") }
      field ? error_options[field] = { code: :invalid_value } : field = :email
      errors.add(field, :fill_a_mandatory_field, field_names: MANDATORY_FIELD_STRING)
    end


    # Should not allow secondary_emails if the contact does not have a primary email
    def check_contact_for_email_before_adding_secondary_emails
      # User triggers a create call with any mandatory field other than email and with secondary_emails
      # Consider a contact with no emails associated and the user tries to trigger an update call with only secondary_emails
      if !(email.present?) && errors[:email].blank?
        errors.add(:email, :conditional_not_blank, child: 'secondary_emails')
      end
    end

    # User triggers an update with current email as an entry in secondary_emails
    def check_secondary_emails_for_primary_email
      if email && secondary_emails.include?(email) && errors[:secondary_emails].blank?
        errors.add(:secondary_emails, :cant_add_primary_resource_to_others, resource: email, attribute: 'secondary_emails', status: 'primary email')
      end
    end

    # multi_language_enabled?, multi_timezone_enabled?, request_for_change_enabled?
    [:multi_language, :multi_timezone].each do |feature_name|
      define_method "#{feature_name}_enabled?"  do
        Account.current.features_included?(feature_name)
      end
    end

  def request_for_change_enabled?
    Account.current.portal_config?(:request_for_change)
  end

  def skip_mandatory_fields_validation?
    !!skip_mandatory_fields_validation
  end

    def attributes_to_be_stripped
      ContactConstants::ATTRIBUTES_TO_BE_STRIPPED
    end
end
