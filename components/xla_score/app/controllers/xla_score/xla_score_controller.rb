# frozen_string_literal: true

module XlaScore
  class XlaScoreController < ApplicationController
    include XlaScore

    skip_before_action :build_object, :load_object, :before_load_object, :after_load_object
    before_action :check_feature_flag
    before_action :validate_score_level_params, only: [:update_score_level]

    def score_level
      @response_data = ::XlaScore::XlaScoreBlueprint.render_as_hash(
        { xla_score_levels: score_levels },
        view: :score_level
      )
      render '/response'
    end

    def update_score_level
      config = current_account.configs.find_or_initialize_by(config_type: ::Config::TYPES[:xla])
      config.config = { 'xla_score_levels' => permitted_levels }
      config.save!

      @response_data = ::XlaScore::XlaScoreBlueprint.render_as_hash(
        {
          xla_score_levels: score_levels,
          created_at: config.created_at,
          updated_at: config.updated_at
        },
        view: :score_level_settings
      )
      render '/response'
    end

    private

    def check_feature_flag
      head :not_found unless current_account.itsm_ticket_xla_policy?
    end

    def update_params
      params.require(:xla_score_levels).permit(
        poor: %i[lower_bound upper_bound],
        average: %i[lower_bound upper_bound],
        good: %i[lower_bound upper_bound],
        excellent: %i[lower_bound upper_bound]
      )
    end

    def validate_score_level_params
      validator = ::XlaScore::XlaScoreLevelValidation.new(xla_score_levels: permitted_levels)
      return if validator.valid?

      @response_data = { errors: validator.errors.full_messages }
      render '/response', status: :bad_request
    end

    def permitted_levels
      @permitted_levels ||= update_params.to_h
    end
  end
end
