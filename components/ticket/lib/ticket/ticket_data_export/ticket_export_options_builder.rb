# frozen_string_literal: true

module Ticket
  module TicketDataExport
    class TicketExportOptionsBuilder < Export::Options::ExportOptionsBuilder
      include ExportCsvUtil

      TICKET_EXPORT_PARAMS_EXPECTED_KEYS = %i[
        export_fields
        custom_fields
        format
        selected_filter_view
        is_agent_portal
        ticket_state_filter
        date_filter
        start_date
        end_date
        workspace_id
      ].freeze

      TicketExportParamsStruct = Struct.new(*TICKET_EXPORT_PARAMS_EXPECTED_KEYS, keyword_init: true)

      attr_reader :ticket_export_params

      def initialize(ticket_export_params)
        super(ticket_export_params)
        @ticket_export_params = TicketExportParamsStruct.new(ticket_export_params.slice(*TICKET_EXPORT_PARAMS_EXPECTED_KEYS))
      end

      def build_columns
        export_fields = ticket_export_params.export_fields

        export_fields.collect do |name, label|
          field_hash = {}

          is_custom = custom_field?(name)
          field_hash[:is_default] = !is_custom
          is_custom ? field_hash[:label] = unescape_html(label) : field_hash[:name] = name

          field_hash
        end
      end

      def build_filters
        filters = []
        filters << ticket_state_filter
        filters
      end

      def get_format
        return 'csv' if ticket_export_params.format == 'csv'
        'xls' if ticket_export_params.format == 'xlsx'
      end

      def build_additional_options
        additional_options = {}

        additional_options[:filter_view] = ticket_export_params.selected_filter_view
        additional_options[:columns_workspace] = columns_workspace
        additional_options[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        additional_options[:is_agent_portal] = ticket_export_params.is_agent_portal

        additional_options
      end

      private

      def custom_field?(field_name)
        custom_fields = ticket_export_params.custom_fields
        custom_fields.is_a?(Hash) && custom_fields.key?(field_name)
      end

      def ticket_state_filter
        ticket_state_filter = {}

        ticket_state_filter[:name] = ticket_export_params.ticket_state_filter
        ticket_state_filter[:date_filter] = ticket_export_params.date_filter
        ticket_state_filter[:relative_time_filter] = relative_time_filter
        ticket_state_filter[:absolute_time_filter] = absolute_time_filter
        ticket_state_filter[:type] = TicketConstants::FILTER_TYPE.TIME_FILTER
        ticket_state_filter
      end

      def relative_time_filter
        TicketConstants::CREATED_BY_KEYS_BY_VALUE[ticket_export_params.date_filter] if ticket_export_params.date_filter != TicketConstants::CUSTOM_DATE_FILTER
      end

      def absolute_time_filter
        absolute_time_filter = {}
        return absolute_time_filter if ticket_export_params.date_filter != ::TicketConstants::CUSTOM_DATE_FILTER
        absolute_time_filter[:start_date] = ticket_export_params.start_date
        absolute_time_filter[:end_date] = ticket_export_params.end_date
        absolute_time_filter
      end

      def columns_workspace
        columns_workspace = {}
        return columns_workspace if Account.current.features_included?(:msp_plugin)

        workspace_id = columns_workspace_display_id
        return columns_workspace if workspace_id.nil?

        columns_workspace[:display_id] = workspace_id
        columns_workspace[:name] = Account.current.workspaces.find_by(display_id: workspace_id).name
        columns_workspace
      end

      def columns_workspace_display_id
        return Workspace::PRIMARY_WORKSPACE_DISPLAY_ID if Workspace.single_workspace_mode
        ticket_export_params.workspace_id
      end
    end
  end
end
