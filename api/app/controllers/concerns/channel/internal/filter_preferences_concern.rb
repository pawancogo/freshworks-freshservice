# frozen_string_literal: true

module Channel
  module Internal
    module FilterPreferencesConcern
      extend ActiveSupport::Concern

      # This endpoint is consumed by microservices to update the user filter preferences
      #
      # Input Params:
      #     filter_type = 'alert'
      #     filter_id = 123
      #     filter_action = 'star'|'unstar'
      def filter_preferences
        send(filter_action.to_sym) if update_preference?
        render_data({ starred_filters.to_sym => user_object.send(starred_filters) }, status: :ok)
      end

      private

      def star
        ids = user_object.send(starred_filters)
        return if ids.include?(filter_id)
        user_object.send("#{starred_filters}=", ids << filter_id)
        user_object.update_columns(text_uc01: user_object.text_uc01.deep_merge(agent_preferences: { starred_filters => ids }))
      end

      def unstar
        ids = user_object.send(starred_filters)
        return unless ids.include?(filter_id)
        ids.delete(filter_id)
        user_object.send("#{starred_filters}=", ids)
        user_object.update_columns(text_uc01: user_object.text_uc01.deep_merge(agent_preferences: { starred_filters => ids }))
      end

      def update_preference?
        %w(star unstar).include?(filter_action) &&
          Users::Preferences::STARRED_FILTERS.include?(params[:filter_type].to_sym)
      end

      def filter_action
        @filter_action ||= params[:filter_action]
      end

      def starred_filters
        @starred_filters ||= "starred_#{params[:filter_type]}_filters"
      end

      def filter_id
        @filter_id ||= params[:filter_id]
      end

      def user_object
        @user_object ||= current_account.users.find(params[:id])
      end
    end
  end
end
