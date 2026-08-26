# frozen_string_literal: true
module Search
  module Association
    module HelperMethods
      private

      def user_name_modified?(model_changes)
        %i(name string_uc02).any? { |prop| model_changes&.key?(prop) }
      end

      def fetch_datasources(lookup_type)
        case lookup_type
        when :user
          %w(requesters agents all_users)
        when :department
          %w(departments)
        when :location
          %w(locations)
        when :asset
          %w(assets)
        end
      end
    end
  end
end
