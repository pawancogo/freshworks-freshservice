# frozen_string_literal: true
module Itil
  class AdvancedExporter
    attr_reader :export_params, :export_type

    ADVANCED_ITIL_MODULES = %w(change release).freeze # Add Problem module when required.

    def initialize(export_params)
      @export_params = export_params
      @export_type = export_params[:export_type]
    end

    def export
      advance_filter_enabled? ? Itil::AdvancedItilExportWorker.new(export_params).perform : ::Export::ItilExporter.new(export_params).export
    end

    private

    def advance_filter_enabled?
      # legacy_export - when export triggered from leagcy ItilExportController.
      ADVANCED_ITIL_MODULES.include?(export_type) && export_params[:legacy_export].blank?
    end
  end
end
