account = Account.current

ticket = Helpdesk::Ticket.seed(:account_id, :subject) do |s|
  s.account_id = account.id
  s.subject = "What’s wrong with my email?"
  s.email = Helpdesk::EMAIL[:default_requester_email]
  s.status = ::Ticket::TicketField::TicketStatus::OPEN
  s.source = TicketConstants::SOURCE_KEYS_BY_TOKEN[:portal]
  s.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low]
  s.ticket_type = "Incident"
  s.cc_email = Helpdesk::Ticket.default_cc_hash
end

#Ticket body separated to get ticket.requester in description in ITIL
Helpdesk::TicketBody.seed(:account_id, :ticket_id) do |s|
  s.ticket_id = ticket.id
  s.account_id = account.id
  s.description = "Hi Team, I have been unable to send any emails since this morning. What’s going on? Regards, #{ticket.requester.name}"
  s.description_html = "<div>Hi Team,<br/> <br/>I have been unable to send any emails since this morning. What’s going on?<br/><br/>Regards,<br/> #{ticket.requester.name} </div>"
end

