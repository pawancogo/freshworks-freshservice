# frozen_string_literal: true

module ItilBusinessRule
  class ApplicationController < ApiApplicationController
    include ItilBusinessRule::Engine.routes.url_helpers

    private

    def engine_url_for
      itil_business_rule_engine.url_for(only_path: false)
    end

    def blueprint_options(view_name:, root_name: :business_rule, meta_info: nil)
      opts = { view: view_name, root: root_name }
      opts.merge!(meta_info) if meta_info.present?
      opts
    end
  end
end
