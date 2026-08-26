['note_helper.rb', 'ticket_helper.rb', 'email_configs_helper.rb'].each { |file| require "#{Rails.root}/spec/support/#{file}" }
module ConversationsTestHelper
  include NoteHelper
  include TicketHelper
  include EmailConfigsHelper

  def note_pattern(expected_output = {}, note)
    body_html = format_ticket_html(note, expected_output[:body]) if expected_output[:body]
    {
      conversation:
      {
        body: body_html || note.body_html,
        body_text: note.body,
        id: Integer,
        incoming: (expected_output[:incoming] || note.incoming).to_s.to_bool,
        private: (expected_output[:private] || note.private).to_s.to_bool,
        user_id: expected_output[:user_id] || note.user_id,
        support_email: note.support_email,
        ticket_id: expected_output[:ticket_id] || note.notable.display_id,
        to_emails: expected_output[:notify_emails] || note.to_emails,
        attachments: Array,
        created_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
        updated_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$}
      }
    }
  end

  def update_note_pattern(expected_output = {}, note)
    body = expected_output[:body] || note.body_html
    note_pattern(expected_output, note)[:conversation].merge(body: body)
  end

  def index_note_pattern(note)
    index_note = {
      from_email: note.from_email,
      cc_emails:  note.cc_emails,
      bcc_emails: note.bcc_emails,
      source: note.source
    }
    single_note = note_pattern({}, note)
    single_note.merge(index_note)
  end

  def private_index_note_pattern(note)
    response = {
      id: note.id,
      user_id: note.user_id,
      to_emails: note.to_emails,
      body: note.body_html,
      body_text: note.body,
      ticket_id: note.notable.display_id,
      created_at: note.created_at.iso8601,
      updated_at: note.updated_at.iso8601,
      incoming: note.incoming,
      private: note.private,
      support_email: note.support_email,
      source: note.source,
      from_email: note.from_email,
      cc_emails: note.cc_emails,
      bcc_emails: note.bcc_emails,
      quoted_text_html: note.quoted_text_html
    }
    response.merge!(private_attachments_association(note))
    response.merge!(private_cloud_files_association(note))
  end

  def private_attachments_association(note)
    return { attachments: [] } if note.attachments.blank?
    Helpdesk::AttachmentBlueprint.render_as_hash(note.attachments, { view: :private_api, root: :attachments })
  end

  def private_cloud_files_association(note)
    return { cloud_files: [] } if note.cloud_files.blank?
    Helpdesk::CloudFileBlueprint.render_as_hash(note.cloud_files, { view: :private_api, root: :cloud_files })
  end

  def reply_note_pattern(expected_output = {}, note)
    body_html = format_ticket_html(note, expected_output[:body]) if expected_output[:body]
    { 
      conversation:
      {
        body: body_html || note.body_html,
        body_text: note.body,
        id: Integer,
        user_id: expected_output[:user_id] || note.user_id,
        from_email: note.from_email,
        cc_emails: expected_output[:cc_emails] || note.cc_emails,
        bcc_emails: expected_output[:bcc_emails] || note.bcc_emails,
        ticket_id: expected_output[:ticket_id] || note.notable.display_id,
        to_emails: note.to_emails,
        attachments: Array,
        created_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
        updated_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$}
      }
    }
  end

  def ticket_reply_private_states_pattern(ticket)
    ticket_states = ticket.ticket_states
    {
      id: ticket.display_id,
      stats: {
        ticket_id: ticket_states.ticket_id,
        closed_at: ticket_states.closed_at,
        first_assigned_at: ticket_states.first_assigned_at,
        assigned_at: ticket_states.assigned_at,
        first_responded_at: ticket_states.first_response_time,
        agent_responded_at: ticket_states.agent_responded_at,
        status_updated_at: ticket_states.status_updated_at,
        first_resp_time_in_secs: ticket_states.first_resp_time_by_bhrs,
        resolution_time_in_secs: ticket_states.resolution_time_by_bhrs,
        requester_responded_at: ticket_states.requester_responded_at,
        created_at: ticket_states.created_at,
        updated_at: ticket_states.updated_at,
        resolved_at: ticket_states.resolved_at
      },
      state: ticket.ticket_subject_style
    }
  end

  def v1_note_payload
    { helpdesk_note: { body: Faker::Lorem.paragraph, to_emails: [Faker::Internet.email, Faker::Internet.email], private: true } }.to_json
  end

  def v2_note_payload
    agent_email1 = @agent.email
    agent_email2 = User.find { |x| x.email != agent_email1 && x.helpdesk_agent == true }.try(:email) || add_test_agent(@account, role: Role.find_by(name: 'Agent').id).email || add_test_agent(@account, role: Role.find_by(name: 'Agent').id).email
    { body: Faker::Lorem.paragraph, notify_emails: [agent_email1, agent_email2], private: true }.to_json
  end

  def v2_note_update_payload
    { body: Faker::Lorem.paragraph }.to_json
  end

  def v1_reply_payload
    { helpdesk_note: { body: Faker::Lorem.paragraph, source: 0, private: false,  cc_emails: [Faker::Internet.email, Faker::Internet.email], bcc_emails: [Faker::Internet.email, Faker::Internet.email] } }.to_json
  end

  def v2_reply_payload
    { body:  Faker::Lorem.paragraph, cc_emails: [Faker::Internet.email, Faker::Internet.email], bcc_emails: [Faker::Internet.email, Faker::Internet.email] }.to_json
  end
end
