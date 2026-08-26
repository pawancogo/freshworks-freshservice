# frozen_string_literal: true

module SkillCore
  class ApplicationController < ApiApplicationController
    private

    def engine_url_for
      skill_core_engine.url_for(only_path: false)
    end
  end
end
