# frozen_string_literal: true
class Workflow::Recurrence::Weekly < Workflow::Recurrence::Base
  def recurrence_rule
    IceCube::Rule.
      secondly(60).
      minute_of_hour(@schedule_data.minute).
      hour_of_day(@schedule_data.hour).
      day(@schedule_data.weekdays)
  end

  def validate
    super
    @schedule_data.validate_minute
    @schedule_data.validate_hour
    @schedule_data.validate_weekdays
  end

  def cron_expression
    "#{@schedule_data.minute} #{@schedule_data.hour} * * #{@schedule_data.weekdays.join(',')}"
  end

  def index_list_info
    weekday_names = @schedule_data.weekdays.map { |wd| Date::DAYNAMES[wd] }
    recurs_on_list_items = weekday_names.each_with_object(String.new) do |day, str|
      str << "<li>#{day}</li>"
    end
    recurs_on_html = "<ul><li class='recurs_on'>Recurs on</li>#{recurs_on_list_items}</ul>"

    {
      show_recurring: true,
      recurs_on_html: recurs_on_html,
      index_list_formatted_schedule: "#{I18n.t('admin.workflow.schedule.type.weekly')} #{I18n.t('at')} #{formatted_hour_min} #{@schedule_data.timezone.name}",
      times_text: "#{@schedule_data.weekdays.size} #{I18n.t('admin.workflow.schedule.times')}"
    }
  end
end
