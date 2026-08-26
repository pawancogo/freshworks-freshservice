# frozen_string_literal: true

# generic email notifier which can be used for various use cases like OCS, Analytics, etc,.
class EmailNotifier < ApplicationMailer
  include EmailHelper
  layout 'email_font'

  def self.trigger(args = {})
    set_email_config(args[:from])

    service_obj = Email::Outbound::NotificationService.new(args)
    send_email(service_obj.mailer_args)
  end

  def self.trigger_template(args = {}, notification_type = nil, workspace_id = nil)
    set_email_config(args[:from])

    service_obj = Email::Outbound::TemplatedNotificationService.new(params: args, notification_type: notification_type, workspace_id: workspace_id)
    return unless service_obj.notification_enabled?

    service_obj.db_users_grouped_by_locale do |to_email, subject, body|
      options = service_obj.mailer_args(to_email, subject, body)
      send_email(options).deliver_custom
    end

    if service_obj.non_db_user_email_arr.present?
      service_obj.non_db_user_emails do |to_email, subject, body|
        options = service_obj.mailer_args(to_email, subject, body)
        send_email(options).deliver_custom
      end
    end

    # since already delivered, return nil
    return nil
  end

  def self.trigger_file_template(args)
    email_params = EmailNotifierRequestParams.new(args).email_params
    service_obj = Email::Outbound::NotificationService.new(email_params)
    send_email(service_obj.mailer_args).deliver_custom
    return nil
  end

  # send_email needs to be public as ActionMailer::Base instantiates a new object from method_missing
  # and relies on 'actions' list for object generation(MessageDelivery).
  def send_email(options = {})
    options.merge!(make_header(options[:service_type], Account.current.id))

    add_attachments(options[:attachments]) if options[:attachments].present?
    add_attachments_from_ids(options[:attachment_ids]) if Account.current.esm_journey_attachments? && options[:attachment_ids].present?
    mail(options) do |part|
      part.html { options[:body] }
    end
  end

  def attachment_by_ids(attachment_ids)
    return if attachment_ids.blank?

    Itil::Attachment.where(id: attachment_ids)
  end

  def add_attachments_from_ids(attachment_ids)
    attachment_objects = attachment_by_ids(attachment_ids)
    return if attachment_objects.blank?

    attachment_objects.each do |attachment|
      attachments[attachment.content_file_name] = {
        mime_type: attachment.content_content_type,
        content: Paperclip.io_adapters.for(attachment.content).read
      }
    end
  end

  private

  def self.set_email_config(from)
    email_config = Account.current.email_configs.find_by(reply_email: from) || Account.current.primary_email_config

    super(email_config)
  end

  def add_attachments(attachment_arr)
    attachment_arr.each do |attachment|
      attachments[attachment[:name]] = { mime_type: attachment[:content_type], data: attachment[:content] }
    end
  end
end
