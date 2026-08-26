# frozen_string_literal: true
class JourneyNotificationsChanges < ActiveRecord::Migration[6.1]
  shard :none
  CUTOFF_TIME = 1750982400 # 27-06-2025 00:00:00

  def up
    subscription_plan_ids = SubscriptionPlan.where(name: ['Pro', 'Enterprise']).collect(&:id)
    notification_types_to_be_corrected = [
      Itil::EmailNotificationConstants::JRN_UNATTENDED_IN_GROUP,
      Itil::EmailNotificationConstants::JRN_STATUS_CHANGED,
      Itil::EmailNotificationConstants::JRN_TASK_REMINDER
    ]
    Sharding.run_on_all_shards do |shard_name|
      AccountIterator.each(joins: :subscription, conditions: ['accounts.created_at > ? AND subscription_plan_id IN(?)', CUTOFF_TIME, subscription_plan_ids]) do |account|
        journey_email_notifications = ::Seeds::Workspace::Itsm::ItilEmailNotifications.journey_email_notifications(account.id, ::Workspace.global_workspace.display_id)
        journey_notifications_present = true
        notification_types_to_be_corrected.each do |notification_type|
          begin
            email_notification = Itil::EmailNotification.find_by(notification_type: notification_type)
            if email_notification.blank?
              journey_notifications_present = false
              break
            end

            corrected_notification = find_notification_template_seed_info(journey_email_notifications, notification_type)
            agent_template_correction_needed = false
            if email_notification.agent_template != corrected_notification[:agent_template]
              agent_template_correction_needed = true
            end

            options_correction_needed = false
            options = {}
            if email_notification.options != corrected_notification[:options] && corrected_notification[:options].present?
              options_correction_needed = true
              options['reminder'] = corrected_notification[:options]['reminder']
            end

            if agent_template_correction_needed && options_correction_needed
              email_notification.update_columns(agent_template: corrected_notification[:agent_template], options: options.to_json)
            elsif agent_template_correction_needed
              email_notification.update_column(:agent_template, corrected_notification[:agent_template])
            elsif options_correction_needed
              email_notification.update_column(:options, options.to_json)
            end
          rescue => e
            Rails.logger.error("Error while making Journey notifications changes for account #{account.id} - #{e.message}")
            Rails.logger.error("Error backtrace: #{e.backtrace.join("\n\t")}")
          end
        end
        next unless journey_notifications_present

        next if Itil::EmailNotification.exists?(notification_type: Itil::EmailNotificationConstants::JRN_TASK_UNASSIGNED)

        task_unassigned_notification = find_notification_template_seed_info(journey_email_notifications, Itil::EmailNotificationConstants::JRN_TASK_UNASSIGNED)
        Itil::EmailNotification.create(task_unassigned_notification)
      end
    end
  end

  def down
    #not needed
  end

  def find_notification_template_seed_info(notification_templates_list, notification_type)
    notification_templates_list.find {|notification| notification[:notification_type] == notification_type }
  end
end
