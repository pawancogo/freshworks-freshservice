# frozen_string_literal: true
class Itil::Approval::ApprovableCustomFieldHelper
  def initialize(field:)
    @field = field
  end

  def call
    return if @field[:value].nil?
    {
      label: label,
      type: @field[:type],
      value: value,
      level: @field[:level]
    }
  end

  private

  def value
    case @field[:type]
    when 'paragraph'
      @field[:value].truncate(300)
    when 'date'
      date_value
    when 'checkbox'
      checkbox_value
    when 'multi_select_dropdown'
      multi_select_dropdown_value
    when 'multi_lookup'
      multi_select_dropdown_value
    when 'decimal'
      decimal_value
    else
      @field[:value]
    end
  end

  def date_value
    DateTime.parse("#{@field[:value]}").strftime(datetime_format)
  end

  def checkbox_value
    @field[:value] ? I18n.t('plain_yes') : I18n.t('plain_no')
  end

  def multi_select_dropdown_value
    @field[:value].map { |value| value.key?(:text) ? value[:text] : value[:name] }.join(', ')
  end

  def decimal_value
    '%.2f' % @field[:value]
  end

  def datetime_format
    @field[:value].is_a?(ActiveSupport::TimeWithZone) ? '%d-%m-%Y, %I:%M %p' : '%d-%m-%Y'
  end

  def label
    @field[:level].present? ? "⮑ #{@field[:label]}" : @field[:label]
  end
end
