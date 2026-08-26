# frozen_string_literal: true

module Task
  class ApplicationController < ApiApplicationController
    private

    def engine_url_for
      task_engine.url_for(only_path: false)
    end
  end
end
