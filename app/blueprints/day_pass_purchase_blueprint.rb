# frozen_string_literal: true
class DayPassPurchaseBlueprint < ApplicationBlueprint
  view :central_skeleton do
    fields :paid_with, :payment_type, :payment_id, :status, :quantity_purchased, :status_message, :source, :performed_by, :account_id
    field(:remaining_day_passes) { |obj| obj.available_passes }
    field(:user_time_zone) { |obj| obj.user.time_zone }
    field(:created_at) { |obj| epoch_time(obj.created_at) }
    field(:updated_at) { |obj| epoch_time(obj.updated_at) }
  end

  def self.epoch_time(time_stamp)
    (time_stamp.to_f * 1000).to_i
  end
end
