# frozen_string_literal: true

module TimeTracking
  module Actions
    module TimeEntryActions
      include TimeTracking::Constants::TimeEntry
      include TimeTracking::Actions::Base

      def time_sheets_exists?
        return itsm_time_sheets.exists? unless Account.current.advanced_time_tracking?
        tt_time_sheets_exists?
      end

      # this will return either true or false based on time entry availability.
      def tt_time_sheets_exists?
        response = perform_tt_service_call(self, :count)
        response[:count].to_i > 0
      end

      def tt_total_non_billable_hrs
        @time_sheets ||= perform_tt_service_call(self, :non_paginated_index)
        time_sheets = @time_sheets[:time_entries] if @time_sheets.present?
        total_seconds = 0
        time_sheets.each do |time_sheet|
          total_seconds += time_sheet[:time_spent].to_i if !time_sheet[:billable]
        end
        total_seconds
      end

      def tt_total_billable_hrs
        @time_sheets ||= perform_tt_service_call(self, :non_paginated_index)
        time_sheets = @time_sheets[:time_entries] if @time_sheets.present?
        total_seconds = 0
        time_sheets.each do |time_sheet|
          total_seconds += time_sheet[:time_spent].to_i if time_sheet[:billable]
        end
        total_seconds
      end

      def tt_time_tracked
        time_sheet_meta = perform_tt_service_call(self, :base_meta)
        time_sheet_meta[:total_time]
      end

      def tt_handle_merge_time_sheets(source_ticket_ids, updated_at)
        make_bulk_update_request(merge_time_sheets_request_body(source_ticket_ids, updated_at))
      end

      def tt_handle_stop_time_entry_timers
        make_bulk_update_request(stop_time_sheets_request_body)
      end

      def tt_handle_parent_workable_type_update(parent_workable_type, target_parent_workable_type)
        # in case of ticket unarchival,the 'from_association' will be different (a proxy model),
        # so we've to substitute it with actual model as sent during archival
        parent_workable_type = Archive::Core::Ticket::ARCHIVED_MODEL if parent_workable_type.eql?(Helpdesk::Archived::Ticket.to_s)

        make_bulk_update_request(parent_type_update_request_body(parent_workable_type, target_parent_workable_type))
      end

      def tt_handle_ws_update_for_timesheets
        make_bulk_update_request(move_ws_time_sheets_request_body)
      end

      def stop_timers_for_parent_workables(parent_workable_ids, parent_workable_type)
        request_body = stop_timers_bulk_request_body(parent_workable_ids, parent_workable_type)
        request_path = "#{TT_BASE_URI}/#{TIME_ENTRY_REST_API[:bulk_update][:rest_url]}"
        method_name = TIME_ENTRY_REST_API[:bulk_update][:method]
        make_tt_rest_call(request_path, method_name, request_body)
      end

      private

      # Performs a time tracking service call by constructing the request details
      # and making a REST call to the time tracking service.
      #
      # @param workable_object [Object] The object related to the time tracking operation.
      # @param action_type [Symbol] The type of action to be performed (e.g., :create, :update, :delete).
      # @param filter_name [String, nil] Optional filter name to refine the request details.
      # @return [Object] The response from the time tracking service call.
      def perform_tt_service_call(workable_object, action_type, filter_name = nil, request_body = {})
        request_path, request_method = construct_request_details(workable_object, action_type, filter_name)
        make_tt_rest_call(request_path, request_method, request_body)
      end

      # Constructs the request details for a time entry action.
      #
      # @param workable_object [Object] The object representing the parent entity for the time entry.
      #   It must respond to `display_id`, `class.name`, and `workspace_id`.
      # @param action_type [Symbol] The type of action to be performed (e.g., :create, :update, etc.).
      #   This is used to fetch the corresponding API details from `TIME_ENTRY_REST_API`.
      # @param filter_name [String, nil] The name of the filter to be applied. If nil, a default
      #   filter (`DEFAULT_PUBLIC_TIME_ENTRY_FILTER`) will be used.
      #
      # @return [Array<String, String>] An array containing the constructed request path as a string
      #   and the HTTP method name as a string (e.g., ['get', 'post']).
      def construct_request_details(workable_object, action_type, filter_name)
        filter = filter_name || DEFAULT_PUBLIC_TIME_ENTRY_FILTER
        request_api = TIME_ENTRY_REST_API[action_type]
        request_path = request_api[:rest_url] % {
          filter: filter,
          parent_workable_id: workable_object.display_id,
          parent_workable_type: workable_object.class.name,
          workspace_id: workable_object.workspace_id,
          id: workable_object.id
        }
        method_name  = request_api[:method]
        request_path = "#{TT_BASE_URI}/#{request_path}"
        [request_path, method_name]
      end

      def make_bulk_update_request(request_body)
        perform_tt_service_call(self, :bulk_update, nil, request_body)
      end

      def merge_time_sheets_request_body(source_ticket_ids, updated_at)
        {
          action: BULK_UPDATE_ACTIONS[:merge],
          payload: {
            target_parent_workable_id: display_id,
            target_parent_workable_db_id: id,
            source_parent_workable_ids: source_ticket_ids,
            parent_workable_type: self.class.name,
            parent_workable_ws_id: workspace_id,
            updated_at: updated_at.utc
          }
        }
      end

      def parent_type_update_request_body(parent_workable_type, target_parent_workable_type)
        {
          action: BULK_UPDATE_ACTIONS[:parent_type_update],
          payload: {
            parent_workable_id: display_id,
            parent_workable_type: parent_workable_type,
            target_parent_workable_type: target_parent_workable_type,
          }
        }
      end

      def stop_time_sheets_request_body
        {
          action: BULK_UPDATE_ACTIONS[:stop_timers],
          payload: {
            parent_workable_id: display_id,
            parent_workable_type: self.class.name,
            parent_workable_ws_id: workspace_id
          }
        }
      end

      def move_ws_time_sheets_request_body
        {
          action: BULK_UPDATE_ACTIONS[:move_workspace],
          payload: {
            parent_workable_id: display_id,
            parent_workable_type: self.class.name,
            parent_workable_ws_id: workspace_id
          }
        }
      end

      def stop_timers_bulk_request_body(parent_workable_ids, parent_workable_type)
        {
          action: BULK_UPDATE_ACTIONS[:bulk_stop_timers],
          payload: {
            parent_workable_ids: parent_workable_ids,
            parent_workable_type: parent_workable_type
          }
        }
      end

      def itsm_time_sheets
        all_time_sheets
        # is_a?(Helpdesk::Ticket) ? all_time_sheets : time_sheets // use this when TT service is extended for PCR modules
      end
    end
  end
end
