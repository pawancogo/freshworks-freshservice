# frozen_string_literal: true

module ResyncHelper
  def update_time(entity)
    entity.updated_at = Time.zone.now + 11.days
    entity.created_at = Time.zone.now + 11.days
    entity.save!
  end
end
