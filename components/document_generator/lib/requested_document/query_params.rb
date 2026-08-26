# frozen_string_literal: true

module RequestedDocument
  class QueryParams
    DEFAULTS = {
      page: 1,
      per_page: 30
    }.freeze

    MAX_PER_PAGE = 100

    DATE_RANGE_PRESETS = %w[today yesterday week month two_months six_months].freeze

    attr_reader :conditions, :page, :per_page, :sort_by, :sort_order

    def initialize(conditions: [], page: DEFAULTS[:page], per_page: DEFAULTS[:per_page], sort_by: nil, sort_order: nil)
      @template_form = find_template_form(conditions)
      @page = [page.to_i, 1].max
      @per_page = [[per_page.to_i, 1].max, MAX_PER_PAGE].min
      @sort_order = sort_order
      @conditions = transform_conditions(conditions)
      @sort_by = transform_sort_column(sort_by)
    end

    private

    def transform_conditions(conditions)
      conditions.map do |condition|
        transform_condition(condition.dup)
      end
    end

    def transform_condition(condition)
      condition = transform_date_condition(condition)
      condition = transform_custom_field(condition)
      condition
    end

    def transform_date_condition(condition)
      return condition unless date_range_condition?(condition)

      condition[:value] = transform_date_range_value(condition[:value])
      condition
    end

    def date_range_condition?(condition)
      condition[:type] == 'date' && condition[:operator] == 'is_in_the_range'
    end

    def transform_custom_field(condition)
      return condition if @template_form.blank?
      return condition unless condition[:condition]&.starts_with?('cf_')

      condition[:condition] = @template_form.column_name(condition[:condition])
      condition
    end

    def transform_sort_column(field_name)
      return if field_name.blank?
      return field_name unless field_name.starts_with?('cf_')

      column_name = @template_form.column_name(field_name)
      column_name.gsub('cf_dropdown', 'cf_dropdown_label').gsub('cf_lookup', 'cf_lookup_label')
    end

    def find_template_form(conditions)
      template_condition = conditions.find { |c| c[:condition] == 'document_template_id' }
      return if template_condition.blank?

      DocumentTemplate.find(template_condition[:value]).form
    end

    # Pure function to transform date range preset values to actual date arrays
    # @param value [String, Array, Hash] - Either a preset string, array of two dates, or hash with from/to keys
    # @return [Array] - Array of [start_date, end_date] in ISO8601 format
    def transform_date_range_value(value)
      return value if value.is_a?(Array)
      return [value[:from] || value['from'], value[:to] || value['to']] if value.is_a?(Hash)

      resolve_date_preset(value)
    end

    def resolve_date_preset(value)
      case value
      when 'today'
        [Time.zone.now.beginning_of_day.utc.iso8601, Time.zone.now.end_of_day.utc.iso8601]
      when 'yesterday'
        [Time.zone.now.yesterday.beginning_of_day.utc.iso8601, Time.zone.now.yesterday.end_of_day.utc.iso8601]
      when 'week'
        [Time.zone.now.beginning_of_week.utc.iso8601, Time.zone.now.end_of_week.utc.iso8601]
      when 'month'
        [Time.zone.now.beginning_of_month.utc.iso8601, Time.zone.now.end_of_month.utc.iso8601]
      when 'two_months'
        [Time.zone.now.beginning_of_day.ago(2.months).utc.iso8601, Time.zone.now.end_of_day.utc.iso8601]
      when 'six_months'
        [Time.zone.now.beginning_of_day.ago(6.months).utc.iso8601, Time.zone.now.end_of_day.utc.iso8601]
      else
        # Check if it's a minute-based preset (parsable integer)
        minute_based_date_range(value)
      end
    end

    def minute_based_date_range(value)
      minutes = value.to_i
      return value unless minutes > 0 && value == minutes.to_s

      [Time.zone.now.ago(minutes.minutes).utc.iso8601, Time.zone.now.utc.iso8601]
    end
  end
end
