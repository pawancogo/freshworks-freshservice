# frozen_string_literal: true

module Entity
  class EntityValidation < ApiValidation
    # Required so CustomAbsenceValidator runs when timezone/language are present in the payload
    CHECK_PARAMS_SET_FIELDS = %w[timezone language].freeze
    DOMAIN_REGEX = /^(?!-)[a-zA-Z0-9-]+(\.[a-zA-Z0-9-]{2,})*(\.[a-zA-Z]{2,6})$/

    attr_accessor :name, :description, :status, :workspace_ids,
                  :timezone, :language, :email_domains

    validates :name, required: true, if: -> { @action == 'create' }
    validates :name, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short }, allow_nil: true
    validates :description, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: 2000, message: :too_long }
    validates :status, data_type: { rules: String, allow_nil: true }, custom_inclusion: { in: Constants::API_ALLOWED_ENTITY_STATUSES, message: :not_included_in_list }
    validates :workspace_ids, data_type: { rules: Array, allow_nil: true }, array: { custom_numericality: { only_integer: true, greater_than: 0 } }
    validates :email_domains, data_type: { rules: Array, allow_nil: true }, array: { custom_format: { with: DOMAIN_REGEX, accepted: :'valid email domain' }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING } }
    validates :timezone, custom_absence: { message: :require_feature_for_attribute, code: :inaccessible_field,
                                           message_options: { attribute: 'timezone', feature: :multi_timezone } }, unless: :multi_timezone_enabled?
    validates :timezone, custom_inclusion: { in: ContactConstants::TIMEZONES }, allow_nil: true

    validates :language, custom_absence: { message: :require_feature_for_attribute, code: :inaccessible_field,
                                           message_options: { attribute: 'language', feature: :multi_language } }, unless: :multi_language_enabled?
    validates :language, custom_inclusion: { in: ContactConstants::LANGUAGES }, allow_nil: true

    validate :check_email_domains

    def initialize(request_params, action = nil)
      @action = action
      super(request_params)
    end

    private

    def multi_timezone_enabled?
      Account.current.features_included?(:multi_timezone)
    end

    def multi_language_enabled?
      Account.current.features_included?(:multi_language)
    end

    def check_email_domains
      return if email_domains.blank? || errors['email_domains'].present?
      check_duplicate_domains_request
    end

    def check_duplicate_domains_request
      duplicates = email_domains.map(&:downcase).group_by(&:itself).select { |_, domains| domains.size > 1 }.keys
      errors.add(:email_domains, "Duplicate email domain(s) in input: #{duplicates.join(', ')}. Please provide unique values.") if duplicates.any?
    end
  end
end
