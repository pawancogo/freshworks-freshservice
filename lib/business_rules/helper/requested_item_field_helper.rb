# frozen_string_literal: true
module BusinessRules::Helper::RequestedItemFieldHelper
  REQUESTED_CATALOG_ITEM_FIELDS = %w(quantity from_date to_date location_id)

  private

  # creates a flattened dictionary of the given fields (along with the nested and section fields) with the value of the key provided.
  # eg. if fields is [field1, field2], key is 'api_name' then the return value would be
  # { <api_name of field1> => field1, <api_name of field2> => field2 }
  def fields_by_key(fields, key = 'name')
    fields.each_with_object({}) do |field, output|
      output[field.safe_send(key)] = field

      if field.dependent?
        field.nested_fields.each do |nested_field|
          output[nested_field.safe_send(key)] = nested_field
        end
      end

      output.merge!(fields_by_key(field.sec_fields, key)) if field.has_section?
    end
  end

  def requested_item_field(field_name, requested_item)
    fields_by_name_by_item(requested_item.item).dig(field_name)
  end

  def default_item_field?(field_name)
    REQUESTED_CATALOG_ITEM_FIELDS.include?(field_name)
  end

  def custom_item_field?(field_name, requested_item)
    requested_item.safe_send('custom_field_names').include?(field_name)
  end

  # fields records are memoized per item to avoid repeated querying
  def fields_by_name_by_item(item)
    @_fields_by_item_id ||= {}
    @_fields_by_item_id[item.id.to_s] ||= fields_by_key(item.fields)
  end
end
