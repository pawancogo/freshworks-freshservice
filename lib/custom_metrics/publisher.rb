# frozen_string_literal: true
module CustomMetrics
  class Publisher
    DEFINED_CUSTOM_METRICS = YAML.load_file(::Rails.root.join('config/custom_metrics_prometheus.yml')).deep_symbolize_keys!
    class << self
      def publish_counter_metrics(metric_name:, options: {})
        raise 'metrics not defined in custom_metrics_prometheus.yml' unless DEFINED_CUSTOM_METRICS[:counter_metrics].key?(metric_name.to_sym)
        $prom_client.send_json(construct_hash(metric_name, options)) unless EnvHelper.skip_prometheus?
      end

      def publish_gauge_metrics(metric_name:, options: {})
        raise 'metrics not defined in custom_metrics_prometheus.yml' unless DEFINED_CUSTOM_METRICS[:gauge_metrics].key?(metric_name.to_sym)
        $prom_client.send_json(construct_hash(metric_name, options)) unless EnvHelper.skip_prometheus?
      end

      def create_span(metric_name: , attributes: {})
        OpenTelemetry.tracer_provider.tracer.in_span(metric_name, attributes: attributes&.as_json) do
          yield
        end
      end

      def add_span_attributes(attributes: {})
        OpenTelemetry::Trace.current_span.add_attributes(attributes.as_json)
      end

      private

      def construct_hash(metric_name, options)
        {type: 'custom', metric: metric_name}.tap do |metric_hash|
          metric_hash.merge!(options)
        end
      end
    end
  end
end
