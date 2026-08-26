# frozen_string_literal: true
# Formserv field ID cleanup on SR Clone
class Catalog::CleanupClonedItemParams
  def initialize(field:, parent_field:, nested_level_field:)
    @field = field
    @parent_field = parent_field
    @old_id = field['id']
    @new_id = unique_id
    @nested_level_field = nested_level_field
  end

  def perform
    dropdown_field?(parent_field) ? section_field_cleanup : extract_field_id
    field['field_options'].extract!('im_api_name')
    nested_choice_cleanup if nested_field?(field)
    sanitize_derived_lookup if derived_lookup_field?
    # clean drop down and ms drop down choices id only
    # skip dependent fields since field choices id are not uuid (eg: "choice.id": "subcategory 1_1")
    clean_field_choices if ms_dropdown_field?(field) || (dropdown_field?(field) && !(nested_field?(field) || nested_field?(parent_field)))
    field.merge!({'parent_id' => nil, 'action' => 'create'})
    [field, parent_field]
  end

  private

  attr_accessor :field, :parent_field, :old_id, :new_id, :nested_level_field

  def dropdown_field?(field)
    field&.dig('type') == Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown]
  end

  def extract_field_id
    field.extract!('id') unless nested_level_field && field['derived']
  end

  def ms_dropdown_field?(field)
    field&.dig('type') == Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_select_dropdown]
  end

  def nested_field?(field)
    field&.dig('field_options', 'dependent')
  end

  def derived_lookup_field?
    field.dig('derived') && [Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint], Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup]].include?(field.dig('type'))
  end

  def sanitize_derived_lookup
    field['reference']['field_options']['conditions'] = field['reference']['field_options']['conditions'].to_json if non_string_conditions_present?
  end

  def non_string_conditions_present?
    conditions = field.dig('reference', 'field_options', 'conditions')
    return true if conditions == []
    conditions.present? && !conditions.is_a?(String)
  end

  def clean_field_choices
    field['choices'].each do |choice|
      choice.extract!('field_id', 'internal_name')
      choice.extract!('id') unless field['derived']
    end
  end

  def nested_choice_cleanup
    field['choices'].each do |choice|
      choice.extract!('field_id', 'internal_name')
    end
  end

  # Section fields
  def section_field_cleanup
    field['id'] = new_id

    section_info = JSON.parse(parent_field['field_options']['section_info'])
    section_info.each { |sec| sec['sectionFields'] << new_id if sec['sectionFields'].delete(old_id) }
    parent_field['field_options']['section_info'] = section_info.to_json
    change_choice_dependent_ids
  end

  def change_choice_dependent_ids
    parent_field['choices'].each do |choice|
      choice.extract!('id', 'field_id', 'internal_name')
      choice['dependent_ids']['field'] << new_id if choice.dig('dependent_ids', 'field')&.delete(old_id)
    end
  end

  def unique_id
    SecureRandom.uuid
  end
end
