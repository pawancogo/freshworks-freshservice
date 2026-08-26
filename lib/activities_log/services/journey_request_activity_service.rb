# frozen_string_literal: true

module ActivitiesLog
  module Services
    class JourneyRequestActivityService
      attr_reader :activity_changes, :key, :transformer

      def initialize(activity_changes, key, transformer: ActivitiesLog::Transformers::ActivityTransformer.new)
        @activity_changes = activity_changes
        @key = key
        @transformer = transformer
      end

      def construct_journey_request_activity
        id = activity_changes[:id].to_i
        journey_request_link = generate_journey_request_link(id)
        action_type = determine_action_type
        generate_content(action_type, journey_request_link)
      end

      private

      def generate_journey_request_link(id)
        return "" if id == -1

        transformer.generate_link({
          type: :journey_request,
          id: id,
          name: activity_changes[:name]
        })
      end

      def determine_action_type
        [:attached, :attached_association].include?(key) ? "attached" : "detached"
      end

      def generate_content(action_type, journey_request_link)
        if action_type == "detached"
          I18n.t("ticket_activities.module_#{action_type}",
                 module_link: journey_request_link,
                 associated_module: :journey)
        else
          I18n.t("ticket_activities.journey_request_#{action_type}",
                 module_link: journey_request_link,
                 associated_module: :journey)
        end
      end
    end
  end
end
