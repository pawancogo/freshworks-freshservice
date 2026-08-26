# frozen_string_literal: true
class DayPassUsageBlueprint < ApplicationBlueprint
  view :central_skeleton do
    fields :user_id, :usage_info, :account_id
    field(:remaining_day_passes) { |obj| obj.available_passes }
    field(:user_time_zone) { |obj| obj.user.time_zone }
    field(:granted_on) { |obj| epoch_time(obj.granted_on) }
    field(:created_at) { |obj| epoch_time(obj.created_at) }
    field(:updated_at) { |obj| epoch_time(obj.updated_at) }
  end

  def self.epoch_time(time_stamp)
    (time_stamp.to_f * 1000).to_i
  end
end
