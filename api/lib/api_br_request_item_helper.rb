# frozen_string_literal: true
module ApiBrRequestItemHelper
  def merge_sr_br_exc_from_form(token, field_exclusions = {})
    return field_exclusions, [] if token.blank?
    item_exclusions = []
    exclude_field_data = JWT.decode(token, '', false, { algorithm: 'HS256' })[0]
    exclude_field_data.each do |item_id, exclude_field_hash|
      next unless exclude_field_hash.is_a?(Hash) || item_id.eql?('bundle_items')
      field_list = uniq_list_values(exclude_field_hash)
      field_exclusions[item_id] = (field_exclusions[item_id] || []).concat(field_list) if field_list.present?
    end
    item_list = uniq_list_values(exclude_field_data['bundle_items']) if exclude_field_data['bundle_items'].present?
    item_exclusions = (item_exclusions || []).concat(item_list) if item_list.present?
    [field_exclusions, item_exclusions]
  end

  # Builds field exclusions from token, filtering by the given exclusion keys (e.g. ['hidden', 'disabled']).
  # Use this when deciding whether to remove :custom_validation errors so optional-only fields keep their errors.
  # @param token [String] JWT token with exclude field data
  # @param exclusion_key_list [Array<String>] keys to include from each item's exclude_field_hash (e.g. Ticket::BrCustomValidationExclusionConcern::VALIDATION_EXCLUSION_LIST_FOR_BR_CONFLICT)
  #
  # Sample decoded payload:
  #   { "1" => { "hidden" => "[\"cf_one\"]", "disabled" => "[]", "optional" => "[\"cf_opt\"]" },
  #     "bundle_items" => { "1" => "[\"29001110520\"]" } }
  #   item_id => exclude_field_hash; exclude_field_hash keys: 'hidden' | 'disabled' | 'optional'; values are JSON arrays.
  #
  # sample result: {
  #  "29" => ["cf_custom_text_1", "cf_custom_number=1"],
  #  "30" => ["cf_custom_url_1", "cf_custom_decimal_1"]
  # }
  def field_exclusions_for_custom_validation(token, exclusion_key_list = [])
    return {} if token.blank?
    payload = JWT.decode(token, '', false, { algorithm: 'HS256' })[0]
    result = {}
    payload.each do |item_id, exclude_field_hash|
      next if item_id.eql?('bundle_items') || !exclude_field_hash.is_a?(Hash)
      field_list = uniq_list_values(exclude_field_hash.slice(*exclusion_key_list))
      result[item_id] = (field_list || []).uniq if field_list.present?
    end
    result
  end

  private

  def uniq_list_values(exclude_field_hash)
    field_list = exclude_field_hash&.values.map { |field| JSON.parse(field) rescue [] }
    field_list.tap(&:flatten!).tap(&:uniq!)
  end
end
