class Itil::SchedulesController < Admin::AdminController

include FormatDates
include ::Cmdb::AssetPermissionsConcern
include StrongParams::Ticket

verify_workspace_access! mod: :scheduler
before_action { |c| c.requires_feature :scheduler }
before_action :load_schedule, only: [:edit, :clone_rule, :update, :update_status, :destroy]
before_action :parse_dates, only: [:update, :create]
before_action :reset_requester_id, only: [:create, :update]
before_action :validate_asset_privileges, only: [:create, :update]

def index
  @schedules=scoper.where(status: [Itil::ScheduleConstants::STATUS_KEYS_BY_TOKEN[:running],Itil::Schedule::STATUS_KEYS_BY_TOKEN[:on_hold]])
end

def show
   redirect_to resource_locator('schedules', :index)
end   

def new
 	@schedule =scoper.new({:frequency =>  Itil::ScheduleConstants::FREQUENCY_KEYS_BY_TOKEN[:monthly], :period_attributes => {}, :handler_attributes => {}})
end

def create
  @schedule = scoper.new(params[:itil_schedule])
  if @schedule.save
    respond_to do |format|
      format.html do
        redirect_to resource_locator('schedules', :index), notice: t("itil.schedule.created"), name: @schedule.name
      end
    end
  else
    err_str = ""
    @schedule.errors.each { |error| err_str << " #{error.attribute} #{error.message} <br />" }
    flash[:error] = err_str.html_safe
    render action: 'new'
  end
end

def update
  params[:itil_schedule][:period_attributes][:schedule_data][:job_id] = @schedule.period.schedule_data[:job_id] # add job id
  if @schedule.update(params[:itil_schedule])
    flash[:highlight] = dom_id(@schedule)
    respond_to do |format|
          format.html do
            redirect_to resource_locator('schedules', :index) ,
            notice: t("itil.schedule.updated"), name: @schedule.name
          end
    end
    else
         err_str = ""
         @schedule.errors.each { |error| err_str << " #{error.attribute} #{error.message} <br />"  }
         respond_to do |format|
            format.html do
              render action: :new,
              notice: RailsSanitizer.full_sanitizer.sanitize(err_str)
            end
        end
    end
end

def destroy  
  if @schedule.destroy
   respond_to do |format|
            format.html do
              redirect_to resource_locator('schedules', :index) ,
              notice: t("itil.schedule.deleted"), name: @schedule.name
            end
    end
    else
         err_str = ""
         @schedule.errors.each { |error| err_str << " #{error.attribute} #{error.message} <br />"  }
         respond_to do |format|
            format.html { render :action=> :new,
               :notice => err_str.html_safe }
        end
    end
end

def clone_rule
  @schedule.name = "%s #{@schedule.name}" % I18n.t('dispatch.copy_of')
  render action: :edit
end

def update_status 
  @schedule.update_attribute(:status, (params[:value].to_bool ? Itil::ScheduleConstants::STATUS_KEYS_BY_TOKEN[:running] : Itil::Schedule::STATUS_KEYS_BY_TOKEN[:on_hold] ))
    render body: "success"
end

private 

def allowed_permit_action?
  [:create, :update].include?(action_name.to_sym)
end

def accessible_permit_keys
  [
    :name, :frequency,
    period_attributes: [
      :schedule_ends_on, :max_no_of_occurrences,
      schedule_data: [:days, :months, :on_date, :start_date, :repeat_monthly_week, :repeat_monthly_day, :every, :monthly_schedule_type, :one_time_schedule_date, :hour, :min, :schedule_ends, days: [], months: []]
    ],
    handler_attributes: [
      :description_html,
      handler_data: [:cc_emails, helpdesk_ticket: ticket_permit_keys, cc_emails: []]
    ]
  ]
end

def ticket_permit_keys
  fields = ::Ticket::ApiTicketConstants::UPDATE_TICKET_PROPERTIES_FIELDS | [:ticket_type, cmdb_requests_attributes: [:item_ids], custom_field: custom_fields_permit_keys(module_path: %w(itil_schedule handler_attributes handler_data helpdesk_ticket))]
  fields |= PlanningConcern::WLM_SCHEDULER_FIELDS if Account.current.workload_management_enabled?
  fields
end

def permit_cname
  :itil_schedule
end
alias_method :nscname, :permit_cname

def helpdesk_ticket_params
  params[permit_cname].dig(:handler_attributes, :handler_data, :helpdesk_ticket)
end

#convert handler and periodic dates into default format before saving 
def parse_dates
  period_dates = params[:itil_schedule][:period_attributes]
  period_dates[:schedule_data][:one_time_schedule_date] = default_date_format(period_dates[:schedule_data][:one_time_schedule_date])
  period_dates[:schedule_ends_on] = default_date_format(period_dates[:schedule_ends_on])
  period_dates[:schedule_data][:start_date] = default_date_format(period_dates[:schedule_data][:start_date])
  handler_dates = params[:itil_schedule][:handler_attributes][:handler_data][:helpdesk_ticket][:custom_field]
  if handler_dates
    handler_dates.keys.grep(/(_date$)/).each do |field|
      handler_dates[field] = default_date_format(handler_dates[field])
    end 
  end
end

def scoper
  Workspace.current.schedules
end

def load_schedule
  @schedule = scoper.find(params[:id])
  @item = @schedule # For ESM changes
end

def check_user_workspace
  access_denied if Workspace.current.try(:global_workspace?) || @current_workspace.nil?
end

#this is to handler phone contact, new requester and existing requesters. Since we cannot ensure requester_id sent from UI is correct always.
#We will set requester_id when scheduler is running through clockworks.
def reset_requester_id
  ticket_params = params[:itil_schedule][:handler_attributes][:handler_data][:helpdesk_ticket] #assuming this structure will always be present
  if ticket_params["email"] =~ /(.+) <(.+?)>/
      email= $2
  elsif ticket_params["email"] =~ /<(.+?)>/ || ticket_params["email"] =~ ParserUtil::EMAIL_REGEX
      email = $1
  end
  ticket_params["requester_id"] = "" if email
end

def custom_fields
  set_current_workspace
  Workspace.current.ticket_fields_from_cache.reject { |f| f.default || f.field_type.eql?('custom_content') }
end

  def validate_asset_privileges
    incoming_asset_ids = helpdesk_ticket_params.dig(:cmdb_requests_attributes, :item_ids)&.split(',') || []
    existing_asset_ids = []
    existing_asset_ids = @item.handler_data.dig(:helpdesk_ticket, :cmdb_requests_attributes, :item_ids)&.split(',') || [] if @item.present?

    incoming_asset_ids.map!(&:to_i)
    existing_asset_ids.map!(&:to_i)

    validatable_asset_ids = (incoming_asset_ids - existing_asset_ids) + (existing_asset_ids - incoming_asset_ids)
    accessible_asset_ids = Account.current.config_items.permissible(@current_user).visible.where(id: validatable_asset_ids).collect(&:id)
    restricted_asset_ids = validatable_asset_ids - accessible_asset_ids

    return if restricted_asset_ids.blank?

    flash[:error] = I18n.t('flash.agents.restricted_error_msg')
    redirect_to resource_locator('schedules', :index)
  end
end
