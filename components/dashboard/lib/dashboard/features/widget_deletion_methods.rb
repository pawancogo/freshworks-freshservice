# frozen_string_literal: true

module Dashboard
  module Features
    class WidgetDeletionMethods
      attr_accessor :access_changes

      def initialize(feature_name = nil)
        if feature_name.eql?(:gamification_enable) || feature_name.eql?(:gamification)
          self.access_changes = {db_quest_restricted: true, widget_type: [Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['leaderboard'],
                                                                          Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['achievement']]}
        elsif feature_name.eql?(:round_robin)
          self.access_changes = {db_round_robin_disabled: true , widget_type: Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['agent_availability']}
        elsif feature_name.eql?(:itil_modules)
          self.access_changes = {db_itil_downgraded: true}
        end
       end

      def enqueue_to_make_inactive
        SidekiqWorker.enqueue(Dashboard::Updater::FilterLevel, {access_changes: access_changes })
       end
    end
  end
end
