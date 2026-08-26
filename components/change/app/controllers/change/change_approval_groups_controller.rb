# frozen_string_literal: true

module Change
  class ChangeApprovalGroupsController < Itil::ApiApprovalGroupsController
    include Change::ChangeApprovalControllerConcern

    private

    def validate_filter_params
      super(%w(change_id))
    end

    def notification_type
      EmailNotification::CAB_MEMBER_NOTIFICATION
    end
  end
end
