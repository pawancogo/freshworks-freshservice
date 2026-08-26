# frozen_string_literal: true
module Change
  module CalendarExport
    class Ics < Itil::CalendarExport::Ics
      include Change::CalendarExport::Helper

      private

      def fetch_module_conditions
        [
          { 'condition' => 'planned_start_date', 'operator' => 'is_before', 'value' => end_date, 'ff_name' => 'default' },
          { 'condition' => 'planned_end_date', 'operator' => 'is_after', 'value' => start_date, 'ff_name' => 'default' }
        ]
      end

      def itil_event(item)
        summary = "#CHN #{item.display_id} - #{item.subject}"
        { start: item.planned_start_date, end: item.planned_end_date, summary: summary, description: item.description }
      end
    end
  end
end
