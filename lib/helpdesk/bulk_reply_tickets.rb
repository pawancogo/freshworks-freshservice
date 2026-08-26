class Helpdesk::BulkReplyTickets
  
  include CloudFilesHelper
  attr_accessor :params, :attachments

  def initialize(args)
    self.params = args
    self.attachments = {:new => [], :shared => []}
    
    load_attachments
  end

  def act
    Account.current.tickets.where(display_id: params[:ticket_ids]).each do |tkt|
      newrelic_begin_rescue {
        add_reply tkt
      }
    end
  end

  def cleanup!
    Helpdesk::Attachment.destroy(attachment_params) if new_attachments?
    User.reset_current_user
  end

  private

    def load_attachments
      self.attachments[:new] = load_new_attachments if new_attachments?
      self.attachments[:shared] = load_shared_attachments if shared_attachments?
    end

    def new_attachments?
      attachment_params.present?
    end

    def shared_attachments?
      params[:shared_attachments].present?
    end

    def load_new_attachments
      (fetch_attachment_records || []).map do |attachment_obj|
        io  = URI.open attachment_obj.authenticated_s3_get_url
        if io
          def io.original_filename; base_uri.path.split('/').last.gsub("%20"," "); end
        end
        io
      end
    end

    def fetch_attachment_records
      Helpdesk::Attachment.where(id: attachment_params)
    end

    def load_shared_attachments
      Helpdesk::Attachment.where(id: params[:shared_attachments])
    end

    def add_reply ticket
      note = ticket.notes.build note_params(ticket)
      build_attachments note
      note.save_note!
    end

    def note_params ticket
      {
        note_body_attributes: reply_content(ticket),
        from_email: ticket.friendly_reply_email,
        cc_emails: ticket.current_cc_emails,
        source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN["email"],
        user_id: params[:user_id],
        private: params[:private] || false
      }
    end

    def reply_content ticket
      render_hash = {'ticket' => ticket, 'service_desk_name_source' => { entity: ticket }}
      render_hash.update({'approval' => ticket.get_final_approval}) if ticket.respond_to?(:approvals) && body_html =~ /approval/i
      {
        body_html: Liquid::TemplateWrapper.parse(body_html).render(render_hash)
      }
    end

    def body_html
      params[:body]
    end

    def build_attachments note
      build_new_attachments(note)
      build_cloud_file_attachments(note)
      build_shared_attachments(note)
    end

    def build_new_attachments note
      (attachments[:new] || []).each do |att|
        note.attachments.build(:content => att , :account_id => note.account_id)
      end
    end 

    def build_shared_attachments note
      (attachments[:shared] || []).each do |a|
        note.shared_attachments.build(:account_id => note.account_id,:attachment=> a )
      end
    end

    def build_cloud_file_attachments note
      attachment_builder(note, [], params[:cloud_file_attachments])
    end

    def attachment_params
      @attachment_params ||= params[:attachments]
    end

end
