# frozen_string_literal: true
module Helpdesk
  module Filters
    class PostIncidentReportFilterQueryHash < CustomFilterQueryHash
      private

      def transform
        super
      end

      def transform_query(query)
        result = query.slice('condition', 'operator', 'ff_name', 'value', 'type', 'datasource')
        result['value'] = transform_value(query)
        result.merge!(transform_condition(query))
        result
      end

      def transform_condition(query)
        condition_to_system_format(query) if system_format?
      end

      def condition_to_system_format(query)
        { 'ff_name' => 'default', 'condition' => sanitize_condition_param(query['condition']), 'type' => 'default' }
      end

      def sanitize_condition_param(condition)
        ::Ticket::PostIncidentReport::FilterConstants.rename_conditions_mapping[condition] || condition
      end

      def transform_value(query)
        return transform_datetime_field(query) if date_time_field?(query)
        transform_value_to_system(query) if system_format?
      end

      def date_time_field?(query)
        return if query['operator'] != ::Ticket::PostIncidentReport::FilterConstants::TIME_RANGE_SUPPORTED_OPERATOR
        ::Ticket::PostIncidentReport::FilterConstants::TIME_RANGE_SUPPORTED_DEFAULT_FIELDS.include?(query['condition'])
      end

      def transform_datetime_field(query)
        ParamsHelper.hash_like?(query['value']) ? date_range_format(query) : query['value'] if system_format?
      end

      def date_range_format(query)
        "#{format_time(query['value']['from'])} - #{format_time(query['value']['to'])}"
      end

      def format_time(time)
        time = Time.zone.parse(time)
        time.strftime('%d %b %Y') if system_format?
      end

      def transform_value_to_system(query)
        val = query['value']
        val = val.map { |h| h['id'] } if autocomplete_field?(query)
        val.is_a?(Array) ? val.join(',') : val
      end

      def autocomplete_field?(query)
        ::Ticket::PostIncidentReport::FilterConstants::AUTOCOMPLETE_FIELDS.include?(query['condition'])
      end
    end
  end
end
