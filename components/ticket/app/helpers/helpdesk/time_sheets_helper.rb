module Helpdesk::TimeSheetsHelper
  include Helpdesk::TimeSheetsFieldsHelper

  INTEGRATED_APPS = [
    [Integrations::Constants::APP_NAMES[:freshbooks],   "#{Integrations::Constants::APP_NAMES[:freshbooks]}_timeentry_widget",   "freshbooksWidget"],
    [Integrations::Constants::APP_NAMES[:harvest],      "#{Integrations::Constants::APP_NAMES[:harvest]}_timeentry_widget",      "harvestWidget"],
    [Integrations::Constants::APP_NAMES[:workflow_max], "#{Integrations::Constants::APP_NAMES[:workflow_max]}_timeentry_widget", "workflowMaxWidget"],
    [Integrations::Constants::APP_NAMES[:quickbooks], "#{Integrations::Constants::APP_NAMES[:quickbooks]}_timeentry_widget", "quickbooksWidget"]
  ]

  def clear_view_timers(page, timeentry, timeentry_cleared)
    if !timeentry.nil? && !timeentry_cleared.nil? && (timeentry.workable.eql?(timeentry_cleared.workable))
      page.replace "timeentry_#{timeentry_cleared.id}", :partial => "time_entry", :object => timeentry_cleared
    end
  end
  
  def render_timesheet_integrated_apps( liquid_values ) 
    INTEGRATED_APPS.map do |app|
      installed_app = get_app_details(app[0])
      next if installed_app.blank?  
      widget_code = get_app_widget_script(app[0], app[1], liquid_values)
      widget_code_with_ticket_id = Liquid::TemplateWrapper.parse(widget_code).render(liquid_values, filters: [Integrations::FdTextFilter])
      note_html = Liquid::TemplateWrapper.parse(installed_app.configs[:inputs]["#{app[0]}_note"]).render(liquid_values, filters: [Integrations::FdTextFilter])
      content_tag :fieldset, :class => "integration still_loading #{app[0]}_timetracking_widget" do
       ("<script type=\"text/javascript\">#{app[0]}inline=true;</script>"+
        '<div class="integration_container">' +
        content_tag(:div, content_tag(:div, '', :class => 'content'), :title => installed_app.configs_title, :id => "#{app[0]}_widget") +
        content_tag(:div, note_html.html_safe, :class => "hide", :id => "#{app[0]}-note") +
        widget_code_with_ticket_id + '</div>' +
         content_tag(:span, :class => "app-logo") do 
            check_box_tag("#{app[0]}-timeentry-enabled", "1", :checked => 'checked') +
            content_tag(:label, t("integrations.#{app[0]}.update-text"), :for => "#{app[0]}-timeentry-enabled" )
          end +
         content_tag(:span, "", :class => "application-logo-#{app[0]}-small") +      
         content_tag(:span, t("integrations.#{app[0]}.error"),:id => "#{app[0]}-error", :class => "app-error error hide") +
         content_tag(:div, t("integrations.#{app[0]}.error-info"), :id => "#{app[0]}-error-info", :class => "app-error-info hide")).html_safe 
      end
    end
  end
  
  def pushToTimesheetIntegratedApps(page, timeentry)
    INTEGRATED_APPS.each do |app|
      unless get_app_details(app[0]).blank? 
        page << "try{"
        page << "if (jQuery('##{app[0]}-timeentry-enabled').is(':checked')) {"
        page << "#{app[2]}.updateNotesAndTimeSpent(#{timeentry.note.to_json}, #{timeentry.time_spent == 0? "0.01" : timeentry.hours}, #{timeentry.billable}, #{timeentry.executed_at.to_json});"
        page << "#{app[2]}.customTaskId(#{timeentry.id});"
        page << "}"
        page << "}catch(e){ log(e)}"
      end
    end
  end

  #Once other integration are enabled in the edit page the quickbooks condition will be removed.
  def updateToTimesheetIntegratedApps(page, timeentry, type = :create)
    INTEGRATED_APPS.each do |app|
      app_detail = get_app_details(app[0])
      unless app_detail.blank? or timeentry.blank?
        integrated_app = timeentry.integrated_resources.find_by(installed_application_id: app_detail)
        if app[0].eql? "quickbooks" or integrated_app.present?
          page << "try{"
          page << "if (jQuery('##{app[0]}-timeentry-enabled').is(':checked')) {" if app[0] == "quickbooks"
          page << "#{app[2]}.updateNotesAndTimeSpent(#{timeentry.note.to_json}, #{timeentry.time_spent == 0? "0.01" : timeentry.hours}, #{timeentry.billable}, #{timeentry.executed_at.to_json});"
          page << "#{app[2]}.logTimeEntry(#{timeentry.id});"
          page << "}" if app[0] == "quickbooks"
          page << "}catch(e){ log(e)}"
        end
      end
    end
    page << "jQuery('#edit_timeentry_#{timeentry.id}').modal('hide');"
  end
  
  def pushToIntegratedAppsWithoutLoading(timeentry, type=:edit)
    script = ""
    INTEGRATED_APPS.each do |app|
      app_detail = get_app_details(app[0])
      unless app_detail.blank? or timeentry.blank?
        integrated_app = timeentry.integrated_resources.find_by(installed_application_id: app_detail)
        unless integrated_app.blank?
          if type == :delete
            script += "#{app[2]}.deleteTimeEntryUsingIds(#{integrated_app.id}, '#{integrated_app.remote_integratable_id}');"
          else
            script += "#{app[2]}.updateTimeEntryUsingIds(#{integrated_app.remote_integratable_id}, #{timeentry.time_spent == 0? "0.01" : timeentry.hours});"
          end 
        end
      end
    end
    script
  end
  
  def modifyTimesheetApps(timeentry)
    script = ""
    INTEGRATED_APPS.each do |app|
      app_detail = get_app_details(app[0])
      unless app_detail.blank? or timeentry.blank?
        integrated_app = timeentry.integrated_resources.find_by(installed_application_id: app_detail)
        #script += "console.log('#{integrated_app.inspect}');"
        if integrated_app.blank?
          script += "#{app[2]}.resetIntegratedResourceIds(undefined, undefined, #{timeentry.id});"
        else
          script += "#{app[2]}.resetIntegratedResourceIds(#{integrated_app.id}, '#{integrated_app.remote_integratable_id}', #{timeentry.id});"
        end
      end
    end
    script.html_safe
  end

  def agent_list
    privilege?(:edit_time_entries) ?
      current_account.users.technicians.visible : [current_user]
  end

  def timesheet_integrations_enabled?
    INTEGRATED_APPS.each do |app|
      app_detail = get_app_details(app[0])
      unless app_detail.blank?
        return true
      end
    end
    false
  end

  def task_list(item)
    privilege?(:edit_time_entries) ? item.itil_tasks.select("id, title").all : item.itil_tasks.where(owner_id: current_user.id)
  end

  # redefining the method defined in format_dates as the field names are not expected to have account id at the end in timesheet custom fields
  def valid_date_time_hash(attr)
    attr.keys.grep(/(_date$)/).each_with_object(attr) do |datefield, result|
        key = datefield.match(/(.+)_date$/)[1]
        result[key] = parse_date(result.delete(datefield), result.delete("#{key}_time"))
    end
  end

  def format_date_time_fields
    params[:time_entry] = valid_date_time_hash(params[:time_entry])
    params[:time_entry][:custom_field] = valid_date_time_hash(params[:time_entry][:custom_field]) if params.dig(:time_entry, :custom_field).present?
  end
end
