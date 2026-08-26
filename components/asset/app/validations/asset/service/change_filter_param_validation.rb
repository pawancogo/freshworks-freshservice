# frozen_string_literal: true
module Asset
  module Service
    class ChangeFilterParamValidation < Asset::AbstractFilterParamValidation
      def filter
        ::Change::Filter
      end

      def default_field_names
        %w(status priority impact due_by requester_id owner_id agent_id group_id department_id category sub_category
        item_category created_at updated_at planned_start_date planned_end_date asset_id change_type risk approval_status watcher_ids)
      end
    end
  end
end
