class Solution::Folder < ApplicationRecord

  self.primary_key = :id

  include Solution::Constants
  include Mobile::Actions::Solution::Folder
  include ::UtilityConcerns::CentralService
  include Itil::ApprovalHelperMethods
  include ::SupportPortalCacheUpdation
  include Workspace::NonArchivedScope
  include ::Portal::WorkspaceScope
  include Solution::SoftDeletable

  DEPTH_HIGHER_PLAN = 10
  DEPTH_LOWER_PLAN = 0
  MAX_HIERARCHY_LIMIT = 25

  ARTICLE_MODEL_NAME = Solution::Article.name.freeze
  MODEL_NAME = name.freeze

  serialize :additional_data, Hash
  validates_presence_of :name
  # Uniqueness validation that checks ALL records including soft-deleted
  validates_uniqueness_of :name, scope: [:account_id, :category_id, :ancestry], case_sensitive: false,
                                 conditions: -> { unscope(where: :deleted) }
  xss_sanitize only: [:name, :description], plain_sanitizer: [:name, :description]
  belongs_to_account
  belongs_to :category, class_name: 'Solution::Category'
  belongs_to :all_categories, -> { with_deleted }, class_name: 'Solution::Category', foreign_key: :category_id, optional: true

  # Override category association to include deleted categories when folder is soft-deleted.
  def category
    if deleted? && Account.current&.er_solution_soft_delete?
      all_categories
    else
      super
    end
  end
  self.table_name = "solution_folders"
  has_ancestry orphan_strategy: :destroy
  before_validation :set_default_values
  before_validation :set_workspace_id
  before_create :populate_account, :folder_max_allowed_depth
  after_commit :push_access_destroy_to_central, on: :update
  before_save :copy_root_fields
  after_commit :copy_root_fields_for_sub_folders, on: :update
  before_update :backup_folder_changes, :clear_group_folder, :clear_portal_accesses_when_leaving_specific_mode
  before_destroy :validate_folder_type
  before_destroy :destroy_group_folder
  after_update :destroy_pending_approvals, if: :approval_settings_changed?
  after_commit :update_search_index, on: :update, if: :visibility_or_portal_access_updated?
  after_commit :update_solution_records, if: :saved_change_to_workspace_id?
  after_update_commit :destroy_group_accesses, if: :saved_change_to_workspace_id?
  after_commit :delete_helpdesk_accesses_on_ancestry_change, on: :update

  has_many :articles, -> { order(:position) }, class_name: 'Solution::Article', dependent: :destroy, inverse_of: :folder
  has_many :published_articles, -> {
    query = translated_articles_with_fallback_to_primary_articles.where(status: STATUS_KEYS_BY_TOKEN[:published]).order(:position)
    query.where('solution_articles.workspace_id IN (?)', WorkspaceStrategies::Helpers::Solution.fetch(:accessible_workspace_ids))
    }, class_name: 'Solution::Article'
  has_many :root_children, -> { order(:position) }, class_name: 'Solution::Folder', foreign_key: :ancestry
  has_many :published_primary_articles, -> { where(status: STATUS_KEYS_BY_TOKEN[:published], language: nil).order(:position) }, class_name: 'Solution::Article'

  has_one :group_folder, class_name: 'Helpdesk::Access', as: 'accessible'

  belongs_to :workspace, class_name: 'Workspace', inverse_of: :solution_folders, primary_key: :display_id

  accepts_nested_attributes_for :group_folder, reject_if: proc { |attr| Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN.fetch_values(:departments, :groups, :requester_groups, :workspaces).exclude?(attr['access_type']) }

  has_one :managing_group_folder, -> { where accessible_type: "Solution::FolderAccess", access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups] },
    class_name: 'Helpdesk::Access', foreign_key: :accessible_id
  has_one :folder_applicability, -> { where accessible_type: "Solution::FolderApplicability", access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:workspaces] },
    class_name: 'Helpdesk::Access', foreign_key: :accessible_id, dependent: :destroy
  accepts_nested_attributes_for :managing_group_folder, allow_destroy: :true

  has_many :portal_accesses, as: :visible, class_name: 'PortalAccess', dependent: :destroy
  has_many :portals, through: :portal_accesses, source: :portal

  enum portal_access_mode: { all: 1, specific: 2 }, _prefix: true

  attr_accessor :portal_ids_changed

  include ::Solution::Folder::PortalAccessMethods

  scope :alphabetical, -> { order(name: :asc) }

  scope :visible, -> (user, portal: nil) {
    merge(Solution::FolderVisibilityScope.new(user: user, portal: portal).call) }
  scope :all_managing_folders, -> (acc_or_cat, privilege = nil, include_deleted: false) do
    merge(Solution::FolderManagingScope.new(
      context: acc_or_cat,
      privilege: privilege,
      include_deleted: include_deleted
    ).call)
  end
  scope :all_visible_and_managing_folders, lambda { |acc_or_cat|
    merge(acc_or_cat.folders.visible(User.current).or(acc_or_cat.folders.all_managing_folders(acc_or_cat)))
  }

  scope :from_accessible_workspaces, -> {
    where('solution_folders.workspace_id IN (?)', WorkspaceStrategies::Helpers::Solution.fetch(:accessible_workspace_ids))
  }

  scope :accessible_in_portal, ->(portal) {
    return all if portal.nil?
    where(portal_access_mode: ::Solution::Folder.portal_access_modes[:all])
      .or(where(id: portal.folder_accesses.select(:visible_id)))
  }

  acts_as_list scope: [:account_id, :category_id]
  
  validates_inclusion_of :visibility, in: VISIBILITY_KEYS_BY_TOKEN.values.min..VISIBILITY_KEYS_BY_TOKEN.values.max

  central_publishable central_target: :folder, blueprint: Solution::FolderBlueprint

  def self.folders_for_category category_id    
    self.find_by(category_id: category_id)    
  end

  def self.as_blueprint(options = {})
    Solution::FolderBlueprint.render_as_json(where(nil), options)
  end

  def self.drafts_folder(include_deleted: false)
    folder_name = I18n.t('default_folder', locale: Account.current.language)
    scope = include_deleted ? Solution::Folder.with_deleted : Solution::Folder
    d_folder = scope.find_by(name: folder_name, account_id: Account.current.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    d_folder = fetch_translated_drafts_folder(include_deleted: include_deleted) if d_folder.blank?
    d_folder
  end

  def visibility_name
    VISIBILITY_NAME_BY_TOKEN[visibility]
  end

  def applicable_to_workspace_ids=(ids)
    build_folder_applicability unless folder_applicability
    folder_applicability.applicable_to_workspace_ids = ids
  end

  def specific_portals_access?
    root.portal_access_mode_specific?
  end

  def self.fetch_translated_drafts_folder(include_deleted: false)
    drafts_folder_names = Hash[
      I18n.available_locales.map { |locale| [locale, I18n.t('default_folder', default: '', locale: locale)] }
    ]
    scope = include_deleted ? Solution::Folder.with_deleted : Solution::Folder
    drafts_folder_names.each do |_key, value|
      d_fol = scope.find_by(name: value, account_id: Account.current.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      return d_fol if d_fol.present?
    end
    nil
  end

  def as_blueprint(options = {})
    Solution::FolderBlueprint.render_as_json(self, options)
  end

  def managing_groups
    root_folder.managing_group_folder&.groups
  end

  def managing_group_accesses
    root_folder.managing_group_folder&.group_accesses
  end

  def groups
    root_folder.group_folder&.groups
  end

  def group_accesses
    root_folder.group_folder&.group_accesses
  end

  def requester_groups
    root_folder.group_folder&.requester_groups
  end

  def requester_group_accesses
    root_folder.group_folder&.requester_group_accesses
  end

  def workspace_accesses
    root_folder.group_folder&.workspace_accesses
  end

  def applicable_to_workspace_accesses
    root_folder.folder_applicability&.applicable_to_workspace_accesses
  end

  def workspaces
    root_folder.group_folder&.workspaces
  end
  def departments
    root_folder.group_folder&.departments
  end

  def department_accesses
    root_folder.group_folder&.department_accesses
  end

  def visible?(user, portal: nil)
    Solution::Folder.visible(user, portal: portal).include?(self)
  end

  def sub_folders_fields
    descendants.select(:id, :name, :ancestry, :created_at)
  end

  def to_xml(options = {})
     options[:root] = 'solution_folder'# TODO-RAILS3
     options[:indent] ||= 2
      xml = options[:builder] ||= ::Builder::XmlMarkup.new(:indent => options[:indent])
      xml.instruct! unless options[:skip_instruct]
      super(:builder => xml, :skip_instruct => true,:include => options[:include],:except => [:account_id,:import_id], :root => options[:root] ) 
  end

  def as_json(options={})
    exclude_fields(options)
    options[:except] = [:account_id,:import_id]
    json_hash = super options
    if json_hash["folder"].key?("published_primary_articles")
      json_hash["folder"]["published_articles"] = json_hash["folder"].delete("published_primary_articles")
    end
    json_hash
  end

  def folder_max_allowed_depth
    return if parent_depth_below_limit?
    errors.add(:parent_id, I18n.t("solution.folders.folder_hierarchy_depth", max_depth: Solution::Folder.max_hierarchy_depth))
  end

  def exclude_fields(options)
    options[:except] = [:account_id,:import_id,:additional_data]
  end

  def self.max_hierarchy_depth
    Account.current.folder_hierarchy_limit
  end

  def to_liquid
    @solution_folder_drop ||= Solution::FolderDrop.new self
  end

  def update_search_index
    SidekiqWorker.enqueue(Search::Update::FolderArticles, { :current_account_id => account_id, :folder_id => id })
  end

  def update_search_index_self_and_descendents
    update_search_index
    descendants.each(&:update_search_index)
  end

  def set_default_values
    self.visibility ||= VISIBILITY_KEYS_BY_TOKEN[:anyone]
  end

  def check_visiblity?(visibility_token)
    visibility == Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[visibility_token]
  end

  def manage_by_group_ids
    managing_group_accesses&.map(&:group_id) || []
  end

  def visible_ids_for_api
    if visible_to_departments?
      department_accesses&.map(&:permissible_id) || [] 
    elsif visible_to_groups?
      group_accesses&.map(&:group_id) || []
    elsif visible_to_requester_groups?
      requester_group_accesses&.map(&:permissible_id) || []
    elsif visible_to_workspaces?
      non_archived_workspace_accesses&.map(&:permissible_id) || []
    end
  end

  def applicable_to_workspace_ids
    non_archived_applicable_to_workspace_accesses.map(&:workspace_id)
  end

  def visible_to_departments?
    root_folder.visibility.eql?(VISIBILITY_KEYS_BY_TOKEN[:departments])
  end

  def visible_to_groups?
    root_folder.visibility.eql?(VISIBILITY_KEYS_BY_TOKEN[:groups])
  end

  def visible_to_requester_groups?
    root_folder.visibility.eql?(VISIBILITY_KEYS_BY_TOKEN[:requester_groups])
  end

  def visible_to_workspaces?
    root_folder.visibility.eql?(VISIBILITY_KEYS_BY_TOKEN[:workspaces])
  end

  def approval_settings
    root? ? additional_data[:approval_settings] : root_folder.additional_data[:approval_settings]
  end

  def approvals_for_private_api
    return if approval_settings.nil?
    {
      approver_ids: UserBlueprint.render_as_json(approvers, view: :basic),
      approval_type: approval_settings[:approval_type]
    }
  end

  def approvers
    account.users.where(id: (approval_settings || {})[:approver_ids])
  end

  def approval_settings=(value)
    if value.blank?
      additional_data.delete(:approval_settings)
    else
      additional_data[:approval_settings] = value.deep_symbolize_keys
    end
  end

  def is_managed_by?(user)
    return @managed_by_user if @managed_by_user
    return true if user.agent&.all_solutions_permission
    return true if !managing_group_folder && user.agent? && WorkspaceStrategies::Helpers::Solution.fetch('agent_workspace_access?', user, self)
    @managed_by_user = managing_group_accesses.present? && (user.agent_groups.map(&:group_id) & managing_group_accesses.map(&:group_id)).present?
  end

  def self.get_managing_folders_scope obj
    folder_ids = managing_folder_ids obj
    folder_ids.blank? ? "" : " OR solution_folders.id IN (#{folder_ids.join(",")})"
  end

  def self.managing_folder_ids obj, privilege = nil
    group_ids = privilege ? User.current.privileged_groups(privilege) : User.current.agent_groups.map(&:group_id)
    obj.folders.includes(managing_group_folder: :group_accesses).collect { |f|
      result = f.managing_group_folder.nil? && User.current.workspaces&.map(&:display_id).include?(f.workspace_id)
      f.id if result || (f.managing_group_accesses.present? && (f.managing_group_accesses.map(&:group_id) & group_ids).present? )
      }.compact
  end

  def translations
    additional_data[:translations] ? additional_data[:translations].to_h.with_indifferent_access : {}
  end

  def translated_name_for(language:)
    translations.dig(language, "name") || name_with_default_fallback
  end

  def translations=(new_values)
    # TODO_CLEANUP_RAILS5
    new_values = new_values.to_unsafe_h.with_indifferent_access if new_values.respond_to?(:to_unsafe_h)
    additional_data[:translations] = new_values
  end

  def category_name
    category.name
  end

  def translated_name
    translated_name_for(language: Solution::Language.current_language)
  end

  def name_with_default_fallback
    is_default ?  I18n.t("default_folder", locale: Solution.current_locale, default: name) : name
  end

  def description_with_default_fallback
    is_default ?  I18n.t("default_folder_description", locale: Solution.current_locale, full_domain: Account.current.kbase_email, default: description) : description
  end

  def translated_description
    translations.dig(Solution::Language.current_language, 'description') || description_with_default_fallback
  end

  def translated_name=(value)
    new_translations = translations.deep_merge(value)
    self.translations = (new_translations)
  end

  def self.delete_translations(languages)
    find_each do |folder|
      next if folder.translations.empty?
      updated_translations = folder.translations.except(*languages)
      unless updated_translations == folder.translations
        folder.additional_data[:translations] = updated_translations
        folder.update_columns(additional_data: folder.additional_data)
      end
    end
  end

  # on group folder update, enqueue folder articles search index method
  def group_folder_attributes=(attr)
    visibility_will_change!
    super
  end

  def portal_ids=(ids)
    return unless portal_access_mode_specific?
    update_portal_accesses(ids)
  end

  def portal_ids
    return [] unless root.specific_portals_access?
    root.portal_accesses.pluck(:portal_id)
  end

  def accessible_in_portal?
    return true unless root.specific_portals_access?
    portal = ::Portal.current_or_main
    root.portal_accesses.exists?(portal_id: portal.id)
  end

  def preserve_removed_groups(params)
    preserve_removed_groups = PreserveRemovedGroup.new(folder: self, params: params).call
    @removed_groups = Marshal.dump(preserve_removed_groups)
  end

  def push_access_destroy_to_central
    return unless @removed_groups
    removed_groups = Marshal.load(@removed_groups)
    removed_groups[:group_access].each do |group_access|
      group_access.safe_send(:push_to_central_v2, group_access.collect_properties_v2.merge( { payload_type: 'group_access_destroy', central_operation: 'destroy'}))
    end
    removed_groups[:requester_access].each do |requester_access|
      requester_access.safe_send(:push_to_central_v2, requester_access.collect_properties_v2.merge( { payload_type: 'requester_access_destroy', central_operation: 'destroy'}))
    end
    removed_groups[:applicable_to_workspace_accesses].each do |applicable_to_workspace_access|
      applicable_to_workspace_access.safe_send(:push_to_central_v2, applicable_to_workspace_access.collect_properties_v2.merge( { payload_type: 'workspace_access_destroy', central_operation: 'destroy'}))
    end
    removed_groups[:portal_accesses].each do |portal_access|
      portal_access.safe_send(:push_to_central_v2, portal_access.collect_properties_v2.merge(payload_type: 'portal_access_destroy', central_operation: 'destroy'))
    end
  end

  def root_folder
    @_root_folder ||= (root? ? self : root)
  end

  def self.with_roots(roots)
    if roots.present?
      Solution::Folder.where(Arel.sql("ancestry in (#{roots.ids.join(',')})"))
    else
      Solution::Folder.where(ancestry: roots.ids)
    end
  end

  def primary_articles
    articles.where(language: nil, parent_id: nil)
  end

  private

    def folder_acl_relevant_change?
      visibility_updated? || saved_change_to_workspace_id?
    end

    def delete_helpdesk_accesses_on_ancestry_change
      return unless saved_change_to_ancestry?
      return if ancestry.blank?
      destroy_group_folder
    end

    def non_archived_workspace_accesses
      workspace_accesses.includes(:workspace).select { |access| access.workspace.present? && !access.workspace.archived? }
    end

    def non_archived_applicable_to_workspace_accesses
      applicable_to_workspace_accesses&.includes(:workspace)&.select { |access| access.workspace.present? && !access.workspace.archived? } || []
    end

    def populate_account
      self.account = category.account
    end

    def parent_depth_below_limit?
      # zero based indexing that's why we are doing 'Solution::Folder::max_hierarchy_depth - 1'
      parent&.depth.to_i + 1 < Solution::Folder.max_hierarchy_depth
    end

    def backup_folder_changes
      @all_changes = self.changes
    end

    def visibility_or_portal_access_updated?
      @all_changes.key?(:visibility) || @all_changes.key?(:portal_access_mode) || portal_ids_changed
    end

    def clear_portal_accesses_when_leaving_specific_mode
      return unless Account.current.esm_multiple_portals_itsm?
      return unless portal_access_mode_changed? && portal_access_mode_all?
      portal_accesses.destroy_all
    end

    def clear_group_folder
      visib_array = Solution::Folder::VISIBILITY_KEYS_BY_TOKEN.fetch_values(:departments, :groups, :requester_groups, :workspaces)
      group_folder.try(:destroy) if (visibility_changed? and visib_array.include?(visibility_was) and visib_array.exclude?(visibility))
    end

    def destroy_group_folder
      group_folder.try(:destroy)
      managing_group_folder&.destroy
    end

    def collect_model_changes
      begin
        return nil  if !account.email_bot_enabled?
        super()
        # if @central_changes.has_key?(:category_id)
        #   @central_changes[:category_id] = [nil,self.category_id]
        #   @associated_articles = self.articles
        #   @article_ids=[]
        #   @associated_articles.each do |article_id|
        #     @article_ids.push(article_id.id)
        #   end
        #   if @article_ids.length > 0
        #     @central_changes[:article_ids] = [nil , @article_ids]
        #   end
        # end
        #we dont need to handle category update separately. ML team confirmed that training restart will happen in this case
    rescue => e
        NewRelic::Agent.notice_error(e)
        @central_changes = nil
      end
    end

    def validate_folder_type
      if is_default?
        errors.add(:base, I18n.t("solution.folders.default_folder"))
        throw(:abort)
      end
    end

  def copy_root_fields
     return if !ancestry
     self.category_id = new_root.category_id
     self.workspace_id = new_root.workspace_id
     self.visibility = new_root.visibility
     self.portal_access_mode = new_root.portal_access_mode if Account.current.esm_multiple_portals_itsm?
   end

   def new_root
     @_new_root ||= begin
      # Use with_deleted scope to find parent even if it's deleted (needed during cascade soft delete)
      # Account.current.folders uses default scope that excludes deleted records
      parent_folder = Account.current.folders.with_deleted.find_by(id: parent_id)
      parent_folder&.root
     end
   end

   def folder_settings_changed?
     (@all_changes.keys & %w(category_id visibility workspace_id parent_id portal_access_mode)).present? || portal_ids_changed
   end

  def copy_root_fields_for_sub_folders
    return if !folder_settings_changed?
    attrs = slice(@all_changes.slice(:category_id, :visibility, :workspace_id, :portal_access_mode).keys, :portal_ids_changed)
    descendants.each { |descendant|  descendant.update(attrs) }
  end

  def descendants_inherit_parent_propery
      return unless parent.present? && Account.current.solution_folder_hierarchy_allowed?
      self.visibility = parent.visibility
      self.category_id = parent.category_id
      self.workspace_id = parent.workspace_id
      self.portal_access_mode = parent.portal_access_mode if Account.current.esm_multiple_portals_itsm?
    end

    def destroy_pending_approvals
      if approval_settings
        new_approver_ids, new_approval_type = approval_settings[:approver_ids], approval_settings[:approval_type]
      else
        new_approver_ids, new_approval_type = [], nil
      end
      self.articles.includes(:approvals).where("approval_status = ?", Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]).find_in_batches { |batch|
        batch.each { |article|
          article.approvals.each do |approval|
            #destroy approvers not in the new approver list. need not add new approvers added to the list.
            approval.destroy and next unless new_approver_ids.include?(approval.member_id)
            #update approval type for remaining approvals if approval_type changed.
            approval.update_column(:approval_type, new_approval_type) if approval.approval_type != new_approval_type
          end
          article.approval_status = article.approvals.reload[0] ? approvable_approval_status(article) : nil
          article.save
        }
      }
    end

    def approval_settings_changed?
      return false unless saved_change_to_additional_data?
      additional_data[:approval_settings] != additional_data_before_last_save[:approval_settings]
      descendants.update(additional_data: { approval_settings: additional_data[:approval_settings] })
    end

    def from_import?
      Thread.current["zenimport_#{account_id}"]
    end

    def can_set_workspace_id?
      can_set = false
      if category.present?
        if User.current.present?
          can_set = User.current.accessible_workspace_ids.include?(category.workspace_id) || fixture_seeding?
          errors.add( :category,  "Not allowed for this category" ) unless can_set
        elsif from_import?
          can_set = true
        end
      end
      can_set
    end

    def set_workspace_id
      self.workspace_id = category.workspace_id if can_set_workspace_id?
    end

    def fixture_seeding?
      Current.workspace_creation_seeding.present? || Current.account_creation_seeding?
    end

    def update_solution_records
      SidekiqWorker.enqueue(Admin::UpdateSolutionRecords, { folder_id: id, new_workspace_id: workspace_id, folder_update: true })
    end

    def destroy_group_accesses
      remove_group_ids = manage_by_group_ids - (workspace&.groups || []).collect(&:id)
      return if remove_group_ids.blank?
      managing_group_folder.group_accesses.where(group_id: remove_group_ids).delete_all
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
    deleted? ? additional_data[:deleted_by] : nil
  end

  def self.include_deleted_descendants(folders, only_deleted: false)
    ancestry_conditions = folders.map do |folder|
      child_ancestry = folder.ancestry.present? ? "#{folder.ancestry}/#{folder.id}" : folder.id.to_s
      sanitize_sql_array(
        ['(solution_folders.ancestry = ? OR solution_folders.ancestry LIKE ?)', child_ancestry, "#{child_ancestry}/%"]
      )
    end.join(' OR ')
    return folders if ancestry_conditions.blank?

    descendant_scope = only_deleted ? Account.current.folders.only_deleted : Account.current.folders.with_deleted
    folders.or(descendant_scope.where(ancestry_conditions))
  end

  # Recursively restore parent folder chain without cascading to siblings
  # Made private - use send() to call from other classes (e.g., from article's cascade_restore)
  private

  def restore_parent_folder_chain
    # Use with_deleted scope to access parent even if it's deleted (default scope excludes deleted records)
    return if ancestry.blank?
    # Parse ancestry to get all parent IDs in the chain (ancestry format: "parent_id" or "grandparent_id/parent_id")
    # The ancestry contains the full path from root to direct parent
    parent_ids = ancestry.split('/').map(&:to_i)
    # Restore each parent in the chain from root (first) to direct parent (last)
    # We restore in order (root to direct parent) to ensure dependencies are restored first
    parent_ids.each do |parent_id|
      parent_folder = Account.current.folders.with_deleted.find_by(id: parent_id)
      if parent_folder&.deleted?
        # Restore this parent's own parent chain first (recursive call handles the full chain)
        # Use send to call private method on another instance
        parent_folder.send(:restore_parent_folder_chain)
        # Then restore this parent itself
        parent_folder.restore!(cascade: false)
      end
    end
  end

  private

  # Whitelisted in UpdateAllBatchPerform: sets deleted_by and saves. Triggers after_commit push_to_central_v2.
  # Used when cascade-soft-deleting descendant folders in batches (can't use update_all due to serialized additional_data).
  # @param deleted_by_user_or_id [User, Integer, Hash, nil] User, user id, or deserialized Hash.
  # @param deleted_at_timestamp [Time, String, nil] Deletion request time (from cascade). Preserves deleted_at accuracy when job runs later.
  def soft_delete_folder_metadata(deleted_by_user_or_id = nil, deleted_at_timestamp = nil)
    self.additional_data ||= {}
    self.additional_data[:deleted_by] = resolve_deleted_by_id(deleted_by_user_or_id)
    self.updated_at = deleted_at_timestamp.present? ? Time.zone.parse(deleted_at_timestamp.to_s) : Time.zone.now
    save!(validate: false)
  end

  # Whitelisted in UpdateAllBatchPerform for exec_method_in_batches_async: clears deleted_by and restores the folder.
  # Used when cascade-restoring descendant folders in batches (can't use update_all due to serialized additional_data).
  def restore_folder_metadata
    clear_deleted_metadata
    self.updated_at = Time.zone.now
    save!(validate: false)
  end

  # Override from SoftDeletable concern - use updated_at (automatic) and store deleted_by in additional_data
  def set_deleted_metadata(deleted_by_user)
    self.additional_data ||= {}
    self.additional_data[:deleted_by] = resolve_deleted_by_id(deleted_by_user)
  end

  # Override from SoftDeletable concern - clear deleted_by from additional_data on restore
  def clear_deleted_metadata
    return if additional_data.blank?
    additional_data.delete(:deleted_by)
    # Keep additional_data hash even if empty to maintain structure
  end

  # Cascade soft delete to all articles and sub-folders (all descendants, not just direct children).
  # DB updates (deleted + metadata for articles) run in foreground; push_to_central via UpdateAllBatchPerform (background).
  # Enqueues in BATCH_SIZE chunks to avoid large Sidekiq payloads (PayloadToS3 at 10KB, S3 reads, memory).
  def cascade_soft_delete(deleted_by_user)
    descendant_folders = descendants
    descendant_folder_ids = descendant_folders.ids
    deleted_at = Time.zone.now
    Solution::SoftDeletable.update_deleted_in_batches(descendant_folders, true, metadata: { updated_at: deleted_at })
    deleted_by_id = resolve_deleted_by_id(deleted_by_user)
    enqueue_update_all_batch_perform_in_slices(MODEL_NAME, descendant_folder_ids, 'soft_delete_folder_metadata', [deleted_by_id, deleted_at], scope: :only_deleted, expected_deleted: true)
    all_folder_ids = [id] + descendant_folder_ids
    article_ids = Solution::Article.where(folder_id: all_folder_ids).ids
    child_article_ids = Solution::Article.where(parent_id: article_ids).ids
    all_article_ids = (article_ids + child_article_ids).uniq
    return if all_article_ids.blank?
    article_metadata = { modified_by: deleted_by_id, modified_at: Time.zone.now, updated_at: Time.zone.now }
    article_relation = Solution::Article.where(account_id: account_id, id: all_article_ids)
    Solution::SoftDeletable.update_deleted_in_batches(article_relation, true, metadata: article_metadata)
    enqueue_update_all_batch_perform_in_slices(ARTICLE_MODEL_NAME, all_article_ids, 'push_to_central_v2', nil, scope: :only_deleted, expected_deleted: true)
  end

  # Cascade permanent delete to all soft-deleted articles and sub-folders.
  # Done synchronously in the same transaction as parent destroy! so descendants are removed before
  # the folder, avoiding orphaned records or partial deletion if background jobs fail.
  # Only process parent articles and root child folders; each cascades to its own descendants.
  def cascade_permanent_delete
    articles.only_deleted.where(parent_id: nil).find_each(&:permanent_delete!)
    children.only_deleted.includes(:group_folder, :managing_group_folder).find_each(&:permanent_delete!)
  end

  # Cascade restore: restore parent category and folders, restore all articles and subfolders recursively.
  # DB updates (deleted flag) run in foreground; metadata updates via UpdateAllBatchPerform (background).
  # NOTE: This runs only when folder.restore! is called (e.g. folder restore API). When an article
  # is restored, we only call folder.restore!(cascade: false) (from Article#cascade_restore), so this
  # cascade_restore is NOT run - thus only that article is restored, not sibling articles (e.g. 30).
  # Enqueues in BATCH_SIZE chunks to avoid large Sidekiq payloads.
  def cascade_restore
    cat = Account.current.solution_categories.with_deleted.find_by(id: category_id)
    cat.restore!(cascade: false) if cat&.deleted?
    restore_parent_folder_chain
    ancestry_path = ancestry.present? ? "#{ancestry}/#{id}" : id.to_s
    folder_relation = Solution::Folder.only_deleted.where(account_id: account_id)
      .where("ancestry = ? OR ancestry LIKE ?", ancestry_path, "#{ancestry_path}/%")
    descendant_folder_ids = folder_relation.ids
    article_ids = Account.current.solution_articles.only_deleted.where(folder_id: [id] + descendant_folder_ids).ids
    Solution::SoftDeletable.update_deleted_in_batches(folder_relation, false)
    enqueue_update_all_batch_perform_in_slices(MODEL_NAME, descendant_folder_ids, 'restore_folder_metadata', nil, expected_deleted: false)
    article_relation = Account.current.solution_articles.only_deleted.where(account_id: account_id, id: article_ids)
    article_metadata = { modified_by: User.current&.id, modified_at: Time.zone.now, updated_at: Time.zone.now }
    Solution::SoftDeletable.update_deleted_in_batches(article_relation, false, metadata: article_metadata)
    enqueue_update_all_batch_perform_in_slices(ARTICLE_MODEL_NAME, article_ids, 'push_to_central_v2', nil, expected_deleted: false)
  end
end
