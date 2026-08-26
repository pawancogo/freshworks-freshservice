# frozen_string_literal: true
class Cmdb::SelfRelationshipValidator < ApiValidator
  private

  def invalid?
    set_nodes_types
    !valid?
  end

  def set_nodes_types
    @attribute_node_type = get_node_type(attribute)
    @comparing_attribute_node_type = get_node_type(comparing_attribute)
  end

  def comparing_attribute
    options[:compare_with]
  end

  def valid?
    @attribute_node_type != @comparing_attribute_node_type || value != comparing_attribute_value
  end

  def comparing_attribute_value
    record.instance_variable_get("@#{comparing_attribute}")
  end

  # Getting the type of node_id/primary_id/secondary_id from node_type/primary_type/secondary_type
  def get_node_type(record_attribute)
    key = record_attribute.to_s.sub('id', 'type')
    record.instance_variable_get("@#{key}")
  end
end
