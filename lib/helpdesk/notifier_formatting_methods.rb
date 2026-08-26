module Helpdesk::NotifierFormattingMethods

  include Redis::RedisKeys
  include Redis::OthersRedis

  REPLY_PREFIX = "Re:"
  FWD_PREFIX  = "Fwd:"

  def default_reply_subject(ticket)
    "#{encoded_ticket_id(ticket)} #{ticket.subject}"
  end

  def formatted_subject(ticket)
    subject = reply_subject(true, ticket)
    "#{REPLY_PREFIX} #{subject}"
  end

  def fwd_formatted_subject(ticket)
    subject = reply_subject(false, ticket)
    "#{FWD_PREFIX} #{subject}"
  end

  def reply_subject(reply, ticket)
    template = ticket.workspace.email_notifications.find_by(notification_type: EmailNotification::DEFAULT_REPLY_TEMPLATE)
    subject_template = reply ? template.get_requester_template(ticket.requester).first : template.requester_subject_template
    subject = Liquid::TemplateWrapper.parse(subject_template).render('ticket' => ticket,
                'service_desk_name_source' => { entity: ticket } ).html_safe
    subject.blank? ? default_reply_subject(ticket) : subject
  end

  def generate_body_html(html)
    html_part = Nokogiri::HTML(html)
    if html_part.at_css('img.inline-image')
      html_part.at_css("body").inner_html.html_safe
    else
      html.html_safe
    end
  end

  def encoded_ticket_id ticket
    ticket.encode_display_id unless ticket.account.features_included?(:id_less_tickets)
  end

  def generate_email_references(ticket)
    ticket.header_info_present? ? "<#{ticket.header_info[:message_ids].join(">,<")}>" : ""
  end

  def in_reply_to(ticket)
    ret_val = ""
    if ticket.header_info_present?
      message_id = ticket.header_info[:message_ids].first
      workspace_id = ticket.workspace.display_id
      value_hash = WorkspaceStrategies::Helpers::EmailTicket.fetch(:get_ticket_details_from_redis, account: ticket.account, message_id: message_id)
      value = value_hash.fetch(workspace_id.to_s, nil) || value_hash.fetch('default', nil)
      ret_val = (value =~ /:(.+)/) ? "<#{$1}>" : "<#{message_id}>"
    end
    ret_val
  end

  def handle_inline_attachments(inline_attachments, html, account)
    html_part = Nokogiri::HTML(html)
    html_part.xpath('//img[@class="inline-image"]').each do |inline|
      inline_attachment = account.attachments.find_by(id: inline['data-id'])
      if inline_attachment
        inline.set_attribute('src', inline_attachments.inline[inline_attachment.content_file_name].url)
        inline.set_attribute('height', inline['data-height']) unless inline['data-height'].blank?
      end
    end
  end

  def requester_subject_template(ticket,e_notification)
      r_s_template = Liquid::TemplateWrapper.parse(e_notification.requester_subject_template)
      r_subject = r_s_template.render("ticket" => ticket).html_safe
  end
end
