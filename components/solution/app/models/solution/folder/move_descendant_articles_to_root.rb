# frozen_string_literal: true
module Solution
  class Folder
    class MoveDescendantArticlesToRoot
      def initialize
        @account = Account.current
        @account.system_user_from_cache.make_current # modified_by field is mandatory in solution articles
      end

      def call
        root_folders.each do |root_folder|
          root_folder.descendants.each do |descendant|
            update_descendants_articles(descendant, root_folder)
          end
          root_folder.children.destroy_all
        end
      end

      private

      def update_descendants_articles(descendant, root_folder)
        descendant.articles.update(folder_id: root_folder.id)
      end

      def root_folders
        @account.folders.roots
      end
    end
  end
end
