# frozen_string_literal: true

module SlackNotificationHelper
  def send_block_notification_to_support(args)
    # return unless Rails.env.production?
    args.deep_symbolize_keys!
    send_notification(AppConfig['slack_notifications']['block_activities_to_support'], message_for_blocking_activities(args))
    send_notification(
      AppConfig['slack_notifications']['block_activities_to_support_cre'],
      message_for_blocking_activities(args)
    ) if CreAccountConstants.account_ids.include?(args[:account_id].to_i)
  end

  def send_notification(url, message)
    begin
      body = { text: message }.to_json
      response = HTTParty.post(url, headers: { 'Content-Type' => 'application/json'}, body: body)
      Rails.logger.info "Slack notification delivery response url: #{url}, status: #{response.code}, body: #{response.body}"
    rescue => e
      Rails.logger.info "Fails to send slack notification to url: #{url}, exception: #{e.message}"
    end
  end

  def message_for_blocking_activities(args)
    message = String.new(<<~MESSAGE)
      <!channel>
      Account ID: #{args[:account_id]}
      Region: #{PodConfig['CURRENT_REGION']}
    MESSAGE
    message.strip!
    message << "\nAccount URL: #{args[:full_domain]}" if args[:full_domain]
    case args[:entity]
    when 'User'
      message << "\nUser ID: #{args[:user_id]}"
    when 'Sidekiq Queue'
      message << "\nSidekiq Queue: #{args[:queue]}"
    when 'IP Address'
      message << "\nIP Address: #{args[:ip]}"
    end
    blocked = args[:entity] + (args[:temp] ? ' Temporarily' : '')
    message << "\nBlocked: #{blocked}"
    message << "\nReason: #{args[:message]}"
  end
end
