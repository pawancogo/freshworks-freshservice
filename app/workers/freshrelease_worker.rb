# frozen_string_literal: true
class FreshreleaseWorker < BaseWorker
  sidekiq_options queue: :freshrelease_sqs_poller, retry: 3, failures: :exhausted

  include ::FreshreleaseConfig
  include Freshrelease::FreshreleaseUtil
  include EmailHelper

  def perform(args)
    safe_send(args[:action], args)
  rescue StandardError => e
    Rails.logger.error ":::: ERROR - FreshreleaseWorker action - #{args[:action]} failed with the message: #{e.message}"
  end

  private

  # freshrelease_api_call must be made by providing api and params in the worker arguments
  def api_call(args)
    Rails.logger.info "Freshrelease API call arguments: #{args.inspect}"
    response = make_api(args[:api].to_sym, freshrelease_domain, { 'setting' => args[:params] }, {})
    raise StandardError, "Freshrelease API call failed with response #{response.inspect}" unless (200...300).to_a.include? response[:status]
    Rails.logger.info 'Freshrelease API call was successful'
  end

  # poll the sqs queue for freshrelease notifications and schedule them for processing
  # notifications in the sqs queue will have the notification type and the reference to the payload uploaded in AWS S3
  def poll_freshrelease_sqs(args)
    Rails.logger.info "Polling Freshrelease SQS - args: #{args.inspect}"
    newrelic_begin_rescue do
      $freshrelease_notification_sqs.bulk_poll do |notification|
        account_id = DomainMapping.find_by(domain: notification['account_full_domain'])&.account_id
        if account_id.present?
          # If account is in valid state but its not found on any shards
          begin
            Sharding.select_shard_of(account_id) do
              Account.fetch_by_id(account_id).make_current
              next if Account.current.subscription.suspended? || !Account.current.new_gen_pm_enabled? || deleted_sandbox_account?(Account.current.id)

              process_freshrelease_email_notifications(notification)
              Rails.logger.info "Freshrelease notification scheduled - Account ID: #{account_id} with message id #{notification['message_id']} - SQS message: #{notification.inspect}"
            end
          rescue => e
            Rails.logger.info "Shard for Account ID: #{account_id} not found"
            NewRelic::Agent.notice_error(e)
          end
        else
          Rails.logger.error(":::: ERROR - Account ID not found for Freshrelease notification: #{notification.inspect}")
        end
      end
    end
  end

  def process_freshrelease_email_notifications(notification_details)
    debug_info = "Account ID: #{Account.current.id}, Message id: #{notification_details['message_id']}"

    e_notification = nil

    fr_notification_type = notification_details.dig('event_type').to_sym
    unless preformatted_notification?(fr_notification_type)
      fs_notification_type = EVENT_TO_NOTIFICATION_MAPPING[fr_notification_type]
      Rails.logger.error(":::: ERROR - Freshrelease notification type not recognized - #{debug_info}") and return if fs_notification_type.blank?

      e_notification = Account.current.email_notifications.find_by(notification_type: fs_notification_type)
      Rails.logger.error(":::: ERROR - Freshrelease notification not present in DB - #{debug_info}") and return if e_notification.blank?
    end

    # if e_notification is blank then its a system notifications. hence always process it.
    # if e_notification is present and turned off, return without doing anything.
    return if e_notification.present? && !e_notification.agent_notification?

    # get the payload for the notification from AWS S3
    payload_notification_for_s3(notification_details, e_notification, debug_info)
  end

  def payload_notification_for_s3(notification_details, e_notification, debug_info)
    payload_key = notification_details.dig('payload_s3_path')
    payload_bucket = S3_CONFIG[:temp_bucket]

    object_exists = CloudAdapter::Storage.exists?(payload_key, payload_bucket)
    Rails.logger.error(":::: ERROR - Freshrelease notification payload not found in AWS S3 - #{debug_info}") and return unless object_exists

    s3_data = CloudAdapter::Storage.read(payload_key, payload_bucket)
    payload = JSON.parse(s3_data)
    recipient_emails = payload.dig('recipients')
    recipient_records = Account.current.users.where(email: recipient_emails)
    send_locale_specific_notification(recipient_records, payload, e_notification)
  end

  def send_locale_specific_notification(recipient_records, payload, e_notification)
    # group by language
    recipient_records.group_by(&:language).each do |_language, recipient_group_by_language|

      # group by time zone
      recipient_group_by_language.group_by(&:time_zone).each do |tz, recipient_group_by_tz|

        payload = preprocess_payload(payload, {time_zone: tz})
        email_params = fr_project_email_params(e_notification, payload, recipient_group_by_tz.first)

        EmailHelper.batch_emails(recipient_group_by_tz.map(&:email)) do |email_batch|
          email_params[:recipients] = email_batch
          Itil::Notifier.send_with_sidekiq(:send_email_for_freshrelease, email_params)
        end
      end
    end
  end

  # generates the parameters for freshrelease notification emails
  # the e_notification parameter's presence indicates if the notification is preformatted
  def fr_project_email_params(e_notification, payload, user)
    email_params = {}
    email_params[:from_email] = Account.current.default_friendly_email

    notification_attachments = payload.dig('attachments').presence || []
    email_params[:attachments] = notification_attachments.is_a?(Hash) ? [notification_attachments] : notification_attachments

    if e_notification.blank?
      email_params[:subject] = payload.dig('subject')
      email_params[:content] = payload.dig('content')
    else
      templates = e_notification.get_agent_template(user)
      rendered_templates = render_email_templates(templates, payload)

      email_params[:subject] = rendered_templates[:subject]
      email_params[:content] = rendered_templates[:content]
    end
    email_params
  end

  def render_email_templates(templates, data)
    parsed_subject_template = Liquid::TemplateWrapper.parse(templates.first)
    parsed_content_template = Liquid::TemplateWrapper.parse(templates.last)
    render_input = {
      'task' => data['task'],
      'project' => data['project'],
      'event_performing_user_email' => data['event_performing_user_email'],
      'event_performing_user_name' => data['event_performing_user_name'],
      'current_comment_added' => data['current_comment_added'],
      'service_desk_name' => Account.current.portal_name
    }
    {
      subject: parsed_subject_template.render(render_input),
      content: parsed_content_template.render(render_input)
    }
  end

  def deleted_sandbox_account?(account_id)
    cloned_instance = InstanceManagement::ClonedInstance.find_by(cloned_account_id: account_id)

    return false if cloned_instance.blank?

    InstanceManagement::ClonedInstance.deleted_statuses.include?(InstanceManagement::ClonedInstance.statuses[cloned_instance.status.to_sym])
  end
end
