# frozen_string_literal: true
module Software
  class ApplicationUserFilterHelper
    FRESHQUERY_TRANSFORM_FIELDS = {
      'department_id' => 'department'
    }.freeze

    DATE_TRANSFORMATIONS = {
      today: ->(fn) { "#{fn}:>'#{Time.zone.now.beginning_of_day.utc.iso8601}'" },
      yesterday: ->(fn) { "#{fn}:>'#{Time.zone.now.yesterday.beginning_of_day.utc.iso8601}' AND #{fn}:<'#{Time.zone.now.beginning_of_day.utc.iso8601}'" },
      last_24_hours: ->(fn) { "#{fn}:>'#{Time.zone.now.ago(24.hours).utc.iso8601}'" },
      week: ->(fn) { "#{fn}:>'#{Time.zone.now.beginning_of_week.utc.iso8601}'" },
      last_week: ->(fn) { "#{fn}:>'#{Time.zone.now.beginning_of_week.ago(1.week).utc.iso8601}'" },
      last_7_days: ->(fn) { "#{fn}:>'#{Time.zone.now.beginning_of_day.ago(7.days).utc.iso8601}'" },
      month: ->(fn) { "#{fn}:>'#{Time.zone.now.beginning_of_month.utc.iso8601}'" },
      last_month: ->(fn) { "#{fn}:>'#{Time.zone.now.beginning_of_day.ago(1.month).utc.iso8601}'" },
      last_30_days: ->(fn) { "#{fn}:>'#{Time.zone.now.beginning_of_day.ago(30.days).utc.iso8601}'" },
      two_months: ->(fn) { "#{fn}:>'#{Time.zone.now.beginning_of_day.ago(2.months).utc.iso8601}'" },
      six_months: ->(fn) { "#{fn}:>'#{Time.zone.now.beginning_of_day.ago(6.months).utc.iso8601}'" }
    }

    def build_filter_query(filter_params, application_id, application_lookup_name, view_name)
      application_filter_query = Search::Utils.build_freshquery({'application_id': application_id})
      filter_query_params = build_filter_params_query(filter_params, application_lookup_name) if filter_params.present?
      filter_query_view = build_filter_from_view(view_name)
      filter_query = [filter_query_params, filter_query_view].compact.reject(&:empty?).join(" AND ")
      [application_filter_query, filter_query].compact.reject(&:empty?).join(" AND ")
    end

    def get_additional_usage_columns_filter(application)
      result = Software::ApplicationUserConstants::DI_ADDITIONAL_COLUMNS_BY_APP_NAME[application.lookup_name]
      result['license_type']['choices'] = fetch_license_types(application) if application.lookup_name == 'microsoft 365'
      result
    end

    private

    def build_filter_params_query(filter_params, application_lookup_name)
      filter_params_query = filter_params.map do |filter|
        field_name = transform_field_name(filter['condition'], application_lookup_name)
        field_operator = filter['operator']
        value = filter['value']
        if value.present?
          case field_name.to_s
          when "department", "source", "contract", "state", /^df_string(?:_array)?_\d+$/
            transform_select_field_data(field_name, filter['data']) if filter['data'].present?
          when "assigned_date", "first_seen", "last_seen"
            transform_date_field(field_name, value)
          when "usage_percentage", /^df_number_\d+$/
            transform_number_field(field_name, value, field_operator)
          else
            nil
          end
        end
      end
      filter_params_query.compact.join(" AND ")
    end

    def transform_field_name(field_name, application_lookup_name)
      if FRESHQUERY_TRANSFORM_FIELDS.key?(field_name)
        field_name = FRESHQUERY_TRANSFORM_FIELDS[field_name]
      elsif Software::ApplicationUserConstants::DI_ADDITIONAL_COLUMN_DATATYPE_MAPPING.key?(application_lookup_name) && Software::ApplicationUserConstants::DI_ADDITIONAL_COLUMN_DATATYPE_MAPPING[application_lookup_name].key?(field_name)
        field_name = Software::ApplicationUserConstants::DI_ADDITIONAL_COLUMN_DATATYPE_MAPPING[application_lookup_name][field_name]
      end
      field_name
    end

    def transform_number_field(field_name, value, field_operator)
      case field_operator.to_sym
      when :is
        "#{field_name}:#{value}"
      when :is_greater_than_or_equal, :is_greater_than
        "#{field_name}:>#{value}"
      when :is_less_than_or_equal, :is_less_than
        "#{field_name}:<#{value}"
      else
        nil
      end
    end

    def transform_date_field(field_name, value)
      transformation = DATE_TRANSFORMATIONS[value.to_sym]
      transformation.call(field_name) if transformation
    end

    def transform_select_field_data(field_name, data)
      result = data.map do |item|
        "#{field_name}:'#{item["value"]}'"
      end.join(" OR ")
      (data.size > 1) ? "(#{result})" : result
    end

    def fetch_license_types(application)
      license_types = Set.new
      application.graph_data.each { |hsh| license_types << hsh[:name] }
      license_types.to_a
    end

    def build_filter_from_view(view_name)
      return "" if view_name.blank?
      query = ""
      case view_name.to_s
      when "unlicensed"
        query = "contract:null"
      else
        nil
      end
      query.to_s
    end
  end
end
