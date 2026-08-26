# frozen_string_literal: true

class Export::CustomReports::RequestObjects::Widget < Blueprinter::Base
  view :base do
    field :existingId do |widget, _options|
      widget[:existing_id]
    end
  end

  view :create do
    include_view :base

    field :title do |widget, _options|
      widget[:name].strip[0, 255]
    end

    field :meta do |_widget, _options|
      nil
    end

    field :resourceId do |_widget, options|
      options[:resource_id]
    end

    field :chartType do |widget, _options|
      widget[:chart_type]
    end

    field :measureUnit do |_widget, _options|
      nil
    end

    field :sortIndex do |_widget, _options|
      nil
    end

    field :imageName do |_widget, _options|
      nil
    end

    field :text do |_widget, _options|
      nil
    end

    field :searchWidgetEnabled do |_widget, _options|
      false
    end

    field :type do |_widget, _options|
      'CUSTOMIZED'
    end

    field :widgetType do |_widget, _options|
      'REPORT'
    end

    field :styling do |widget, _options|
      %w[pie donut].include?(widget[:chart_type]) ?
        {
          chart: {
            colors: [
              {
                type: 'PALETTE',
                color: [
                  {
                    key: 'palette1',
                    value: {
                      colors: %w[#EB8321 #F4B171 #00A35D #87D4B3 #A9A023 #DAD14D #0098A3 #5ECCD4 #BF1D47 #E27994 #586C7E #8D9FAF #A923A0 #D26ACC #795367 #B898A9 #4C6B6C #93B2B3 #1479EB #85BEFF]
                    },
                    active: true
                  }
                ]
              }
            ],
            custom: true
          },
          header: {
            color: 'rgba(17, 19, 21, 1)'
          },
          widget: {
            border: 'ALL',
            bgColor: 'rgba(255, 255, 255, 1)',
            opacity: 100,
            borderColor: 'rgba(230, 232, 235, 1)',
            borderStyle: '1',
            borderRadius: '4',
            borderWeight: '1'
          },
          padding: {
            top: '0',
            left: '0',
            right: '0',
            bottom: '0'
          },
          showHeader: true
        } :
        nil
    end

    field :interactiveConfig do |widget, _options|
      widget[:chart_type].eql?('line') ?
        [{
           type: 'groupBy',
           eqIndex: 1,
           sortIndex: 1
         }] :
        []
    end

    association :metrics, blueprint: Export::CustomReports::RequestObjects::Metric, view: :custom_report do |widget, _options|
      [widget]
    end

    field :sortLimit do |_widget, _options|
      0
    end

    association :nestedFilter, default: nil, blueprint: Export::CustomReports::RequestObjects::NestedFilter, view: :custom_report do |widget, _options|
      widget[:filter_hash].present? ? { filter_hash: widget[:filter_hash].reject { |filter|  filter[:metric_filter].to_s.to_bool }, module_name: widget[:module_name] } : nil
    end

    association :widgetSchedule, default: nil, blueprint: Export::CustomReports::RequestObjects::Schedule, view: :create do |widget, _options|
      widget[:schedule_params].present? ? { schedule: widget[:schedule_params], schedule_type_format: widget[:chart_type] } : nil
    end

    field :groupBy, default: [] do |widget, options|
      options["#{widget[:chart_type]}_metric_builder"].group_by_attributes
    end

    field :widgetSubscribes do |_widget, options|
      options[:widget_subscribes] || []
    end
  end

  view :edit do
    include_view :base
    association :widgetSchedule, unless: ->(widget, _options) { widget[:schedule_params].nil? }, blueprint: Export::CustomReports::RequestObjects::Schedule, view: :edit do |widget, _options|
      { schedule: widget[:schedule_params] }
    end
  end

  view :default_view do

    include_view :base

    field :title do |widget, _options|
      widget[:name]
    end

    field :meta do |_widget, _options|
      nil
    end

    field :resourceId do |_widget, options|
      options[:resource_id]
    end

    field :chartType do |widget, _options|
      widget[:chart_type]
    end

    field :measureUnit do |widget, _options|
      widget[:measure_unit] || nil
    end

    field :sortIndex do |widget, _options|
      widget[:sort_index] || nil
    end

    field :imageName do |_widget, _options|
      nil
    end

    field :text do |_widget, _options|
      nil
    end

    field :searchWidgetEnabled do |_widget, _options|
      false
    end

    field :type do |_widget, _options|
      'CUSTOMIZED'
    end

    field :widgetType do |_widget, _options|
      'REPORT'
    end

    field :styling do |widget, _options|

    end

    field :interactiveConfig do |_widget, _options|
      nil
    end

    association :metrics, blueprint: Export::CustomReports::RequestObjects::Metric, view: :default_view do |widget, _options|
      [widget[:metrics]]
    end

    field :sortLimit do |_widget, _options|
      0
    end

    association :nestedFilter, default: nil, blueprint: Export::CustomReports::RequestObjects::NestedFilter, view: :default_view do |widget, _options|
      widget[:nested_filter]
    end

    field :widgetSchedule do |_widget, _options|
      nil
    end

    field :groupBy, default: [] do |widget, _options|
      result = []
      if widget[:group_by].nil?
        result
      else
        params = {
          "attribute": {
            "id": widget[:group_by][:id],
            "label": null,
            "dataType": null,
            "attributeTypeValue": null,
            "measureUnit": null,
            "resource": null,
            "association": null,
            "unitType": null,
            "fetchCustom": false,
            "belongsTo": null,
            "parentAttributeId": null,
            "derivedFilterAttributes": null,
            "type": null,
            "dependantAttributeIds": null,
            "defaultDateAttribute": null,
            "isHistoricOrTimeSpent": false,
            "formula": null,
            "function": null,
            "physicalAttribute": null,
            "functions": null,
            "description": null,
            "isCustom": false,
            "formatType": null,
            "dynamicFiltersSupported": null,
            "dependant": false,
            "enumerated": false,
            "filterMandatory": false,
            "searchEnabled": false,
            "userDefined": false,
            "oneToManyCol": false
          },
          "unit": null,
          "limit": null,
          "buckets": null
        }
        params.merge!("association": {
          "1": {
            "label": null,
            "id": widget[:group_by][:association][:id],
            "resource": null,
            "name": null,
            "type": null,
            "associationFilterMap": null
          }
        }) if widget[:group_by][:association].present?
        result << params
      end

    end

    field :widgetSubscribes do |_widget, _options|
      []
    end
  end
end
