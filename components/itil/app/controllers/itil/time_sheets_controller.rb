class Itil::TimeSheetsController < Helpdesk::TimeSheetsController
  include Mobile::Controllers::Itil::TimeSheet
  include Itil::Permissions
  include Itil::TimeSheetsHelper
  
  skip_before_action :load_ticket, :verify_permission

  before_action :load_params_for_api, only: [:create, :index, :new], if: :api_call?
  before_action :load_module, only: [:show, :index, :new, :create, :edit, :update, :toggle_timer, :destroy]
  before_action :verify_module_permission, only: [:show, :create, :index, :update, :toggle_timer, :destroy]
  before_action :params_for_update, only: [:update], if: :api_call?
  before_action :validate_task, only: [:create, :update], if: :api_call?
  before_action :check_module_privilege_for_api, only: [:create, :update, :toggle_timer], if: :api_call?
  before_action :set_native_mobile, only: [:index, :create, :update, :new, :edit, :toggle_timer, :destroy]

  TIME_SHEET_MODULE_TYPES = %w(tickets problems changes releases itil_changes).freeze 

  def index
    options = { skip_custom_fields: true}
    respond_to do |format|
      format.html do
        @time_sheets = @item.time_sheets.includes({user: :avatar}).all
        render :index, :layout => false
      end
      format.json do
        unless @item.nil?
          @time_sheets = @item.time_sheets.includes(:user).all
        else
          get_time_sheets
        end
        render json: @time_sheets.as_json(options)     #:include => {:workable =>{:include => [:requester]}})
      end
      format.nmobile do
        @time_sheets = @item.time_sheets.includes({:user => :avatar}).all
        render json: { time_entries: @time_sheets.map { |time_entry| time_entry.to_mob_json_detail(options)[:time_entry] }}
      end
    end
  end

  def new
    respond_to do |format|
      format.js{}
      format.nmobile {        
        render :json => {:time_sheets_properties => time_sheet_form_json}
      }
    end
  end

  def edit
    respond_to do |format|      
      format.js{}
      format.nmobile {
        render :json => {:time_sheets_properties => time_sheet_form_json}
      }
    end
  end

  private

  def load_time_entry
    load_params_for_api if api_call?
    @time_entry = scoper.find(params[:id])
  end
  
  def scoper
    current_account.send(module_type).find_by(display_id: params[:module_id]).time_sheets
  end

  def module_type
    ((params[:module] == "changes")? "itil_changes" : params[:module]) if TIME_SHEET_MODULE_TYPES.include?(params[:module])
  end

  def load_module
    @item = current_account.send(module_type).find_by!(display_id: params[:module_id]) if params[:module] && params[:module_id]
  end

  def load_params_for_api
    params[:module] = params[:ticket_id] ? "tickets" : (params[:problem_id] ? "problems" : (params[:change_id] ? "changes" : (params[:release_id] ? "releases" : nil )))
    params[:module_id] = params["#{params[:module].singularize}_id".to_sym] if params[:module]
  end

  def params_for_update
    params[:time_entry].delete(:user_id) #user_id updation not allowed in FS
  end

  def validate_task
    handle_error(StandardError.new("Task not found for given item")) if params[:time_entry][:it_task_id].present? && @item.itil_tasks.find_by(id: params[:time_entry][:it_task_id]).nil?
  end

  def check_module_privilege_for_api
    item = @item.class.to_s.demodulize.downcase.pluralize
    access_denied if !(privilege?("edit_#{item}".to_sym) || privilege?("manage_#{item}".to_sym))
  end

  def workable_id_for_api
  end

  def get_time_sheets 
    # start date is set to the zero if nothing is specified similarly End date is set to current time.
    start_date = (params[:start_date].blank?) ? Time.zone.at(0) : params[:start_date]
    end_date =  (params[:end_date].blank?) ? Time.zone.now.to_time : params[:end_date]
    page = params[:page]
    per_page = (params[:per_page].blank? || params[:per_page].to_i > 50) ? 50 : params[:per_page]
    
    raise ActiveRecord::RecordNotFound if params[:agent_id] && current_account.agents.find_by(user_id: params[:agent_id]).blank?

    #agent/email name 
    email = params[:email]
    unless email.blank?
      requester = current_account.users.find_by(email: email)
      if !requester.nil? && requester.agent? 
        params[:agent_id] = requester.id
      else
        raise ActiveRecord::RecordNotFound
      end
    end
    department_ids = params[:departments] ? params[:departments].split(',') : []
    agent_id = params[:agent_id] || []
    module_name = (["ticket","problem","change","release"].include?(params[:module_name]) && department_ids.blank?) ? params[:module_name] : "ticket"

    group_ids = params[:groups] ? params[:groups].split(',') : []
    billable = !params[:billable].blank? ? params[:billable].to_s.to_bool : [true,false]

    criteria_hash = {:groups => group_ids,:departments => department_ids}
    @time_sheets = current_account.time_sheets.by_agent(agent_id).created_at_inside(start_date,end_date).hour_billable(billable).
                          find_by_module(module_name,criteria_hash,true,page,per_page)
  end

  def verify_module_permission
    if params[:module] == "tickets".freeze
      if verify_ticket_permission(@item) && @time_entry
        time_entry_parent = @time_entry.workable
        verify_ticket_permission(time_entry_parent)
      end
    else
      module_name = params[:module] == "itil_changes" ? "change" : params[:module]
      verify_itil_permission(@item, module_name.singularize)
    end
    access_denied if User.current.business_agent? && module_type != 'tickets'
  end

end
