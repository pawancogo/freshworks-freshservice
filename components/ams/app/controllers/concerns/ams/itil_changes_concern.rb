# frozen_string_literal: true
module Ams
  module ItilChangesConcern
    extend ActiveSupport::Concern

    private

    def change_window_valid?(itil_change)
      change_window = itil_change.change_window
      return false unless change_window

      change_window.maintenance_window? &&
        change_window.alert_suppression? &&
        can_suppress_alert?(alert_occurrence_time, change_window)
    end

    def can_suppress_alert?(timestamp, change_window)
      mw_start_date = change_window.start_time
      mw_end_date = change_window.end_time
      timestamp.between?(mw_start_date, mw_end_date)
    end

    def parse_ids_in_params
      %w[asset_ids device_ids resource_ids businessapp_ids].each do |key|
        params[key] = params[key].split(',').map(&:strip).map(&:to_i) if params[key].present? && params[key].is_a?(String)
      end
    end

    def validate_open_changes_params
      validator = Ams::ItilChangesValidation.create(params)
      render_errors(validator.errors, validator.error_options) unless validator.valid?(action)
    end
  end
end
