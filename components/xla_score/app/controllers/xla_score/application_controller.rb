# frozen_string_literal: true

module XlaScore
  class ApplicationController < ApiApplicationController
    private

    def engine_url_for
      xla_score_engine.url_for(only_path: false)
    end
  end
end
