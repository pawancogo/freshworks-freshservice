def self.workspace_id
  Current.workspace_creation_seeding[:workspace_id]
end

def self.selected_request_type
  Current.workspace_creation_seeding[:selected_request_type]
end

def self.account
  Account.current
end

def self.seed_hr_ticket_ws_data
  ticket = Helpdesk::Ticket.seed(:account_id, :workspace_id, :subject) do |s|
    s.account_id = account.id
    s.subject = "My payslip is showing the wrong designation"
    s.email = 'andrea@freshservice.com'
    s.status = ::Ticket::TicketField::TicketStatus::OPEN
    s.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low]
    s.ticket_type = selected_request_type || TicketConstants::CASE
    s.cc_email = Helpdesk::Ticket.default_cc_hash
    s.workspace_id = workspace_id
  end

  Helpdesk::TicketBody.seed(:account_id, :ticket_id) do |s|
    s.ticket_id = ticket.id
    s.account_id = account.id
    s.description = "Hey, I've recently moved to the Marketing Department from Sales but my payslip continues to show my old designation. Could you please update it with my current designation and share it with me?"
    s.description_html = "<div>Hey<br/><br/>I've recently moved to the Marketing Department from Sales but my payslip continues to show my old designation.<br/><br/>Could you please update it with my current designation and share it with me? </div>"
  end
end

def self.seed_it_ticket_ws_data
  ticket = Helpdesk::Ticket.seed(:account_id, :workspace_id, :subject) do |s|
    s.account_id = account.id
    s.subject = "What’s wrong with my email?"
    s.email = Helpdesk::EMAIL[:default_requester_email]
    s.status = ::Ticket::TicketField::TicketStatus::OPEN
    s.source = TicketConstants::SOURCE_KEYS_BY_TOKEN[:portal]
    s.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low]
    s.ticket_type = TicketConstants::INCIDENT
    s.cc_email = Helpdesk::Ticket.default_cc_hash
    s.workspace_id = workspace_id
  end

  #Ticket body separated to get ticket.requester in description in ITIL
  Helpdesk::TicketBody.seed(:account_id, :ticket_id) do |s|
    s.ticket_id = ticket.id
    s.account_id = account.id
    s.description = "Hi Team, I have been unable to send any emails since this morning. What’s going on? Regards, #{ticket.requester.name}"
    s.description_html = "<div>Hi Team,<br/> <br/>I have been unable to send any emails since this morning. What’s going on?<br/><br/>Regards,<br/> #{ticket.requester.name} </div>"
  end
end

def self.seed_facilities_ticket_ws_data
  ticket = Helpdesk::Ticket.seed(:account_id, :workspace_id, :subject) do |s|
    s.account_id = account.id
    s.subject = "Lost my access card"
    s.email = Helpdesk::EMAIL[:default_requester_email]
    s.status = ::Ticket::TicketField::TicketStatus::OPEN
    s.source = TicketConstants::SOURCE_KEYS_BY_TOKEN[:portal]
    s.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]
    s.ticket_type = selected_request_type || TicketConstants::CASE
    s.cc_email = Helpdesk::Ticket.default_cc_hash
    s.workspace_id = workspace_id
  end

  #Ticket body separated to get ticket.requester in description in ITIL
  Helpdesk::TicketBody.seed(:account_id, :ticket_id) do |s|
    s.ticket_id = ticket.id
    s.account_id = account.id
    s.description = "Hi I lost my access card on the way back from office yesterday. How do I obtain a new access card? Also, until the new access card is issued to me, could you help me understand how I can access the office again?"
    s.description_html = "<div>Hi <br><br>I lost my access card on the way back from office yesterday. How do I obtain a new access card? <br><br>Also, until the new access card is issued to me, could you help me understand how I can access the office again? </div>"
  end
end


def self.seed_finance_ticket_ws_data
  ticket = Helpdesk::Ticket.seed(:account_id, :workspace_id, :subject) do |s|
    s.account_id = account.id
    s.subject = "Salary not credited"
    s.email = Helpdesk::EMAIL[:default_requester_email]
    s.status = ::Ticket::TicketField::TicketStatus::OPEN
    s.source = TicketConstants::SOURCE_KEYS_BY_TOKEN[:portal]
    s.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]
    s.ticket_type = selected_request_type || TicketConstants::REQUEST
    s.cc_email = Helpdesk::Ticket.default_cc_hash
    s.workspace_id = workspace_id
  end

  #Ticket body separated to get ticket.requester in description in ITIL
  Helpdesk::TicketBody.seed(:account_id, :ticket_id) do |s|
    s.ticket_id = ticket.id
    s.account_id = account.id
    s.description = "Hey I believe our salary usually gets processed on the 28th of every month but I haven't received it till now.Could you please check what's wrong?"
    s.description_html = "<div>Hi <br><br>I believe our salary usually gets processed on the 28th of every month but I haven't received it till now.Could you please check what's wrong?</div>"
  end
