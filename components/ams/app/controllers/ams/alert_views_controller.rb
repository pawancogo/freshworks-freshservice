# frozen_string_literal: true

require_relative './application_controller'

module Ams
  class AlertViewsController < ApplicationController
    VIEW_PREFERENCES = %w(compact table).freeze
    DEFAULT_PREFERENCE = 'table'.freeze

    private_constant :VIEW_PREFERENCES, :DEFAULT_PREFERENCE

    def update_preference
      current_user.update_columns(text_uc01: current_user.text_uc01.deep_merge(agent_preferences: { alert_ui_preference: preference_param }))
      head :no_content
    end

    private

    def preference_param
      return params['view_preference'] if VIEW_PREFERENCES.include?(params['view_preference'])
      DEFAULT_PREFERENCE
    end
  end
end
