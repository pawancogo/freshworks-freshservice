# frozen_string_literal: true

module Export
  module Options
    module Requester
      class Service < Export::Options::ExportOptionsService
        def self.source_key
          DataExport::EXPORT_TYPE[:contact]
        end

        register_service

        def self.build_options(export_params)
          return {} unless Account.current.er_req_export_audit_log?
          begin
            export_options_builder = Export::Options::Requester::Builder.new(export_params)
            return export_options_builder.build_export_options
          rescue Exception => e
            Rails.logger.error("ERROR_BUILDING_OPTIONS_DURING_REQUESTER_EXPORT - #{e.message}")
            return {}
          end
        end

        # Return true on flag cleanup as base class returns false if we remove function
        def self.audit_enabled?
          Account.current.er_req_export_audit_log?
        end

        def push_to_central_v2?
          Account.current.er_req_export_audit_log?
        end

        def additional_keys
          [:workspace_id]
        end
      end
    end
  end
end
