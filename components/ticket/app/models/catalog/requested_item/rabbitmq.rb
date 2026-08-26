class Catalog::RequestedItem
  module Rabbitmq
    extend ActiveSupport::Concern

  def manual_publish_to_rmq(action, key, options = {},extra_changes = {})
    uuid = self.event_uuid || Thread.current[:event_uuid]
    @extra_changes = extra_changes
    manual_publish_to_xchg(uuid, "requested_item", subscriber_manual_publish("requested_item", action, options, uuid), key)
  end

  def to_rmq_json(action)
   return requested_item_identifiers if destroy_action?(action) 
   rmq_requested_item_details ||= [ requested_item_identifiers , requested_item_basic_properties , 
                                     requested_item_custom_properties,item_basic_properties].reduce(&:merge) 
   rmq_requested_item_details
  end

  private

  def requested_item_identifiers
    {
      "id".freeze          => id,
      "ticket_id".freeze   => (service_request.try(:id) || service_request_id),
      "account_id".freeze  => account_id,
      "item_id".freeze     => item_id
    }
  end

  def requested_item_basic_properties
    {
      "is_parent".freeze        => is_parent,
      "stage".freeze            => stage,
      "item_quantity".freeze    => quantity,
      "created_at_date".freeze  => created_at ? created_at.utc : nil,
      "cost_per_request".freeze => self.requested_item_cost,
      "created_at".freeze       => created_at
    }
  end

  def item_basic_properties
    {
      "category_id".freeze  => item.category_id,
      "cost".freeze         => item.cost,
      "delivery_time".freeze => item.delivery_time
    }
  end

  def requested_item_custom_properties
    custom_fields = Account.current.catalog_item_fields.includes(:nested_fields).where("item_id = #{item_id} and field_type NOT IN('custom_paragraph','custom_text')")
    has_additional_field = Account.current.catalog_extra_fields?
    requested_item_columns = Catalog::RequestedItemValue.column_names
    custom_field_hash = custom_fields.each_with_object({}) { |field,custom_hash|
      next if has_additional_field && requested_item_columns.exclude?(field.column_name)
      custom_hash[field.column_name] = requested_item_value[field.column_name].is_a?(ActiveSupport::TimeWithZone) ?  
          requested_item_value[field.column_name].utc : requested_item_value[field.column_name]
      if field.field_type.eql? "nested_field"
        field.nested_fields.collect { |item| custom_hash[item.column_name] = requested_item_value[item.column_name] if !(has_additional_field && requested_item_columns.exclude?(item.column_name)) } 
      end
    }
    { "custom_fields".freeze => custom_field_hash}
  end
  end
end
