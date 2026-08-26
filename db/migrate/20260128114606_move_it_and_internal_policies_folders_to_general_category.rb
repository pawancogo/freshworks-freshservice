# frozen_string_literal: true

class MoveItAndInternalPoliciesFoldersToGeneralCategory < ActiveRecord::Migration[6.1]
  shard :none

  REDIS_EXPIRY = 14.days.to_i

  def self.up
    Sharding.run_on_all_shards do
      AccountIterator.each({ conditions: { mode: AccountConstants::ACCOUNT_MODES[:msp] } }) do |account|
        process_account_migration(account)
      end
    end
  end

  def self.down
    Sharding.run_on_all_shards do
      AccountIterator.each({ conditions: { mode: AccountConstants::ACCOUNT_MODES[:msp] } }) do |account|
        process_account_rollback(account)
      end
    end
  end

  private

  def self.process_account_migration(account)
    begin
      Rails.logger.info "[Account: #{account.id}] Processing Account: #{account.id} (#{account.name})"
      default_category = account.solution_categories.find_by(is_default: true)
      general_category = find_or_seed_categories(account, [:account_id, :name, true], I18n.t('general_category', locale: account.language || 'en'), I18n.t('general_description', locale: account.language || 'en'), false)
      move_folders_to_general_category(account, default_category, general_category)
      push_to_central(account)
    rescue => e
      Rails.logger.error "[Account: #{account.id}] ERROR processing account #{account.id}: #{e.message}\n#{e.backtrace.join("\n")}"
    end
  end

  def self.process_account_rollback(account)
    begin
      Rails.logger.info "[Account: #{account.id}] Processing Account: #{account.id} (#{account.name})"
      default_category = account.solution_categories.find_by(is_default: true)
      restore_folders_to_default_category(account, default_category)
      push_to_central(account)
      BaseRedis.remove_key("SOL_FOLDER_#{account.id}")
    rescue => e
      Rails.logger.error "[Account: #{account.id}] ERROR processing account #{account.id}: #{e.message}\n#{e.backtrace.join("\n")}"
    end
  end

  def self.move_folders_to_general_category(account, default_category, general_category)
    folders_to_move = default_category.folders.where(is_default: false)
    return log_no_folders(account) unless folders_to_move.any?

    BaseRedis.set_key_and_expiry("SOL_FOLDER_#{account.id}", folders_to_move.ids.join(','), REDIS_EXPIRY)
    update_folder_categories(folders_to_move, general_category.id)
    Rails.logger.info "[Account: #{account.id}] Moved #{folders_to_move.count} folders from default_category to general_category"
  end

  def self.restore_folders_to_default_category(account, default_category)
    folder_ids = BaseRedis.get_key("SOL_FOLDER_#{account.id}")&.split(',')
    return log_no_folders(account) if folder_ids.blank?

    folders_to_move = account.folders.where(id: folder_ids)
    return log_no_folders(account) unless folders_to_move.any?

    update_folder_categories(folders_to_move, default_category.id)
    delete_general_category(account)
    Rails.logger.info "[Account: #{account.id}] Moved #{folders_to_move.count} folders back from general_category to default_category"
  end

  def self.update_folder_categories(folders, category_id)
    folders.each { |folder| folder.update(category_id: category_id) }
  end

  def self.log_no_folders(account)
    Rails.logger.info "[Account: #{account.id}] No folders to move found"
  end

  def self.find_or_seed_categories(account, seed_params, name, description, default = false)
    existing_category = account.solution_categories.find_by(name: name, is_default: false)
    return existing_category if existing_category

    category = Solution::Category.seed(*seed_params) do |category|
      category.account_id = account.id
      category.name = name
      category.description = description
      category.is_default = default
      category.workspace_id = ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    end
    BaseRedis.set_key_and_expiry("SOL_CATEGORY_#{account.id}", category.id, REDIS_EXPIRY)
    category
  end

  def self.delete_general_category(account)
    general_category_id = BaseRedis.get_key("SOL_CATEGORY_#{account.id}")
    return if general_category_id.blank?
    general_category = account.solution_categories.find_by(id: general_category_id)
    general_category.destroy if general_category.present? && general_category.folders.empty?
    BaseRedis.remove_key("SOL_CATEGORY_#{account.id}")
  end

  def self.push_to_central(account)
    resync_solution_articles(account)
  end

  def self.resync_solution_articles(account)
    folders = account.folders.where(id: BaseRedis.get_key("SOL_FOLDER_#{account.id}")&.split(','))
    folders.each do |folder|
      folder.articles.find_each(batch_size: 100) do |article|
        article.reload.generate_event_id
        article.send(:push_to_central_v2, article.collect_properties_v2({payload_type: 'article_sync', meta: 'article_resync', re_sync: true}))
      end
    end
  end
end
