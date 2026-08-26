module IntegrationServices::Services::Slack::Formatter
  class MessageFormatter < BaseFormatter

    def text
      message = @payload[:act_hash][:slack_text]
      return I18n.t('integrations.slack_v2.message.empty_description') if message.blank?
      triggered_event = @payload[:triggered_event]
      message = Liquid::TemplateWrapper.parse(h(message)).render( 'ticket' => @ticket, 'service_desk_name_source' => { entity: @ticket },
                                          'triggered_event' => triggered_event)
      Helpdesk::HtmlSanitizer.plain(message).strip
    end

  end

end