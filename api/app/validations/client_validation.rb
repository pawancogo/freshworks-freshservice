# frozen_string_literal: true
# Need to Change this Validation style and have a common Validation class for Workspace and Client
class ClientValidation < ApiValidation
  attr_accessor :name, :description, :state, :display_id, :preferences, :metadata, :email_domains, :support_portal_id, :custom_fields
  DOMAIN_REGEX = /^(?!-)[a-zA-Z0-9-]+(\.[a-zA-Z0-9-]{2,})*(\.[a-zA-Z]{2,6})$/
  MAX_STR_LENGTH = 255

  validate :check_workspace_limit
  validates :name, required: true, if: -> { @action == 'create' }
  validates :name, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 2, message: :too_long_too_short }
  validates :description, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: 2000, message: :too_long }
  validates :state, custom_inclusion: { in: Client::allowed_states, message: 'Invalid value for state.'}
  validates :state, custom_inclusion: { in: [Workspace::WORKSPACE_STATE[:active], Workspace::WORKSPACE_STATE[:inactive]], message: 'Invalid value for state.' }, if: -> { @action == 'create' }
  validates :email_domains, data_type: { rules: Array, allow_nil: true }, array: { custom_format: { with: DOMAIN_REGEX, accepted: :'valid email domain' }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING } }
  validates :support_portal_id, data_type: { rules: Integer, allow_nil: true }
  validates :metadata, data_type: { rules: Hash, allow_nil: true }
  validate :check_metadata
  validate :check_support_portal_id
  validate :check_email_domains

  # validate if the custom fields are valid Hash and meet the specification
  validates :custom_fields, data_type: { rules: Hash }
  validates :custom_fields, custom_field: { custom_fields: {
    validatable_custom_fields: proc { Account.current.workspace_form_from_cache.custom_non_dropdown_fields },
    required_attribute: :required,
    ignore_string: :allow_string_param
  } }

  # @param request_params [Hash|ActionController::Parameters] The request parameters
  # @param action [String] The action to be performed
  # @param item [Client] Client object
  # @param allow_string_param [Boolean] Whether to allow string parameters
  # @param from_import [Boolean] Whether the validation is from client import
  def initialize(request_params, action, item = nil, allow_string_param = false, from_import = false)
    # skipping metadata here and validating it seperately
    self.skip_hash_params_for_parameters = ['metadata', :metadata]
    @action = action
    @item = item
    @from_import = from_import
    # custom_fields is a hash of custom fields, so we need to convert it to the format that is expected by the custom_field validator
    # This is required not only here but also in the subsequent logic. Since this is specific to form, we are keeping it here.
    if request_params[:custom_fields].present?
      request_params[:custom_fields] = params_hash(request_params)[:custom_fields].each_with_object({}) do |(name, value), custom_fields|
        custom_fields["cf_#{name}"] = value
      end
    end
    check_and_fill_custom_fields(request_params)
    super(request_params, item, allow_string_param)
  end

  private

  attr_reader :item, :from_import

  # Converts the given parameter to a hash with indifferent access if possible.
  #
  # @param param [Object] The parameter to be converted.
  # @return [Hash, Object] The parameter converted to a hash with indifferent access if it is valid.
  def params_hash(param)
    return param.to_h.with_indifferent_access if param.respond_to?(:to_h)
    param
  end

  def check_and_fill_custom_fields(request_params)
    # If the incoming data has custom field values, then we need to set their respective flags as true to validate them
    check_params_set(request_params[:custom_fields]) if ParamsHelper.hash_like?(request_params[:custom_fields])
    # If the existing data has custom field values, then we need to merge them with the incoming values
    fill_custom_fields(request_params, item.custom_field) if item && item.custom_field.present?

  end

  def check_workspace_limit
    errors.add(:workspace, I18n.t('js_translations.workspace.validation.max_limit')) if @action.eql?('create') && EntityCreationRaceConditionHandler.creation_allowed?(Client::LIMIT, Account.current.clients.visible.count, :workspace_addition_in_process_count)
  end

  def check_metadata
    if @action == 'create'
      errors.add('metadata.primary_contact', :missing_primary_contact_details, code: :missing_primary_contact_details) if metadata.nil? || metadata[:primary_contact].blank?
      errors.add('metadata.location_id', :invalid_field, code: :invalid_field) if metadata&.key?(:location_id)
      validate_location(metadata&.dig(:location))
    elsif @action == 'update'
      errors.add('metadata.location', :location_update_is_not_allowed, code: :location_update_is_not_allowed) if metadata&.key?(:location)
    end
    validate_contact_details(metadata&.dig(:primary_contact))
  end

  def validate_location(location)
    return if location.blank?
    location_filter = Cmdb::LocationFilterValidation.new(location)
    location_filter.send(:action, @action)
    return if location_filter.valid?
    location_filter.errors.each do |error|
      errors.add("metadata.location.#{error.attribute}", error.message)
    end
  end

  def validate_contact_details(contact)
    return if contact.blank?
    validate_first_name(contact)
    validate_email(contact)
    validate_phone(contact)
  end

  def validate_first_name(contact)
    %i[first_name last_name].each do |field|
      next unless @action == 'create' || contact.key?(field)
      if contact[field].blank? || !contact[field].is_a?(String) || contact[field].strip.empty?
        errors.add("metadata.primary_contact.#{field}", "contact_#{field}_mandatory".to_sym, code: :"contact_#{field}_mandatory".to_sym)
      elsif contact[field].to_s.length > MAX_STR_LENGTH
        errors.add("metadata.primary_contact.#{field}", message: :too_long_too_short, current_count: contact[field].to_s.length, element_type: 'characters', min_count: 1, max_count: MAX_STR_LENGTH, code: :too_long_too_short)
      end
    end
  end

  def validate_email(contact)
    return unless @action == 'create' || contact.key?(:email)
    if contact[:email].blank? || !contact[:email].is_a?(String)
      errors.add('metadata.primary_contact.email', :contact_email_mandatory, code: :contact_email_mandatory)
    elsif contact[:email].to_s.length > MAX_STR_LENGTH
      errors.add('metadata.primary_contact.email', message: :too_long_too_short, current_count: contact[:email].to_s.length, element_type: 'characters', min_count: 1, max_count: MAX_STR_LENGTH, code: :too_long_too_short)
    elsif !contact[:email].to_s.match(AccountConstants::EMAIL_VALIDATOR)
      errors.add('metadata.primary_contact.email', :contact_email_mandatory, code: :contact_email_mandatory)
    end
  end

  def validate_phone(contact)
    return unless contact[:phone].present? && contact[:phone].to_s.length > MAX_STR_LENGTH
    errors.add('metadata.primary_contact.phone', message: :too_long_too_short, current_count: contact[:phone].to_s.length, element_type: 'characters', min_count: 1, max_count: MAX_STR_LENGTH, code: :too_long_too_short)
  end

  def check_support_portal_id
    return if support_portal_id.blank? || Portal.exists?(id: support_portal_id)
    errors.add('metadata.support_portal_id', "Invalid support_portal_id: #{support_portal_id}")
  end

  # In case of client import, we are not checking for duplicate domains in the request and database because this validation is already done efficiently in the client import worker
  def check_email_domains
    return if !email_domains.is_a?(Array) || email_domains.empty?
    unless from_import
      check_duplicate_domains_request
      check_duplicate_domains_db
    end
    check_play_god_admin_email_domains if errors['metadata.email_domains'].blank?
  end

  def check_duplicate_domains_request
    duplicates = email_domains.map(&:downcase).group_by(&:itself).select { |_, domains| domains.size > 1 }.keys
    errors.add('metadata.email_domains', "Duplicate email domain(s) in input: #{duplicates.join(', ')}. Please provide unique values.") if duplicates.any?
  end

  def check_duplicate_domains_db
    domains_scope = Account.current.helpdesk_permissible_domains.where(domain: email_domains)
    domains_scope = domains_scope.where.not(workspace_id: display_id) unless @action == 'create'
    domains = domains_scope.pluck(:domain)
    errors.add('metadata.email_domains', I18n.t('js_translations.workspace.validation.email_domain_non_unique', domains: domains.join(', '), count: domains.count), code: :duplicate_value) if domains.present?
  end

  # For MSP client, the email domains should include at least one of the play god admin email domains
  # For non-MSP clients, the email domains should not include any of the play god admin email domains
  # Error is added when the above conditions are not met
  def check_play_god_admin_email_domains
    play_god_admin_email_domains = BaseRedis.smembers(Redis::RedisKeys.key(:admin_email_domains, Account.current.id)) || []
    downcased_email_domains = email_domains.map(&:downcase)
    matched_domains = play_god_admin_email_domains & downcased_email_domains
    has_matched_domains = matched_domains.any?

    # For create action, always treat as non-MSP client
    if @action == 'create'
      errors.add('metadata.email_domains', I18n.t('js_translations.workspace.validation.email_domain_agent_domain_mismatch.non_msp_client', domains: matched_domains.join(', ')), code: :invalid_value) if has_matched_domains
      return
    end

    # For update action, check based on the client type
    if @item.msp_client?
      errors.add('metadata.email_domains', I18n.t('js_translations.workspace.validation.email_domain_agent_domain_mismatch.msp_client'), code: :invalid_value) unless has_matched_domains
    else
      errors.add('metadata.email_domains', I18n.t('js_translations.workspace.validation.email_domain_agent_domain_mismatch.non_msp_client', domains: matched_domains.join(', ')), code: :invalid_value) if has_matched_domains
    end
  end
end
