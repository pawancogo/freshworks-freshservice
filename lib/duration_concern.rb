# frozen_string_literal: true

module DurationConcern
  extend ActiveSupport::Concern

  DURATION_UNIT = { hour: 'h', minute: 'm' }.freeze
  DURATION_SEPARATOR = ' '

  class_methods do
    def duration_attributes(*names)
      names.each do |name|
        define_method("#{name}") do
          minutes_to_duration(super())
        end
        define_method("#{name}=") do |value|
          minutes = duration_to_minutes(value.to_s)
          minutes = nil if minutes == 0
          super(minutes)
        end
        define_method("#{name}_in_minutes") do
          name = has_attribute?(name) ? name : self.class.send("#{name}")
          read_attribute(name)
        end
      end
    end
  end

  # will convert the minutes to duration format
  def minutes_to_duration(minutes)
    return nil unless minutes
    hours, minutes = minutes.divmod(60)
    [
      build_duration(hours, DURATION_UNIT[:hour]),
      build_duration(minutes, DURATION_UNIT[:minute])
    ].compact.join(DURATION_SEPARATOR)
  end

  # will convert the duartion format to minutes
  def duration_to_minutes(duration_string)
    duration = 0
    return nil if duration_string.blank?
    duration_string.strip!
    duration_string.split(DURATION_SEPARATOR).each do |duration_split|
      value, unit = duration_unit_value(duration_split)
      duration += case unit
                  when DURATION_UNIT[:hour]
                    value * 60
                  else
                    value
                  end
    end
    duration.to_i
  end

  # will return duation format string 1h or 1m
  def build_duration(value, unit)
    "#{value.to_i}#{unit}" if value.positive?
  end

  # will return float value
  def duration_unit_value(duration_split)
    value = duration_split.to_f
    unit = DURATION_UNIT.value?(duration_split.last) ? duration_split.last : DURATION_UNIT[:hour]
    [value, unit]
  end

  def validate_planned_effort
    errors.add(:planned_effort, I18n.t('errors.maximum_effort_limit')) if planned_effort_in_minutes.to_i >= PlanningConcern::MAX_EFFORT
  end
end
