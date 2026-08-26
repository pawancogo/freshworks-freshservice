# frozen_string_literal: true

module ServiceBot::Slack::TicketFieldHelper
  FIELD_VALIDATION = { decimal: '2', number: '1' }
  TIME_ARRAY = begin
    time_array = ['12:00 AM']
    old_time = Time.parse('12:00 AM')
    (1..95).each_with_object(time_array) do
      time = (Time.parse(old_time.to_s) + 15 * 60).strftime('%I:%M %p')
      time_array << time
      old_time = time
    end
    time_array
  end

  def field_type_validations(field)
    case field.field_type.to_sym
    when :custom_decimal
      FIELD_VALIDATION[:decimal]
    when :default_number, :custom_number
      FIELD_VALIDATION[:number]
    end
  end

  def form_field_block_id(field)
    {
      block_id: field.name,
      vl: field_type_validations(field)
    }
  end
end
