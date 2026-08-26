# frozen_string_literal: true
# adding sidekiq middleware tracing here since the changes added in sidekiq.rb is overridden by tracing.rb
require Rails.root.join('lib/middleware/sidekiq/server/account_tracing_middleware')
Sidekiq.configure_server do |config|
  config.server_middleware do |chain|
    chain.add Middleware::Sidekiq::Server::AccountTracingMiddleware
  end
end
require Rails.root.join('lib/middleware/shoryuken/server/account_tracing_middleware')
Shoryuken.configure_server do |config|
  config.server_middleware do |chain|
    chain.add Middleware::Shoryuken::Server::AccountTracingMiddleware
  end
end
