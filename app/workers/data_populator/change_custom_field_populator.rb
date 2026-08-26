# frozen_string_literal: true
unless Rails.env.production?
  module DataPopulator
    class ChangeCustomFieldPopulator < BasePopulator
      sidekiq_options queue: :data_populator

      def perform(args)
        args.deep_symbolize_keys!
        additional_info = get_additional_info(args) || {}
        additional_info[:workspace_id] = set_current_workspace(additional_info.delete(:workspace_id))
        args[:additional_info] = additional_info
        super(args)
        clear_cache
      end

      private

      def clear_cache
        Account.current.clear_change_fields_from_cache
        Account.current.clear_change_multi_select_fields_from_cache
        Workspace.current.clear_change_fields_from_cache
        Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Itil::ChangeField',
                                                      workspace_id: Workspace.current.display_id)
      end
    end
  end
end
