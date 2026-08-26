# frozen_string_literal: true

if TRACING_CONFIG[:enabled]

  def fetch_configurator_options
    exporter = nil
    logger = nil

    if Rails.env.development? || Rails.env.test?
      require 'custom_logger'

      # To pass APP_VERSION to OTEL, start server using APP_VERSION=branch_name rail s

      exporter = OpenTelemetry::SDK::Trace::Export::ConsoleSpanExporter.new
      logger = CustomLogger.new(Rails.root.join('log', 'tracing.log'))
    else
      exporter = OpenTelemetry::Exporter::OTLP::Exporter.new(
        endpoint: "#{TRACING_CONFIG[:tracing_host]}:#{TRACING_CONFIG[:tracing_host_port]}#{TRACING_CONFIG[:otlp_tracing_path]}"
      )
      logger = Rails.logger
    end

    {
      'logger' => logger,
      'sampler' => OpenTelemetry::SDK::Trace::Samplers.parent_based(
        root: OpenTelemetry::SDK::Trace::Samplers.trace_id_ratio_based(
          TRACING_CONFIG[:sampler_probability]
        )
      ),
      'span_processor' => OpenTelemetry::SDK::Trace::Export::BatchSpanProcessor.new(
        exporter,
        max_export_batch_size: TRACING_CONFIG[:span_batch_size]
      )
    }
  end

  def fetch_service_name
    service_name = TRACING_CONFIG[:service_name]
    service_name = "#{service_name}_sidekiq_server" if ::Sidekiq.server?
    service_name = "#{service_name}_shoryuken_server" if ::Shoryuken.server?
    service_name
  end

  def fetch_app_version
    "#{ENV['APP_VERSION']}"
  end

  host_ip = Socket.ip_address_list.detect(&:ipv4_private?).try(:ip_address)
  configurator_options = fetch_configurator_options

  OpenTelemetry::SDK.configure do |c|
    c.logger = configurator_options['logger']

    c.use 'OpenTelemetry::Instrumentation::Rails'
    c.use 'OpenTelemetry::Instrumentation::Rack', {
      propagate_headers: TRACING_CONFIG[:propagate_headers] || ''
    }
    c.use 'OpenTelemetry::Instrumentation::ActionPack'
    c.use 'OpenTelemetry::Instrumentation::ActionView'
    c.use 'OpenTelemetry::Instrumentation::Mysql2', { db_statement: :include }
    c.use 'OpenTelemetry::Instrumentation::Redis', { db_statement: :include }
    c.use 'OpenTelemetry::Instrumentation::Dalli'
    c.use 'OpenTelemetry::Instrumentation::Ethon'
    c.use 'OpenTelemetry::Instrumentation::Net::HTTP'
    c.use 'OpenTelemetry::Instrumentation::Faraday'
    c.use 'OpenTelemetry::Instrumentation::Sidekiq'
    c.use 'OpenTelemetry::Instrumentation::Shoryuken' if TRACING_CONFIG[:shoryuken_enabled]
    c.use 'OpenTelemetry::Instrumentation::MetaErrors'
    if TRACING_CONFIG[:karafka_enabled]
      require 'middleware/karafka/configuration' # OTel Karafka instrumentation expects Middleware::Karafka to be defined
      c.use 'OpenTelemetry::Instrumentation::Karafka'
    end
    c.use 'OpenTelemetry::Instrumentation::Grpc'
    c.use 'OpenTelemetry::Instrumentation::ActiveSupport'

    # Add EnrichSpanProcessor FIRST for header propagation
    c.add_span_processor(OpenTelemetry::SDK::Trace::Export::EnrichSpanProcessor.new)

    # Add BatchSpanProcessor SECOND
    c.add_span_processor(configurator_options['span_processor'])
    # TODO: Based on runtime -
    # Append `_{web/sidekiq/rake/shoryuken}` to TRACING_CONFIG[:service_name]
    c.resource = OpenTelemetry::SDK::Resources::Resource.create(
      'host.ip' => host_ip,
      'host.name' => TRACING_CONFIG[:host_name],
      'service.name' => fetch_service_name,
      'application.version' => fetch_app_version,
      'rails.upgrade' => 'true'
    )
  end

  # Set sampler AFTER SDK.configure returns (real TracerProvider is installed then; inside the block it's still ProxyTracerProvider)
  OpenTelemetry.tracer_provider.sampler = configurator_options['sampler']
end
