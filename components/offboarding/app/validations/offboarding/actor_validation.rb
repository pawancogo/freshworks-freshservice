# frozen_string_literal: true
module Offboarding
  class ActorValidation < ApiValidation
    include Constants
    include Admin::PlaceholderSyntaxHelper
    attr_reader :action, :name, :new_actor_id, :actor_id, :visible_initiator_fields, :email, :form

    validates :name, data_type: {rules: String}, required: { allow_nil: false, message: :missing_field}, custom_length: { maximum: ApiConstants::TAG_MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short }, presence: true,
      if: -> { %w[create update].include?(action) }
    validates :new_actor_id, data_type: {rules: Integer }, presence: true, if: -> { ['create'].include?(action) }
    validates :actor_id, custom_inclusion: { in: proc { |x| x.actor_ids_from_cache }, message: :invalid_actor }, presence: true, if: -> { %w[update destroy].include?(action) }
    validate :validate_actor_inclusion, if: -> { ['create'].include?(action) }
    validate :form_validation, if: -> { %w[destroy update].include?(action) }
    validate :field_labels_with_same_name, if: -> { %w[create update].include?(action) }
    validate :validate_initiator_delete, if: -> { ['destroy'].include?(action) }
    validate :validate_visible_fields, if: -> { %w[create update].include?(action) }
    validate :check_existing_offboarding_request , if: -> { %w[create destroy].include?(action) }
    validate :validate_email_template, if: -> { %w[create update].include?(action) }
    def initialize(request_params, default_params)
      @cparams = default_params
      super(request_params)
    end

    def validate_actor_inclusion
      return if errors[:name].any? || errors[:new_actor_id].any?
      errors.add(:limit_exceeded, I18n.t('activerecord.errors.messages.limit_exceeded')) if new_actor_id.to_i > MAXIMUM_ACTORS_LIMIT
      errors.add(:new_actor_id, I18n.t('activerecord.errors.messages.limit_exceeded_active_users')) if errors[:limit_exceeded].blank? and new_actor_id.present? and actors_cache.count >= ACTIVE_ACTORS_LIMIT
    end

    def form_validation
      errors.add(:form_not_present, I18n.t('activerecord.errors.messages.form_not_present') ) if name_and_actor_id_error_check? and form.actor_form(actor_id).blank?
    end

    def field_labels_with_same_name
      return if new_actor_id.eql?(INITIATOR)
      initiator_name = actors_cache.find { |f| f[:id].eql?(INITIATOR) }[:name]
      fields = @cparams['fields'].is_a?(String) ? JSON.parse(@cparams['fields']) : @cparams['fields']
      errors.add(:duplicate_field_label, I18n.t('activerecord.errors.messages.duplicate_field')) if name_and_actor_id_error_check? and
      new_actor_id_and_form_present_error_check? and initiator_fields_label_check(fields, initiator_name)
    end

    def validate_initiator_delete
      return if errors[:actor_id].any? or errors[:form_not_present].any?
      errors.add(:actor_id, I18n.t('activerecord.errors.messages.exclusion')) if actor_id.eql?(INITIATOR)
    end

    def validate_visible_fields
      return if initiator? or visible_initiator_fields.blank? # handled for both nil and array blank case
      errors.add(:visible_initiator_fields, I18n.t('activerecord.errors.messages.visible_fields_not_present')) if initiator_form.validate_visible_fields(visible_initiator_fields)
    end

    def check_existing_offboarding_request
      errors.add(:progressing_request, I18n.t('activerecord.errors.messages.eof_existing_request_present')) if offboarding_requests.all_waiting.any?
    end

    def validate_email_template
      return if initiator? or !name_and_actor_id_error_check? or !new_actor_id_and_form_present_error_check? or email.blank?
      errors.add(:email_template, I18n.t('activerecord.errors.messages.email_empty')) if email[:subject].blank?
      errors.add(:email_template, I18n.t('activerecord.errors.messages.email_contains_spam')) if errors[:email_template].empty? and spam_check?
      errors.add(:email_template, I18n.t('js_translations.employee_offboarding.errors.placeholder_error')) if invalid_email_template?
    end

    def actor_ids_from_cache
      actors_cache.collect { |f| f[:id] }
    end

    private

    def name_and_actor_id_error_check?
      errors[:name].blank? and errors[:actor_id].blank?
    end

    def invalid_email_template?
      error_in_body = check_for_placeholder_syntax(email[:message])
      error_in_subject = check_for_placeholder_syntax(email[:subject])
      error_in_body.present? || error_in_subject.present?
    end

    def new_actor_id_and_form_present_error_check?
      errors[:new_actor_id].blank? and errors[:form_not_present].blank?
    end

    def spam_check?
      Email::AntiSpam.template_contains_spam?(email[:subject], email[:message], email[:actor_id]) if email[:subject].present? || email[:message].present?
    end

    def initiator?
      [new_actor_id, actor_id].map(&:to_i).include?(INITIATOR)
    end

    def current_account
      @account ||= Account.current
    end

    def actors_cache
      @actor_cache ||= current_account.offboarding_actors_from_cache(form)
    end

    def initiator_fields_label_check(fields, initiator_name)
      return false unless fields

      fields.each do |field|
        return true if field_valid?(field, initiator_name)
        return true if section_or_dependent_field?(field) && initiator_fields_label_check(field['fields'], initiator_name)
      end

      false
    end

    def field_valid?(field, initiator_name)
      return false if field.with_indifferent_access[:name] == "actor_#{actor_id}" || field.with_indifferent_access[:deleted] == true
      label_matches?(field, initiator_name) || custom_static_rich_text?(field, initiator_name)
    end

    def label_matches?(field, initiator_name)
      field.with_indifferent_access[:label] == initiator_name
    end

    def custom_static_rich_text?(field, initiator_name)
      field.with_indifferent_access[:type] == ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text] && field.with_indifferent_access[:field_options][:content_name] == initiator_name
    end

    def section_or_dependent_field?(field)
      field.dig('field_options', 'isSection')&.to_bool || field.dig('field_options', 'dependent')&.to_bool
    end

    def offboarding_requests
      current_account.offboarding_requests
    end

    def initiator_form
      current_account.employee_offboarding_form
    end
  end
end
