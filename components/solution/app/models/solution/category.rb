# require Rails.root+'/app/models/solution/folder.rb'
#In the gamification environment, Solution::Folder::VISIBILITY_KEYS_BY_TOKEN was not
#accessible. It may be due to some screw up with the order of class loading.
#So, temporarily put the 'require' here. Shan

class Solution::Category < ApplicationRecord

  self.primary_key = :id
  include Solution::Constants
  include ::UtilityConcerns::CentralService
  include ::SupportPortalCacheUpdation
  include Workspace::NonArchivedScope
  include ::Portal::WorkspaceScope
  include Solution::SoftDeletable

  FOLDER_MODEL_NAME = Solution::Folder.name.freeze
  ARTICLE_MODEL_NAME = Solution::Article.name.freeze
  
  self.table_name =  "solution_categories"

  validates_presence_of :name, :account
  # Uniqueness validation that checks ALL records including soft-deleted
  validates_uniqueness_of :name, scope: [:account_id, :workspace_id], case_sensitive: false,
                                 conditions: -> { unscope(where: :deleted) }
  validate :validate_category_type, on: :update
  belongs_to_account
  xss_sanitize only: [:name, :description], plain_sanitizer: [:name, :description]
  before_destroy :before_destroy_validate_category_type

  has_many :folders, -> { order("solution_folders.position") }, class_name: 'Solution::Folder', dependent: :destroy
  has_many :public_folders, -> { 
    where([" solution_folders.visibility = ? ",VISIBILITY_KEYS_BY_TOKEN[:anyone]]).order(:position) 
  }, class_name: 'Solution::Folder'
  has_many :published_articles, through: :public_folders
  has_many :articles, through: :folders
  has_many :portal_solution_categories, class_name: 'PortalSolutionCategory', foreign_key: :solution_category_id, 
    dependent: :delete_all

  has_many :portals, through: :portal_solution_categories
  has_many :user_folders, -> { 
    where([" solution_folders.visibility in (?,?) ", VISIBILITY_KEYS_BY_TOKEN[:anyone], VISIBILITY_KEYS_BY_TOKEN[:logged_users]])
    .order(:position)
  }, class_name: 'Solution::Folder'

  belongs_to :workspace, class_name: 'Workspace', inverse_of: :solution_categories, primary_key: :display_id

  after_create_for_account :assign_portal, mode: :itsm
  
  before_save_for_account :set_workspace_id, mode: :itsm, if: -> { workspace_id.nil? }

  before_validation_for_account :set_workspace_id_for_msp, on: :create, mode: :msp

  after_commit :update_solution_records, if: :saved_change_to_workspace_id?
  
  acts_as_list scope: :account_id

  scope :customer_categories, -> { where(is_default: false) }

  central_publishable central_target: :category, blueprint: Solution::CategoryBlueprint

  def self.as_blueprint(options = {})
    Solution::CategoryBlueprint.render_as_json(where(nil), options)
  end

  def as_blueprint(options = {})
    Solution::CategoryBlueprint.render_as_json(self, options)
  end

  def to_xml(options = {})
     options[:root] ||= 'solution_category'
     options[:indent] ||= 2
      xml = options[:builder] ||= ::Builder::XmlMarkup.new(:indent => options[:indent])
      xml.instruct! unless options[:skip_instruct]
      super(:builder => xml, :skip_instruct => true,:include => options[:include],:except => [:account_id,:import_id], :root => options[:root]) 
  end
  
  def as_json(options={})
    options[:except] = [:account_id,:import_id]
    super options
  end

  def self.folder_names(account)
    account.solution_categories.map { |category| 
      [ category.name, category.folders.map {|folder| [folder.id, folder.name] } ]
    }
  end
  
  def self.get_default_categories_visibility(user)
    user.customer? ? {:is_default=>false} : {}
  end
  
  def to_liquid
    @solution_category_drop ||= (Solution::CategoryDrop.new self)
  end

  def mobile_folders
    folders.visible(User.current).map(&:attributes)
  end

  def visible_folders_without_article_load
    folders.visible(User.current)
  end

  def folders_managed_by_agent_groups
    scope = User.current.agent.find_scope(:solution)
    if scope.eql?(:group)
      agent_groups = User.current.agent_groups.map(&:group_id)
      visible_folders = folders.includes(managing_group_folder: :group_accesses).collect do |folder| 
        folder if !folder.managing_group_accesses or (folder.managing_group_accesses.map(&:group_id) & agent_groups).present?
      end
      return visible_folders.compact
    else
      visible_folders_without_article_load
    end
  end
  
  # This is for rendering folders for mobile(as key name allowed
  # is public_folders and to avoid overriding public_folder association)
  def to_mob_json_index(options = {})    
    options[:except]  = [:account_id,:import_id]
    options[:methods] = [:mobile_folders]
    result = as_json(options)
    result["category"]["public_folders"] = result["category"].delete("mobile_folders")
    result
  end   

  def get_position
    WorkspaceStrategies::Helpers::Solution.fetch(:category_position, self, Portal.current)
  end

  def get_portal_ids
    self.portal_solution_categories.map(&:portal_id)
  end

  def translations
    return {} unless additional_data
    additional_data["translations"] || {}
  end

  def translated_name_for(language:)
    translations.dig(language, "name") || name_with_default_fallback
  end

  def translations=(new_values)
    self.additional_data = {"translations" => new_values}
  end

  def translated_name
    translated_name_for(language: Solution::Language.current_language)
  end

  def name_with_default_fallback
    is_default ?  I18n.t("default_category", locale: Solution.current_locale, default: name) : name
  end

  def description_with_default_fallback
    is_default ?  I18n.t("default_category_description", locale: Solution.current_locale, full_domain: Account.current.kbase_email, default: description) : description
  end

  def translated_description
    translations.dig(Solution::Language.current_language, 'description') || description_with_default_fallback
  end

  def translated_name=(value)
    new_translations = translations.deep_merge(value)
    self.translations = (new_translations)
  end

  def self.delete_translations(languages)
    find_each do |category|
      next if category.translations.empty?
      updated_translations = category.translations.except(*languages)
      unless updated_translations == category.translations
        category.additional_data = {"translations" => updated_translations}
        category.update_columns(additional_data: category.additional_data)
      end
    end
  end

  private

  def validate_category_type
    return unless !RequestStore.store[:skip_category_type_validation] && is_default? && !additional_data_changed?

    errors.add(:base, I18n.t('solution.category.default_category'))
    throw(:abort)
  end

  def before_destroy_validate_category_type
    if is_default? && !additional_data_changed?
      errors.add(:base, I18n.t("solution.category.default_category"))
      throw(:abort)
    end
  end

  def collect_model_changes
    begin
      return nil if !account.email_bot_enabled?
      super()
  rescue => e
      NewRelic::Agent.notice_error(e)
      @central_changes = nil
    end
  end

  def assign_portal
    self.portal_ids += [account.main_portal_from_cache.id] unless self.portal_ids.include?(account.main_portal_from_cache.id)
  end

  def set_workspace_id
    self.workspace_id = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
  end

  def set_workspace_id_for_msp
    self.workspace_id = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
  end

  def update_solution_records
    SidekiqWorker.enqueue(Admin::UpdateSolutionRecords, { category_id: id, new_workspace_id: workspace_id, category_update: true })
  end

  # ==========================================
  # Soft Delete Methods
  # ==========================================

  public

  # deleted_at accessor - uses existing updated_at column
  def deleted_at
    deleted? ? updated_at : nil
  end

  # deleted_by accessor - stored in additional_data
  def deleted_by
    deleted? ? additional_data&.dig('deleted_by') : nil
  end

  private

  # Override from SoftDeletable concern - use updated_at (automatic) for deleted_at, store deleted_by in additional_data
  def set_deleted_metadata(deleted_by_user)
    self.additional_data ||= {}
    self.additional_data['deleted_by'] = deleted_by_user&.id || User.current&.id
  end

  # Override from SoftDeletable concern - clear deleted_by from additional_data on restore
  def clear_deleted_metadata
    return if additional_data.blank?
    additional_data.delete('deleted_by')
    # Keep additional_data hash even if empty to maintain structure
  end

  # Cascade soft delete to all folders (which will cascade to articles).
  # DB updates (deleted + metadata for articles) run in foreground; push_to_central via UpdateAllBatchPerform (background).
  def cascade_soft_delete(deleted_by_user)
    deleted_by_id = resolve_deleted_by_id(deleted_by_user)
    folder_relation = folders
    folder_ids = folder_relation.ids
    return if folder_ids.blank?
    article_relation = Account.current.solution_articles.where(folder_id: folder_ids) # To avoid default scoping in folders model asscociation
    article_ids = article_relation.ids
    deleted_at = Time.zone.now
    article_metadata = { modified_by: deleted_by_id, modified_at: deleted_at, updated_at: deleted_at }
    Solution::SoftDeletable.update_deleted_in_batches(folder_relation, true, metadata: { updated_at: deleted_at })
    enqueue_update_all_batch_perform_in_slices(FOLDER_MODEL_NAME, folder_ids, 'soft_delete_folder_metadata', [deleted_by_id, deleted_at], scope: :only_deleted, expected_deleted: true)
    return if article_ids.blank?
    Solution::SoftDeletable.update_deleted_in_batches(article_relation, true, metadata: article_metadata)
    enqueue_update_all_batch_perform_in_slices(ARTICLE_MODEL_NAME, article_ids, 'push_to_central_v2', nil, scope: :only_deleted, expected_deleted: true)
  end

  # Cascade permanent delete to all soft-deleted folders (which will cascade to articles).
  # Done synchronously in the same transaction as category destroy! so folders are removed before
  # the category, avoiding orphaned records or partial deletion if background jobs fail.
  # Only process root folders so each folder's cascade handles its descendants.
  def cascade_permanent_delete
    folders.only_deleted.where(ancestry: nil).includes(:group_folder, :managing_group_folder).find_each(&:permanent_delete!)
  end

  # Cascade restore: restore all folders, subfolders and articles recursively.
  # DB updates (deleted flag) run in foreground; metadata updates via UpdateAllBatchPerform (background).
  def cascade_restore
    folder_relation = folders.only_deleted
    folder_ids = folder_relation.ids
    return if folder_ids.blank?
    Solution::SoftDeletable.update_deleted_in_batches(folder_relation, false)
    enqueue_update_all_batch_perform_in_slices(FOLDER_MODEL_NAME, folder_ids, 'restore_folder_metadata', nil, expected_deleted: false)
    article_relation = articles.only_deleted
    article_ids = article_relation.ids
    return if article_ids.blank?
    article_metadata = { modified_by: User.current&.id, modified_at: Time.zone.now, updated_at: Time.zone.now }
    Solution::SoftDeletable.update_deleted_in_batches(article_relation, false, metadata: article_metadata)
    enqueue_update_all_batch_perform_in_slices(ARTICLE_MODEL_NAME, article_ids, 'push_to_central_v2', nil, expected_deleted: false)
  end
end
