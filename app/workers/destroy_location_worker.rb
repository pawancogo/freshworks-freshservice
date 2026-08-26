# frozen_string_literal: true

class DestroyLocationWorker < BaseWorker
  sidekiq_options queue: :destroy_location
  LOCATION_BATCH_SIZE = 100

  def perform(args)
    Rails.logger.info "Starting DestroyLocationWorker with args: #{args.inspect}"
    location_id = args[:location_id]

    begin
      parent_location = Cmdb::Location.find_by(id: location_id)

      if parent_location.nil?
        Rails.logger.warn "Location with ID #{location_id} not found"
        return
      end

      # Get all locations in reverse order (children first, then parents)
      # We need to destroy children first to avoid duplicate central push event
      ordered_locations = Cmdb::Location.where(id: parent_location.subtree_ids).order(ancestry: :desc).ids

      ordered_locations.each_slice(LOCATION_BATCH_SIZE) do |batch_ids|
        locations = Cmdb::Location.where(id: batch_ids).order(ancestry: :desc)

        locations.each do |location|
          location.destroy
        end
      end

    rescue => e
      Rails.logger.error "Error in DestroyLocationWorker: #{e.message}"
      Rails.logger.error e.backtrace.join("\n")
    end
  end
end
