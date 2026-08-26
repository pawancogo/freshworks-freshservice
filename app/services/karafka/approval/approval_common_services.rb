# frozen_string_literal: true

module Karafka
  module Approval
    module ApprovalCommonServices
      include ServiceBot::Notifications::CommonNotificationMethods

      NOTIFICATION_TYPE = {
        'Itil::Change' => EmailNotification::CAB_MEMBER_NOTIFICATION,
        'Helpdesk::Ticket' => EmailNotification::SERVICE_REQUEST_APPROVAL,
        'Helpdesk::PostIncidentReport' => EmailNotification::PIR_APPROVAL,
        'JourneyRequestActivity' => EmailNotification::JRN_ACTIVITY_APPROVAL
      }
      JOURNEY_REQUEST_ACTIVITY_MODEL = 'JourneyRequestActivity'.freeze

      NOTIFICATION_BY_MODULE = {
        'Helpdesk::Ticket' => :sr_approval,
        'Itil::Change' => :change_approval
      }

      ID_COL_MAPPING = {
        id: :service_id,
        product_id: :id
      }

      ACTION_EPOCH_REDIS_KEY = 'approval_service_actn_epoc_%{account_id}_%{approval_id}'

      # Approvable types that skip reverse-sync upsert. Extend this array to exclude more types.
      APPROVABLES_EXCLUDED_FROM_UPSERT = [JOURNEY_REQUEST_ACTIVITY_MODEL].freeze

      # Approvable types that skip wf_resumption. Extend this array to exclude more types.
      APPROVABLES_EXCLUDED_FROM_WF = [JOURNEY_REQUEST_ACTIVITY_MODEL].freeze

      def trigger_mail_notifications
        notify_watchers unless @approval.not_default_template?
        notifying_approval_members if @approval.not_default_template?
      end

      def notify_channels
        return unless notify_channels?
        run_through_channels(config_name: config_name, notify_to: @approval.member, options: { type: :approval_notification }) if valid_approver?(@approval.member)
        run_through_channels(config_name: config_name, notify_to: @approval.delegatee, options: { type: :approval_notification }) if valid_approver?(@approval.delegatee)
      end

      def notify_watchers
        # If an auto-approval is initiated via workflow, first the Approval is created and another API is made to change it to Approved. This is done for parallel approvals
        # to avoid multiple approval chain creation. Hence when the consumer receives the approval_create payload for an AutoApproval, mail notification should not be initiated
        return unless (@approval.approval_requested? && is_status_changed? && !@approval.try(:skip_notification)) || (@approval.approval_peer_responded? && is_created_at_changed?) || @approval.reminder
        notification = NOTIFICATION_TYPE[@approval.approvable_type] || EmailNotification::SERVICE_REQUEST_APPROVAL
        Itil::Notifier.send_with_sidekiq(
          :notify_approval_member,
          notification, @approval, @approval.try(:email_content), nil, @approval.try(:from)
        )
        return unless @approval.delegatee_id

        Itil::Notifier.send_with_sidekiq(
          :notify_approval_member_delegatee, @approval,
          @approval.try(:from), @approval.try(:email_content), @approval.try(:default_template)
        )
      end

      def notifying_approval_members
        notification = NOTIFICATION_TYPE[@approval.approvable_type] || EmailNotification::SERVICE_REQUEST_APPROVAL
        Itil::Notifier.send_with_sidekiq(
          :notify_approval_member_for_non_default_template,
          @approval, notification, @approval.try(:from), @approval.try(:description) || @approval.try(:email_content),
          @approval.try(:email_subject), @approval.try(:default_template)
        )
        return unless @approval.delegatee_id

        Itil::Notifier.send_with_sidekiq(
          :notify_approval_member_delegatee, @approval, @approval.try(:from),
          @approval.try(:email_subject), @approval.try(:default_template)
        )
      end

      %w[status approval_type created_at user_id].each do |mod|
        define_method("is_#{mod}_changed?") { @model_changes.key?(mod) }
      end

      def supported_approvables
        Itil::Approval::ITIL_APPROVABLES.include?(@approval.approvable_type)
      end

      def transform_approval_model(model, associations)
        status_hash = model['approval_status']
        model['approval_status'] = status_hash['id']
        model['token'] = model['delegatee_token']
        model['approvable_id'] = associations['approvable']['id'] if associations['approvable']
        model
      end

      def notify(job_input, channel_type)
        SidekiqWorker.enqueue(ServiceBot::ServiceBotNotificationsWorker, {
          config_name: job_input[:config_name],
          object_id: @approval.id,
          channel_type: channel_type,
          options: job_input[:options].merge!({
               doer_id: User.current.try(:id),
               model_changes: @model_changes
          })
        })
      end

      def notify_ms_teams_dm(job_input, options)
        SidekiqWorker.enqueue(ServiceBot::NotificationsWorker, {
          notification_type: msteams_template(job_input[:notify_to], job_input[:config_name], options),
          object_id: @approval.id,
          options: job_input[:options]
        })
      end

      def notify_channels?
        @model_changes && (is_user_id_changed? || rerequested?)
      end

      def rerequested?
        @model_changes.dig(:approval_status).eql?([Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled], Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]])
      end

      def valid_approver?(user_obj)
        user_obj&.has_email?
      end

      def config_name
        @_config_name ||= NOTIFICATION_BY_MODULE[@approval.approvable_type]
      end

      def module_options(config_name, notify_to)
        { approver_id: notify_to.id }
      end

      def approval_params(model_properties, id_column)
        allowed_props = %w(user_id member_id approval_status approvable_id approvable_type remark last_reminded_at created_at updated_at triggered_at delegatee_id level_id approval_type)
        model_properties.slice(*allowed_props).merge(id_column => model_properties['id'])
      end

      def upsert_approval(model_properties, action_epoch)
        id_column = ID_COL_MAPPING[model_properties['id_key'].to_sym]
        action_epoch_key = ACTION_EPOCH_REDIS_KEY % { account_id: Account.current.id, approval_id: model_properties['id'] }
        return if stale_event?(action_epoch, action_epoch_key)

        BaseRedis.set_key_and_expiry(action_epoch_key, action_epoch.to_f, 5.minutes)

        Account.current.approvals.upsert_all([approval_params(model_properties, id_column)])
      end

      def stale_event?(action_epoch, action_epoch_key)
        return false unless BaseRedis.key_exists?(action_epoch_key)

        BaseRedis.get_key(action_epoch_key).to_f > action_epoch.to_f
      end

      def excluded_from_upsert?(approvable_type)
        APPROVABLES_EXCLUDED_FROM_UPSERT.any? { |klass| approvable_type == klass }
      end

      def parallel_approvals_enabled?(approvable_type)
        Account.current.parallel_approvals? || ::Approval::Record::Base::APPROVABLES_WITH_PARALLEL_APPROVALS.any? { |klass| klass == approvable_type }
      end
    end
  end
end
