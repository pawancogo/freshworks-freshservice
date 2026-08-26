# frozen_string_literal: true
module Asset
  module AssignmentHistoryHelper
    def user_assignment_history_pattern(assignment_histories, private_api = false)
      assignment_histories_json = []
      assignment_histories.each do |assignment_history|
        result = common_assignment_fields(assignment_history).merge(
          {
            asset_name: assignment_history.asset_name,
            managed_by_name: assignment_history.managed_by_name,
            managed_by_id: assignment_history.managed_by_id,
            asset_id: assignment_history.asset_display_id
          }
        )
        additional_fields = private_api ? { assigned_till: format_date(assignment_history.assigned_till) } : { unassigned_on: format_date(assignment_history.assigned_till) }
        result.merge!(additional_fields)
        assignment_histories_json << result
      end
      return { assignment_history: assignment_histories_json }.deep_stringify_keys
    end

    def asset_assignment_history_pattern(assignment_histories, private_api = false)
      assignment_histories_json = []
      assignment_histories.each do |assignment_history|
        result = common_assignment_fields(assignment_history).merge(
          {
            user_id: assignment_history.user_id,
            user_name: assignment_history.user_name
          }
        )
        additional_fields = private_api ? { user_avatar_url: assignment_history.user_avatar_url, assigned_till: format_date(assignment_history.assigned_till) } : { unassigned_on: format_date(assignment_history.assigned_till) }
        result.merge!(additional_fields)
        assignment_histories_json << result
      end
      return { assignment_history: assignment_histories_json }.deep_stringify_keys
    end

    private

    def common_assignment_fields(assignment_history)
      {
        id: assignment_history.id,
        created_at: format_date(assignment_history.created_at),
        updated_at: format_date(assignment_history.updated_at),
        assigned_on: format_date(assignment_history.assigned_on),
        assigned_by: assignment_history.assigned_by,
        assigned_by_name: assignment_history.assigned_by_name,
        unassigned_by: assignment_history.unassigned_by,
        unassigned_by_name: assignment_history.unassigned_by_name,
        assigned_by_source: assignment_history.assigned_by_source_name,
        unassigned_by_source: assignment_history.unassigned_by_source_name
      }
    end

    def format_date(date_val)
      date_val.iso8601 rescue nil
    end
  end
end
