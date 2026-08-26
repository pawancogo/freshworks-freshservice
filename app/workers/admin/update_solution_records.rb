# frozen_string_literal: true

module Admin
  class UpdateSolutionRecords < BaseWorker
    sidekiq_options queue: :solution_workspace_update

    def perform(args)
      if args[:category_update]
        category = find_category(args[:category_id])
        update_folders(category&.folders, args[:new_workspace_id])
      else args[:folder_update]
        folder = find_folder(args[:folder_id])
        update_articles(folder&.articles, args[:new_workspace_id])
      end
    end

    private

    def find_folder(folder_id)
      Solution::Folder.find_by(id: folder_id)
    end

    def find_category(category_id)
      Account.current.solution_categories.find_by(id: category_id)
    end

    def update_folders(folders, new_workspace_id)
      folders.each do |folder|
        folder.update(workspace_id: new_workspace_id)
        update_articles(folder.articles, new_workspace_id)
      end
    end

    def update_articles(articles, new_workspace_id)
      articles.find_each do |article|
        article.update(workspace_id: new_workspace_id)
      end
    end
  end
end
