# frozen_string_literal: true
module Onboarding
    class OnboardingFilterQueryHash < CustomFilterQueryHash
      include Itil::LookupMethods
      AUTOCOMPLETE_FIELDS = %w[requester_id]

      attr_reader :query_hash, :meta, :current_context

      def initialize(query_hash, current_context = Account.current)
        @query_hash = query_hash
        @meta = {}
        @current_context = current_context
      end

      private

      def transform_value(query)
        return formatted_created_at(query) if date_time_field?(query)
        system_format? ? transform_value_to_system(query) : transform_value_to_presentable(query)
      end

      def date_time_field?(query)
        return if query['operator'] != FilterConstants::TIME_RANGE_SUPPORTED_OPERATOR
        unless custom_field?(query)
          Onboarding::FilterConstants::TIME_RANGE_SUPPORTED_DEFAULT_FIELDS.include?(query['condition'])
        end
      end

      def convert_comma_to_dollar(value)
        convert_to(value, ',', '$$$')
      end

      def convert_to(value, pattern, replacement)
        if value.is_a?(String)
          value.gsub(pattern, replacement)
        elsif value.is_a?(Array) && value[0].is_a?(String)
          value.map { |val| val.gsub(pattern, replacement) }
        else
          value
        end
      end

      def custom_field?(query)
        query['type'].eql?('custom_field')
      end

      def transform_value_to_presentable(query)
        construct_meta(query) if autocomplete_field?(query)
        val = query['value']
        val = val.is_a?(String) ? val.split(',') : Array(val) if OnboardingFilterConstants.array_valued_operators.include?(query['operator'])
        custom_field?(query) ? convert_dollar_to_comma(val) : val
      end

      def formatted_created_at(query)
        if system_format?
          ParamsHelper.hash_like?(query['value']) ? system_created_at(query) : query['value']
        else
          return query['value'] unless query['value'].include?(' - ')
          from, to = query['value'].split(' - ')
          { from: format_time(from), to: format_time(to) }
        end
      end

      def system_created_at(query)
        "#{format_time(query['value']['from'])} - #{format_time(query['value']['to'])}"
      end

      def format_time(time)
        time = Time.zone.parse(time)
        system_format? ? time.strftime('%d %b %Y') : time.iso8601
      end

      # method to override in the derived class
      def transform_query(query)
        return if deleted_custom_field_or_spam?(query)
        result = query.slice('condition', 'operator', 'value', 'type', 'datasource')
        result = result.except('type') if system_format?
        result['value'] = transform_value(query)
        return result if skip_transform?(query)
        if presentable_format?
          is_custom_field = custom_field?(query)
          result['type'] = is_custom_field ? 'custom_field' : 'default'
          result['operator'] = 'is_in' if result['operator'].eql?('is_not_provided')
        end
        result
      end

      def skip_transform?(query)
        (presentable_format? && query.key?('type')) || (system_format? && !query.key?('type'))
      end

      def deleted_custom_field_or_spam?(query)
        return true if OnboardingFilterConstants.excluded_conditions.include?(query['condition']) && query['type'] != 'custom_field'
      end

      def presentable_format?
        @format.eql?(:presentable)
      end

      def transform_value_to_system(query)
        val = query['value']
        val = val.map { |h| h['id'] } if autocomplete_field?(query) || lookup_field?(query)
        val = convert_comma_to_dollar(val) if custom_field?(query)
        return val.each_with_object([]) { |val, arr| arr << { 'id' => val } } if lookup_field?(query)
        val.is_a?(Array) ? val.join(',') : val
      end

      def autocomplete_field?(query)
        OnboardingFilterConstants.autocomplete_fields.include?(query['condition'])
      end

      def lookup_field?(query)
        query['datasource'].present?
      end

      def construct_meta(query)
        meta[sanitize_condition_param(query['condition'], true)] = safe_send("#{query['condition']}_meta", query['value'].split(','))
      end

      def requester_id_meta(ids)
        replace_with_current_user_id(ids)
        UserBlueprint.render_as_hash(Account.current.all_users.name_only.select(:deleted).where(id: ids), view: :requester_ticket_filter)
      end

      def replace_with_current_user_id(ids)
        return unless ids.include?('0')
        ids.delete('0'.freeze)
        ids << User.current.try(:id)
      end

      def sanitize_condition_param(condition, reverse_lookup = false)
        (reverse_lookup ? OnboardingFilterConstants.rename_conditions_mapping.key(condition) : OnboardingFilterConstants.rename_conditions_mapping[condition]) || condition
      end
    end
end
