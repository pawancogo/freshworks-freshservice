module Integrations::InstalledApplicationsHelper
	QUICKBOOKS_PLACEHOLDER = {
    tickets: [
			['{{ticket.id}}', 'Ticket ID', '', 'ticket_id'],
			['{{ticket.subject}}', 'Subject', '', 'ticket_subject'],
			['{{ticket.public_url}}', 'Public Ticket URL', 'URL for accessing the tickets without login', 'ticket_public_url'],
			['{{ticket.due_by_time}}', 'Due by time', '', 'ticket_due_by_time'],
			['{{ticket.tags}}', 'Tags', '', 'ticket_tags'],
			['{{ticket.group.name}}', 'Group name', '', 'ticket_group_name'],
			['{{ticket.agent.name}}', 'Agent name', '', 'ticket_agent_name'],
			['{{ticket.agent.email}}', 'Agent email', "", 'ticket_agent_email'],
			['{{ticket.requester.name}}', 'Ticket Requester name', '', 'ticket_requester_name'],
			['{{ticket.requester.firstname}}', 'Ticket Requester first name', '', 'ticket_requester_firstname'],
			['{{ticket.requester.lastname}}', 'Ticket Requester last name', '', 'ticket_requester_lastname'],
			['{{ticket.from_email}}', 'Ticket Requester email', "", 'ticket_requester_email'],
			['{{ticket.requester.phone}}', 'Requester phone number', "", 'ticket_requester_phone'],
			['{{ticket.requester.address}}', 'Requester address', "", 'ticket_requester_address']
		],
		ticket_fields: [
			['{{ticket.status}}', 'Status', '', 'ticket_status'],
			['{{ticket.ticket_type}}', 'Ticket type', '', 'ticket_type']
		],
		helpdesk: [
			['{{service_desk_name}}', 'Service Desk name', '', 'helpdesk_name'],
			['{{ticket.portal_name}}', 'Product portal name', 'Product specific portal name in multiple product/brand environments.', 'ticket_portal_name']
		]
	}.deep_freeze
	
	def quickbooks_tickets_placeholder
		QUICKBOOKS_PLACEHOLDER
  end
end