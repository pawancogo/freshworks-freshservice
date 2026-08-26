# frozen_string_literal: true

module Contract
  class ApplicationController < ApiApplicationController
  	private

    def engine_url_for
      contract_engine.url_for(only_path: false)
    end
  end
end
