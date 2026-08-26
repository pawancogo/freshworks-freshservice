# frozen_string_literal: true
class Workflow::Recurrence::None < Workflow::Recurrence::Base
  INDEX_SCHEDULE_DATE_FORMAT = '%d %B %Y GMT %:z'

  INDEX_SCHEDULE_TIME_NONE = {
    '12h' => '%I:%M%P',
    '24h' => '%H:%M'
  }

  def next_occurrence
    create_local_time
  end

  def validate
    super
    create_local_time
  end

  def recurrance_for_kairos
    {}
  end

  def index_list_info
    {
      show_recurring: false,
      recurs_on_html: '',
      index_list_formatted_schedule: "#{I18n.t('admin.workflow.schedule.type.once')} #{I18n.t('on')} #{formatted_date} #{@schedule_data.timezone.name} #{I18n.t('at')} #{formatted_hour_min}",
      times_text: ''
    }
  end

  def formatted_date
    create_local_time.strftime(Account.current.date_type(:short_day_separated))
  end

  def formatted_hour_min
    create_local_time.strftime(INDEX_SCHEDULE_TIME_NONE[time_format])
  end

  private

  def create_local_time
    @local_time ||= @schedule_data.timezone.local(
      @schedule_data.year,
      @schedule_data.month,
      @schedule_data.date,
      @schedule_data.hour,
      @schedule_data.minute
    )
  end
end
