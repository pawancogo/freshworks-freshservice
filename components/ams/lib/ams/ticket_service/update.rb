# frozen_string_literal: true

module Ams
  class TicketService
    class Update < Ams::TicketService::Base
      include WorkflowActionTransformer
      include Helpdesk::TagMethods

      attr_reader :ticket, :meta

      def initialize(params, ticket, meta)
        @params = params
        @current_account ||= ::Account.current
        @ticket = ticket
        @meta = meta.to_h
      end

      def call
        update_ticket
        update_schema_less_ticket
        enqueue_incident_asset_association_worker
      end

      private

      def update_ticket
        if alert_automator_enabled?
          update_ticket_with_system_changes
        else
          ticket.update(ticket_params) if update_ticket?
        end
      end

      def update_schema_less_ticket
        return unless @params.key?(:alerts_attached)

        ticket.alerts_info = {
          attached: @params[:alerts_attached]
        }
        ticket.schema_less_ticket.save(validate: false)
      end

      def enqueue_incident_asset_association_worker
        return if @params[:assets].blank?

        SidekiqWorker.enqueue(Ams::IncidentAssetAssociationWorker, { ticket_id: ticket.id, assets: @params[:assets].presence }) if @params[:assets][:id].present? || @params[:assets][:hostname].present?
      end

      def ticket_params
        @ticket_params ||= if alert_automator_enabled?
          super
        else
          @params.slice(:status, :priority)
        end
      end

      # TODO: Ams - Alert Rules Cleanup
      def update_ticket?
        (ticket_params[:priority].present? && ticket_params[:priority] >= ticket.priority) || ticket_params[:status].present?
      end

      def update_ticket_with_system_changes
        ticket.assign_attributes(ticket_params) if ticket_params.present?
        handle_ticket_custom_fields(ticket)
        handle_workflow_actions(ticket)
        build_notes(ticket, note_params)

        # The `tag_names=` method, by default, replaces existing tags.
        # To retain existing tags, `update_tags` method is used.
        update_tags(tag_params, false, ticket) if tag_params.present?
        set_system_changes(ticket, parse_alert_automator_system_changes(ticket, alert_workflow[:changes])) if alert_workflow.present?
        ticket.save_ticket
      end

      # Overriding build_note from NoteHelper inorder to add system_changes
      def build_note(ticket_obj, note)
        note = super(ticket_obj, note)
        set_system_changes(note) if alert_workflow.present?
      end

      # Display alert workflow details in ticket activities when the ticket is updated via alert workflows.
      # These system changes are requried to achieve it.
      def set_system_changes(obj, changes = {})
        obj.system_changes = {
          automation: { type: Va::Config::ALERT_WORKFLOW },
          rule: alert_workflow.slice(:id, :name, :workspace_id, :properties).tap do |hsh|
            hsh[:changes] = changes
          end
        }
      end

      def alert_workflow
        @alert_workflow ||= meta.present? ? meta[:workflow] : nil
      end

      def alert_automator_enabled?
        @alert_automator_enabled ||= Ams::AlertWorkflowUtil.alert_automator_only_account?
      end

      # Filter out blank/empty tag values to prevent validation errors
      # This prevents issues when workflow sends empty tag values like ["", "valid_tag", "   "]
      def update_tags(tag_list, remove_tags, item)
        # Filter out blank/empty tag values to prevent validation errors
        tag_list = tag_list.split(',') if tag_list.is_a?(String)
        new_tag_list = tag_list.map(&:strip).reject(&:blank?)
        super(new_tag_list, remove_tags, item)

        # Filter out empty tags from alert_workflow changes before generating system changes
        alert_workflow[:changes] = filter_empty_tags_from_workflow_changes(alert_workflow[:changes]) if alert_workflow.present?
      end

      # Filter out blank/empty tag values from workflow changes to prevent showing them in activity
      # Handles cases like:
      # - values: [""] (array with empty string)
      # - values: [] (empty array)
      # - values: ["", "valid", "  "] (mixed array)
      def filter_empty_tags_from_workflow_changes(changes)
        return changes unless changes.is_a?(Array)

        changes.filter_map do |change|
          if change[:name] == 'add_tag'
            # Skip if values is nil, empty array, or contains only blank strings
            filtered_values = Array.wrap(change[:values]).map { |v| v.to_s.strip }.reject(&:blank?)

            # Skip this change entirely if no valid tags remain
            next if filtered_values.empty?

            # Return the change with filtered values
            change.merge(values: filtered_values)
          else
            change
          end
        end
      end
    end
  end
end
