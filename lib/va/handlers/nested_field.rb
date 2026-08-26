class Va::Handlers::NestedField < RuleEngine::Handlers::RuleHandler

  def match_nested_rules(evaluate_on)
    to_ret = false
    if obj_respond_to?(evaluate_on, condition.key)
      #return evaluate_on.send(filter.key).send(operator_fn(@operator), @values)
      return true if value == '--'
      #making sure that condition.operator is not tampered, to prevent remote code execution security issue
    return to_ret if condition.operator.nil? || Va::Constants.operator_list[condition.operator.to_sym].nil?
      to_ret = safe_send(condition.operator, get_value(evaluate_on, condition.key), value)
      return to_ret unless to_ret
      
      (nested_rules || []).each do |nested_rule|
        return true if nested_rule[:value] == '--'
        if obj_respond_to?(evaluate_on, nested_rule[:name])
          to_ret = safe_send(condition.operator, get_value(evaluate_on, nested_rule[:name]), nested_rule[:value])
          return to_ret unless to_ret
        else
          # Rails.logger.debug "############### The ticket did not respond to #{nested_rule[:name]} property"
        end
      end
    end
    
    to_ret
  end

  def matches(evaluate_on)
    match_nested_rules(evaluate_on)  
  end

  def handle_any_condition
    RequestStore.store[:supervisor_can_skip_processing] = false
    return ''
  end

  def filter_query
    return handle_any_condition if value == "--"
    query_conditions = send("filter_query_#{condition.operator}", condition.key, (query_value value))
    (nested_rules || []).each do |nested_rule|
      return ["(#{interpolate_conditions(query_conditions)})"] if nested_rule[:value] == "--"
      query_condition = send("filter_query_#{condition.operator}", nested_rule[:name], (query_value nested_rule[:value]))
      query_conditions = "#{query_conditions} and #{query_condition}"
    end
    ["(#{interpolate_conditions(query_conditions)})"]
  end

  private

    def interpolate_conditions(qc)
      qc.is_a?(Array) ? qc.join() : qc
    end

    def nested_rules
      rule_hash[:nested_rules]
    end

    def query_value value
      value.empty? ? 'null' : "'#{mysql_escape(value.to_s)}'"
    end

    def in(evaluate_on_value, field_value)
      field_value.include?(evaluate_on_value)
    end

    def does_not_includes(evaluate_on_value, field_value)
      !includes(evaluate_on_value, field_value)
    end
    alias_method :does_not_include, :does_not_includes

    def includes(evaluate_on_value, field_value)
      field_value.include?(evaluate_on_value)
    end

    # rubocop:disable Naming/PredicateName
    def is_empty(evaluate_on_value, field_value)
      evaluate_on_value.blank?
    end

    def is_not_empty(evaluate_on_value, field_value)
      !is_empty(evaluate_on_value, field_value)
    end

    # added is any value operator to support SLA ANY value filter conditions
    def is_any_value(evaluate_on_value, field_value)
      true
    end
    # rubocop:enable Naming/PredicateName

    def is(evaluate_on_value, field_value)
      evaluate_on_value.to_s.casecmp(field_value.to_s) == 0
    end

    def is_not(evaluate_on_value, field_value)
      !is(evaluate_on_value, field_value)
    end
   
    def filter_query_is(field_key,field_value)
      construct_query (field_value != 'null' ? '=' : 'is'), field_key, field_value
    end
    
    def filter_query_is_not(field_key,field_values)
      construct_query (field_value != 'null' ? '!=' : 'is not'), field_key, field_value
    end

    def construct_query query_operator, field_key, field_value
      if TicketConstants::CATEGORY_FIELDS.include?(field_key.to_sym)#to handle default_category field
        module_name = @rule_hash&.[](:evaluate_on)
        return "itil_#{module_name.pluralize}.#{field_key} #{query_operator} #{field_value}" if %w(problem change release).include?(module_name)
        return "helpdesk_tickets.#{field_key} #{query_operator} #{field_value}"
      elsif condition.try(:global_field?, field_key)
        global_column = condition.try(:ticket_global_field_column, field_key)
        return "helpdesk_ticket_additional_data.#{global_column} #{query_operator} #{field_value}"
      else 
        return "flexifields.#{FlexifieldDefEntry.ticket_db_column field_key} #{query_operator} #{field_value}"
      end
    end

    def filter_query_negation(field_key,field_value)
      if TicketConstants::CATEGORY_FIELDS.include?(field_key.to_sym)#to handle default_category field
        [ "#{condition.db_column} IS NULL OR #{condition.db_column} != #{field_value}" ]
      end
    end

    def mysql_escape(object)
      Mysql2::Client.escape(object)
    end

  def obj_respond_to? (obj, meth)
    rule_hash[:getter].present? || obj.respond_to?(meth) || (perform_hash_based_evaluation?(obj) && obj.key?(meth))
  end

  def get_value (obj, key)
    return get_value_from_subflow_data(obj, key) if rule_hash[:parent_type].eql?('subflow') || rule_hash[:parent_type].eql?('input')
    return get_value_from_reader_data(obj, key) if rule_hash[:parent_type].eql?('reader') && rule_hash[:is_enhanced_reader_field].eql?('true')
    return obj[key] if perform_hash_based_evaluation?(obj) && obj.is_a?(Hash) && obj.key?(key)
    rule_hash[:getter].present? ? obj.safe_send(rule_hash[:getter], {name: key}) : obj.safe_send(key)
  end

  def get_value_from_subflow_data(obj, key)
    subflow_data = obj[@rule_hash[:evaluate_on]]
    return nil if subflow_data.blank?
    value = key.split('.').reduce(subflow_data) do |acc, key|
      acc.is_a?(Hash) ? acc[key.to_sym] || acc[key] : nil
    end
    value
  end

  def get_value_from_reader_data(obj, key)
    reader_data = obj[@rule_hash[:evaluate_on]]
    return nil if reader_data.blank?
    value = reader_data[key]
    (value.is_a?(Hash) && value.key?('nested_fields')) ? reader_data["#{key}_dd1"] : value
  end
end
