# frozen_string_literal: false

# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
class DocumentTemplateForm::Field
  extend Inherits::Field

  inherits_field field_choice_class: 'DocumentTemplateForm::FieldChoice',
                form_id: 'template_form_id'

  before_save :set_choice_internal_names

  def lookup_field?
    type_as_token == 'big_number' && field_options[:data_source].present?
  end

  def api_name
    field_options[:api_name]
  end

  private

  def set_choice_internal_names
    return if choices.blank?

    field_type_name = DocumentTemplateForm::TYPE_TO_NAME[type]
    return unless %i[dropdown multi_select_dropdown].include?(field_type_name)

    existing_internal_names = choices.filter_map(&:internal_name)
    choices.each do |choice|
      next if choice.internal_name.present?

      choice.internal_name = DocumentGenerator::FormHelper.generate_unique_choice_internal_name(
        api_name,
        choice.value,
        existing_internal_names
      )
      existing_internal_names << choice.internal_name
    end
  end
end
# rubocop:enable Style/ClassAndModuleChildren, Cop/CopDisableFinder
