# frozen_string_literal: true
class Workflow::ScheduleData
  DIRECT_SCHEDULE_ATTRIBUTES = %i(minute hour weekdays date month months year)

  def initialize(data)
    raise ArgumentError if data.blank?

    @data = data.with_indifferent_access

    raise ArgumentError if @data[:type].blank?

    @type = @data[:type].to_i
    raise ArgumentError unless Workflow::SCHEDULE_TYPES.value?(@type)

    @recurrence =
      case @type
      when Workflow::SCHEDULE_TYPES[:once]
        Workflow::Recurrence::None.new(self)
      when Workflow::SCHEDULE_TYPES[:daily]
        Workflow::Recurrence::Daily.new(self)
      when Workflow::SCHEDULE_TYPES[:weekly]
        Workflow::Recurrence::Weekly.new(self)
      when Workflow::SCHEDULE_TYPES[:monthly]
        Workflow::Recurrence::Monthly.new(self)
      end

    @recurrence.validate
  end

  def recurrance_for_kairos
    @recurrence.recurrance_for_kairos
  end

  def next_occurrence
    @recurrence.next_occurrence
  end

  DIRECT_SCHEDULE_ATTRIBUTES.each do |attribute|
    define_method(attribute) { @data[attribute] }
  end

  def type
    @type
  end

  def timezone
    ActiveSupport::TimeZone.new(@data[:timezone])
  end

  def index_list_info
    @recurrence.index_list_info
  end

  def validate_weekdays
    raise ArgumentError unless @data[:weekdays].is_a?(Array) && @data[:weekdays].present?

    @data[:weekdays].each do |day|
      raise TypeError unless day.is_a?(Integer)
      raise RangeError unless day >= 0 && day <= 6
    end
  end

  def validate_date
    raise TypeError unless date.is_a?(Integer)
    raise RangeError unless date >= 1 && date <= 31
  end

  def validate_months
    raise ArgumentError unless @data[:months].is_a?(Array) && @data[:months].present?

    @data[:months].each do |month|
      raise TypeError unless month.is_a?(Integer)
      raise RangeError unless month >= 1 && month <= 12
    end
  end

  def validate_hour
    raise TypeError unless hour.is_a?(Integer)
    raise RangeError unless hour >= 0 && hour <= 23
  end

  def validate_minute
    raise TypeError unless minute.is_a?(Integer)
    raise RangeError unless minute >= 0 && minute <= 60
  end

  def validate_timezone
    raise ArgumentError if @data[:timezone].blank?
    raise TypeError if ActiveSupport::TimeZone.all.detect { |tz| tz.name.eql?(@data[:timezone]) }.blank?
  end
end
