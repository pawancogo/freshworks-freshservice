module Change::ApiChangeWindowConstants
  
  FILTER = %w(maintenance_window blackout_window itil_changes cab_meeting).freeze
  CHANGE_PLANNING_INDEX_FIELDS = %w(module filter start_date end_date data_hash workspace_id).freeze
  CHANGE_VIEW_LIMIT = 4
  CALENDAR_ALL_GROUPS = -1
  UNASSIGNED_AGENT = 0
end
