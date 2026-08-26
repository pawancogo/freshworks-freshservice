# frozen_string_literal: true
module Seeds
  module Account
    module Itsm
      class MapGlobalFields < Seeds::BaseFixture
        CUSTOM_FORM_TYPES = [:change, :problem, :release].freeze

        def seed
          map_ticket_fields
          map_custom_form_fields
          map_change_analysis_fields
        end

        private

        def map_ticket_fields
          field_states = Helpdesk::TicketField::FIELD_STATES.dup
          mappings = current_account.ticket_fields.unscope(:includes, where: :state).where.not(field_type: 'default_workspace').where(state: [field_states[:active], field_states[:inactive]]).map do |field|
            Helpdesk::TicketFieldWsMapping.new(position: field.position, field_id: field.id, workspace_id: ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
          end
          Helpdesk::TicketFieldWsMapping.import! mappings, validate: false, on_duplicate_key_update: [:position, :field_id]
        end

        def map_custom_form_fields

          CUSTOM_FORM_TYPES.each do |type|
            mappings = current_account.send("#{type}_fields").unscope(:includes).where.not(field_type: 'default_workspace').include_inactive.map do |field|
              Itil::CustomFormFieldWsMapping.new(position: field.position, field_id: field.id, workspace_id: ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
            end
            Itil::CustomFormFieldWsMapping.import! mappings, validate: false, on_duplicate_key_update: [:position, :field_id]
          end
        end

        def map_change_analysis_fields
          mappings = current_account.change_planning_fields.unscope(:includes).map do |field|
            Itil::CustomFormFieldWsMapping.new(position: field.position, field_id: field.id, workspace_id: ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
          end
          Itil::CustomFormFieldWsMapping.import! mappings, validate: false, on_duplicate_key_update: [:position, :field_id]
        end
      end
    end
  end
end
