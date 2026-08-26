# frozen_string_literal: true

module Workload
  class MigrateHistoricalDataWorker < BaseWorker
    sidekiq_options queue: :workload_migration

    def perform(args)
      from_date = Time.zone.today - 62.days
      last_turn_off_date = args[:last_turn_off_date]&.to_datetime
      %w[Change Release].each do |mod|
        entities = "Itil::#{mod}".constantize.where.not(owner_id: nil).where('planned_start_date >= ? OR planned_end_date >= ?', from_date, from_date)
        entities = entities.where('updated_at >= ?', last_turn_off_date) if last_turn_off_date.present?
        entities.find_each do |entity|
          next if ResourceCalendar.find_by(entity_id: entity.id, entity_type: "Itil::#{mod}").present?
          construct_allocation_matrix(entity, mod)
        end
      end
    end

    private

    def construct_allocation_matrix(entity, mod)
      begin
        # tech_debt - need to add cap for date range
        Workload::ConstructResourceCalendar.new.perform({ entity_id: entity.id, entity_type: "Itil::#{mod}"})
      rescue => e
        Rails.logger.info "Error for #{mod}_id: #{entity.id}, error: #{e.message}"
      end
    end
  end
end
