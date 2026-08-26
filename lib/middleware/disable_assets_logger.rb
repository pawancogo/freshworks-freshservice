# frozen_string_literal: true

module Middleware
  class DisableAssetsLogger
    def initialize(app)
      @app = app
    end

    def call(env)
      Rails.logger.level = Logger::ERROR if env['PATH_INFO'].starts_with?("/assets/") || env['PATH_INFO'].starts_with?("/a/assets/")
      @app.call(env)
    ensure
      Rails.logger.level = Logger::DEBUG
    end
  end
end
