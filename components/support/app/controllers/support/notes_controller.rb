class Support::NotesController < ApplicationController

  skip_before_action :check_privilege
  include ::Bot::NoteMethods

  before_action :set_native_mobile, :check_anonymous_user, only: [:create, :index]

  def create
    @ticket = Helpdesk::Ticket.find_by_param(params[:ticket_id], current_account)
    raise ActiveRecord::RecordNotFound unless @ticket
    return redirect_to(send(Helpdesk::ACCESS_DENIED_ROUTE)) unless ticket_reply_permission(@ticket)
    if @ticket.visible? && !create_note.nil?
      flash[:notice] = t(:'flash.tickets.notes.create.success')
    else
      flash[:error] = t(:'flash.tickets.notes.create.failure')
    end
    respond_to do |format|
      format.html{
        redirect_back(fallback_location: root_path)
      }
      format.nmobile {
        render :json => {:server_response => true}.to_json
      }
  end
  end

  def index
    @parent = Helpdesk::Ticket.find_by_param(params[:ticket_id], current_account) if params[:ticket_id]
    raise ActiveRecord::RecordNotFound unless @parent
    return redirect_to(send(Helpdesk::ACCESS_DENIED_ROUTE)) unless ticket_reply_permission(@parent)
    if params[:since_id].present?
      @notes = @parent.conversation_since_for_requester(params[:since_id])
    elsif params[:before_id].present?
      @notes = @parent.conversation_before_for_requester(params[:before_id])
    else
      @notes = @parent.conversation_for_requester(params[:page])
    end
    options = {}
    options.merge!({:human=>true}) if(!params[:human].blank? && params[:human].to_s.eql?("true"))  #to avoid unneccesary queries to users
    respond_to do |format|
      format.json do
        render json: @notes.to_json(options)
      end
      format.nmobile do   
          array = []
          @notes.each do |note|
             note_json=note.to_mob_json
          ## This has to be changed to full text html in to_mob_json method by the next deployment cycle of mobile team 
            note_json["note"]["body_html"]=note.full_text_html
            array << note_json   
            end   
            render json: array
          end 
    end
  end

  
  private
  def ticket_reply_permission(ticket)
    current_user.customer_ticket_reply_permission?(ticket: ticket)
  end
end
