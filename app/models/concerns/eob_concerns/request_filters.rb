# frozen_string_literal: true
module EobConcerns
  module RequestFilters
    extend ActiveSupport::Concern

    included do
      def star
        ids = current_user.send(starred_filter_name)
        save_starred_filter(ids) unless ids.include?(@item[:id])
        @response_data = {  "#{starred_filter_name}": current_user.send(starred_filter_name) }
        render '/response'
      end

      def unstar
        ids = current_user.send(starred_filter_name)
        if ids.include?(@item[:id])
          ids.delete(@item[:id])
          save_starred_filter(ids)
        end
        @response_data = {  "#{starred_filter_name}": current_user.send(starred_filter_name) }
        render '/response'
      end

      def save_starred_filter(ids)
        updated_ids = (current_action?('star') ? ids << @item[:id] : ids) & (scoper.ids + request_filter_class.default_views.map { |df| df[:id] })
        current_user.update_columns(text_uc01: current_user.text_uc01.deep_merge(agent_preferences: { starred_filter_name.to_sym => updated_ids }))
      end
    end
  end
end
