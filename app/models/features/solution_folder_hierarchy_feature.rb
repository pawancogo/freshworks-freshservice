# frozen_string_literal: true
class SolutionFolderHierarchyFeature < Features::Feature
  after_destroy :delete_folder_hierarchy

  private

  def delete_folder_hierarchy
    SidekiqWorker.enqueue(Solution::Folder::MoveDescendantArticlesToRootWorker, {})
  end
end
