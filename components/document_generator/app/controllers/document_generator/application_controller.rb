# frozen_string_literal: true

module DocumentGenerator
  class ApplicationController < ApiApplicationController
    private

    def engine_url_for
      document_generator_engine.url_for(only_path: false)
    end
  end
end
