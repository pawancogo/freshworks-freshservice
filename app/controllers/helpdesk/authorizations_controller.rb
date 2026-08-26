class Helpdesk::AuthorizationsController < ApplicationController
 

  include HelpdeskControllerMethods

  def index
    @items = Helpdesk::Authorization.paginate(
      :page => params[:page], 
      :order => Helpdesk::Ticket::SORT_SQL_BY_KEY[(params[:sort] || :created_asc).to_sym],
      :per_page => 20)
  end
  
  def autocomplete #Copied from HelpDeskControllerMethods -Shan
      deliver_autocomplete autocomplete_scoper
  end
  
  def agent_autocomplete
     deliver_autocomplete autocomplete_scoper.technicians
  end

  def deliver_autocomplete auto_scoper
    items = auto_scoper.select(["users.id as `id` , users.name as `name`, user_emails.email as `email_found`"])
      .joins(["INNER JOIN user_emails ON user_emails.user_id = users.id AND user_emails.account_id = users.account_id"])
      .where(["(users.name like ? or user_emails.email like ?) and users.deleted = 0", "%#{params[:v]}%", "%#{params[:v]}%"])
      .limit(1000)
    r = {:results => items.map {|i| {:id => i.email_found, :value => i.name, :user_id => i.id }}}
    r[:results].push({:id => current_account.kbase_email, :value => ""}) if params[:v] =~ /(kb[ase]?.*)/
    
    respond_to do |format|
      format.json { render :json => r.to_json }
    end
  end

  def department_autocomplete
    respond_to do |format|
      format.json {
        render json: current_account.departments.custom_search(params[:name]).map{ |department|
          [department.name, department.id]
        }
      }
    end
  end

protected

  def item_url
    helpdesk_authorizations_url
  end

  def autocomplete_field
    'email'
  end

  def autocomplete_scoper
    current_account.users
  end
  
  def autocomplete_id(item)
    item.id
  end

  def edit_error
    redirect_back(fallback_location: root_path)
  end

  def create_error
    redirect_back(fallback_location: root_path)
  end

end
