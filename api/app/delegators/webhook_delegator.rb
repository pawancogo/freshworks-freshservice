class WebhookDelegator < BaseDelegator
  attr_accessor :agent, :ticket, :contact

  validate :validate_agent_email, if: -> { self[:agent_email] }
  validate :validate_ticket_id, if: -> { self[:ticket_display_id] }
  validate :validate_contact_id, if: -> { self[:contact_id] }

  def validate_ticket_id
	    ticket = Account.current.tickets.find_by(display_id: self[:ticket_display_id])
	    errors.add(:no_ticket, :no_ticket) and return unless ticket
	    self.ticket = ticket
	  end

	  def validate_agent_email
	    agent = Account.current.technicians.where(email: self[:agent_email]).first
	    errors.add(:agent_email, :"is invalid") and return unless agent
	    agent.make_current
	    self.agent = agent
	  end

	  def validate_contact_id
	    contact = Account.current.users.find_by(id: self[:contact_id])
	    errors.add(:no_contact, :no_contact) and return unless contact
	    self.contact = contact
	  end

end
