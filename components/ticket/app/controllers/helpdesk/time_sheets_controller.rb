# encoding: utf-8
class Helpdesk::TimeSheetsController < ApplicationController

  include Helpdesk::Permissible
  include Helpdesk::TimeSheetsHelper
  include FormatDates

  around_replica_for(actions: %i[index])

  before_action { |c| c.requires_feature :timesheets }
  before_action :load_ticket, only: [:new, :create, :index, :show, :edit, :update, :destroy, :toggle_timer], if: -> { params.key?(:ticket_id) }
  before_action :load_time_entry, only: [ :show, :edit, :update, :destroy, :toggle_timer ]
  before_action :create_permission, only: :create
  before_action :timer_permission, only: :toggle_timer
  before_action :verify_permission, only: [:new, :create, :index, :show, :edit, :update, :destroy, :toggle_timer ]
  before_action :check_agents_in_account, only: [:create]
  before_action :set_native_mobile, only: [:create , :index, :destroy]
  before_action :format_date_time_fields, only: [:create, :update]

  rescue_from ActiveRecord::UnknownAttributeError, with: :handle_error

  def index
    options = { skip_custom_fields: true }
    unless @ticket.nil?
      @time_sheets = @ticket.all_time_sheets.includes(:user)
    else
      get_time_sheets # Added for time_sheets API
    end
    respond_to do |format|
      format.html do 
        render :index, :layout => false
      end
      format.xml do
        render :xml=>@time_sheets.to_xml({:root=>"time_entries"})
      end
       format.json do
        render json: @time_sheets.as_json(options)
      end
      format.nmobile do
        render json: @time_sheets.map { |timesheet| timesheet.to_mob_json(options) }
      end
    end
  end

  def new
    render :layout => false
  end

  def edit
    render :layout => false
  end
  
  def create
    hours_spent = params[:time_entry][:hhmm]
    params[:time_entry].delete(:hhmm)

    update_running_timer params[:time_entry][:user_id] if hours_spent.blank?
    
    sync_installed_apps #added to sync the installed apps

    workable_id_for_api

    time_entry =  { "start_time" => Time.zone.now(),
                    "executed_at" => Time.zone.now(),
                    "time_spent" => convert_duration(hours_spent),
                    "timer_running" => hours_spent.blank?
                  }.merge(params[:time_entry])
    @time_entry = scoper.new(time_entry)    #throws unknown attribute error
    if @time_entry.save
      respond_to_format @time_entry
    else
      respond_to do |format|
        format.json { render :json =>@time_entry.errors, :status => :unprocessable_entity}
        format.nmobile { render json: { success: false, errors: @time_entry.errors.full_messages } }
      end
    end
  end
   
  def show
     respond_to_format @time_entry
  end

  def allowed_permit_action?
    [:update].include?(action_name.to_sym)
  end

  def accessible_permit_keys
    [:hhmm, :billable, :executed_at_date, :executed_at_time, :note, :time_spent, custom_field: {}]
  end

  def permit_cname
    :time_entry
  end

  def update  
    params[:time_entry].delete(:timer_running) #update timer_running not allowed in api
    hours_spent = params[:time_entry][:hhmm]
    params[:time_entry].delete(:hhmm)
    params[:time_entry].merge!({:time_spent => convert_duration(hours_spent)}) unless hours_spent.blank?
    time_entry = params[:time_entry]

    unless params[:time_entry][:user_id].blank?
      raise ActiveRecord::RecordNotFound if current_account.agents.find_by(user_id: params[:time_entry][:user_id]).blank?
    end

    if @time_entry.update(time_entry)
      respond_to_format @time_entry
    else
      respond_to do |format|
        format.json { render :json =>@time_entry.errors, :status => :unprocessable_entity}
        format.nmobile { render json: { success: false, errors: @time_entry.errors.full_messages } }
      end
    end
  end 
  
  def toggle_timer     
     if @time_entry.timer_running
        @time_entry.update({ :timer_running => false, :time_spent => calculate_time_spent(@time_entry) })        
     else
        update_running_timer @time_entry.user_id
        @time_entry.update({ :timer_running => true, :start_time => Time.zone.now })
     end
     sync_installed_apps
     respond_to_format @time_entry
  end
  
  def destroy
    @time_entry.destroy    
    respond_to do |format|
      format.js
      format.html
      format.nmobile do
        render :json => {:success => true} 
      end
      format.xml do 
        render :xml => {:success => true} 
      end
      format.json do
        render :json => :deleted 
      end
    end
  end

