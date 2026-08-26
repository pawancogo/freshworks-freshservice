# frozen_string_literal: true

module TimeTracking
  module Constants
    module TimeEntry
      include TimeTracking::Constants::Base
      DEFAULT_QUERY_PARAMS = "filter=%{filter}&parent_workable_id=%{parent_workable_id}&parent_workable_type=%{parent_workable_type}&workspace_id=%{workspace_id}"

      TIME_ENTRY_REST_API = {
        index: {
          method: 'get',
          rest_url: "time-entries?#{DEFAULT_QUERY_PARAMS}&executed_at=%{executed_at}&end_time=%{end_time}&next_token=%{next_token}&prev_token=%{prev_token}&page_size=%{page_size}&ts_approval_id=%{ts_approval_id}"
        },
        create: {
          method: 'post',
          rest_url: "time-entries",
          req_payload: :create_time_entry
        },
        update: {
          method: 'put',
          rest_url: "time-entries/%{id}",
          req_payload: :update_time_entry
        },
        show: {
          method: 'get',
          rest_url: "time-entries/%{id}"
        },
        destroy: {
          method: 'delete',
          rest_url: "time-entries/%{id}"
        },
        count: {
          method: 'get',
          rest_url: "time-entries/count?#{DEFAULT_QUERY_PARAMS}"
        },
        meta: {
          method: 'get',
          rest_url: "time-entries/meta?#{DEFAULT_QUERY_PARAMS}&executed_at=%{executed_at}&end_time=%{end_time}&ts_approval_id=%{ts_approval_id}"
        },
        base_meta: {
          method: 'get',
          rest_url: "time-entries/meta?#{DEFAULT_QUERY_PARAMS}"
        },
        bulk_update: {
          method: 'put',
          rest_url: 'time-entries/bulk-update'
        },
        non_paginated_index: {
          method: 'get',
          rest_url: "time-entries?#{DEFAULT_QUERY_PARAMS}"
        },
        running_timer: {
          method: 'get',
          rest_url: "time-entries?filter=active_timer&user_id=%{user_id}"
        }
      }

      DEFAULT_TIME_ENTRY_FILTER = :mine
      DEFAULT_PUBLIC_TIME_ENTRY_FILTER = :all
      TIME_ENTRY_FILTERS = %w(mine all active_timer workable_active_timers).freeze
      TASK_TYPE = 'Itil::ItTask'

      # Time tracking fields
      ESM_TIME_ENTRY_FIELDS = [
        :agent_id, :billable, :task_id, :note, :time_spent,
        :executed_at, :timer_running, { custom_fields: {} }
      ]
      MSP_TIME_ENTRY_FIELDS = ESM_TIME_ENTRY_FIELDS + %w(end_time work_type).freeze

      # Rename for TT consumption
      SANITISE_KEYS = {
        agent_id: :user_id,
        task_id: :it_task_id
      }

      BULK_UPDATE_ACTIONS = {
        merge: 'merge',
        stop_timers: 'closure',
        bulk_stop_timers: 'stop_timers',
        move_workspace: 'move_ws',
        parent_type_update: 'parent_type_update',
      }

      TT_MS_INDEX_FIELDS = %w(filter next_token prev_token executed_at end_time ts_approval_id).freeze

      STATUS_MAP = {
        1 => 'Draft',
        2 => 'Saved',
        3 => 'Pending approval',
        4 => 'Approved',
        5 => 'Rejected'
      }

      # For TimeEntriesConsumer
      WHITELISTED_PAYLOAD_TYPES = %w(timesheet_create timesheet_update).freeze
    end
  end
end
