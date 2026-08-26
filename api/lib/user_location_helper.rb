# frozen_string_literal: true
module UserLocationHelper
  def get_or_create_location_from_name(location_name)
    location = Account.current.cmdb_locations.where(name: RailsFullSanitizer.sanitize(location_name)).order(created_at: :asc).first
    if location.blank?
      begin
        location = Cmdb::Location.new( { name: location_name} )
        location.save!
      rescue Exception => e
        Rails.logger.error "Error while creating location via agent/requester create and update, #{e.message} : #{e.backtrace}"
      end
    end
    location
  end

  def get_location_id(location_name)
    location = get_or_create_location_from_name(location_name) if location_name.present?
    return location.id if location.present?
  end
end
