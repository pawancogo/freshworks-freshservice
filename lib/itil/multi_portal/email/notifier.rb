# frozen_string_literal: true

module Itil
  module MultiPortal
    module Email
      class Notifier
        def initialize(portal:, workspace:, users:, notification_type:)
          @portal = portal
          @account = portal.account
          @workspace = workspace
          @users = users
          @email_notification = @workspace.email_notifications.find_by(notification_type: notification_type)
        end

        def call
          send_requester_email
          send_agent_email
        end

        private

        def send_requester_email
          return unless @email_notification&.requester_notification?
          @users.contacts.each do |contact|
            next unless contact.active
            subject_template, body_template = @email_notification.get_requester_template(contact)
            subject, body = liquidize_content(contact, subject_template, body_template)
            params = { to_emails: contact.email, from_email: get_client_email_config.to_email, body: body, subject: subject}
            Rails.logger.info "MSP:::: Req Email: #{params.inspect}"
            Itil::Notifier.send_with_sidekiq(:portal_access_mail, @account, params)
          end
        end

        def send_agent_email
          return unless @email_notification&.agent_notification? || agent_changed_own_portal_mapping?
          agents.each do |agent|
            next unless agent.active
            subject_template, body_template = @email_notification.get_agent_template(agent)
            subject, body = liquidize_content(agent, subject_template, body_template)
            params = { to_emails: agent.email, from_email: get_client_email_config.to_email, body: body, subject: subject}
            Rails.logger.info "MSP:::: Agent Email: #{params.inspect}"
            Itil::Notifier.send_with_sidekiq(:portal_access_mail, @account, params)
          end
        end

        def liquidize_content(user, subject, body)
          subject_template = Liquid::TemplateWrapper.parse(subject)
          body_template = Liquid::TemplateWrapper.parse(body)
          subject = subject_template.render('service_desk_name' => @portal.name, 'service_desk_url' => @portal.full_url)
          body = body_template.render('agent' => user, 'contact' => user, 'service_desk_name' => @portal.name, 'service_desk_url' => @portal.full_url)
          return [subject, body]
        end

        def get_client_email_config
          @workspace.primary_email_config || Workspace.global_workspace.primary_email_config
        end

        def agent_changed_own_portal_mapping?
          @own_portal_mapping_changed ||= @workspace.display_id.eql?(Client::MSP_CLIENT_DISPLAY_ID) # All agents mapped to MSP client. Hence agent is changing his own portal mapping
        end

        def agents
          agents = []
          agents << @users.where(helpdesk_agent: true) if @email_notification.agent_notification?
          agents << User.current if agent_changed_own_portal_mapping?
          agents.flatten.uniq
        end
      end
    end
  end
end
