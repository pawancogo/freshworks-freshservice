# frozen_string_literal: true
module ServiceCatalog
  class ApplicationController < ApiApplicationController
    before_action { |c| c.requires_feature :service_catalog }

    private

    def engine_url_for
      service_catalog_engine.url_for(only_path: false)
    end
  end
end
