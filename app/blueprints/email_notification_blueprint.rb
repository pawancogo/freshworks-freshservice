# frozen_string_literal: true

class EmailNotificationBlueprint < ApplicationBlueprint
  view :central_skeleton do
    fields :id, :account_id, :requester_notification, :requester_template, :agent_notification, :agent_template, :created_at, :updated_at, :notification_type, :requester_subject_template, :agent_subject_template, :version, :workspace_id
  end

  view :private_api_skeleton do
    field :notification_type, name: :id
    field :enabled do |template, options|
      options[:agent_notification] ? template.agent_notification? : template.requester_notification?
    end
  end

  view :private_api_index do
    include_view :private_api_skeleton
    # label field will describe the email template
    # @example: New ticket created
    # field :label
  end

  view :private_api_show do
    include_view :private_api_skeleton
    field :subject do |template, options|
      template.is_a?(DynamicNotificationTemplate) ? template.subject : template.subject(options[:agent_notification])
    end
    field :body do |template, options|
      template.is_a?(DynamicNotificationTemplate) ? template.description : template.body(options[:agent_notification])
    end
  end

  # used for sandbox export
  view :config_export do
    field :notification_toggle do |template, options|
      options[:agent_notification] ? template.agent_notification? : template.requester_notification?
    end
    field :subject do |template, options|
      template.is_a?(DynamicNotificationTemplate) ? template.subject : template.subject(options[:agent_notification])
    end
    field :description do |template, options|
      template.is_a?(DynamicNotificationTemplate) ? template.description : template.body(options[:agent_notification])
    end
    field :options do |template, _options|
      template.options unless template.is_a?(DynamicNotificationTemplate)
    end
    field :outdated do |template, _options|
      template.outdated if template.is_a?(DynamicNotificationTemplate)
    end
    field :language do |template, _options|
      template.account.language unless template.is_a?(DynamicNotificationTemplate)
    end
    field :agents do |template, options|
      template.agents.map(&:api_name) if options[:agent_notification] && !template.is_a?(DynamicNotificationTemplate)
    end
    field :notification_settings do |template, _options|
      notification_settings = template.notification_settings unless template.is_a?(DynamicNotificationTemplate)
      if notification_settings
        {
          notify_before: notification_settings.notify_before,
          to_emails: notification_settings.to_emails[:to_email_ids]
        }
      end
    end
    transform EmailNotificationTransformer
  end

  view :config_dependencies do
    association :agents, blueprint: InstanceManagement::EntityDependencyBlueprint do |email_notification, _options|
      email_notification.agents.map.each { |user| user&.im_dependency_root }
    end
    transform InstanceManagement::DependencyTransformer
  end

  view :ocs_template_export do
    include_view :private_api_skeleton
    field :agent_template, name: :email_body do |template|
      # static footer which is not saved into the db and is added to the agent_template body (which contains the footer body including the ack/res/esc links) are appended on runtime.
      if template.notification_type == Itil::EmailNotificationConstants::OCS_EP_NOTIFICATION
        template.agent_template << Itil::EmailNotificationConstants::OCS_EP_NOTIFICATION_BODY_STATIC_FOOTER
      else
        template.agent_template
      end
    end
    field :agent_subject_template, name: :email_subject
  end
end
