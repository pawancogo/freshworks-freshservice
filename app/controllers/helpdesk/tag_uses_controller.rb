class Helpdesk::TagUsesController < ApplicationController

  def create
    ticket = Helpdesk::Ticket.find_by_param(params[:ticket_id], current_account)
    raise ActiveRecord::RecordNotFound unless ticket

    tag = Helpdesk::Tag.find_by(name: params[:name], account_id: current_account) || Helpdesk::Tag.new( name: params[:name],
      account_id: current_account.id)

    begin
      ticket.tags << tag
    rescue ActiveRecord::RecordInvalid => e
    end

    respond_to do |format|
        format.html {
          flash[:notice] = t(:'ticket.tags.create_success')
          redirect_back(fallback_location: root_path)
        }
        format.xml { render :xml => tag.to_xml , :status => :created }
        format.json { render :json => tag.to_json, :status => :created }
    end
  end

  def destroy
    ticket = Helpdesk::Ticket.find_by_param(params[:ticket_id], current_account)
    raise ActiveRecord::RecordNotFound unless ticket

    tag = ticket.tags.find_by(id: params[:id])
    raise ActiveRecord::RecordNotFound unless tag

    taggable_type = params[:taggable_type] || "Helpdesk::Ticket"
    # ticket.tags.delete(tag) does not call tag_use.destroy, so it won't 
    # decrement the counter cache. This is a workaround. need to re-work..now this will work only for ticket module
    
    Helpdesk::TagUse.find_by(taggable_id: ticket.id, tag_id: tag.id, taggable_type: taggable_type ).destroy
    count = tag.tag_uses_count - 1
    tag.update_attribute(:tag_uses_count,count )
    
    respond_to do |format|
        format.html {
          flash[:notice] = t(:'ticket.tags.destroy_success')
          redirect_back(fallback_location: root_path)
        }
        format.xml { render :xml => tag.to_xml }
        format.json { render :json => tag.to_json }
    end
    
  end
  
  
end
