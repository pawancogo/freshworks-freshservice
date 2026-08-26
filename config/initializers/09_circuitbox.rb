
Circuitbox.configure do |config|
  config.default_notifier = Circuitbox::Notifier::Null.new
  config.default_timer = Circuitbox::Timer::Null.new
  config.default_circuit_store = Moneta.new(:Redis, backend: $redis_service, expires: 900)
end