# frozen_string_literal: true
class Catalog::RequestedItem
  module Esv2Methods
    extend ActiveSupport::Concern
  # requested item search service payload json
  def to_esv2_json
    as_json({root: false,
    # tailored_json: true,
    methods: [ :service_request_id, :catalog_item ],
    only: [ :account_id, :created_at, :updated_at ]
    }).merge(es_fields).to_json
  end

  # requested item custom field key and values
  def es_fields
    additional_fields = false
    es_json = if account.catalog_extra_fields? and requested_item_value.requested_item_additional_value
                additional_fields = true
                requested_item_value.as_json(root: false, only: ::Catalog::ItemConstants::ES_FIELDS_TO_FETCH).merge(
                requested_item_value.requested_item_additional_value.as_json(root: false, only: ::Catalog::ItemConstants::CHARACTER_ADDN_FIELDS))
              else
                requested_item_value.as_json(root: false, only: ::Catalog::ItemConstants::ES_FIELDS_TO_FETCH)
              end
    if account.itsm_sr_new_fields? && requested_item_additional_value_ext.present?
      additional_data_json = requested_item_additional_value_ext.as_json(root: false, only: ::Catalog::ItemConstants::ES_FIELDS_TO_FETCH)
      process_richtext_fields(additional_data_json)
      process_formula_fields(additional_data_json)
      es_json.merge!(additional_data_json)
    end
    if account.itsm_sr_new_fields? && field_attachments.present?
      attachments_by_field = field_attachments.group_by(&:parent_type)
      attachments_by_field.each do |parent_type, atts|
        es_json[parent_type] = atts.map(&:content_file_name)
      end
    end
    es_json.merge!(es_custom_fields(additional_fields))
  end

  # New architecture custom field filtering keys and values
  def es_custom_fields(additional_fields = false)
    multi_select_values = multi_select_fields_for_es
    es_custom_json = {custom_multi_select_dropdown_tags: multi_select_values[:ids], custom_multi_select_dropdowns: multi_select_values[:values]}
    preprocess_custom_fields(additional_fields)
    es_custom_json.merge!(custom_dropdown_tags_ri: custom_dropdown_tags, custom_boolean_tags_ri: custom_boolean_tags, ff_single_line_tf: ff_single_line_tf, custom_paragraphs_ri: custom_paragraphs)
  end

  # Returns array of custom dropdown and nested fields select values in the pattern of
  # "123::$::1::$::category_1_1" where 123 is the field id and category_1_1 is the choice id
  def custom_dropdown_tags
    item.fields.each_with_object([]) do |field, res|
      next unless field.dropdown? && !field.deleted?
      value = safe_send(field.name, include_archived: true)
      next if value.blank?
      choice = find_choice(value, field.catalog_picklist_value_from_cache)
      next if choice.blank?
      res << "#{field.id}#{separator}#{choice[:id]}"
      nested_field_values(field, choice, res)
    end
  end

  # nested field choices for custom_dropdown_tags
  def nested_field_values(field, choice, res)
    field.nested_fields.each do |nested_field|
      value = safe_send(nested_field.name, include_archived: true)
      choice = find_choice(value, choice[:nested_options])
      break if choice.blank?
      res << "#{nested_field.id}#{separator}#{choice[:id]}"
    end
  end

  # Returns array of boolean fields column names for which requested item value is set as true
  def preprocess_custom_fields(additional_fields = false)
    @custom_boolean_tags, @ff_single_line_tf, @custom_paragraphs = [], [], []
    ::Catalog::RequestedItemValue.column_names.each do |column_name|
      next if requested_item_value[column_name].blank?
      @custom_boolean_tags << column_name and next if column_name =~ /^boolean_ri/
      @custom_paragraphs << requested_item_value[column_name] and next if column_name =~ /^text_ri/
      @ff_single_line_tf << requested_item_value[column_name] if column_name =~ /^string_ri/
    end
    process_additional_fields if additional_fields
  end

  def custom_boolean_tags
    process_custom_fields if @custom_boolean_tags.blank?
    @custom_boolean_tags
  end

  # Returns array of boolean and string fields from additional item values
  def process_additional_fields
    ::Catalog::RequestedItemAdditionalValue.column_names.each do |column_name|
      next if requested_item_value.requested_item_additional_value[column_name].blank?
      @custom_boolean_tags << column_name and next if column_name =~ /^boolean_ri/
      @ff_single_line_tf << requested_item_value.requested_item_additional_value[column_name] if /^string_ri/.match?(column_name)
    end
  end

  # Returns array of paragraph values of the requested items
  def custom_paragraphs
    process_custom_fields if @custom_paragraphs.blank?
    @custom_paragraphs
  end

  def find_choice(value, possible_choices)
    possible_choices.index_by { |choice| choice[:value] }&.send(:[], value)
  end

  # Returns array of text values of custom dropdowns', text fields', nested fields' values of the requested item
  def ff_single_line_tf
    process_custom_fields if @ff_single_line_tf.blank?
    @ff_single_line_tf
  end

  private

  def process_custom_fields
    preprocess_custom_fields(account.catalog_extra_fields? && requested_item_value.requested_item_additional_value)
  end

  # Sanitizes richtext fields to remove HTML tags for search indexing
  def process_richtext_fields(rich_text_hash)
    ::Catalog::ItemConstants::RICH_TEXT_FIELDS.each do |field_name|
      rich_text_hash[field_name] = sanitize_rich_text_content(rich_text_hash[field_name], field_name)
    end
  end

    # Merges formula field values from the formulas JSON column into ES hash
    def process_formula_fields(es_hash)
      formulas = requested_item_additional_value_ext&.formulas
      return if formulas.blank?

      formulas.each do |column_name, value|
        es_hash[column_name] = value
      end
    end
  end
end
