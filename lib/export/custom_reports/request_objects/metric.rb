# frozen_string_literal: true

class Export::CustomReports::RequestObjects::Metric < Blueprinter::Base
  view :custom_report do
    field :source do |_metric, options|
      {
        applicationId: options[:application_id],
        lastModifiedDate: nil,
        bundleId: nil,
        orgId: nil,
        tenantId: options[:tenant_id],
        portalUrl: nil,
        exportScheduleLimit: nil,
        name: nil,
        label: nil,
        active: true
      }
    end

    field :applicationId do |_metric, options|
      options[:application_id]
    end

    field :function do |_metric, _options|
      _options["#{_metric[:chart_type]}_metric_builder"].metric_function
    end

    field :selectColumn do |_metric, _options|
      _options["#{_metric[:chart_type]}_metric_builder"].metric_attributes
    end

    field :resource do |metric, options|
      options["#{metric[:chart_type]}_metric_builder"].fetch_metric_resource
    end

    field :label do |_metric, _options|
      _options["#{_metric[:chart_type]}_metric_builder"].metric_label
    end

    field :sortIndex do |_metric, _options|
      1
    end

    association :nestedFilter, blueprint: Export::CustomReports::RequestObjects::NestedFilter, view: :custom_report do |metric, _options|
      metric[:filter_hash].present? ? { filter_hash: metric[:filter_hash].reject { |filter| !(filter[:metric_filter].to_s.to_bool) }, module_name: metric[:module_name] } : nil
    end

    field :configs do |metric, _options|
      _options["#{metric[:chart_type]}_metric_builder"].config_attribute_ids
    end
  end

  view :default_view do
    field :source do |_metric, options|
      {
        applicationId: options[:application_id],
        lastModifiedDate: nil,
        bundleId: nil,
        orgId: nil,
        tenantId: options[:tenant_id],
        portalUrl: nil,
        exportScheduleLimit: nil,
        name: nil,
        label: nil,
        active: true
      }
    end

    field :applicationId do |_metric, options|
      options[:application_id]
    end

    field :function do |_metric, _options|

    end

    field :selectColumn do |_metric, _options|

    end

    field :resource do |_metric, _options|

    end

    field :label do |_metric, _options|

    end

    field :sortIndex do |_metric, _options|
      1
    end

    association :nestedFilter, blueprint: Export::CustomReports::RequestObjects::NestedFilter do |_metric, _options|
      nil
    end

    field :configs do |_metric, _options|
    end
  end
end
