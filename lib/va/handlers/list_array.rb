class Va::Handlers::ListArray < RuleEngine::Handlers::RuleHandler

  private

  JSON_FIELD_TYPE = %w(custom_multi_lookup custom_multi_select_dropdown)

  def includes_any(evaluate_on_value)
    if evaluate_on_value.is_a? ActiveRecord::Relation
      includes_check = value_array & eval_on_vals(evaluate_on_value)
      return includes_check.present? unless subconditions.present? && includes_check.present?
      includes_any_with_conditions(evaluate_on_value)
    elsif evaluate_on_value.is_a? ActiveRecord::Base
      value_array(:downcase).include?(evaluate_on_value.id.to_s)
    elsif evaluate_on_value.is_a?(Array)
      # formserv choices are in string format. Hence converting to string and comparing
      if rule_hash[:field_type].eql?("custom_multi_select_dropdown")
        (value_array(:to_s) & evaluate_on_value.map(&:to_s)).present?
      else
        (value_array & evaluate_on_value).present?
      end
    elsif evaluate_on_value.is_a?(Integer)
      value_array.include?(evaluate_on_value)
    else
      value_array(:downcase).include?(evaluate_on_value.to_s.downcase)
    end
  end

  alias_method :includes, :includes_any

  def does_not_include(evaluate_on_value)
    !includes_any(evaluate_on_value)
  end

  def includes_all(evaluate_on_value)
    if evaluate_on_value.is_a? Array
      (value_array - eval_on_vals(evaluate_on_value)).blank?
    else
      value_array(:downcase).include?(evaluate_on_value.to_s.downcase)
    end
  end

  def contains(evaluate_on_value)
    evaluate_on_value && evaluate_on_value.downcase.include?(value.downcase)
  end

  def does_not_contain(evaluate_on_value)
    !contains(evaluate_on_value)
  end

  def starts_with(evaluate_on_value)
    evaluate_on_value && evaluate_on_value.downcase.starts_with?(value.downcase)
  end

  def ends_with(evaluate_on_value)
    evaluate_on_value && evaluate_on_value.downcase.ends_with?(value.downcase)
  end

  def includes_any_with_conditions(evaluate_on_value)
    evaluate_on_value.each { |eval_on|
      eval_on_val = eval_on.send(column_name)
      return true if value_array.include?(eval_on_val) && (!subconditions.key?(eval_on_val.to_s) ||
        eval_all_conditions(eval_on_val.to_s, eval_on))
    }
    false
  end

  def belongs_to(evaluate_on_value)
    return evaluate_on_value.nil? == value.empty? if evaluate_on_value.nil? || value.empty?
    evaluate_on_value.belongs_to?(value)
  end

  def is(evaluate_on_value)
    evaluate_on_value.to_s.casecmp(value) == 0
  end

  def is_not(evaluate_on_value)
    !is(evaluate_on_value)
  end

  def is_empty(evaluate_on_value)
    !is_not_empty(evaluate_on_value)
  end
  alias_method :is_not_included, :is_empty

  def is_not_empty(evaluate_on_value)
    evaluate_on_value.present?
  end
  alias_method :is_included, :is_not_empty

  def any_of(evaluate_on_value)
    return if evaluate_on_value.blank?
    value.each do |val|
      val = Regexp.escape(val.downcase)
      # this will validate input string with <space> or <comma> or <dot> as prefix or suffix.
      return true if evaluate_on_value.downcase =~ /(\s|^|\.|\,)#{val}(\s|$|\.|\,)/
    end
    false
  end

  def none_of(evaluate_on_value)
    !any_of(evaluate_on_value)
  end

  # Helper Methods

  def value_array(op = :to_i)
    Array(value).map(&op)
  end

  def eval_on_vals(evaluate_on_value)
    evaluate_on_value.map(&column_name)
  end

  def column_name
    condition.column_name
  end

  def subconditions
    rule_hash[:subconditions]
  end

  def eval_all_conditions(eval_on_val, eval_on)
    subconditions[eval_on_val].each { |sc|
      if attachment_presence_condition?(sc)
        return false unless matches_attachment_presence_condition?(sc, eval_on)
        next
      end

      subcondition = RuleEngine::Condition.new(sc)
      begin
        next if sc[:field_type] == "custom_dropdown" && eval_on.safe_send(subcondition.key).present? && ((sc[:value].is_a?(String) && sc[:value].eql?('--') && sc[:operator] == 'is') || (sc[:value].is_a?(Array) && sc[:value].include?('--') && sc[:operator] == 'includes'))
        # if a custom field is deleted; skip this iteration else
        # subcondition.matches will return nil and the evaluation will return false
        next unless eval_on.respond_to? subcondition.key
        return false unless subcondition.matches(eval_on, nil)
      rescue => e
        # todo: raise InvalidConfigException
        # :nocov:
        Rails.logger.info("Exception in eval_all_conditions - #{e.message}, for account_id #{Account.current.id}")
        # :nocov:
        return false
      end
    }
    # return true if all subconditions are matched or if there are no subconditions
    true
  end

  def attachment_presence_condition?(condition)
    condition[:field_type].to_s.eql?(FormService::Constants::CUSTOM_ATTACHMENT_FIELD_TYPE)
  end

  def matches_attachment_presence_condition?(condition, evaluate_on)
    return false unless evaluate_on.respond_to?(:field_attachments)
    column_name = condition[:column_name].presence || resolve_attachment_column_name(condition, evaluate_on)
    return false if column_name.blank?
    has_attachments = evaluate_on.field_attachments.where(parent_type: column_name).exists?
    condition[:operator].to_s.eql?('is_empty') ? !has_attachments : has_attachments
  end

  # Resolve column_name from requested_item when missing (e.g. workflow_nodes do not set it).
  def resolve_attachment_column_name(condition, evaluate_on)
    return unless condition[:name].present? && evaluate_on.respond_to?(:item)
    item = evaluate_on.item
    return unless item.respond_to?(:flat_fields)
    field = fields_by_name_for_item(item)[condition[:name].to_s]
    field.column_name if field.try(:attachment_field?)
  end

  def fields_by_name_for_item(item)
    @_fields_by_name_for_item ||= {}
    @_fields_by_name_for_item[item.id.to_s] ||= build_fields_by_name(item.flat_fields)
  end

  def build_fields_by_name(fields)
    fields.index_by { |field| field.name.to_s }
  end

  def filter_query_is_empty
    [ "(#{condition.db_column} is NULL or JSON_EXTRACT(#{condition.db_column},'$.#{@rule_hash[:name]}') is null)" ]
  end

  def filter_query_is_not_empty
    [ "(#{condition.db_column} is not NULL or JSON_EXTRACT(#{condition.db_column},'$.#{@rule_hash[:name]}') is not null)" ]
  end

  def filter_query_includes_any
    return ["#{condition.db_column} IN (?)", value] if !JSON_FIELD_TYPE.include?(rule_hash[:field_type])
    [construct_filter_query]
  end

  def filter_query_does_not_include
    return ["#{condition.db_column} NOT IN (?)", value] if !JSON_FIELD_TYPE.include?(rule_hash[:field_type])
    [ "(#{condition.db_column} is NULL or !#{construct_filter_query})" ]
  end

  def construct_filter_query
    query = "("
    if value.is_a?(String)
      query << "json_contains(#{condition.db_column}, '{\"#{@rule_hash[:name]}\": [#{value.to_i}]}')"
    else
      len = value.length - 1
      for array_ind in 0..len do
        query << "json_contains(#{condition.db_column}, '{\"#{@rule_hash[:name]}\": [#{value[array_ind].to_i}]}')"
        query << " or " if array_ind < len
      end
    end
    query << ")"
    query
  end
end
