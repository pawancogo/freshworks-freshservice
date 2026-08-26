# frozen_string_literal: true

module Dashboard::Widgets
  class Scorecard < EsWidget
    ERROR_OPTIONS = { fields: 'filter_id' }

    private

    def fetch_count
      begin
        count_result = Dashboard::Widgets::SearchServiceTrendCount.new(trend_count_options).fetch_count
        count_result = parse_aggregate_result(count_result)
      rescue => e
        NewRelic::Agent.notice_error(e)
        Rails.logger.error("Error in scorecard fetch_count: #{e.message} backtrace: #{e.backtrace.join("\n")}")
        count_result = Dashboard::Widgets::TrendCount.new(false, trend_count_options).fetch_count_for_es_widgets
        count_result.as_json
      end
      warning_widgets(count_result, 'es_widget')
    end

    def parse_aggregate_result(response)
      @widget_trends.each_with_object({}) do |counter_type, type|
        module_url = parse_module_url(counter_type)
        score_card_details = response['total'] || response['results'][counter_type.to_s]['total']
        if counter_type[:id].nil?
          type.merge!({ count: score_card_details, module_url: module_url })
        else
          type.merge!({ "#{counter_type[:id]}" => { count: score_card_details, module_url: module_url } })
        end
      end
    end

    def preview_trend(options)
      # nil to accommodate for the preview call for scorecard widget
      [{ id: nil, view: options[:filter_id], module_type: options[:module_type], sub_filter_id: options[:sub_filter_id], sub_module_type: options[:sub_module_type] }]
    end

    class << self
      include Dashboard::Widgets::WidgetConfigValidationMethods

      def valid_config?(options)
        validate_filter_id_and_type(options[:filter_id], options[:module_type].to_i) ? true : ERROR_OPTIONS
      end
    end
  end
end
