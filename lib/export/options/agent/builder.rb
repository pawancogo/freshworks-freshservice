# frozen_string_literal: true

module Export
  module Options
    module Agent
      class Builder < Export::Options::ExportOptionsBuilder
        include ExportCsvUtil

        AGENT_EXPORT_PARAMS_EXPECTED_KEYS = %i[
          exported_fields
          all_agents
        ].freeze

        AgentExportParamsStruct = Struct.new(*AGENT_EXPORT_PARAMS_EXPECTED_KEYS, keyword_init: true)

        attr_reader :agent_export_params

        def initialize(agent_export_params)
          super(agent_export_params)
          @agent_export_params = AgentExportParamsStruct.new(agent_export_params.slice(*AGENT_EXPORT_PARAMS_EXPECTED_KEYS))
        end

        def build_columns
          export_fields = agent_export_params.exported_fields

          export_fields.collect do |label, name|
            field_hash = {}
            field_hash[:is_default] = !custom_field?(name)
            field_hash[:label] = unescape_html(label)
            field_hash[:name] = name
            field_hash
          end
        end

        def custom_fields
          @custom_fields ||= Account.current.contact_form.custom_contact_fields.pluck(:name)
        end

        def custom_field?(field_name)
          custom_fields.include?(field_name)
        end

        def build_filters
          [{ all_agents: agent_export_params.all_agents }]
        end

        def build_additional_options
          {
            workspace_id: ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
          }
        end
      end
    end
  end
end
