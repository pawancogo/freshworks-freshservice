# frozen_string_literal: true

module Karafka
  module Approval
    class ApprovalCreateService < SyncService
      include Karafka::Approval::ApprovalCommonServices

      attr_reader :approval
      def call
        @approval = ::Approval::Record::Base.call(response: transform_approval_model(model, associations))
        return unless supported_approvables
        trigger_mail_notifications
        notify_channels

        approvable = approval.approvable
        approvable.add_approvers_to_cc([approval.member.email])
        approvable.update_columns(cc_email: approvable.cc_email)

        return unless Account.current.itsm_approval_reversesync? && !excluded_from_upsert?(@approval.approvable_type)

        upsert_approval(model, action_epoch)
      end
    end
  end
end
