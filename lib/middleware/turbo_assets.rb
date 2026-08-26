# frozen_string_literal: true

# Bypass other middlewares in dev environment if a static asset has already been downloaded
# This will reduce the DB/cache calls that are made in the other middleware and will end up
# making the app server faster.
# Reference - https://github.com/discourse/discourse/blob/a5c21a92b2890dcbc75be8fa8610683b95f9402c/lib/middleware/turbo_dev.rb
module Middleware
  class TurboAssets
    def initialize(app, settings = {})
      @app = app
    end

    def call(env)
      is_asset = (env['REQUEST_PATH'] =~ %r{^#{Rails.application.config.assets.prefix}/})

      # If "Disable cache" is enabled in developer tools, If-None-Match header wouldnt be sent
      if (etag = env['HTTP_IF_NONE_MATCH']) && is_asset
        name = $'
        etag = etag.delete "\""
        asset = Rails.application.assets.find_asset(name)
        return [304, {}, []] if asset && asset.digest == etag
      end

      status, headers, response = @app.call(env)
      headers['Cache-Control'] = 'no-cache' if is_asset
      [status, headers, response]
    end
  end
end
