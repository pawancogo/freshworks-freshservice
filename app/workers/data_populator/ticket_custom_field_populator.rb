# frozen_string_literal: true
unless Rails.env.production?
  module DataPopulator
    class TicketCustomFieldPopulator < BasePopulator
      sidekiq_options queue: :data_populator

      def perform(args)
        args.deep_symbolize_keys!
        additional_info = get_additional_info(args) || {}
        additional_info[:workspace_id] = set_current_workspace(additional_info.delete(:workspace_id))
        args[:additional_info] = additional_info
        super(args)
        clear_ticket_fields_cache(args)
      end

      private

      def clear_ticket_fields_cache(args)
        Account.current.clear_ticket_fields_from_cache
        Helpdesk::TicketField.new.clear_cache
        Account.current.clear_ticket_multi_select_fields_from_cache if args[:func_name] == 'custom_multi_select_dropdown'
      end
    end
  end
end
