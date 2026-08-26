# frozen_string_literal: true
# Builds query params for ITAM/CMDB APIs. Filter hash supports:
#   - Scalar:  name: 'x'           -> name="x"
#   - Array:   id: [1, 2]          -> id IN (1, 2)
#   - CONTAINS: name: { op: 'contains', value: 'ARzKa' }  -> name CONTAINS ("ARzKa")
#   - NOT IN:   id: { op: 'not_in', value: [41] }         -> id NOT IN (41)
module Itam
  module Utils
    module QueryHelper
      private

      def build_query_params(args, columns, options)
        query = args.key?(:filter) ? construct_filter_query(args).dup : args.dup
        query[:include_cols] = columns.join(',') if columns.present?
        query[:page] = options[:page] || Itam::Constants::DEFAULT_PAGINATE_OPTIONS[:page]
        query[:per_page] = options[:per_page] || Itam::Constants::DEFAULT_PAGINATE_OPTIONS[:per_page]
        format_query(query.to_hash)
      end

      def format_query(query)
        query.transform_values do |v|
          v.is_a?(Array) ? v.join(',') : v
        end
      end

      def construct_filter_query(args)
        query = ''
        args[:filter].each do |field, value|
          query += ' AND ' if query != ''
          query += build_filter_condition(field, value)
        end
        args[:filter] = query
        args
      end

      def build_filter_condition(field, value)
        if operator_value?(value)
          build_operator_condition(field, value)
        elsif value.is_a?(Array)
          "#{field} IN #{format_array_values(value)}"
        else
          "#{field}=#{format_value(value)}"
        end
      end

      def operator_value?(value)
        return false unless value.is_a?(Hash)
        (value.key?(:op) || value.key?('op')) && (value.key?(:value) || value.key?('value'))
      end

      def build_operator_condition(field, op_spec)
        op = (op_spec[:op] || op_spec['op']).to_s.downcase
        val = op_spec[:value] || op_spec['value']
        case op
        when 'contains'
          "#{field} CONTAINS (#{format_value(val)})"
        when 'not_in'
          "#{field} NOT IN #{format_array_values(Array(val))}"
        else
          "#{field}=#{format_value(val)}"
        end
      end

      def format_array_values(value)
        '(' + value.map { |v|
          format_value(v)
        }.join(',') + ')'
      end

      def format_value(value)
        value.is_a?(String) ? add_double_quotes(value) : value.to_s
      end

      def add_double_quotes(value)
        '"' + value + '"'
      end
    end
  end
end
