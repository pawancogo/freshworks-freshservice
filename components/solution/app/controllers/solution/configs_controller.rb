# frozen_string_literal: true

module Solution
  class ConfigsController < Solution::ApplicationController
    skip_before_action :load_object, only: %i[update index]
    skip_before_action :validate_filter_params, only: :index

    def update
      solution_article_config.update!(config: params[:config])
      head :ok
    end

    def index
      render_data({ config: solution_article_config.config })
    end

    private

    def solution_article_config
      @solution_article_config ||= current_config || new_config
    end

    def current_config
      current_account.configs.find_by(config_type: ::Config::TYPES[:solution_article])
    end

    def new_config
      current_account.configs.build(
        config_type: ::Config::TYPES[:solution_article],
        config: { status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:draft] }
      )
    end
  end
end
