class Integrations::OfficeCalendarController < Integrations::OauthController

  include Integrations::Marketplace::LayoutHelper

  before_action :build_installed_app, only: [:new, :install]
  before_action :load_installed_app, only: [:meeting_timings, :schedule_meeting, :fetch_meeting, :edit, :update]
  before_action :verify_user_credential, only: [:meeting_timings, :schedule_meeting, :fetch_meeting]
  before_action :build_app_configs, only: [:install, :update]
  before_action :schedule_meeting_enabled?, :check_ticket_permission, only: [:schedule_meeting]

  APP_NAME = APP_NAMES[:office365]

	def new
    unless current_account.installed_app_data(APP_NAME).blank?
      flash[:error] = t(:'flash.application.install.error')
      redirect_to integrations_applications_path and return
    end
    @action = "install".freeze
    render_office_calendar_settings
	end

  def install
    begin
      super
      Itil::Notifier.send_with_sidekiq(:integration_activation, {app: APP_NAME, subject: "Connect Freshservice to Microsoft Office".freeze, admin: current_user.name})
    rescue => e
      handle_error(e)
    end
    redirect_to integrations_applications_path
  end

  def edit
    @action = "update".freeze
    render_office_calendar_settings
  end

  def meeting_timings
    date_picker_format = current_account.dateformat_type :datepicker_full_date unless params[:date]
    payload = meeting_times_payload
    time_limit_condition = payload[:end_date_time] - payload[:start_date_time] < 30.minutes
    render :json => { :error => true, :error_type => :limited_duration, :date_picker_format => date_picker_format} and return if time_limit_condition
    @service_obj = service_obj payload
    response = @service_obj.receive('meeting_timings')
    if response[:error]
      render :json => { :error => true, :date_picker_format => date_picker_format, :error_message => response[:error_message]}
    else
      render :json => { :error => false, :response => response[:meeting_timings], :date_picker_format => date_picker_format}
    end
  end

  def schedule_meeting
    @service_obj = service_obj schedule_meeting_payload
    response = @service_obj.receive('create')
    if response[:error]
       render :json => {:error => true, :error_message => response[:error_message] }
    else
      date_picker_format = current_account.dateformat_type :moment_date_with_week
      @ticket.create_activity(current_user, 'activities.tickets.schedule_meeting.long', {}, 'activities.tickets.schedule_meeting.short' )
      render :json => {  :error => false, :response => response[:event], :date_picker_format => date_picker_format}
    end
  end

  def fetch_meeting
    integrated_resource = Integrations::IntegratedResource.find_by!(id: params[:integrated_resource_id], local_integratable_type: TicketConstants::HELPDESK_TICKET_MODEL)
    @service_obj = service_obj({:integrated_resource => integrated_resource})
    response = @service_obj.receive('fetch_meeting')
    if response[:error]
       render :json => { :error => true, :error_status => response[:status], :error_message => response[:error_message]}
    else
      meeting_completed = false
      date_picker_format = current_account.dateformat_type :moment_date_with_week
      if Time.zone.parse(response[:meeting]["end"]["dateTime"]) <= Time.zone.now
        integrated_resource.destroy
        meeting_completed = true
      end
      render :json => { :error => false, :response => response[:meeting], :completed => meeting_completed, :date_picker_format => date_picker_format}
    end
  end

  private

  	def render_office_calendar_settings
      render :template => "integrations/office_calendar/office_calendar_settings"
    end

    def build_app_configs
      params_hash(params["configs"]).map { |k, v| @installed_app["configs"][:inputs][k] = v.to_bool }
    end

    def service_obj payload = nil
      IntegrationServices::Services::OfficeCalendarService.new(@installed_app, payload, {:user_credential => @user_credential})
    end

    def meeting_times_payload
      date = params[:date] ? params[:date].to_date : Time.zone.today
      start_date_time = date == Time.zone.today ?  Time.zone.now : date.to_time
      end_date_time = date.next.to_time
      payload = { 
        :requester => params[:requester],
        :time_zone => current_user.time_zone,
        :start_date_time => start_date_time,
        :end_date_time => end_date_time,
        :msp_enabled => msp_enabled?
      }
    end

    def schedule_meeting_payload
      start_time = Time.zone.parse(params[:start_time])
      end_time = Time.zone.parse(params[:end_time])
      end_time =  start_time > end_time ? end_time + 1.day : end_time
      payload ={
        :attendee => params[:requester],
        :time_zone => current_user.time_zone,
        :start_time => start_time,
        :end_time => end_time,
        :object => @ticket,
        :subject => @ticket.subject,
        :description => @ticket.description_html,
        :url => generate_public_url
      }
    end

    def check_ticket_permission
      @ticket = Helpdesk::Ticket.find_by(id: params[:ticket_id])
      head(:not_found) and return unless @ticket
      head(:forbidden) and return unless current_user.has_ticket_permission?(@ticket)
    end

    def schedule_meeting_enabled?
      head(:forbidden) and return unless @installed_app.configs_allow_schedule_meeting
    end

    def generate_public_url
      @ticket.populate_access_token if @ticket.access_token.blank?
      public_ticket_url(@ticket.access_token, :host => @ticket.portal_host, :protocol=> @ticket.url_protocol)
    end
end