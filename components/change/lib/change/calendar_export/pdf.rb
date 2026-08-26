# frozen_string_literal: true
module Change
  module CalendarExport
    class Pdf < Itil::CalendarExport::Pdf
      include Change::CalendarExport::Helper

      private

      def fetch_module_conditions
        [
          { 'condition' => 'workspace_id', 'operator' => 'is', 'value' => fetch_workspace_id, 'ff_name' => 'default' },
          { 'condition' => 'planned_start_date', 'operator' => 'is_before', 'value' => end_date, 'ff_name' => 'default' },
          { 'condition' => 'planned_end_date', 'operator' => 'is_after', 'value' => start_date, 'ff_name' => 'default' }
        ]
      end

      def fetch_workspace_id
        workspace_id.presence || User.current.user_workspaces_exclude_global(:view_changes).map(&:display_id)
      end
    end
  end
end
