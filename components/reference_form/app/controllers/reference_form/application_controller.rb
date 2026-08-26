# frozen_string_literal: true

module ReferenceForm
  class ApplicationController < ApiApplicationController
    private

    def engine_url_for
      reference_form_engine.url_for(only_path: false)
    end
  end
end
