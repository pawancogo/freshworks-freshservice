# frozen_string_literal: true

module RequestedDocument
  class FqlBuilder
    OPERATORS = [:is, :is_in, :is_in_the_range, :is_greater_than, :is_less_than].freeze
    NULL_VALUE = 'null'

    attr_accessor :user, :conditions, :search_term

    def initialize(user:, conditions:, search_term: nil)
      self.user = user
      self.conditions = conditions || []
      self.search_term = search_term
    end

    def build
      fql_conditions = conditions.filter_map { |c| build_condition(c) if valid_condition?(c) }
      fql_conditions.unshift(build_search_condition) if search_term.present?
      permission_fql = Workspace::PermissibleQuery::RequestedDocumentsGlobalSearch.build(user)
      fql_conditions << permission_fql.to_s if permission_fql.to_s.present?
      fql_conditions.join(' AND ')
    end

    private

    def build_search_condition
      fields = ["name^10", "document_template_name^5", "requester_name^3"]
      fields += DocumentTemplateForm.cf_string_fields
      fields += DocumentTemplateForm.cf_text_fields
      "~#{fields.join(',')}:'#{escape_string(search_term)}'"
    end

    def valid_condition?(condition)
      return false unless condition.is_a?(Hash)
      return false if condition[:condition].blank?
      return false if condition[:operator].blank?
      return false unless OPERATORS.include?(condition[:operator].to_sym)
      true
    end

    def build_condition(condition)
      field = condition[:condition]
      operator = condition[:operator].to_sym
      value = condition[:value]
      formatted_value = format_value(value)

      case operator
      when :is, :is_in
        "#{field}:#{formatted_value}"
      when :is_in_the_range
        build_range_condition(field, value)
      when :is_greater_than
        "#{field}:>#{formatted_value}"
      when :is_less_than
        "#{field}:<#{formatted_value}"
      else
        ""
      end
    end

    def format_value(value)
      return NULL_VALUE if value.nil? || (value.is_a?(Array) && value.empty?)

      if value.is_a?(Array)
        formatted_values = value.map { |v| format_value(v) }.reject(&:blank?)
        return formatted_values.join(',')
      end

      value.is_a?(::String) ? "'#{escape_string(value)}'" : value.to_s
    end

    def build_range_condition(field, value)
      raise Result::Error.new(code: :fql_invalid_range_params) unless value.is_a?(Array) && value.size == 2

      "(#{field}:>#{format_value(value[0])} AND #{field}:<#{format_value(value[1])})"
    end

    def escape_string(value)
      value.to_s.gsub("\\", "\\\\\\\\").gsub("'", "\\\\'")
    end
  end
end
