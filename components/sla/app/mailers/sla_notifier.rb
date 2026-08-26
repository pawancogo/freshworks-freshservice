class SlaNotifier < ApplicationMailer
	
	layout "email_font"
	include EmailHelper

	def escalation(entity, agent, params)
		set_action_mailer_email_config(entity.reply_email_config)
		headers = construct_sla_notifier_header(entity, agent, params)
		params[:attachments].each do |a|
	      attachments[a.content_file_name] = {
	        :mime_type => a.content_content_type,
	        :content => Paperclip.io_adapters.for(a.content).read
	      } 
	    end if params[:attachments].present?
		mail(headers) do |part|
			part.text do
				@body = Helpdesk::HtmlSanitizer.plain(params[:email_body])
				render "escalation", formats: [:text]
			end
			part.html do
				@body = params[:email_body]
    			@account = entity.account
				render "escalation", formats: [:html]
			end
		end
	end

	def construct_sla_notifier_header(entity, agent, params)
		{
			subject: params[:subject],
			to: agent.email,
			from: entity.friendly_reply_email,
			reply_to: entity.friendly_reply_email,
			sent_on: Time.zone.now
		}.tap do |header_hash|
			header_hash[AUTO_RESPONSE_SUPPRESS] = AUTO_REPLY
			header_hash[AUTO_SUBMITTED] = AUTO_GENERATED
			email_type_text = get_notification_type_text(entity.account, params[:notification_type], 'Escalation')
			header_hash.merge!(make_header(email_type_text, entity.account_id, SYSTEM, entity.display_id, nil, entity.try(:source)))
		end
	end

	def set_action_mailer_email_config(config)
		ActionMailer::Base.set_email_config(config)
	end

	def self.send_email(ticket, agents, n_type, n_time)
		with_liquid_escape(ticket) do
			time_zone = Time.zone # save current time_zone
			# Sets portal timezone as current timezone while sending notifications
			Time.zone = ticket.account.time_zone
			e_notification = ticket.workspace.email_notifications.find_by(notification_type: n_type)
			agents.each do |agent|
				begin
					agent_template = e_notification.get_agent_template(agent)
					service_desk_name_data = { entity: ticket, recipient: agent }
					template_metadata = WorkspaceStrategies::Helpers::PlaceholderMethods.fetch('resolve_template_metadata', agent)
					email_subject = CGI.unescapeHTML(Liquid::TemplateWrapper.parse(agent_template.first).render({'ticket' => ticket, 'service_desk_name_source' => service_desk_name_data, 'escalation_time' => n_time}, **template_metadata))
					email_body = Liquid::TemplateWrapper.parse(agent_template.last).render(MobileFooterUrlEmailNotifications.construct_mobile_url({
					                'ticket' => ticket, 'service_desk_name_source' => service_desk_name_data, 'escalation_time' => n_time}, e_notification.notification_type, recipient: agent), **template_metadata)
				ensure
					Time.zone = time_zone
				end
				params = { email_body: email_body, subject: email_subject, notification_type: e_notification.notification_type }
				params[:attachments] = ticket.attachment_list({ attachments: true, item_attachments: true }) if agent_template.last.match?('{{include_attachments}}')

				begin
					escalation(ticket, agent, params).deliver_custom
				rescue Net::SMTPFatalError => e
					Rails.logger.tagged("SLA-NOTIFICATION-ERROR on sla_notifier Account:#{Account.current.id}") do
						Rails.logger.info("Error=>#{e.message} : Backtrace=> #{e.backtrace}")
					end
				end
			end
		end
	end

  def self.with_liquid_escape(mod)
    begin
      return yield unless mod.is_a?(Helpdesk::Ticket)
      escape_liquid_attributes_prev_val = mod.escape_liquid_attributes
      mod.escape_liquid_attributes = true if Account.current&.itsm_ticket_subject_html_sanitize?
      yield
    ensure
      mod.escape_liquid_attributes = escape_liquid_attributes_prev_val if mod.is_a?(Helpdesk::Ticket)
    end
  end
end
