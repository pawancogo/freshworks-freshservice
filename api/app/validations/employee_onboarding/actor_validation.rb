# frozen_string_literal: true
class EmployeeOnboarding::ActorValidation < ApiValidation
  include FormService::EmpOnboardingConstants
  include Admin::PlaceholderSyntaxHelper
  attr_reader :action, :name, :new_actor_id, :actor_id, :visible_initiator_fields, :email, :items_visible

  validates :name, data_type: {rules: String}, required: { allow_nil: false, message: :missing_field}, custom_length: { maximum: ApiConstants::TAG_MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short },
    if: -> { %w[create update].include?(action) }
  validates :new_actor_id, data_type: {rules: Integer }, presence: true, if: -> { ['create'].include?(action) }
  validates :actor_id, custom_inclusion: { in: proc { Account.current.onboarding_actors_from_cache.collect { |f| f[:id] } }, message: :invalid_actor }, presence: true, if: -> { %w[update destroy].include?(action) }
  validates :items_visible, data_type: { rules: 'Boolean', ignore_string: :allow_string_param , required: false}, if: -> { %w[create update].include?(action) }
  validate :validate_actor_inclusion, if: -> { ['create'].include?(action) }
  validate :form_validation, if: -> { %w[destroy update].include?(action) }
  validate :field_labels_with_same_name, if: -> { %w[create update].include?(action) }
  validate :validate_initiator_delete, if: -> { ['destroy'].include?(action) }
  validate :validate_visible_fields, if: -> { %w[create update].include?(action) }
  validate :check_existing_onboarding_request , if: -> { %w[create destroy].include?(action) }
  validate :validate_email_template, if: -> { %w[create update].include?(action) }
  def initialize(request_params)
    super(request_params)
  end

  def validate_actor_inclusion
    return if errors[:name].any? || errors[:new_actor_id].any?
    errors.add(:limit_exceeded, I18n.t('activerecord.errors.messages.limit_exceeded')) if new_actor_id.to_i > MAXIMUM_ACTORS_LIMIT
    errors.add(:new_actor_id, I18n.t('activerecord.errors.messages.limit_exceeded_active_users')) if errors[:limit_exceeded].blank? and new_actor_id.present? and actors_cache.count >= ACTIVE_ACTORS_LIMIT
  end

  def form_validation
    errors.add(:form_not_present, I18n.t('activerecord.errors.messages.form_not_present') ) if name_and_actor_id_error_check? and eob_form.actor_form(actor_id).blank?
  end

  def field_labels_with_same_name
    return if new_actor_id.eql?(INITIATOR)
    errors.add(:duplicate_field_label, I18n.t('activerecord.errors.messages.duplicate_field')) if name_and_actor_id_error_check? and new_actor_id_and_form_present_error_check? and initiator_fields_label_check?
  end

  def validate_initiator_delete
    return if errors[:actor_id].any? or errors[:form_not_present].any?
    errors.add(:actor_id, I18n.t('activerecord.errors.messages.exclusion')) if actor_id.eql?(INITIATOR)
  end

  def validate_visible_fields
    return if initiator? or visible_initiator_fields.blank? # handled for both nil and array blank case
    errors.add(:visible_initiator_fields, I18n.t('activerecord.errors.messages.visible_fields_not_present')) if eob_form.validate_visible_fields(visible_initiator_fields)
  end

  def check_existing_onboarding_request
    errors.add(:progressing_request, I18n.t('activerecord.errors.messages.existing_request_present')) if onboarding_request.all_waiting.any?
	end

  def validate_email_template
    return if initiator? or !name_and_actor_id_error_check? or !new_actor_id_and_form_present_error_check?
    errors.add(:email_template, I18n.t('activerecord.errors.messages.email_empty')) if email[:subject].blank?
    errors.add(:email_template, I18n.t('activerecord.errors.messages.email_contains_spam')) if errors[:email_template].empty? and spam_check?
    errors.add(:email_template, I18n.t('js_translations.employee_offboarding.errors.placeholder_error')) if invalid_email_template?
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
    Email::AntiSpam.template_contains_spam?(email[:subject], email[:message], email[:actor_id])
  end

  def initiator?
    [new_actor_id, actor_id].map(&:to_i).include?(INITIATOR)
  end

  def current_account
    @account ||= Account.current
  end

  def eob_form
    current_account.employee_onboarding_form
  end

  def actors_cache
    @actor_cache ||= current_account.onboarding_actors_from_cache
  end

  def initiator_fields_label_check?
    eob_form.actor_form.active_fields.any? { |field| field.label == name and (field.name != "actor_#{actor_id || new_actor_id}" ) } || eob_form.actor_form.label == name
  end

  def onboarding_request
    current_account.employee_onboardings
  end
end
