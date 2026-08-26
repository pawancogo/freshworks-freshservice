# frozen_string_literal: true
class Workflow::Recurrence::Daily < Workflow::Recurrence::Base
  def recurrence_rule
    IceCube::Rule.secondly(60).minute_of_hour(@schedule_data.minute).hour_of_day(@schedule_data.hour)
  end

  def validate
    super
    @schedule_data.validate_minute
    @schedule_data.validate_hour
  end

  def cron_expression
    "#{@schedule_data.minute} #{@schedule_data.hour} * * *"
  end

  def index_list_info
    {
      show_recurring: false,
      index_list_formatted_schedule: "#{I18n.t('admin.workflow.schedule.type.daily')} #{I18n.t('at')} #{formatted_hour_min} #{@schedule_data.timezone.name}",
      recurs_on_html: '',
      times_text: ''
    }
  end
end
