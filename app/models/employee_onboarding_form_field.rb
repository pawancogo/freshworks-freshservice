# frozen_string_literal: true
class EmployeeOnboardingFormField < ServiceFormField
  include ::Formserv::FormField
  include ::Formserv::CentralService
  validate :field_uniqueness, unless: -> { deleted }

  inherits_field field_choice_class: 'EmployeeOnboardingFormFieldChoice', form_id: 'employee_onboarding_form_id'

  include ::Formserv::FormFieldOverridableMethods
  central_publishable central_target: :employee_onboarding_field, blueprint: EmployeeOnboarding::EmployeeOnboardingFormFieldBlueprint, formserv: true
  before_save :trim_label, if: Proc.new { label.length > 255 || content_field? && field_options['content_name'].length > 255 }
  before_save :trim_content_details, if: -> { content_field? }
  before_save :validate_static_rich_text_field, if: Proc.new { content_field? && id.blank? }
  after_save :hard_delete, if: :deleted?
  after_save :update_onboarding_field_data, if: Proc.new { section? }
  before_save :bo_lookup_params, if: Proc.new { !deleted && all_lookup_field? && bo_lookup? }

  def actor_id
    fetch_actor_id(self)
  end

  def fetch_active_fields(active_actor_ids, field_arr)
    active_actor_ids.each do |actor_id|
      next if skip_actor?(actor_id)
      actor_form_data = eob_form.actor_form(actor_id)
      next if actor_form_data.blank?
      add_actor_form_fields(actor_form_data.fields.select { |f| f.deleted == false }, field_arr)
    end
  end

  def skip_actor?(actor_id)
    field_class&.sub('actor_', '').to_i == actor_id || eob_form.actor_form(actor_id).blank?
  end

  def add_actor_form_fields(actor_form_fields, field_arr)
    actor_form_fields.each { |field| extract_field_and_class(field, field_arr) }
  end

  def extract_field_and_class(field, field_arr)
    field_name = (field.name.blank? || field.name.start_with?('actor')) ? 'cf_' + field.label.to_s.parameterize('_') : field.name
    field_arr << { field_name => field.field_class } unless field.deleted
    field.fields.each { |nested_field| extract_field_and_class(nested_field, field_arr) } if field.fields.present?
  end

  def determine_active_actors
    actors_hash = eob_form.form_data[:actors]
    active_actor_ids = actors_hash ? actors_hash.select { |actor| actor[:active] }.map { |actor| actor[:id] } : ACTORS_BY_KEY.keys
    active_actor_ids.compact
  end

  def handle_duplicate_field_error(field_label, field_arr)
    return unless should_handle_duplicate?(field_label, field_arr)
    actor_field_value = field_arr.find { |hash| hash.key?(field_label) }&.fetch(field_label, nil)
    actor_id = actor_field_value&.sub('actor_', '').to_i
    dup_field_actor_name = eob_form.form_data.dig(:actors)&.find { |actor| actor[:id] == actor_id }&.fetch(:name, nil)
    errors.add(:duplicate_field_name, I18n.t('js_translations.employee_onboarding.duplicate_field', field_name: content_field? ? field_label.sub('cf_', '') : label, actor: dup_field_actor_name))
  end

  def should_handle_duplicate?(field_label, field_arr)
    name.blank? && field_arr.any? { |hash| hash.key?(field_label) && hash[field_label].present? }
  end

  def validate_static_rich_text_field
    onboarding_forms = @parent_form.fields
    onboarding_forms.each do |form|
      content_count = form.fields.count { |x| x.content_field? && !x.deleted }
      errors.add(name.to_sym, 'Max Content fields Limit Reached') if content_count > EmployeeOnboardingForm::STATIC_RICH_TEXT_FIELD_LIMIT
    end
  end

  private

  def fetch_actor_id(field)
    if field.name.starts_with?('actor_')
      field.name.gsub('actor_', '').to_i
    else
      fetch_actor_id(field.root_field)
    end
  end

  def field_uniqueness
    return if eob_form&.fields.blank?
    active_actor_ids = determine_active_actors
    field_arr = []
    if content_field?
      field_label = 'cf_' + field_options['content_name'].parameterize('_').gsub('-', '_')
    else
      field_label = 'cf_' + label.parameterize('_').gsub('-', '_')
    end
    fetch_active_fields(active_actor_ids, field_arr)
    handle_duplicate_field_error(field_label, field_arr)
  end
end
