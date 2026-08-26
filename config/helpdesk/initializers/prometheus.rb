unless EnvHelper.skip_prometheus?
  require 'prometheus_exporter'
  require 'prometheus_exporter/middleware'
  require 'prometheus_exporter/instrumentation'
  require 'prometheus_exporter/client'
   
  $prom_client = PrometheusExporter::Client.new;

  Rails.application.middleware.use PrometheusExporter::Middleware, instrument: :prepend
  # This reports stats per request like HTTP status and timings (sql, memcache, redis, queue)
  PrometheusExporter::Instrumentation::Process.start(type: "master")
end
