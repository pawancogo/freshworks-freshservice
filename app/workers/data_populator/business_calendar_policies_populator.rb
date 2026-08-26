# frozen_string_literal: true
unless Rails.env.production?
  module DataPopulator
    class BusinessCalendarPoliciesPopulator < BasePopulator
      sidekiq_options queue: :data_populator

      def perform(args)
        args.deep_symbolize_keys!
        additional_info = get_additional_info(args) || {}
        additional_info[:workspace_id] = set_current_workspace(additional_info.delete(:workspace_id))
        args[:additional_info] = additional_info
        super(args)
      end
    end
  end
end
