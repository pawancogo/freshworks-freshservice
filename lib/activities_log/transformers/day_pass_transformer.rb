# frozen_string_literal: true
module ActivitiesLog
  module Transformers
    class DayPassTransformer < ActivitiesLog::Transformers::ActivityTransformer
      def transform
        if @response['data'].present?
          start_token = @response['links'].blank? ? '' : extract_start_token(@response['links'][0]['href'])
          @response = @response['data']
        end
        parsed_activities = []
        @response.each do |activity|
          newrelic_begin_rescue do
            activity = activity.with_indifferent_access
            properties = activity.dig(:content, :properties)
            parsed_activity = {
              actor: parse_actor(activity, properties),
              created_at: parse_timestamp(properties[:created_at], properties[:user_time_zone], true),# timestamp column will be the time of activity in the performed user time zone
              timestamp: parse_timestamp(activity[:timestamp], User.current.time_zone), # created_at column will be the time of activity in the viewing user time zone
            }
            parsed_activity.merge!(parse_action_content(activity, properties))
            parsed_activities.push(parsed_activity)
          end
        end
        append_start_token_to_parsed_activities(parsed_activities, start_token || nil)
        parsed_activities
      end

      def parse_action_content(activity, properties)
        action_key, content_key, quantity = case activity[:action]
        when 'day_pass_usage_create'
          ['Consumed', 'consumed_detail', 1]
        else
          if properties[:source] == DayPassPurchase::SOURCE_BY_NAME[:freshops]
            ['Added', 'added_detail', properties[:quantity_purchased]]
          else
            ['Purchased', 'purchased_detail', properties[:quantity_purchased]]
          end
        end
        {
          action: action_key,
          content: I18n.t("day_pass_activities.#{content_key}", quantity: quantity, remaining_day_passes: properties[:remaining_day_passes])
        }
      end

      def parse_timestamp(epoch_time, user_time_zone, include_time_zone = false)
        activity_time = Time.at(epoch_time / 1000).in_time_zone(user_time_zone)
        include_time_zone ? "#{formated_date(activity_time, {include_year: true})} (#{activity_time.zone})" : formated_date(activity_time, {include_year: true})
      end

      def parse_actor(activity, properties)
        actor_id = activity.dig(:actor, :id).to_i
        if activity[:action] == 'day_pass_usage_create' || properties[:source] == DayPassPurchase::SOURCE_BY_NAME[:buy_now]
          user = ::Account.current.all_users.find_by(id: actor_id)
          build_actor_hash(actor_id, user)
        else
          build_actor_hash(actor_id, nil, DayPassPurchase::USER_BY_SOURCE[properties[:source]])
        end
      end

      def build_actor_hash(actor_id, user, default_name = '')
        {
          id: actor_id,
          name: user ? user.name : default_name,
          email: user ? user_email(user) : ''
        }
      end

      def user_email(user)
        user.system_user? ? '' : user.email
      end
    end
  end
end