private
  def scoper
    current_account.time_sheets
  end

  def convert_duration(duration)
    if duration&.to_s =~ /^([0-9]|0[0-9]|1[0-9]|2[0-3]):[0-5][0-9]$/
      time_pieces = duration.split(":")
      hours = time_pieces[0].to_i
      minutes = (time_pieces[1].to_f/60.0)

      duration = hours + minutes
    end

    (duration.to_f * 60 * 60).to_i
  end
  
  def load_time_entry
    @time_entry = @ticket ? @ticket.all_time_sheets.find(params[:id]) : scoper.find(params[:id])
  end
  
  def load_ticket
    @ticket = current_account.tickets.find_by(display_id: params[:ticket_id])
    @ticket || raise(ActiveRecord::RecordNotFound)
  end
  
  #Following method will stop running timer for the user. at a time one user can have only one timer..
  def update_running_timer user_id
    @time_cleared = current_account.time_sheets.find_by(user_id: user_id, timer_running: true)
    if @time_cleared
       @time_cleared.update({:timer_running => false, :time_spent => calculate_time_spent(@time_cleared) }) 
    end
  end

  def sync_installed_apps
    Integrations::TimeSheetsSync.applications.each do |app_name|
      installed_app = current_account.installed_applications.with_name(app_name)
      next if installed_app.blank?  
      Integrations::TimeSheetsSync.send(app_name,installed_app.first,@time_entry,current_user) unless @time_entry.blank?
      Integrations::TimeSheetsSync.send(app_name,installed_app.first,@time_cleared,current_user) unless @time_cleared.blank?
    end
  end
  
  def calculate_time_spent time_entry
    from_time = time_entry.start_time
    to_time = Time.zone.now
    from_time = from_time.to_time if from_time.respond_to?(:to_time)
    to_time = to_time.to_time if to_time.respond_to?(:to_time)
    running_time =  ((to_time - from_time).abs).round 
    return (time_entry.time_spent + running_time)
  end

  def respond_to_format result
    respond_to do |format|
      format.js
      format.html
      format.nmobile do
        render :json => {:success => true, :item => result.to_mob_json_detail}.to_json and return
      end
      format.xml do 
        render :xml => result.to_xml and return 
      end
      format.json do
        if(result.frozen?)
          render :json => {:success => true}
        else
          render :json => result.to_json and return 
        end
      end
    end
  end

  #API Method
  def get_time_sheets
    # start date is set to the zero if nothing is specified similarly End date is set to current time.
    start_date = (params[:start_date].blank?) ? Time.zone.at(0) : Time.zone.parse(params[:start_date])
    end_date =  (params[:end_date].blank?) ? Time.zone.now.to_time : Time.zone.parse(params[:end_date])
    
    #agent/email name 
    email = params[:email]
    unless email.blank?
      requester = current_account.user_emails.user_for_email(email) 
      unless requester.nil? 
        params[:agent_id] = requester.agent.user_id if requester.agent?
      end
    end
    company_id = []
    # company_id = params[:company_id] || [] 
    # unless params[:company_name].blank?
    #   company = current_account.companies.find_by_name(params[:company_name])
    #   # raise ActiveRecord::RecordNotFound if(company.blank?)#indication company not found
    #   company_id = company.id unless company.nil?
    # end
    agent_id = params[:agent_id] || []

    billable = (!params[:billable].blank? && !params[:billable].to_s.eql?("falsetrue")) ? [params[:billable].to_s.to_bool] : true
    #search by contact
    contact_email = params[:contact_email]

    # company_id and agent_id if passed null will return all data.
    @time_sheets = (if contact_email.present?
                      current_account.time_sheets.for_contacts(contact_email).by_agent(agent_id).created_at_inside(start_date, end_date).hour_billable(billable)
                    else
                      current_account.time_sheets.by_agent(agent_id).created_at_inside(start_date, end_date).hour_billable(billable)
                    end).paginate(page: params[:page], per_page: 30)
  end

   def workable_id_for_api
    #Added for API calls where user will not be knowing the id for ticket, instead provide only the display id.
    #Need to think about another way of handling this
    if params[:time_entry][:workable_id].blank? #this will be always present when called from portal's 'Add Time'
      check_ticket = current_account.tickets.find_by(display_id: params[:ticket_id]) unless params[:ticket_id].nil?
      unless check_ticket.blank?
        params[:time_entry][:workable_id] = check_ticket.id
      else
          raise ActiveRecord::RecordNotFound
      end
    end
  end

  def check_agents_in_account
    #ADDED for SECURITY ISSUE: Users from other account are allowed to be added
    #by specifying user_id in the api.
    unless params[:time_entry][:user_id].blank?
      handle_error(StandardError.new("Agent not found for given user_id")) if current_account.agents.find_by(user_id: params[:time_entry][:user_id]).blank?
    else
      params[:time_entry][:user_id] = current_user.id
    end
  end

  def create_permission
    if(!privilege?(:edit_time_entries) && params[:time_entry][:user_id].to_i != current_user.id)
      flash[:error] = t('flash.tickets.timesheet.create_error')
      respond_to do |format|
        format.js
        format.json{render :json => {:access_denied => true}}
      end
    end
  end

  def timer_permission
    if(!privilege?(:edit_time_entries) && @time_entry.user_id != current_user.id)
      flash[:error] = t('flash.tickets.timesheet.create_error')
      respond_to do |format|
        format.js
        format.json{render :json => {:access_denied => true}}
      end
    end
  end

  def verify_permission
    return verify_ticket_permission(@ticket) if params[:ticket_id]
    if @time_entry && @time_entry.workable.is_a?(Helpdesk::Ticket)
      time_entry_ticket = @time_entry.workable
      verify_ticket_permission(time_entry_ticket)
    end
  end

end

