# encoding: utf-8
class Solution::Article < ApplicationRecord
  enum source: { agent_portal: 1, generative_ai: 2, problem: 3}

  extend ::Itil::Search::SaElasticSearchMethods

  self.primary_key= :id
  self.table_name = :solution_articles
  MODEL_NAME = name.freeze

  concerned_with :esv2_methods
  include ::Solution::Article::Esv2Methods

  include Search::ElasticSearchIndex
  include ::UtilityConcerns::CentralService
  include ::GamificationConcerns::Quest
  include ::SupportPortalCacheUpdation
  include ::SearchConcerns::EsIndex
  include Mobile::Actions::Article
  include Solution::Constants
  include Workspace::NonArchivedScope
  include ::Portal::WorkspaceScope
  include Solution::SoftDeletable

  include ::InfraConcerns::BigBrother
  def _bb_user_id
    user_id
  end

  serialize :additional_data, Hash
  acts_as_voteable

  belongs_to :folder, class_name: 'Solution::Folder', inverse_of: :articles
  belongs_to :all_folders, -> { with_deleted }, class_name: 'Solution::Folder', foreign_key: :folder_id, optional: true

  # Override folder association to include deleted folders when item is soft-deleted.
  def folder
    if deleted? && Account.current&.er_solution_soft_delete?
      all_folders
    else
      super
    end
  end

  delegate :category_id, :category, :accessible_in_portal?, to: :folder
  belongs_to :user, class_name: 'User'
  belongs_to :last_modified_user, class_name: 'User', foreign_key: 'modified_by'
  belongs_to_account
  
  handle_record_not_unique(index: "index_solution_articles_on_account_id_and_parent_id_and_language", message: {
    base: "cannot create more than one child article for the same language and parent article combination"
  })
  xss_sanitize only: [:title, :description], plain_sanitizer: [:title], article_sanitizer: [:description]
  has_many :voters, -> { order("#{Vote.table_name}.id DESC").uniq }, through: :votes, source: :user
  
  has_many_attachments
  has_many_cloud_files
  
  has_many :activities, class_name: 'Helpdesk::Activity', as: 'notable', dependent: :destroy
  has_many :tag_uses, as: :taggable, class_name: 'Helpdesk::TagUse', dependent: :destroy
  has_many :tags, class_name: 'Helpdesk::Tag', through: :tag_uses
  has_many :versions, class_name: 'Solution::ArticleVersion', dependent: :destroy, inverse_of: :article

  has_many :support_scores, as: :scorable, dependent: :destroy

  has_many :article_ticket, dependent: :destroy
  has_many :tickets, through: :article_ticket

  has_many :problem_articles, class_name: 'Itil::ProblemArticle', dependent: :destroy
  has_many :problems, through: :problem_articles
  has_many :approvals, as: :approvable, class_name: 'Itil::Approval', dependent: :destroy

  has_many :children, class_name: 'Solution::Article', foreign_key: :parent_id, inverse_of: :parent
  belongs_to :current_version, class_name: 'Solution::ArticleVersion', foreign_key: :version_id, optional: true
  belongs_to :parent, class_name: 'Solution::Article', inverse_of: :children
  belongs_to :workspace, class_name: 'Workspace', inverse_of: :solution_articles, primary_key: :display_id
  belongs_to :article_template, class_name: 'Solution::ArticleTemplate', foreign_key: :template_id, optional: true

  attr_accessor :highlight_title, :highlight_desc_un_html, :reminded, :knowledge_cue_id, :attachment_params

  before_validation :check_if_external, if: :status_changed?
  before_validation :check_if_approval_requested, unless: :approval_status_changed?
  before_validation :check_if_valid_child, on: :create, if: -> { parent_id_changed? || language_changed? }
  before_validation :prevent_child_update, on: :update, if: -> { parent_id_changed? || language_changed? }
  before_validation :check_user_privilege
  before_validation :set_default_values
  before_validation :set_workspace
  acts_as_list scope: [:account_id, :folder_id]

  validates_presence_of :title, :user_id , :account_id
  validates_presence_of :description, unless: :external?
  validates_length_of :title, in: 3..240
  validates_numericality_of :user_id
  validates_inclusion_of :status, in: STATUS_KEYS_BY_TOKEN.values
  validates_inclusion_of :art_type, in: TYPE_KEYS_BY_TOKEN.values

  before_save :check_folder_settings, if: :modified?
  before_save :update_description
  before_create :set_last_modified_at
  before_create :check_parent_id, if: :parent_id_changed?
  before_update :set_last_modified_user, if: :modified?
  after_create :create_activity
  after_update :update_folder_id_for_children, if: [:parent?, :saved_change_to_folder_id?]
  after_commit :delete_child_articles, on: :destroy, if: -> { parent? && children.presence }
  after_commit :set_reminder_on_create, on: :create, if: :has_review_date?
  after_commit :process_approval, on: :update
  after_commit :remove_reminder, on: [:update, :destroy], if: -> { reminded.nil? && should_remove_reminder? }
  after_commit :set_reminder, on: :update, if: -> { reminded.nil? && should_reset_reminder? }
  after_commit -> { update_approvals_statuses(self.approvals) }, on: :update
  before_update :set_status_draft
  after_commit :create_version
  after_commit :update_version_status
  scope :visible, -> { where(status: STATUS_KEYS_BY_TOKEN[:published]) }
  scope :newest, lambda {|num| limit(num).order('modified_at DESC') }
 
  scope :by_user, lambda { |user|
    where(user_id: user.id)
  }

  scope :articles_for_portal, lambda { |portal|
    where([' solution_articles.language is NULL AND solution_folders.category_id in (?) AND solution_folders.visibility = ? ',
      portal.portal_solution_categories.map(&:solution_category_id), 
      Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[:anyone] ])
    .joins(:folder)
  }

  scope :popular, lambda { |portal, user|
    query = visible_to(user, portal)
      .where('solution_folders.workspace_id IN (?)', WorkspaceStrategies::Helpers::Solution.fetch(:accessible_workspace_ids))
      .translated_articles_with_fallback_to_primary_articles

    unless ::Account.current.multiple_portals_itsm_enabled?
      query = portal.main_portal ? query : query.where("solution_folders.category_id in (?)", portal.portal_solution_categories.pluck(:solution_category_id))
    end

    query.limit(5)
      .reorder("solution_articles.hits DESC, solution_articles.thumbs_up DESC")
  }

  #articles visible to a user
  scope :visible_to, lambda { |user, portal = nil|
    joins(:folder).merge(Solution::Folder.visible(user, portal: portal))
  }

  scope :unhelpful, -> {
    select("solution_articles.*,((inserted_into_tickets + thumbs_up - thumbs_down)/(hits+1)) as score")
    .where("((inserted_into_tickets + thumbs_up - thumbs_down)/(hits+1)) < ?", 0).reorder("score")
  }

  scope :manually_generated_by, lambda { |user|
    by_user(user)
    .where('created_at >= ? AND source = ?', 1.month.ago, sources[:agent_portal])
  }

  scope :ai_generated_by, lambda { |user|
    by_user(user)
    .where('created_at >= ? AND source = ?', 1.month.ago, sources[:generative_ai])
  }

  scope :translated_articles, lambda { |language|
    language ? where(language: language).where.not(parent_id: nil) : none
  }

  scope :untranslated_articles, lambda { |language|
    translated_parent_ids = translated_articles(language).pluck(:parent_id)
    local_scoper = where(parent_id: nil)
    return local_scoper if translated_parent_ids.blank?
    local_scoper.where.not(id: translated_parent_ids)
  }

  scope :translated_articles_with_fallback_to_primary_articles, -> {
    return where(language: nil, parent_id: nil) unless Solution::Language.current_language
    select("`solution_articles`.*")
    .joins("LEFT JOIN solution_articles secondary_articles ON
      (solution_articles.account_id = secondary_articles.account_id and solution_articles.id = secondary_articles.parent_id and secondary_articles.language = '#{Solution::Language.current_language}')")
    .where("(solution_articles.language is NULL OR solution_articles.language = ?) AND secondary_articles.language is NULL", Solution::Language.current_language)
  }

  VOTE_TYPES = [:thumbs_up, :thumbs_down]
  ARTICLE_INCLUDES = [{ folder: :category }.freeze].freeze

  central_publishable central_target: :article, blueprint: Solution::ArticleBlueprint

  alias_attribute :responder_id, :user_id

  def clean_description
    desc_un_html.present? ? RailsSanitizer.full_sanitizer.sanitize(desc_un_html).gsub('&nbsp;', ' ') : desc_un_html
  end

  def external?
    self.url.present?
  end

  def type_name
    TYPE_NAMES_BY_KEY[art_type]
  end

  def type_token
    TYPE_TOKEN_BY_KEY[art_type].capitalize
  end

  def status_name
    STATUS_NAMES_BY_KEY[status]
  end

  def status_token
    STATUS_TOKEN_BY_KEY[status].capitalize
  end

  def source_name
    SOURCE_NAME[source]
  end

  def approval_status_name
    Itil::Approval::APPROVAL_STATUS_NAME_BY_KEY[approval_status]
  end

  def published?
    status == STATUS_KEYS_BY_TOKEN[:published]
  end

  def approved?
    status == STATUS_KEYS_BY_TOKEN[:approved]
  end

  def publish!
    # approval_status is nil for articles within folders which do not have approval_settings configured.
    return false if approval_status && !approval_approved?
    self.status = STATUS_KEYS_BY_TOKEN[:published]
    self.save
  end
  
  def to_param
    id ? "#{id}-#{title[0..100].downcase.gsub(/[^a-z0-9]+/i, '-')}" : nil
  end

  def nickname
    title
  end
  
  def to_s
    nickname
  end

  def hit!
    self.class.increment_counter :hits, id
  end

  def self.translated_articles_in_search_result_order(ids)
    order_expr = ids.present? ? "FIELD(solution_articles.id, #{ids.join(',')})" : 'solution_articles.id'
    translated_articles_with_fallback_to_primary_articles.where(id: ids).reorder(Arel.sql(order_expr))
  end

  def to_xml(options = {})
     options[:root] = 'solution_article'# TODO-RAILS3:: In Rails3 Model.model_name.element returns only 'article' not 'solution_article'
     options[:indent] ||= 2
     #Not sure why we are explicitly discarding options[:include] if passed to this method.So
     #including attachments directly in the include section of to_xml as it is needed for xml export
     options.merge!(Solution::Constants::API_OPTIONS.merge(:include => {}))
      xml = options[:builder] ||= ::Builder::XmlMarkup.new(:indent => options[:indent])
      xml.instruct! unless options[:skip_instruct]
      super(:builder => xml, :skip_instruct => true,:include => :attachments,:except => options[:except], :root => options[:root]) 
  end
 
  def as_json(options={})
    return super(options) unless options[:tailored_json].blank?
    options.merge!(Solution::Constants::API_OPTIONS)
    json_hash = super options
    if json_hash["article"]["folder"].key?("department_accesses")
      json_hash["article"]["folder"]["department_folders"] = json_hash["article"]["folder"].delete("department_accesses")
      json_hash["article"]["folder"]["department_folders"].each do |dep_hash|
        dep_hash["department_id"] = dep_hash.delete("permissible_id")
      end
    end
    json_hash
  end

  def as_blueprint(options = {})
    Solution::ArticleBlueprint.render_as_json(self, options)
  end

  def self.as_blueprint(options = {})
    Solution::ArticleBlueprint.render_as_json(where(nil), options)
  end

  # Added for portal customisation drop
  def self.filter_records(_per_page = self.per_page, _page = 1)
    paginate :per_page => _per_page, :page => _page
  end
  
  def to_liquid
    @solution_article_drop ||= Solution::ArticleDrop.new self
  end

  VOTE_TYPES.each do |method|
    define_method "toggle_#{method}!" do
      increment(method)
      decrement((VOTE_TYPES - [method]).first)
      save!
    end
  end

  def self.article_type_option
    TYPES.map { |i| [I18n.t(i[1]), i[2]] }
  end

  def self.article_status_option
    STATUSES.map { |i| [I18n.t(i[1]), i[2]] }
  end

  def get_tag_names
    self.tags.map(&:name)
  end

  def set_approval_status(status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], approval)
    self.update(approval_status: status)
  end

  def process_approval
    return unless previous_changes.key?(:approval_status) && Itil::Approval.is_rejected_or_approved.include?(approval_status)
    Itil::Notifier.send_with_sidekiq(:notify_article_approval_process, self)
  end

  def review_date=(datetime)
    if datetime.blank?
      additional_data.delete(:review_date)
    else
      additional_data.delete(:expired)
      additional_data[:review_date] = Time.parse(datetime).to_fs(:db)
    end
  end

  def review_date
    @review_date ||= additional_data[:review_date] && Time.zone.parse(additional_data[:review_date])
  end

  def keywords=(words_arr)
    if words_arr.blank?
      additional_data.delete(:keywords)
    else
      additional_data[:keywords] = words_arr
    end
  end

  def keywords
    additional_data[:keywords] || []
  end

  def url=(link)
    additional_data[:url] = link
  end

  def direct_url
    url || main_portal_url
  end

  def url
    additional_data[:url]
  end

  def translated_category_name=(value)
    new_translation = { language => { "name" => value } }
    category.translated_name = (new_translation)
    category.update_columns(additional_data: category.additional_data)
  end

  def translated_folder_name=(value)
    new_translation = { language => { "name" => value } }
    folder.translated_name = (new_translation)
    folder.update_columns(additional_data: folder.additional_data)
  end

  def main_portal_url
    Rails.application.routes.url_helpers.support_solutions_article_url(id: id, host: account.host, protocol: 'https')
  end

  def remind!
    self.reminded = true
    self.additional_data.delete(:review_date)
    if Account.current.mee_article_lifecycle?
      self.status = expiry_config_status
      additional_data[:expired] = true
    else
      self.status = STATUS_KEYS_BY_TOKEN[:draft]
    end
    self.save!
    Itil::Notifier.send_with_sidekiq(:article_review_date_reminder_mail, self)
  end

  def create_version
    version = new_version.call
    update_version_id(version)
  end

  def update_version_id(version)
    return unless version
    update_columns(version_id: version.id)
    reload # to update the current version with new
    send_to_esv2(true)
  end

  def new_version
    @_new_version ||= Solution::ArticleVersionCreate.new(article: self)
  end

  def update_version_status
    return if new_version.success? || !article_status_changed?
    current_version.update(status: status, updated_by: last_modified_user)
    update_version_id(current_version)
  end

  def article_status_changed?
    current_version && previous_changes.key?('status')
  end

  def is_managed_by?(current_user)
    can_manage_folder = folder.root.is_managed_by?(current_user)
    if can_manage_folder && current_user.agent&.assigned_solutions_permission
      return self.user_id == current_user.id
    else
      return can_manage_folder
    end
  end

  %w(approved rejected requested).each do |item|
    define_method("approval_#{item}?") do
      self.approval_status.eql?(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[item.to_sym])
    end
  end
  alias_method :approval_requested, :approval_requested?

  def parent?
    parent_id.nil?
  end

  def self.delete_articles_of_languages(languages)
    where(language: languages).find_each(batch_size: 300) { |article| article.destroy }
  end

  def workspace
    Workspace.current_workspace(read_attribute(:workspace_id))
  end

  def increment_count(column_name = nil, payload = nil)
    SidekiqWorker.enqueue(Solution::Article::IncrementCountWorker, article_id: id, column_name: column_name, payload: payload.as_json)
  end

  def global_workspace?
    workspace_id.eql?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
  end

  def attachment_names
    attachments_from_version.map(&:content_file_name)
  end

  def attachments_from_version
    current_version ? current_version.attachments : attachments
  end

  def cloud_attachments_from_version
    current_version ? current_version.cloud_attachments : cloud_files
  end

  # Override to prevent updating all lower item's positions and disable automatic reorder;
  # manual positioning is managed via a separate reorder utility.
  def decrement_positions_on_lower_items
    # do nothing
  end

  def send_reminder_email
    Itil::Notifier.send_with_sidekiq(:article_review_date_reminder_mail, self)
  end

  def schedule_next_reminder(current_stage)
    case current_stage.to_s
    when "seven_days_before"
      schedule_reminder_at(:three_days_before, review_date - 3.days)
    when "three_days_before"
      schedule_reminder_at(:on_date, review_date)
    when "on_date"
      # no next stage
    end
  end

  def portal_ids
    ::WorkspaceStrategies::Helpers::Solution.fetch(:portal_ids, folder)
  end

  def expired?
    !!additional_data[:expired]
  end

  private

  # +configs+ row +solution_article+ (+Solution::ConfigsController+): +config[:status]+ is a +STATUS_KEYS_BY_TOKEN+ value.
  def expiry_config_status
    cfg = account.configs.find_by(config_type: ::Config::TYPES[:solution_article])&.config
    return STATUS_KEYS_BY_TOKEN[:draft] if cfg.blank?
    cfg[:status]
  end

  # Detects changes to status or folder_id that affect article visibility/ACL (which users can see this article).
  # Used to determine when to invalidate caches or publish central events.
  def article_acl_relevant_change?
    saved_change_to_status? || saved_change_to_folder_id?
  end

  def delete_child_articles
    children.destroy_all
  end

  def update_folder_id_for_children
    children.each { |child| child.update(folder_id: folder_id) }
  end

  def set_status_draft
    return unless folder_id_changed?
    return if published?
    self.status = Solution::Article::STATUS_KEYS_BY_TOKEN[:draft]
  end

  def status_changed_to_publish?
    (changes[:status] || [])[1].eql?(STATUS_KEYS_BY_TOKEN[:published])
  end

  def update_description
    return unless description_changed? && !description.empty?
    if self.external?
      self.description = self.desc_un_html = nil
    else
      doc = Nokogiri::HTML.parse(self.description)
      node = doc.search('script')
      node.remove
      self.description = doc.css('body').inner_html
      self.desc_un_html = Helpdesk::HtmlSanitizer.plain(description)
    end
  end

  def create_activity
    self.activities.create(
      description: 'activities.solutions.new_solution.long',
      short_descr: 'activities.solutions.new_solution.short',
      account: account,
      user: user,
      activity_data: {}
    )
  end

  def set_default_values
    self.art_type ||= TYPE_KEYS_BY_TOKEN[:permanent]
    self.status ||= STATUS_KEYS_BY_TOKEN[:draft]
  end

  def modified?
    @modified ||= title_changed? || description_changed? || status_changed? || position_changed? ||
      folder_id_changed? || art_type_changed? || additional_data_changed? || deleted_changed?
  end

  def set_last_modified_at
    self.modified_at = Time.zone.now
  end

  def set_last_modified_user
    return if reminded
    return Rails.logger.warn("set_last_modified_user: User.current is nil or unavailable, unable to set modified_by") unless User.current
    self.modified_by = User.current.id
    set_last_modified_at
  end

  def collect_model_changes
    begin
      collect_misc_changes
      collect_attachment_changes if Account.current.mee_multi_modal_support?
      super()
    rescue => e
      NewRelic::Agent.notice_error(e)
      @central_changes = nil
    end
  end

  def collect_misc_changes
    @central_changes ||= {}
    @central_changes[:misc_changes] ||= {}
    @central_changes[:misc_changes][:knowledge_cue_id] = knowledge_cue_id if knowledge_cue_id.present?
  end

  def collect_attachment_changes
    @central_changes ||= {}
    @central_changes[:attachments] = attachments.filter_map do |attachment|
      next if attachment.saved_changes.blank?
      attachment.saved_changes.symbolize_keys.merge(
        id: attachment.id,
        content_file_name: attachment.content_file_name
      )
    end
  end

  def has_review_date?
    self.review_date.present? && published?
  end

  def should_remove_reminder?
    return published? && self.review_date.present? if self.destroyed?
    changes = self.previous_changes
    status_drafted = changes.dig(:status,1) == STATUS_KEYS_BY_TOKEN[:draft]
    date_modified = changes.key?(:additional_data) && changes.dig(:additional_data,1,:review_date).nil?
    (status_drafted && self.review_date.present?) || (date_modified && (published? || status_drafted))
  end

  def should_reset_reminder?
    changes = self.previous_changes
    status_published = changes.dig(:status,1) == STATUS_KEYS_BY_TOKEN[:published]
    date_modified = changes.dig(:additional_data,1,:review_date).present?
    (status_published && self.review_date.present? ) || (date_modified && published?)
  end

  REMINDER_STAGES = %w[seven_days_before three_days_before on_date].freeze

  def remove_reminder
    # Legacy single job (scheduled at review_date only)
    SidekiqWorker.enqueue(Scheduler::KairosScheduler, method: "deque_job", id: id, partition: KairosWrapper::LOW_RPM, webhook_params: { to_invoke: "article_review_date_reminder" })
    return unless Account.current.mee_article_lifecycle?
    REMINDER_STAGES.each do |stage|
      args = { method: "deque_job", id: reminder_job_id_for(stage), partition: KairosWrapper::LOW_RPM, webhook_params: { to_invoke: "article_review_date_reminder" } }
      SidekiqWorker.enqueue(Scheduler::KairosScheduler, **args)
    end
  end

  def set_reminder
    if Account.current.mee_article_lifecycle?
      schedule_first_staged_reminder
    else
      args = {method: "enque_job", id: id, scheduled_time: review_date.iso8601, partition: KairosWrapper::LOW_RPM, webhook_params: {account_id: account.id, to_invoke: "article_review_date_reminder"} }
      SidekiqWorker.enqueue(Scheduler::KairosScheduler, **args)
    end
  end
  alias_method :set_reminder_on_create, :set_reminder

  # First Kairos job only: pick the earliest stage that is still in the future (calendar days until +review_date+).
  def schedule_first_staged_reminder
    return if review_date.blank?

    days_until = (review_date.to_date - Time.zone.today).to_i

    if days_until > 7
      schedule_reminder_at(:seven_days_before, review_date - 7.days)
    elsif days_until > 3
      schedule_reminder_at(:three_days_before, review_date - 3.days)
    else
      schedule_reminder_at(:on_date, review_date)
    end
  end

  def reminder_job_id_for(stage)
    "#{id}_#{stage}"
  end

  def schedule_reminder_at(stage, scheduled_time)
    return if scheduled_time.past?
    args = {
      method: "enque_job",
      id: reminder_job_id_for(stage),
      scheduled_time: scheduled_time.iso8601,
      partition: KairosWrapper::LOW_RPM,
      webhook_params: {
        account_id: account.id,
        to_invoke: "article_review_date_reminder",
        article_id: id,
        reminder_stage: stage.to_s
      }
    }
    Rails.logger.info "schedule_reminder_at params : #{args}"
    SidekiqWorker.enqueue(Scheduler::KairosScheduler, **args)
  end

  def update_approvals_statuses(approvals)
    return unless approvals.present? && self.previous_changes.include?(:approval_status)
    approval_type = approvals[0].approval_type
    if (self.approval_approved? || self.approval_rejected?)
      update_approvals_in_requested_state approvals
    elsif self.approval_requested?
      update_approvals_in_peer_responded_state approvals
    end
  end

  def update_approvals_in_peer_responded_state approvals
    approvals.each do |approval|
      approval.update_attribute(:approval_status, Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]) if approval.approval_peer_responded?
    end
  end

  def update_approvals_in_requested_state approvals
    approvals.each do |approval|
      approval.update_attribute(:approval_status, Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded]) if approval.approval_requested?
    end
  end

  # we should not update the author if he does not have access to the folder.
  def check_user_privilege
    return unless user_id_changed?
    user = (is_from_import?  || self.user_id != User.current.id) ? (Account.current.agents_from_cache.detect { |x| x.user_id == self.user_id })&.user : User.current
    return if user && ((is_from_import? && user.agent?) || folder.is_managed_by?(user))
    errors.add(:base, "The specified user cannot own this article.")
    throw(:abort)
  end

  def prevent_child_update
    errors.add(:base, I18n.t("solution.error_msg.article.invalid_child_update"))
    throw(:abort)
  end

  def check_if_valid_child
    if language.present? && (Account.current.kbase_multilingual_enabled? ? [nil, *Account.current.supported_languages] : [nil]).exclude?(language)
      errors.add(:base, I18n.t("solution.error_msg.article.invalid_language"))
      throw(:abort)
    end
    return if (language.present? && parent_id.present?) || (language.nil? && parent_id.nil?)
    errors.add(:base, I18n.t("solution.error_msg.article.missing_parent_id_or_language"))
    throw(:abort)
  end

  def check_parent_id
    article = Solution::Article.untranslated_articles(language).detect { | article | article.id == parent_id }
    unless article && article.parent?
      errors.add(:base, I18n.t("solution.error_msg.article.invalid_parent"))
      throw(:abort)
    end
  end

  def check_folder_settings
    return if deleted_changed?
    return unless !external? && Account.current.features_included?(:solution_approvals) && folder.approval_settings
    return if approved_or_published?
    return unless edited_after_publish?
    self.status = Solution::Constants::STATUS_KEYS_BY_TOKEN[:draft]
    self.approval_status = nil
  end

  def approved_or_published?
    status_changed? && (published? || approved?) && approval_approved?
  end

  def edited_after_publish?
    !changes.empty? && (published? || approval_approved?)
  end

  def check_if_external
    errors.add(:base, "Cannot set status of external article as draft") if external? and !published?
  end

  def check_if_approval_requested
    errors.add(:base, "Cannot edit article in approval requested state.") if approval_requested?
  end

  def is_from_import?
    Thread.current["zenimport_#{account_id}"]
  end

  def set_workspace
    # Rails built-in `will_save_change_to_name?` method that tracks if folder is changed and not saved in DB.
    current_folder = will_save_change_to_folder_id? ? Account.current.folders.find_by(id: folder_id) : folder
    self.workspace_id = current_folder&.workspace_id
  end

  # ==========================================
  # Soft Delete Methods
  # ==========================================

  # deleted_at accessor - uses existing modified_at column
  def deleted_at
    deleted? ? modified_at : nil
  end

  # deleted_by accessor - uses existing modified_by column
  def deleted_by
    deleted? ? modified_by : nil
  end

  private

  # Cascade soft delete to child articles (translations).
  # Articles have only one level (parent -> child); check_parent_id enforces parent must be root.
  # DB updates (deleted + metadata) run in foreground via update_all; push_to_central via UpdateAllBatchPerform (background).
  def cascade_soft_delete(deleted_by_user)
    deleted_by_id = resolve_deleted_by_id(deleted_by_user)
    metadata = { modified_by: deleted_by_id, modified_at: Time.zone.now }
    child_ids = children.ids
    return if child_ids.blank?
    Solution::SoftDeletable.update_deleted_in_batches(children, true, metadata: metadata)
    enqueue_update_all_batch_perform_in_slices(MODEL_NAME, child_ids, 'push_to_central_v2', nil, scope: :only_deleted, expected_deleted: true)
  end

  # Cascade permanent delete to soft-deleted child articles (translations).
  # Done synchronously in the same transaction as parent destroy! so children are removed before parent,
  # avoiding orphaned records or partial deletion if background jobs fail.
  def cascade_permanent_delete
    children.only_deleted.find_each(&:permanent_delete!)
  end

  # Cascade restore: restore parent folder, category, and parent article if they are deleted
  # For translation articles (children), also restores the parent article
  # For parent articles, also restores all translated child articles (translations)
  # Order matters: restore folder/category first, then parent article, then child articles
  #
  # CRITICAL: When restoring an article (parent or translation), we must use
  # folder.restore!(cascade: false) - NEVER folder.restore! - so we do not cascade-restore
  # all articles in the folder (e.g. translation 30 when we only want to restore parent 29).
  def cascade_restore
    folder_record = Account.current.folders.with_deleted.find_by(id: folder_id)
    restore_category_for_folder(folder_record)
    restore_folder_if_deleted(folder_record)
    restore_parent_article_chain_if_present
    restore_child_articles_if_parent
  end

  def restore_category_for_folder(folder_record)
    return unless folder_record
    category_record = folder_record.category
    category_record.restore!(cascade: false) if category_record&.deleted?
  end

  def restore_folder_if_deleted(folder_record)
    return unless folder_record&.deleted?
    folder_record.send(:restore_parent_folder_chain) if folder_record.respond_to?(:restore_parent_folder_chain, true)
    folder_record.restore!(cascade: false)
  end

  def restore_parent_article_chain_if_present
    return if parent_id.blank?
    parent_article = Account.current.solution_articles.with_deleted.find_by(id: parent_id)
    return unless parent_article&.deleted?
    parent_article.restore!(cascade: false)
  end

  def restore_child_articles_if_parent
    return if parent_id.present?
    child_ids = Account.current.solution_articles.only_deleted.where(parent_id: id).ids
    return if child_ids.blank?
    article_relation = Account.current.solution_articles.only_deleted.where(account_id: account_id, id: child_ids)
    article_metadata = { modified_by: User.current&.id, modified_at: Time.zone.now, updated_at: Time.zone.now }
    Solution::SoftDeletable.update_deleted_in_batches(article_relation, false, metadata: article_metadata)
    enqueue_update_all_batch_perform_in_slices(MODEL_NAME, child_ids, 'push_to_central_v2', nil, expected_deleted: false)
  end
end
