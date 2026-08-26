# frozen_string_literal: true

module Communication
  module SlackHelper
    def slack_installed_application(channel_id: 'test_channel_id_123')
      @_slack_installed_application ||= begin
        return service_bot_installed if service_bot_installed
        Account.current.installed_applications.create(application: application,
                                                      configs: {
        'inputs' => { 'channel_id' => channel_id},
        'notifications' => { 'ticket_status_change' => true, 'ticket_reply' => true,
        'sr_approval' => true, 'change_approval' => true },
        'virtual_agent' => true
        })
      end
    end

    def slack_application
      @_slack_application ||= begin
        return service_bot_slack if service_bot_slack
        Integrations::Application.create(
          name: 'service_bot_slack',
          display_name: 'integrations.servicebot.slack.label',
          description: 'integrations.servicebot.slack.description',
          listing_order: 53,
          options: { direct_install: true,
                     auth_url: '/integrations/service_bot/slack/oauth',
                     edit_url: '/integrations/service_bot/slack/edit' },
          application_type: 'slack'
        )
      end
    end

    def service_bot_installed
      Integrations::InstalledApplication.find_by(application_id: service_bot_slack.id)
    end

    def service_bot_slack
      Integrations::Application.find_by(name: 'service_bot_slack')
    end

    def message_received_event(email:, channel_id:)
      {
        metadata: {
          source: 'DM', requestTag: '0b123a51-d406-46a6-913b-59a98784e993' },
        app_users: [{
          role: 1,
          user_id: 7839866231326643084,
          profile: {
            is_oauth_done: 1,
            timezone: 'Asia/Kolkata',
            bot: false,
            profile_id: 7839866231326643004,
            name: 'testrandomemail123@gmail.com',
            is_bot: false,
            profile_unique_id: email,
            secondary_email: "secondary_#{email}",
            external_user_id: 'U029VB1PUSF'},
            email: "product_#{email}"
        }],
        app_user_ids: [7839866231326643084],
        received_at: 1629394566561,
        client:{ channel_unique_id: 'T029NCQJDAA', account_id: 1, account_domain: @account.domain, account_cname: '', org_id: 342181577263614195, name: @account.domain, owner_application_id: 3, channel_id: channel_id, application_id: 15 },
        event: 'MESSAGE_RECEIVED',
        channel_type: 'SLACK',
        bundle: { type: 'None' },
        request_id: '0b123a51-d406-46a6-913b-59a98784e993',
        channel_message_id: '1629394565.000500',
        ext_conversation_id: 'D029V5WR1AN',
        version: 'channel',
        id: 'slack',
        user_email: email,
        message: 'Test'
      }
    end
  end
end
