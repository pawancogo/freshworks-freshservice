# frozen_string_literal: true
# patching is done for new arch to support extra ticket custom fields in search
module Freshquery::Model
  include ::Utils::Freshquery

  def transform_query_new_arch(tree, mapping, es_keys = false)
    @new_arch_es_keys = es_keys ? mapping.es_keys : mapping.field_data
    @new_arch_es_keys = @new_arch_es_keys.sort_by { |k, _v| k.length }.reverse.to_h
    @fqhelper = mapping.fqhelper
    get_search_str(tree, "")
  end

  def get_field_value_new_arch(field_alias, field_value)
    field_hash = @new_arch_es_keys[field_alias]
    field_type = field_hash[:type]
    field_alias = field_hash[:new_arch_type] || field_alias
    if field_type.eql?(:custom_checkbox)
      field_alias = "-#{field_alias}" unless field_value.to_bool
      field_value = field_hash[:column]
    elsif field_hash[:new_arch_value]
      field_value = "#{field_hash[:new_arch_value]}#{field_value}"
    end
    [field_alias, field_value]
  end

  def get_field_value_with_tags(field_obj, field_value)
    field_alias = field_obj[:alias].to_s
    field_value = field_obj[:choice_map].fetch(field_value, nil) if field_obj[:type] == :custom_multi_select_dropdown
    field_value = [field_obj[:name], field_value].join('_')
    [field_alias, field_value]
  end

  def get_field_alias_and_value(field_alias, field_value)
    if @new_arch_es_keys.include?(field_alias)
      if @new_arch_es_keys[field_alias].class == Hash
        field_obj = @new_arch_es_keys[field_alias]
        if field_obj[:new_arch_type]
          field_alias, field_value = get_field_value_new_arch(field_alias, field_value)
        elsif [:custom_multi_lookup, :custom_lookup, :custom_multi_select_dropdown].include?(field_obj[:type])
          field_alias, field_value = get_field_value_with_tags(field_obj, field_value)
        elsif field_obj[:transform_value]
          field_alias = field_obj[:alias].to_s
          field_value = @fqhelper.send(field_obj[:transform_value], field_value)
        else
          field_alias = field_obj[:column]
        end
      else
        field_alias = @new_arch_es_keys[field_alias]
      end
    end
    field_alias = field_alias.remove(".not_analyzed") if field_alias.end_with?(".not_analyzed") # remove_not_analyzed_suffix
    [field_alias, field_value]
  end

  def get_data(current, field_alias, field_value)
    # separate handling for operators [< , >]. Other possibility would be change in expression parser code.
    # not enclosing numbers within quotes
    return " #{field_alias}: null " if field_value.nil?

    value = get_value(field_alias, field_value)
    get_expression(current, field_alias, value)
  end

  def get_search_str(current, query_str = "")
    return "" if current.nil?
    if current.data.class == Hash
      field_alias = current.data.keys[0]
      field_value = current.data[field_alias]
      field_alias, field_value = get_field_alias_and_value(field_alias, field_value)
      temp = get_data(current, field_alias, field_value)
    else
      temp = current.data
    end
    if current.data.class != Hash
      query_str += " (#{get_search_str(current.left, query_str)}#{temp}#{get_search_str(current.right, query_str)}) "
    else
      query_str += "#{get_search_str(current.left, query_str)}#{temp}#{get_search_str(current.right, query_str)}"
    end
    query_str
  end

  def validate_and_transform_es_query_new_arch(type, query, es_keys = false)
    parser = Freshquery::Parser::SearchParser.new
    mapping = get_mapping(type)
    tree = construct_expression_tree(query.strip, parser, mapping.query_length)
    record = parser.record
    valid = mapping.should_validate? ? mapping.valid?(record) : true
    if valid == true
      query = transform_query_new_arch(tree, mapping, es_keys)
      Freshquery::Response.new(true, query)
    else
      Freshquery::Response.new(false, nil, valid)
    end
  rescue Freshquery::Errors::QueryLengthException => e
    Freshquery::Utils.error_response(nil, :query, format(Freshquery::Constants::QUERY_LENGTH_INVALID, current_count: e.to_s, max_count: mapping.query_length))
  rescue Freshquery::Errors::QueryFormatException
    Freshquery::Utils.error_response(nil, :query, Freshquery::Constants::QUERY_FORMAT_INVALID)
  end
end
