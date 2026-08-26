module ApiWebhooks::PlaceholderMethods

  NOTE_PLACEHOLDERS = [
    ['{{note.id}}', 'note_id'],
    ['{{note.description_text}}', 'note_comment'],
    ['{{note.description}}', 'note_comment_html'],
    ['{{note.private}}', 'note_private'],
    ['{{note.commenter.name}}', 'note_commenter_name'],
    ['{{note.commenter.email}}', 'note_commenter_email'],
    ['{{note.note_ticket.original_id}}', 'ticket_display_id'],
    ['{{note.note_ticket.subject}}', 'ticket_subject'],
    ['{{note.api_attachments}}', 'note_attachments'],
    ['{{note.note_source}}', 'note_source'],
  ].deep_freeze

  USER_PLACEHOLDERS = [
    ['{{user.id}}','user_id'],
    ['{{user.address}}','user_address'],
    ['{{user.is_agent}}','user_agent'],
    ['{{user.first_name}}','user_firstname'],
    ['{{user.last_name}}','user_lastname'],
    ['{{user.departments}}','user_departments'],
    ['{{user.email}}','user_email'],
    ['{{user.active}}','user_active'],
    ['{{user.job_title}}','user_job_title'],
    ['{{user.phone}}','user_phone_number'],
    ['{{user.mobile}}','user_mobile_number'],
    ['{{user.description}}','user_description'],
    ['{{user.address}}','user_address']
  ].deep_freeze

	def ticket_placeholder
    place_holders = [
      ['{{ticket.id}}','ticket_display_id'],
      ['{{ticket.raw_id}}','ticket_id'],
      ['{{ticket.subject}}','ticket_subject'],
      ['{{ticket.description}}','ticket_description_html'],
      ['{{ticket.description_text}}','ticket_description'],
      ['{{ticket.deleted}}','ticket_is_deleted'],
      ['{{ticket.url}}','ticket_url'],
      ['{{ticket.public_url}}','ticket_public_url'],
      ['{{ticket.portal_url}}','ticket_portal_url'],
      ['{{ticket.status}}','ticket_status'],
      ['{{ticket.priority}}','ticket_priority'],
      ['{{ticket.source}}','ticket_source'],
      ['{{ticket.ticket_type}}','ticket_type'],
      ['{{ticket.tags}}','ticket_tags'],
      ['{{ticket.due_by_time}}','ticket_due_by_time'],
      ['{{ticket.requester.name}}','ticket_requester_name'],
      ['{{ticket.requester.firstname}}' ,'ticket_requester_firstname'],
      ['{{ticket.requester.lastname}}' ,'ticket_requester_lastname'],
      ['{{ticket.requester.email}}','ticket_requester_email'],
      ["{{ticket.department}}","ticket_department_name"],
      ['{{ticket.requester.phone}}','ticket_requester_phone'],
      ['{{ticket.requester.address}}','ticket_requester_address'],
      ['{{ticket.group.name}}','ticket_group_name'],
      ['{{ticket.agent.name}}','ticket_agent_name'],
      ['{{ticket.agent.email}}','ticket_agent_email'],
      ['{{ticket.latest_public_comment}}','ticket_latest_public_comment'],
      ['{{service_desk_name}}', 'helpdesk_name'],
      ['{{ticket.portal_name}}','ticket_portal_name'],
      ['{{ticket.category_def}}', 'ticket_category'],
      ['{{ticket.sub_category_def}}', 'ticket_sub_category'],
      ['{{ticket.item_category_def}}', 'ticket_item_category'],
    ]
    current_account.ticket_fields.all_custom_fields.each do |custom_field|
      name = custom_field.name[0..custom_field.name.rindex('_') - 1]
      place_holders << ["{{ticket.#{name}}}", "ticket_custom_fields__#{name}"] unless name == "type"
    end
    place_holders
  end

  def note_placeholder
    NOTE_PLACEHOLDERS
  end

  def user_placeholder
    USER_PLACEHOLDERS
  end
end