# frozen_string_literal: true

module Ticket
  module TicketDataExport
    class TicketExportOptionsService < Export::Options::ExportOptionsService
      def self.source_key
        DataExport::EXPORT_TYPE[:ticket]
      end

      register_service

      def self.build_options(export_params)
        return {} unless export_params[:is_agent_portal]
        begin
          export_options_builder = Ticket::TicketDataExport::TicketExportOptionsBuilder.new(export_params)
          return export_options_builder.build_export_options
         rescue Exception => e
           Rails.logger.error("ERROR_BUILDING_OPTIONS_DURING_TICKET_EXPORT - #{e.message}")
           return {}
        end
      end

      # Return true on flag cleanup as base class returns false if we remove function
      def self.audit_enabled?
        true
      end

      def push_to_central_v2?
        options.present? && options[:is_agent_portal]
      end

      def should_validate_keys?
        super && options[:is_agent_portal]
      end

      def additional_keys
        [:filter_view, :columns_workspace, :workspace_id, :is_agent_portal]
      end
    end
  end
end
