# frozen_string_literal: true

module Karafka
  module Approval
    class ApprovalDestroyService < SyncService
      def call
        return unless Account.current.itsm_approval_reversesync?

        delete_approval(model)
      end

      private

      def delete_approval(model_properties)
        approval = Account.current.approvals.by_service_id_or_id(id: model_properties['id']).first
        approval&.delete
      end
    end
  end
end
