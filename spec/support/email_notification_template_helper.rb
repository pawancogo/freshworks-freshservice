# frozen_string_literal: true

module EmailNotificationTemplateHelper
  def create_dynamic_notification_template(params)
    @account.dynamic_notification_templates.create(
      language: DynamicNotificationTemplate::LANGUAGE_MAP[params[:language]],
      category: params[:category] || 1,
      active: true,
      email_notification_id: params[:email_notification_id],
      subject: "new #{params[:language]} subject",
      description: "new #{params[:language]} description",
      outdated: true
    )
  end

  def create_email_notification(params)
    notification_type = params[:notification_type]
    attrs = {
      requester_notification: params.fetch(:requester_notification, true),
      requester_subject_template: "#{Faker::Lorem.sentence} {{placeholder_1}}",
      requester_template: "{{placeholder_3}} #{Faker::Lorem.paragraph} {{placeholder_2}}",
      agent_notification: params.fetch(:agent_notification, true),
      agent_subject_template: "{{placeholder_1}} #{Faker::Lorem.sentence}",
      agent_template: "{{placeholder_2}} #{Faker::Lorem.paragraph} {{placeholder_3}}"
    }

    notification = @account.email_notifications.find_by(notification_type: notification_type)
    if notification
      notification.update!(attrs)
      notification
    else
      @account.email_notifications.create!(attrs.merge(notification_type: notification_type))
    end
  end

  def create_ws_email_notification(params)
    notification_type = params[:notification_type]
    attrs = {
      requester_notification: params.fetch(:requester_notification, true),
      requester_subject_template: "#{Faker::Lorem.sentence} {{placeholder_1}}",
      requester_template: "{{placeholder_3}} #{Faker::Lorem.paragraph} {{placeholder_2}}",
      agent_notification: params.fetch(:agent_notification, true),
      agent_subject_template: "{{placeholder_1}} #{Faker::Lorem.sentence}",
      agent_template: "{{placeholder_2}} #{Faker::Lorem.paragraph} {{placeholder_3}}"
    }

    notification = Workspace.current.email_notifications.find_by(notification_type: notification_type)
    if notification
      notification.update!(attrs)
      notification
    else
      Workspace.current.email_notifications.create!(attrs.merge(notification_type: notification_type))
    end
  end
end
