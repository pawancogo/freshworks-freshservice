# frozen_string_literal: true

module Va::FunctionalNodeHandler
  def matches(evaluate_on)
    evaluate_rule(evaluate_on)
  end

  private

  def evaluation_value(evaluate_on)
    column_name = rule_hash[:name]
    # rule_hash[:parent_value] will have the reader node's id for which we have to check condition
    node_value = evaluate_on[rule_hash[:parent_value]]
    # nested data format stored is "category_field_2"=>"112", "category_field_3"=>nil, "category_field_1"=>"111",
    # "category_field"=>{"nested_fields"=>{"category_field_1_value"=>"Network", "category_field_2_value"=>"Access", "category_field_3_value"=>nil},
    if rule_hash.key?(:parent_type) && rule_hash[:parent_type].eql?('parser') && node_value.present?
      column_name = column_name.split('.') # splitting to send its parents and selected value eg: root.helpdesk_ticket.name
      match_value = node_value.resolve_path(column_name) if node_value.is_a?(JsonDrop)
    elsif node_value.present?
      match_value = node_value.dig(*column_name.split('.'))
    else
      match_value = nil
    end
    (match_value.is_a?(Hash) && match_value.key?('nested_fields')) ? nested_condition("#{column_name}_dd1", node_value) : match_value
  end

  def nested_condition(column_name, node_value)
    # here column_name is always first level column
    node_value[column_name] || nil
  end
end
