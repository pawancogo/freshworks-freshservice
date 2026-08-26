# frozen_string_literal: true

module Solution
  class Folder
    class UnmapPortal
      def initialize(params:)
        @folder_ids = params[:folder_ids]
        @account = Account.current
      end

      def call
        if account_has_single_portal?
          switch_specific_root_folders_to_all
        else
          reindex_descendent_articles
        end
      end

      private

      def account_has_single_portal?
        @account.portals.count == 1
      end

      def switch_specific_root_folders_to_all
        @account.folders.roots.where(portal_access_mode: ::Solution::Folder.portal_access_modes[:specific]).update(portal_access_mode: ::Solution::Folder.portal_access_modes[:all])
      end

      def reindex_descendent_articles
        return if @folder_ids.blank?
        @account.folders.where(id: @folder_ids).find_each(&:update_search_index_self_and_descendents)
      end
    end
  end
end
