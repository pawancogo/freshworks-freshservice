# frozen_string_literal: true

module Billing
  class ApplicationController < ApiApplicationController
  	private

    def engine_url_for
      billing_engine.url_for(only_path: false)
    end
  end
end
