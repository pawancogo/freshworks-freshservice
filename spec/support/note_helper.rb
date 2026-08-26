module NoteHelper

  def create_note(params = {})
    test_note = FactoryBot.build(:helpdesk_note, :source => params[:source],
                                          notable_id: params[:ticket_id] || params[:notable_id],
                                         :created_at => params[:created_at],
                                         :user_id => params[:user_id],
                                         :account_id => @account.id,
                                          notable_type: params[:notable_type] || 'Helpdesk::Ticket')
    test_note.incoming = params[:incoming] if params[:incoming]
    test_note.private = params[:private] if params[:private]
    test_note.category = params[:category] if params[:category]
    test_note.build_note_body(:body => params[:body], :body_html => params[:body])
    test_note.to_emails = params[:to_emails] if params[:to_emails]
    test_note.from_email = params[:from_email] if params[:from_email]
    test_note.cc_emails = params[:cc_emails] if params[:cc_emails]
    test_note.bcc_emails = params[:bcc_emails] if params[:bcc_emails]
    test_note.created_at = params[:created_at] if params[:created_at]
    test_note.updated_at = params[:updated_at] if params[:updated_at]
    if params[:attachments]
      params[:attachments].each do |attach|
        test_note.attachments.build(content: attach[:resource],
                                      description: attach[:description],
                                      account_id: test_note.account_id)
      end
    end
    test_note.save_note
    test_note
  end
end
