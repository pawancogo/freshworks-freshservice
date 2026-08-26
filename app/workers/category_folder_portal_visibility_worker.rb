# frozen_string_literal: true

class CategoryFolderPortalVisibilityWorker < BaseWorker
  sidekiq_options queue: :solution_workspace_update, retry: 3

  def perform(args)
    set_current_user args
    account = Account.current
    return if account.blank?
    begin
      migrate_solution_folder_portals_from_category_mapping!(account)
    rescue StandardError => e
      Rails.logger.error( "CategoryFolderPortalVisibilityWorker failed for account_id=#{account.id}: #{e.class}: #{e.message}\n#{e.backtrace&.join("\n")}")
      raise
    end
  end

  private

  def migrate_solution_folder_portals_from_category_mapping!(account)
    all_portal_ids = account.portals.ids.sort
    account.solution_categories.find_each do |category|
      apply_portal_mapping_to_folder_roots!(category, all_portal_ids: all_portal_ids)
    end
  end

  def apply_portal_mapping_to_folder_roots!(category, all_portal_ids:)
    mapped = Array(category.portal_ids).map(&:to_i).uniq.sort
    category.folders.roots.find_each do |folder|
      if mapped.empty?
        folder.portal_access_mode = :specific
        folder.save!(validate: false)
      elsif mapped == all_portal_ids
        folder.portal_access_mode = :all
        folder.save!
      else
        folder.portal_access_mode = :specific
        folder.portal_ids = mapped
        folder.save!
      end
    end
    map_default_portal_to_category(category) if mapped.empty?
  end

  def map_default_portal_to_category(category)
    category.portal_ids = [category.account.main_portal.id]
    category.save!(validate: false)
  end
end
