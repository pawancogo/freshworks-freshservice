# frozen_string_literal: true
RSpec.describe CustomMetrics::Publisher do
  let(:metric_name) { :sample_metric }
  let(:options) { { value: 1, labels: { service: 'order' } } }

  before do
    stub_const('CustomMetrics::Publisher::DEFINED_CUSTOM_METRICS', {
      counter_metrics: { sample_metric: true },
      gauge_metrics: { sample_metric: true }
    })
  end

  describe '.publish_counter_metrics' do
    context 'when metric is defined' do
       before do
         allow(EnvHelper).to receive(:skip_prometheus?).and_return(false)
         allow($prom_client).to receive(:send_json)
       end

       it 'sends the counter metric to Prometheus' do
         expect($prom_client).to receive(:send_json).with({ type: 'custom', metric: metric_name }.merge(options))
         described_class.publish_counter_metrics(metric_name: metric_name, options: options)
       end

       context 'skip_prometheus is true' do
         it 'should not push the metrics' do
           allow(EnvHelper).to receive(:skip_prometheus?).and_return(true)
           expect($prom_client).not_to receive(:send_json)
           described_class.publish_counter_metrics(metric_name: metric_name, options: options)
         end
       end
     end

    context 'when metric is not defined' do
      it 'raises an error' do
        expect { described_class.publish_counter_metrics(metric_name: :undefined_metric) }
          .to raise_error('metrics not defined in custom_metrics_prometheus.yml')
      end
    end
  end

  describe '.publish_gauge_metrics' do
    context 'when metric is defined' do

      before do
        allow(EnvHelper).to receive(:skip_prometheus?).and_return(false)
        allow($prom_client).to receive(:send_json)
      end

      it 'sends the guage metric to Prometheus' do
        expect($prom_client).to receive(:send_json).with({ type: 'custom', metric: metric_name }.merge(options))
        described_class.publish_gauge_metrics(metric_name: metric_name, options: options)
      end

      context 'skip_prometheus is true' do
          it 'should not push the metrics' do
            allow(EnvHelper).to receive(:skip_prometheus?).and_return(true)
            expect($prom_client).not_to receive(:send_json)
            described_class.publish_gauge_metrics(metric_name: metric_name, options: options)
          end
        end
    end

    context 'when metric is not defined' do
      it 'raise an error' do
        expect { described_class.publish_gauge_metrics(metric_name: :undefined_metric) }
              .to raise_error('metrics not defined in custom_metrics_prometheus.yml')
      end
    end
  end

  describe '.create_span' do
    let(:span) { instance_double(OpenTelemetry::Trace::Span) }

    it 'creates a span and yield a block' do
      expect(OpenTelemetry.tracer_provider.tracer).to receive(:in_span)
           .with(metric_name, attributes: options.as_json)
           .and_yield

      result = described_class.create_span(metric_name: metric_name, attributes: options) { 'block result' }
      expect(result).to eq('block result')
    end

    it 'creates a span with nil attributes' do
      expect(OpenTelemetry.tracer_provider.tracer).to receive(:in_span)
           .with(metric_name, attributes: nil)
           .and_yield

      result = described_class.create_span(metric_name: metric_name, attributes: nil) { 'block result' }
      expect(result).to eq('block result')
    end
  end

  describe '.add_span_attributes' do
    let(:span) { instance_double(OpenTelemetry::Trace::Span) }
    it 'add attributes to an current span' do
      allow(OpenTelemetry::Trace).to receive(:current_span).and_return(span)
      expect(span).to receive(:add_attributes).with(options.as_json)
      described_class.add_span_attributes(attributes: options)
    end
  end
end
