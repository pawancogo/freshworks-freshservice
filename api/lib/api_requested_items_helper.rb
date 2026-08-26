# frozen_string_literal: true
module ApiRequestedItemsHelper
  ALLOWED_STAGE_PARAMS = %w(stage).freeze
  ALLOWED_CANCEL_STAGE_PARAMS = (ALLOWED_STAGE_PARAMS + %w(remarks)).freeze
  ALLOWED_UPDATE_LOANED_ITEM_PARAMS = %w(from_date to_date location_id).freeze
  ALLOWED_CREATE_LOANED_ITEM_PARAMS = ALLOWED_UPDATE_LOANED_ITEM_PARAMS | %w(avail_asset item_type)
  CUSTOM_FIELDS_PARAM = 'custom_fields'
  BR_TOKEN_PARAM = 'br_validation_excludes' # pragma: allowlist secret
  ATTACHMENT_PARAMS = %w(attachments cloud_attachments)
  ATTACHMENT_ERROR_KEYS = %w(attachments custom_field_attachments)

  def invalid_update_loaner_field_stages
    [Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:cancelled], Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:returned]]
  end

  def cancel_stage_request?(stage_value)
    loaned_cancel_stage?(stage_value) || not_loaned_cancel_stage?(stage_value)
  end

  def only_stage?(request_params)
    request_params['stage'] && (request_params.keys - %w(stage remarks)).blank?
  end

  def validate_custom_fields(display_id, params, custom_fields, is_child = false, default_fields = [], index = 0, support_portal = false, default_attachments = [])
    custom_fields ||= {}
    params ||= ActionController::Parameters.new({})
    custom_field_validator = Catalog::RequestItemsFieldValidation.new(params, custom_fields, default_fields, support_portal,
      { journey_validator: @journey_validator, attachments: default_attachments })
    field_param_name[display_id] = custom_field_validator.field_param_name
    # Store custom field attachments for both private and public API
    # Uses is_uploaded_file flag to differentiate between uploaded files (public) and attachment IDs (private)
    merge_custom_field_attachments(custom_field_validator.custom_field_attachments)
    return if custom_field_validator.valid?
    fields_by_api_name = fields_by_key(custom_fields, 'api_name')
    custom_field_validator.errors.each do |error|
      if ATTACHMENT_ERROR_KEYS.include?(error.attribute.to_s)
        handle_attachment_errors(error, is_child, index)
        next
      end
      desanitized_field_name = custom_field_validator.desanitized_names[error.attribute.to_s]
      error_value = error.type
      if is_child
        error_key = "child_items_#{index}_#{desanitized_field_name}"
        errors.add(error_key, error_value, **error.options)

        store_error_for_br(error_key, error_value, fields_by_api_name[desanitized_field_name.to_s])
      else
        errors.add(desanitized_field_name.to_sym, error_value, **error.options)

        store_error_for_br(desanitized_field_name.to_sym, error_value, fields_by_api_name[desanitized_field_name.to_s])
      end
    end
  end

  private

  def loaned_cancel_stage?(stage_value)
    (@item.loaned? && stage_value.to_i == Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:cancelled])
  end

  def not_loaned_cancel_stage?(stage_value)
    (!@item.loaned? && stage_value.to_i == Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:cancelled])
  end

  def handle_attachment_errors(error, is_child, index)
    base_key = error.attribute.to_s
    error_key = is_child ? "child_items_#{index}_#{base_key}" : base_key
    errors.add(error_key, error.type, **error.options)
  end

  # Merges custom field attachment metadata from field validator into parent validator
  # @custom_field_attachments contains both private API (attachment IDs) and public API (uploaded files)
  # differentiated by the is_uploaded_file flag
  def merge_custom_field_attachments(attachments)
    return if attachments.blank?
    @custom_field_attachments ||= {}
    @custom_field_attachments.merge!(attachments)
  end

  # custom_fields_hash: { "param_key" => value } e.g. { "custom_text" => "john" }
  # field_param_name: { item_display_id => { "param_key" => "internal_field_name" } } e.g. { 30 => { "custom_text" => "cf_custom_text_1" } }
  # returns {"internal_field_name" => value} e.g. { "cf_custom_text_1" => "john" }
  def build_attributes_for_field_validation(item, custom_fields_hash)
    return {} if custom_fields_hash.blank?

    field_name_by_param = field_param_name[item.display_id]
    return {} if field_name_by_param.blank?

    attributes = {}
    custom_fields_hash.each do |k, v|
      field_name = field_name_by_param[k]
      attributes[field_name] = v if field_name
    end
    attributes
  end

  def process_custom_validation(item, custom_fields)
    adapter = FormService::Formula::Adapters::CatalogItemAdapter.new(item)
    FormService::Expression::Evaluators::ValidationEvaluator.call(
      adapter: adapter,
      attributes: custom_fields
    )
  end

  # Merges persisted line-item custom fields with +request_attributes+ (request wins on key overlap),
  # then removes section children that do not belong to the merged parent choice
  # (+remove_section_fields_of_unselected_choice!+ on the merged hash).
  # Pass +requested_item+ as +nil+ when there is no persisted line item (e.g. API body-only validation).
  def merge_attributes_from_db(catalog_item, requested_item, request_attributes)
    db_attributes = requested_item ? requested_item.custom_fields_hash(strip_id: false, raw_lookup: true) : {}
    merged_attributes = db_attributes.merge(request_attributes)
    remove_section_fields_of_unselected_choice!(catalog_item, merged_attributes)
    merged_attributes
  end

  # For each section parent in the item's +fs_visible_fields+, drops keys from +merged_attributes+ for children that are
  # not in +section_for(parent_choice)+, using +merged_attributes[parent]+ as +parent_choice+ (missing key
  # behaves like +nil+).
  # Mutates +merged_attributes+ in place.
  def remove_section_fields_of_unselected_choice!(catalog_item, merged_attributes)
    return if merged_attributes.blank?

    catalog_item.fs_visible_fields.select(&:has_section?).each do |section_parent|
      remove_unselected_section_children!(section_parent, merged_attributes)
    end
  end

  def remove_unselected_section_children!(section_parent, merged_attributes)
    key = section_parent.name.to_s
    parent_choice = merged_attributes[key]

    child_field_ids_for_parent_choice = child_field_ids_for_section_choice(section_parent, parent_choice)

    # Only fields in the branch for +parent_choice+ stay in +merged_attributes+; strip every other child
    # under this section (and nested keys) so values from unselected options are not validated.
    section_parent.sec_fields_with_content_fields.each do |child|
      remove_field_and_nested_from_attributes!(merged_attributes, child) unless child_field_ids_for_parent_choice.include?(child.id)
    end
  end

  def child_field_ids_for_section_choice(section_parent, parent_choice)
    return [] if parent_choice.nil?

    section_parent.section_for(parent_choice)&.map(&:id) || []
  end

  def remove_field_and_nested_from_attributes!(attributes, field)
    attributes.delete(field.name)

    field.nested_fields&.each do |nested|
      attributes.delete(nested.name)
    end
  end

  # Adds validation errors for custom fields and records them for Business Rules (BR) so BR can override
  # them via @item_field_name_error. Use is_child_item: true and child_index: when validating child items
  # so error keys follow the "child_items_<index>_<api_name>" convention expected by the API.
  def add_custom_validation_errors(error_fields, item, is_child_item: false, child_index: nil, support_portal: false)
    error_fields.each do |field|
      error_options = { message: field.field_options['validation_error_message'] }
      if Current.private_api? || support_portal
        meta = { type: :inline }
        meta[:item_id] = item.display_id if is_child_item
        meta[:field_name] = field.api_name if is_child_item
        error_options[:meta] = meta
      end
      error_key = (is_child_item && child_index.is_a?(Integer)) ? "child_items_#{child_index}_#{field.api_name}" : field.api_name
      errors.add(error_key, :custom_validation, **error_options)
      # Store the error in @item_field_name_error so that Business Rules (BR) can override those errors.
      store_error_for_br(error_key, :custom_validation, field)
    end
  end
end
