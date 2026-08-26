# frozen_string_literal: true
module Change
  module CalendarExport
    module Helper
      CHANGE_EXPORT_ORDER_BY = 'planned_start_date'
      ES_PER_PAGE = 100

      private

      def additional_params
        { search_preload_models: Change::ChangeEventHelper::CHANGE_INFO_PRELOAD, type: 'CHANGE', per_page: ES_PER_PAGE, page: 1, wf_order: CHANGE_EXPORT_ORDER_BY, wf_order_type: ApiSearchConstants::EXPORT_SORT_DIRECTION }.deep_freeze
      end
    end
  end
end
