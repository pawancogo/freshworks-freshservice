# frozen_string_literal: true

class Change::CabMeetingsController < Change::ChangeWindowsController
  include Itil::PermissibleMethods
  before_action :build_cab_agenda, only: [:create, :update]
  before_action :load_change, :load_cab_agenda, only: [:save_agenda_comment, :get_agenda_comment], if: -> { ember_view? }

  def create
    begin
      meta_properties = { send_email: @send_email }
      @item.save!
      SidekiqWorker.enqueue(Change::RecurrenceWindow, {window_id: @item.id, operation: :create,
                                                     user_id: api_current_user.id, meta: meta_properties})
      render_view(Change::ChangeWindowBlueprint, @item , 201 ,{view: :private_api, root: "#{params[:type]}"})
    rescue Exception => e
      NewRelic::Agent.notice_error(e)
      Rails.logger.error("Error While creating change window #{e.message}")
      render_errors(nil)
    end
  end

  def update
    begin
      update_type = params[cname].delete(:update_type)
      event = @item.change_event
      change_event_params = params[cname].delete("change_event")
      if change_event_params.present?
        event.attributes=(change_event_params)
        event.save
      end
      @item.attributes=(params[cname])
      meta_properties = {start_date_changed: @item.changes.key?(:start_time), send_email: @send_email, update_type: update_type}
      @item.save
      SidekiqWorker.enqueue(Change::RecurrenceWindow, {window_id: @item.id, operation: :update,
                                                     user_id: api_current_user.id, meta: meta_properties})
      @response_data = {success: true, message: "update_success" }
      render "/response"
    rescue => e
      NewRelic::Agent.notice_error(e)
      Rails.logger.error("Error While updating change window #{e.message}")
      render_errors(nil)
    end
  end

  def associated_changes
    @response_data = {}
    change_ids = @item.cab_agenda.pluck(:change_id)
    preload_modules = []
    view_name = if params[:calendar_view]
                  preload_modules << :owner << :itil_module_status
                  :private_api_calendar_data
                else
                 :private_api_associated_changes
                end
    changes = current_account.itil_changes.includes(preload_modules).where(id: change_ids).order(Arel.sql("FIELD(id, #{change_ids.join(',')})")) if change_ids.present?
    @response_data[:itil_changes] = Change::ChangeBlueprint.render_as_hash(changes, view: view_name) if changes.present?
    render "/response"
  end

  def meeting_summary
    @response_data = {}
    reminder_info = @item.change_event.reminder_info["meeting_reminder"]
    @response_data[:subject] = reminder_info["subject"]
    @response_data[:description] = Itil::Notifier.cab_reminder_content(reminder_info["description"], @item)
    render "/response"
  end

  def get_agenda_comment
    if ember_view?
      render_view(Change::CabAgendaBlueprint, @cab_agenda, :ok, { view: :private_api, root: :cab_agenda })
    else
      agenda = cab_agenda(params['change_id'])
      @response_data = agenda.comments if agenda.present?
      render '/response'
    end
  end

  def save_agenda_comment
    begin
      agenda = ember_view? ? @cab_agenda : cab_agenda(params['change_id'])
      agenda.comments = params["comments"]
      agenda.save!
      @response_data = {success: true, message: "update_success" }
    rescue => e
      NewRelic::Agent.notice_error(e)
      error_msg = "#{e}\nMessage - #{e.message}\nBacktrace -\n#{e.backtrace.join("\n")}"
      Rails.logger.error("Save Agenda Comment: #{current_account.id} \n#{error_msg}")
    end
    render "/response"
  end

  def send_cab_summary
    Itil::Notifier.send_with_sidekiq(:cab_summary_email,@item,get_attendees_email(@item),params["subject"],params["description"])
    @response_data = { success: true, message: "update_success" }
    render "/response"
  end

  def cname
    :change_window
  end

  private

  def accessible_permit_keys
    super | cab_meetings_permit_keys
  end

  def meta_values
    super
    current_account = Account.current
    users = current_account.users.where(id: @item.user_list["user"]).select(:id, :name, :email, :string_uc02)
    @meta_data[:meta][:user_info] = UserBlueprint.render_as_hash(users, view: :summary)
    @meta_data[:meta][:cab_info] = current_account.cabs.where(id: @item.user_list["cab"]).map{|c| { :id =>c.id, :name => c.name}}
  end

  def initialize_search_parameters
    super
    @fallback = true
    self.search_results = { results: [] }
  end

  def build_cab_agenda
    cab_agenda = []
    @cab_agenda.each do |item|
      agenda_id = item.delete(:id)
      if agenda_id.present?
        agenda = @item.cab_agenda.find(agenda_id)
        agenda.update(item)
      else
        agenda = @item.cab_agenda.new(item)
        agenda.change_id = item[:change_id]
      end
      cab_agenda << agenda
    end
    @item.user_list = @user_list
    @item.cab_agenda = cab_agenda
  end

  def sanitize_params
    super
    @send_email = params[cname].delete(:send_email)
    reminder = params[cname][:change_event][:reminder_info][:meeting_reminder]
    reminder[:description] = Helpdesk::HtmlSanitizer.clean(reminder[:description])
    reminder[:subject] = Helpdesk::HtmlSanitizer.clean(reminder[:subject])
    if action.eql?(:update)
      @item.change_event.reminder_info.each do |type, details|
        params[cname][:change_event][:reminder_info][type][:job_id] = details["job_id"]
        params[cname][:change_event][:reminder_info][type][:meeting_id] = details["meeting_id"]
      end
    end
  end

  def cab_agenda(change_id)
    @response_data = {}
    return @response_data unless change_id.present?
    agenda = @item.cab_agenda.where(change_id: change_id).first
  end

  def load_cab_agenda
    @cab_agenda = @item.cab_agenda.find_by(change_id: @change.id)
    log_and_render_404 unless @cab_agenda
  end

  def ember_view?
    return @ember_view if defined?(@ember_view)
    @ember_view = private_api? && params[:ember].eql?('true')
  end

  def load_change
    @change = permissible_changes.find_by(display_id: params[:change_id])
    log_and_render_404 unless @change
  end
end
