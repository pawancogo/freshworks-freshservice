# frozen_string_literal: true

module Cmdb
  class ApplicationController < ApiApplicationController
    include Cmdb::Engine.routes.url_helpers
  	private

    def engine_url_for
      cmdb_engine.url_for(only_path: false)
    end
  end
end
