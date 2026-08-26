# frozen_string_literal: true

module Karafka
  module Approval
    class ApprovalUpdateService < SyncService
      include Karafka::Approval::ApprovalCommonServices

      attr_reader :approval
      def call
        @approval = ::Approval::Record::Base.call(response: transform_approval_model(model, associations))
        return unless supported_approvables
        trigger_mail_notifications
        notify_channels

        return unless Account.current.itsm_approval_reversesync? && !excluded_from_upsert?(@approval.approvable_type)

        upsert_approval(model, action_epoch)
      end
    end
  end
end
