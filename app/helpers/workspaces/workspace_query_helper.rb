# frozen_string_literal: true
module Workspaces
  class WorkspaceQueryHelper < CustomFilterQueryHash
    include Itil::LookupMethods

    private

    def transform_query(query)
      result = query.slice('condition', 'operator', 'ff_name', 'value', 'type', 'datasource', 'evaluate_on', 'nested_fields')
      result['value'] = transform_value(query)
      return result if skip_transform?(query)
      result.merge!(transform_condition(query))
      result
    end

    def transform_condition(query)
      ff_name = "#{query['condition']}"
      if query['type'].to_s.start_with?('custom')
        {
          'condition' => "#{get_column_by_name(ff_name)}"
        }
      else
        { 'ff_name' => 'default', 'condition' => query['condition'] }
      end
    end

    def get_column_by_name(name)
      client = Client.first
      data = client.custom_field_hash_v2
      result = system_format? ? data.find { |item| item[:name] == "cf_#{name}" } : data.find { |item| item[:column] == name }
      return name unless result
      system_format? ? result[:column] : result[:name].to_s.sub(/^cf_/, '')
    end

    def skip_transform?(query)
      (system_format? && !query.key?('type'))
    end

    def transform_value(query)
      return formatted_created_at(query) if date_time_field?(query)
      system_format? ? transform_value_to_system(query) : transform_value_to_presentable(query)
    end

    def transform_value_to_system(query)
      val = query['value']
      val.is_a?(Array) ? val.join(',') : val
    end

    def transform_value_to_presentable(query)
      val = query['value']
      val.is_a?(String) ? val.split(',') : val
    end

    def date_time_field?(query)
      return unless %w(is_greater_than is_in_the_range on).include?(query['operator'])
      %w(created_at updated_at).include?(query['condition'])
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
  end
end
