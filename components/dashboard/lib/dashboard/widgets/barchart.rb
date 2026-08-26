# frozen_string_literal: true

module Dashboard::Widgets
  class Barchart < EsWidget
    ERROR_OPTIONS = { fields: 'filter_id' }

    private

    def preview_trend(options)
      [{ id: nil, view: options[:filter_id], category: options[:category], module_type: options[:module_type].to_i , workspace_id: options[:workspace_id], sub_module_type: options[:sub_module_type], options: options[:options] }]
    end

    def fetch_count
      begin
        count_result = Dashboard::Widgets::SearchServiceTrendCount.new(search_count_options).fetch_count
        count_result = parse_aggregate_result(count_result)
      rescue => e
        Rails.logger.error("Error in barchart fetch_count: #{e.message} backtrace: #{e.backtrace.join("\n")}")
        NewRelic::Agent.notice_error(e)
        count_result = Dashboard::Widgets::TrendCount.new(false, trend_count_options).fetch_count_for_es_widgets
        count_result.as_json
      end
      warning_widgets(count_result, 'es_widget')
    end

    def parse_aggregate_result(count_result)
      results = {}
      @widget_trends.each_with_index do |trend, i|
        module_url = parse_module_url(trend)
        module_name = MODULE_TYPE_VS_STR_NAME[trend[:module_type]]
        if module_name.eql?('onboarding') || module_name.eql?('offboarding')
          return {} unless %w(status requester_id).include?(trend[:category])
          category_label = trend[:category].eql?('status') ? I18n.t('dashboard.widget.onbofb.status') : I18n.t('dashboard.widget.onbofb.initiated_by')
          result = barchart_response_onb_ofb_journey(trend, module_url, count_result, module_name, category_label)
        elsif module_name.eql?('journey')
          return {} unless Dashboard::Constants::SPECIAL_CATEGORIES['journey'].include?(trend[:category])
          category_label = get_journey_category_label(trend)
          result = barchart_response_onb_ofb_journey(trend, module_url, count_result, module_name, category_label)
        elsif module_name.eql?('task') && Account.current.itsm_task_search?
          group_by_field = @agg_options[i]['group_by_field']
          result = barchart_response_task(trend, module_url, count_result, module_name, group_by_field)
        else
          @form_field = get_form_field(trend[:category], trend[:module_type], trend[:view])
          result = { filter_type: trend[:view],
                    category_type: fetch_category_type(module_name, @form_field, trend[:category]),
                    category_label: @form_field.translated_label,
                    field_type: @form_field.field_type,
                    items_count: count_result['total'],
                    module_url: module_url,
                    module_type: module_name.pluralize,
                    default_field: @form_field.is_default_field?,
                    datasource: @form_field.data_source }
          result[:chart_details] = parse_aggs_result(count_result, @agg_options[i]['group_by_field'], module_name)
        end
        results = (trend[:id] ? { trend[:id] => result } : result)
      end
      results
    end

    def barchart_response_task(trend, module_url, count_result, module_name, group_by_field)
      category = trend[:category]
      category_label = fetch_task_category_label(category, trend[:module_type], trend[:view])
      { filter_type: trend[:view],
        category_type: category,
        category_label: category_label,
        default_field: task_default_field?(category),
        items_count: count_result['total'],
        module_url: module_url,
        module_type: module_name.pluralize,
        chart_details: parse_aggs_result(count_result, group_by_field, module_name)
      }
    end

    def barchart_response_onb_ofb_journey(trend, module_url, count_result, module_name, category_label)
      { filter_type: trend[:view],
        category_type: trend[:category],
        category_label: category_label,
        options: trend[:options],
        items_count: count_result['total'],
        module_url: module_url,
        module_type: module_name.pluralize,
        chart_details: parse_aggs_result(count_result, @agg_options[i]['group_by_field'], module_name)
      }
    end

    class << self
      include Dashboard::Widgets::WidgetConfigValidationMethods

      def valid_config?(options)
        validate_filter_id_and_type(options[:filter_id], options[:module_type].to_i) ? true : ERROR_OPTIONS
      end
    end
  end
end