end

def self.service_request_items
  [
    { :subject => "Request for Andrea: NDA Review (Customer)", :item_name => "NDA Review (Customer)", :qty => 1 }
  ]
end

def self.seed_legal_ticket_ws_data
  [
    ["Access to Litigation Documents Folder for Vanessa", 'jack@freshservice.com', "Hey I believe our salary usually gets processed on the 28th of every month but I haven't received it till now. Could you please check what's wrong?", "<div>Hey <br><br>As I'll be leaving the organization next month and Vanessa Smith will be taking over, could you please grant her access to the Litigation Documents folder so that I can help her understand what we've been working on?</div>", true],
    ["Legal Advice", 'jack@freshservice.com', "Could you please share guidelines on how our customer's personally identifiable information is to be handled if it's downloaded to the computer?", "<div>Could you please share guidelines on how our customer's personally identifiable information is to be handled if it's downloaded to the computer?</div>", false]
  ].each do |tkt|
    ticket = Helpdesk::Ticket.seed(:account_id, :workspace_id, :subject) do |s|
      s.account_id = account.id
      s.subject = tkt[0]
      s.email = tkt[1]
      s.status = ::Ticket::TicketField::TicketStatus::OPEN
      s.source = TicketConstants::SOURCE_KEYS_BY_TOKEN[:portal]
      s.priority = tkt[4] ? TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high] : TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low]
      s.ticket_type = selected_request_type || TicketConstants::REQUEST
      s.cc_email = Helpdesk::Ticket.default_cc_hash
      s.workspace_id = workspace_id
    end

    #Ticket body separated to get ticket.requester in description in ITIL
    Helpdesk::TicketBody.seed(:account_id, :ticket_id) do |s|
      s.ticket_id = ticket.id
      s.account_id = account.id
      s.description = tkt[2]
      s.description_html = tkt[3]
    end
  end
end

def self.seed_all_purpose_ticket_ws_data
  [
    ["My payslip is showing the wrong designation", "Hey I've recently moved to the Marketing Department from Sales but my payslip continues to show my old designation. Could you please update it with my current designation and share it with me?", "<div>Hey <br><br>I've recently moved to the Marketing Department from Sales but my payslip continues to show my old designation. <br><br>Could you please update it with my current designation and share it with me?</div>", true, 'andrea@freshservice.com'],
    ["Request for Jack: Event Registration", "Event Name: Marketing Impact Awards Location: Third Floor Auditorium Date: #{(Date.today+10).strftime("%Y-%m-%d")}", "<div>Event Name: Marketing Impact Awards <br>Location: Third Floor Auditorium <br>Date: #{(Date.today+10).strftime("%Y-%m-%d")}</div>", true,'jack@freshservice.com' ],
    ["Where can I find more information about employee health benefits?", "", "", false, 'jack@freshservice.com'],
    ["What's wrong with my email?", "Hi Team, I have been unable to send any emails since this morning. What's going on? Regards, Andrea", "<div>Hi Team, <br><br>I have been unable to send any emails since this morning. What's going on? <br><br>Regards, <br>Andrea</div>", true, 'andrea@freshservice.com']
  ].each do |tkt|
    ticket = Helpdesk::Ticket.seed(:account_id, :workspace_id, :subject) do |s|
      s.account_id = account.id
      s.subject = tkt[0]
      s.email = tkt[4]
      s.status = ::Ticket::TicketField::TicketStatus::OPEN
      s.source = TicketConstants::SOURCE_KEYS_BY_TOKEN[:portal]
      s.priority = tkt[3] ? TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium] : TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low]
      s.ticket_type = selected_request_type || TicketConstants::REQUEST
      s.cc_email = Helpdesk::Ticket.default_cc_hash
      s.workspace_id = workspace_id
    end

    #Ticket body separated to get ticket.requester in description in ITIL
    Helpdesk::TicketBody.seed(:account_id, :ticket_id) do |s|
      s.ticket_id = ticket.id
      s.account_id = account.id
      s.description = tkt[1]
      s.description_html = tkt[2]
    end
  end
end

begin
  return if account.msp? # should not create sample tickets during workspace creation in account mode: msp.
  send("seed_#{Current.workspace_creation_seeding[:template_type]}_ticket_ws_data") unless Workspace.current.cloned_workspace?
rescue => e
  Rails.logger.tagged("ESM-FIXTURE") { Rails.logger.info("Exception raised in tickets, #{e}\nMessage - #{e.message}\nBacktrace -\n#{e.backtrace.join("\n")}, acc: #{Account.current.id}") }
  NewRelic::Agent.notice_error(e, {description: "Error occurred while creating tickets for Acc ID = #{account.id}"}) if Rails.env.staging?
end
