# frozen_string_literal: true
module TimeOff
  class RequestValidation < ApiValidation
    attr_reader :start_date, :end_date, :type, :user_id, :requested_by_id

    validates :start_date, required: true, date_time: { message: :invalid_time }
    validates :end_date, required: true, date_time: { message: :invalid_time }
    validates :user_id, required: false, custom_numericality: { only_integer: true, greater_than: 0, allow_nil: true }
    validates :requested_by_id, required: false, custom_numericality: { only_integer: true, greater_than: 0, allow_nil: true }
  end
end
