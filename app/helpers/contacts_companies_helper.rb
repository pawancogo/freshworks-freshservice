module ContactsCompaniesHelper

  include ::Ticket::TicketsHelperMethods
  def contact_tabs(type)
    tabs = [['contacts', t('contacts.title')],
        ['customers', t('company.title')]]
    ul tabs.map{ |t| 
                  link_to t[1], "/#{t[0]}", :id => "#{t[0]}Tab", :class => "#{t[2]}"
                }, { :class => "tabs nav-tabs", :id => "contacts-tab" }, type.eql?('user') ? 0 : 1
  end 

  def ticket_activity ticket, user_page = false
    icon = content_tag(:span, '', :class => 'ficon-timeline-ticket')
    icon_wrapper = content_tag(:div, icon, :class => 'timeline-icon ticket')

    grey_class = ticket.active? ? 'bold-title' : 'muted';
    text = t('contacts.conversations.ticket_subject',
                :ticket_url => helpdesk_ticket_path(ticket.display_id),
                :ticket_subject => h("#{ticket.subject} ##{ticket.display_id}")).html_safe
    text_wrapper = content_tag(:p, text, :class => "break-word timeline-head #{grey_class}")

    sentence_type = user_page ? "user_ticket_timeinfo" : "company_ticket_timeinfo"
    time_info = t('contacts.conversations.' + sentence_type,
                    :user_name => requester(ticket),
                    :time => time_ago_in_words(ticket.created_at),
                    :status => h(ticket.status_name.html_safe),
                    :agent_name => ticket.freshness == :new ? t('none') : h(ticket.responder.display_name)).html_safe
    time_div = content_tag(:p, time_info, :class => 'muted')

    (icon_wrapper + text_wrapper + time_div)
  end
end
