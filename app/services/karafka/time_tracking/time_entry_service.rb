# frozen_string_literal: true

module Karafka
  module TimeTracking
    class TimeEntryService < SyncService
      include Va::Observer::CommonWorkflowUtil

      def call
        get_model_changes
        return unless user_present?(WORKFLOW) && Account.current.workflow_feature_enabled?
        enqueue_workflow_job
      end

      private

      def enqueue_workflow_job
        evaluate_on_id = payload.dig('model_properties', 'workable_id')
        doer_id = system_trigger? ? system_user_id : payload.dig('model_properties', 'user_id')
        enqueue_ticket_worker(@model_changes, evaluate_on_id, doer_id, 'Helpdesk::Ticket'.freeze)
      end

      def transaction_include_any_action?(actions)
        actions.any? do |action|
          case action
          when :create
            event.include?('create')
          when :destroy
            event.include?('destroy')
          when :update
            event.include?('update')
          end
        end
      end

      def get_model_changes
        return if payload.dig('model_properties', 'workable_type') != 'Helpdesk::Ticket'
        central_model_changes = payload.dig('changes', 'model_changes')
        return if central_model_changes.blank?

        time_spent_change = central_model_changes['time_spent']
        return if time_spent_change.nil?

        from, to = time_spent_change
        @model_changes = get_filtered_changes(from, to) # to mimic the update_observer_events in components/ticket/app/models/helpdesk/time_sheet.rb
      end

      def get_filtered_changes(from, to)
        model_changes = {}

        if from.nil?
          model_changes[:time_sheet_action] = :added unless to == 0
        elsif from == 0
          model_changes[:time_sheet_action] = :added
        else
          model_changes[:time_sheet_action] = :updated
        end

        model_changes
      end

      def account_id
        Account.current.id
      end
    end
  end
end
