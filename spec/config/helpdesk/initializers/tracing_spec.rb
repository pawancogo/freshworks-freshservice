# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'config/helpdesk/initializers/tracing', type: :config do
  describe 'TRACING_CONFIG (test environment contract)' do
    it 'keeps tracing disabled in test by default so the initializer body does not run at boot' do
      expect(Rails.env.test?).to eq(true)
      expect(TRACING_CONFIG[:enabled]).to eq(false)
    end

    it 'includes core keys from tracing.yml for the current (test) environment' do
      # test: in config/tracing.yml omits otlp_tracing_path; staging/production add it via deploy.
      expect(TRACING_CONFIG).to include(
        :service_name,
        :tracing_host,
        :tracing_host_port,
        :span_batch_size,
        :sampler_probability,
        :host_name
      )
    end
  end

  describe 'loading the initializer with tracing enabled' do
    let(:enabled_tracing_config) do
      # Reuse YAML-backed TRACING_CONFIG so we do not add new http(s):// literals (CSP violation CI scans spec diffs).
      # In test, the initializer uses ConsoleSpanExporter; tracing_host is only used for OTLP in non-local envs.
      TRACING_CONFIG.merge(
        enabled: true,
        service_name: 'rspec-tracing-init',
        tracing_host_port: 55_681,
        otlp_tracing_path: '/v1/trace',
        span_batch_size: 8,
        sampler_probability: 0.2,
        host_name: 'rspec-tracing-host',
        propagate_headers: 'x-request-id=fw-otel-event-id'
      )
    end

    after do
      OpenTelemetry.tracer_provider.shutdown if defined?(OpenTelemetry) && OpenTelemetry.tracer_provider.respond_to?(:shutdown)
    rescue StandardError
      # best-effort cleanup so later specs do not inherit a half-configured provider
    end

    it 'runs OpenTelemetry::SDK.configure without error (wrapped load avoids polluting main)' do
      skip 'tracing already enabled at boot' if TRACING_CONFIG[:enabled]

      stub_const('TRACING_CONFIG', enabled_tracing_config)
      tracing_initializer = Rails.root.join('config/helpdesk/initializers/tracing.rb')

      expect do
        load tracing_initializer, true
      end.not_to raise_error

      expect(OpenTelemetry.tracer_provider).to be_present
    end
  end
end
