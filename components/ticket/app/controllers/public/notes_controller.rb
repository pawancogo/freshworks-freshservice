class Public::NotesController < ApplicationController

  include ParserUtil
  include SupportNoteControllerMethods
  include PagySupportMethods
  include ::PortalSelector::ControllerMethods
  
  skip_before_action :check_privilege
  before_action :validate_feature, only: :index
  before_action :load_parent
  helper_method :for_public

  def index
    respond_to do |format|
      format.html do
        @notes = load_notes([:attachments_sharable, :cloud_files, :survey_remark, :user])
        head :ok, status: :no_content and return if @notes.blank?
        render partial: '/helpdesk/tickets/note', collection: @notes, status: :ok
      end
      format.json do
        @notes = load_notes([:schema_less_note])
       render json: { success: true, public_notes: @notes }.to_json
     end
      format.nmobile do
        @notes = load_notes([:attachments_sharable, :user])
        public_notes = []
        @notes.each do |note|
          note_json = note.to_mob_public_json
          note_json['note']['body_html'] = note.full_text_html
          public_notes << note_json
        end
        render json: { success: true, public_notes: public_notes }.to_json
      end
    end
  end

  def create

    unless current_user
      unless can_add_note?(params[:requester_email])
         flash[:error] = t(:'flash.tickets.notes.create.invalid_email')
         return redirect_back(fallback_location: root_path)
      end
    end
    @attachments = params[:helpdesk_note].delete(:attachments)
    @note = @ticket.notes.build({
          "incoming" => true,
          "private" => false,
          "source" => Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'],
          "user_id" => (current_user && current_user.id) || (@requester && @requester.id),
          "account_id" => current_account && current_account.id
        }.merge(params[:helpdesk_note]))
    
    build_attachments
    begin
      user = current_user || @requester
      user.make_current
      if @note.save_note
        update_cc_list if (current_user || @requester).privilege?(:client_manager)
        flash[:notice] = t(:'flash.tickets.notes.create.success')
      else
        flash[:error] = t(:'flash.tickets.notes.create.failure')
      end
    ensure
      User.reset_current_user
    end
    respond_to do |format|
      format.html{
        redirect_back(fallback_location: root_path)
      }
    end
  end
  
  
  private
    def validate_feature
      access_denied unless request.headers['X-Requested-With'].eql?('XMLHttpRequest') || %w(nmobile json).include?(params[:format])
    end

    def load_notes(eager_load_options = [])
      eager_load_options.push(:attachments, :note_body)

      if :asc.eql?(params[:order])
        @notes = paginate_items(@ticket.notes.includes(eager_load_options).public_notes.exclude_source('meta').exclude_source('feedback'))
      else
        @notes = paginate_items(@ticket.notes.includes(eager_load_options).public_notes.exclude_source('meta').exclude_source('feedback').newest_first)
      end
    end

    def load_parent
      @show_public_page = true
      schema_less_ticket = current_account.schema_less_tickets.find_by(access_token: params[:ticket_id])
      @ticket = current_account.archived_tickets.exclude_archived_ws.find_by(access_token: params[:ticket_id]) if Account.current.ticket_archival? && !schema_less_ticket
      @ticket ||= schema_less_ticket.ticket&.from_non_archived_ws
      raise ActiveRecord::RecordNotFound unless @ticket
    end

    def for_public
      @show_public_page
    end

    def can_add_note?(email)
      @requester = current_account.user_emails.user_for_email(email)
      return false if @requester&.deleted? # Restricting Deactivated users to add notes from public tickets page.
      return true if @requester && @requester.id == @ticket.requester_id  # return if requester had added note
      get_cc_email
      @cc_parsed_array.each do |cc_parsed|
        if cc_parsed[:email].include?(email)    #check if cc has added a note
          unless @requester
            @requester = UserCreateService.new({ user_params: { email: email }, portal: current_portal, portal_selection: current_portal_selection}).call
            return false if @requester.nil?
          end
          return true # cc has added
        end
      end
      return false     #  not an cc or not a requester or not a valid user    
    end

    def get_cc_email
      cc_email_hash_value = @ticket.cc_email_hash
      @cc_parsed_array = []
      if cc_email_hash_value
        cc_array =  cc_email_hash_value[:cc_emails] 
        cc_array.each do |cc|
          @cc_parsed_array <<  parse_email_text(cc)
        end
      end
    end

end
