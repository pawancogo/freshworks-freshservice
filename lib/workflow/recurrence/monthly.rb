# frozen_string_literal: true
class Workflow::Recurrence::Monthly < Workflow::Recurrence::Base
  def recurrence_rule
    IceCube::Rule.
      secondly(60).
      minute_of_hour(@schedule_data.minute).
      hour_of_day(@schedule_data.hour).
      day_of_month(@schedule_data.date).
      month_of_year(@schedule_data.months)
  end

  def validate
    super
    @schedule_data.validate_minute
    @schedule_data.validate_hour
    @schedule_data.validate_date
    @schedule_data.validate_months
  end

  def cron_expression
    "#{@schedule_data.minute} #{@schedule_data.hour} #{@schedule_data.date} #{@schedule_data.months.join(',')} *"
  end

  def index_list_info
    month_names = @schedule_data.months.map { |mon| Date::MONTHNAMES[mon] }
    recurs_on_list_items = month_names.each_with_object(String.new) do |mon, str|
      str << "<li>#{mon}</li>"
    end
    recurs_on_html = "<ul><li class='recurs_on'>Recurs on</li>#{recurs_on_list_items}</ul>"

    {
      show_recurring: true,
      recurs_on_html: recurs_on_html,
      index_list_formatted_schedule: "#{I18n.t('admin.workflow.schedule.type.monthly')} #{I18n.t('on')} #{@schedule_data.date.ordinalize} #{I18n.t('at')} #{formatted_hour_min} #{@schedule_data.timezone.name}",
      times_text: "#{@schedule_data.months.size} #{I18n.t('admin.workflow.schedule.times')}"
    }
  end
end
