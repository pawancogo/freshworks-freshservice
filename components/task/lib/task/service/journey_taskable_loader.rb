# frozen_string_literal: true

module Task
  module Service
    # Journey is tableless; polymorphic association does not load it.
    # Call this to set task.taskable explicitly when needed (e.g. before validation or response).
    class JourneyTaskableLoader
      class << self
        def call(task)
          return unless task.taskable_type == 'Journey' && task.taskable_id.present?

          journeys = Journey.build([task.taskable_id])
          task.taskable = journeys.is_a?(Array) ? journeys.first : journeys
          Rails.logger.info("[JourneyTaskableLoader] task_id=#{task.id} taskable_id=#{task.taskable_id} taskable_set=#{task.taskable.present?}")
        end
      end
    end
  end
end
