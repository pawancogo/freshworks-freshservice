# frozen_string_literal: true

module Communication
  module Channels
    module Email
      class EmailDeliveryService < Channels::BaseService
        include Constants

        def send_communications
          EmailHelper.batch_emails(to_emails) do |batch_tos|
              EmailNotifier.send_communication(communication, headers, batch_tos).deliver_custom
            end
        end

        def send_preview
          EmailNotifier.send_preview(communication, headers, [communication.sender_email]).deliver_custom
        end

        private

        def headers
          {
            subject: communication.subject,
            # add a OR condition if reply_email_config is not associated with the messagable, for now TPCR is having the association.
            from: communication.messagable.reply_email_config.reply_email,
            'Reply-to': communication.messagable.reply_email_config.random_noreply_email,
            'Message-ID': "<#{Mail.random_tag}.#{::Socket.gethostname}@notification.#{AppConfig['base_domain'][Rails.env]}>",
            'Auto-Submitted': 'auto-generated',
            'X-Auto-Response-Suppress': 'DR, RN, OOF, AutoReply',
            sent_on: Time.now.utc
          }
        end

        def to_emails
          to_emails = communication.communication_channels.find_by(
            channel_type: CommunicationChannel.channel_types[:email]).notifiers.each_with_object([]) do |notifier, arr|
            formatted_emails = send("get_#{notifier_type(notifier)}_addresses", notifier)
            arr.concat(formatted_emails)
          end
          to_emails.uniq
        end

        def notifier_type(notifier)
          NOTIFIER_TYPES_BY_ID[notifier['type']]
        end

        def get_agent_addresses(notifier)
          user = Account.current.users.find_by(id: notifier['id'])
          [formatted_email(user.name, user.email)]
        end

        def get_requester_addresses(notifier)
          get_agent_addresses(notifier)
        end

        def get_agent_group_addresses(notifier)
          Account.current.groups.find_by(id: notifier['id']).agents.each_with_object([]) do |agent, arr|
            arr << formatted_email(agent.name, agent.email)
          end
        end

        def get_requester_group_addresses(notifier)
          requester_emails = []
          Account.current.requester_groups.find_by(id: notifier['id']).requesters.find_in_batches(batch_size: 300) do |requesters|
            requesters.each do |requester|
              requester_emails << formatted_email(requester.name, requester.email)
            end
          end
          requester_emails
        end

        def get_email_addresses(notifier)
          [notifier['address']]
        end

        def formatted_email(name, address)
          %("#{name}" <#{address}>)
        end
      end
    end
  end
end
