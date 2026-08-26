module ConversationHelperMethods
  include Redis::TicketsRedis

  def default_twitter_body_val (ticket)
    if (ticket.tweet && ticket.tweet.tweet_type == 'mention')
     return "@#{ticket.requester.twitter_id}"
    else
     return ""
    end
  end

  def bind_last_reply(item, signature, forward = false, quoted = false, remove_cursor = false)
    ticket = (item.is_a? Helpdesk::Ticket) ? item : item.notable
    # last_conv = (item.is_a? Helpdesk::Note) ? item : 
                # ((!forward && ticket.notes.visible.public_notes.last) ? ticket.notes.visible.public_notes.last : item)
    key = 'HELPDESK_REPLY_DRAFTS:'+current_account.id.to_s+':'+current_user.id.to_s+':'+ticket.id.to_s

    draft_message = get_tickets_redis_key(key)

    if(remove_cursor)
      unless draft_message.blank?
        nokigiri_html = Nokogiri::HTML(draft_message)
        nokigiri_html.css('[rel="cursor"]').remove
        draft_message = nokigiri_html.at_css("body").inner_html.to_s
      end
    end

    return ( draft_message || bind_last_conv(item, signature, false, quoted) )
  end

  def bind_last_conv(item, signature, forward = false, quoted = true)    
    ticket = (item.is_a? Helpdesk::Ticket) ? item : item.notable
    default_reply = (signature.blank?)? "<p/><br/>": "<p/><div>#{signature}</div>"
    quoted_text = ""

    if quoted or forward
      quoted_text = quoted_text(item, forward)
    else
      default_reply = parsed_reply_template(ticket, signature)
    end 

    "#{default_reply} #{quoted_text}"
  end

  def parsed_reply_template(ticket, signature, ember_api = false, template_metadata = nil)
    # Adding <p> tag for the IE9 text not shown issue
    # default_reply = (signature.blank?)? "<p/><br/>": "<p/><div>#{signature}</div>"
    requester_template = ticket.workspace.email_notifications.find_by(notification_type: EmailNotification::DEFAULT_REPLY_TEMPLATE).get_reply_template(ticket.requester)
    if(!requester_template.nil?)
      requester_template.gsub!("{{ticket.satisfaction_survey}}", "{{ticket.preview_survey}}")
      template_metadata = if Account.current&.multiple_portals_itsm_enabled?
        template_metadata || WorkspaceStrategies::Helpers::PlaceholderMethods.fetch(
          'resolve_template_metadata',
          ticket.requester,
          resolution_type: :requester,
          requester: ticket.requester,
          workspace: ticket.workspace,
          source_portal: ticket.try(:source_portal)
        )
      else
        {}
      end
      reply_email_template = Liquid::TemplateWrapper.parse(requester_template).render(
        { 'ticket' => ticket, 'service_desk_name_source' => { entity: ticket } },
        **template_metadata
      )
      # Adding <p> tag for the IE9 text not shown issue
      default_reply = frame_default_reply(reply_email_template, signature, ember_api)
    end
    default_reply
  end

  def frame_default_reply(reply_email_template, signature, ember_api)
    if ember_api
      signature.blank? ? "#{reply_email_template}" : "#{reply_email_template}<br/>#{signature}"
    else
      signature.blank? ? "<p/><div>#{reply_email_template}</div>" : "<p/><div>#{reply_email_template}<br/>#{signature}</div>"
    end
  end

  def quoted_text(item, forward = false)
    # item can be note/ticket
    # If its a ticket we will be getting the last note from the ticket
    @last_item = (item.is_a?(Helpdesk::Note) or forward) ? item : (item.notes.visible.public_notes.last || item)

    html_content = @last_item.is_a?(Helpdesk::Note) ? extract_quote_from_note(@last_item) : @last_item.description_html

    %(<div class="freshdesk_quote">
        <blockquote class="freshdesk_quote">#{I18n.t('ticket.quoted_text.wrote_on')} #{formated_date(@last_item.created_at)}
          <span class="separator" />, #{user_details_template(@last_item)} #{I18n.t('ticket.quoted_text.wrote')}:
          #{html_content}
        </blockquote>
       </div>)
  end

  def formated_date(date_time, options={})
      return "--" if date_time.nil?
      default_options = {
        :format => :short_day_with_time,
        :include_year => false,
        :translate => true
      }
      options = default_options.merge(options)
      time_format = Account.current.date_type(options[:format])
      unless options[:include_year]
        time_format = time_format.gsub(/,\s.\b[%Yy]\b/, "") if (date_time.year == Time.now.year)
      end
      final_date = options[:translate] ? (I18n.l date_time , :format => time_format) : (date_time.strftime(time_format))
  end


end