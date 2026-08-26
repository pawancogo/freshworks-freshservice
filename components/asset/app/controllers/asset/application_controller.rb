# frozen_string_literal: true

module Asset
  class ApplicationController < ApiApplicationController
    include Asset::Engine.routes.url_helpers
  	private

    def engine_url_for
      asset_engine.url_for(only_path: false)
    end
  end
end
