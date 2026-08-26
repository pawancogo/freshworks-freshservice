class Helpdesk::TagUse < ApplicationRecord
  self.table_name =  "helpdesk_tag_uses"
  self.primary_key = :id

  belongs_to_account
  belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id
  belongs_to :tags, class_name: 'Helpdesk::Tag', foreign_key: 'tag_id', inverse_of: :tag_uses

  belongs_to :taggable, polymorphic: true
  before_create :set_account_id
  before_save :update_counter_cache
  before_destroy :decrement_counter_cache
  before_create :set_workspace_id

  validates_uniqueness_of :tag_id, scope: [:account_id, :taggable_id, :taggable_type]

  handle_record_not_unique({ index: 'index_helpdesk_tag_uses_on_accid_wsid_tagid_taggable', message: { tag_id: :taken } })

  scope :tags_to_remove, lambda { |taggable_id,tag_id,taggable_type|
    where(taggable_id: taggable_id, tag_id: tag_id, taggable_type: taggable_type)
  }

  after_commit :send_tag_update_if_workspace_changed, on: [:update]
  after_commit :send_tag_update_on_first_workspace_use, on: :create
  after_commit :update_taggables, on: [:update, :destroy]
  after_commit :clear_tags_cache, on:[:create, :update]

  include ::UtilityConcerns::CentralService
  # Deprecated callback for old reports. Commented out due to errors during workspace update.
  # Needs cleanup in future.
  # include FsRabbitMq::Publisher
  include Workspace::ModelMethods
  include ::ArchivalConcerns::PolymorphicAgreement

  central_publishable central_target: :tag_use, blueprint: Helpdesk::TagUseBlueprint

  def self.tickets_count(tag_ids=[])
    Sharding.run_on_replica do
      tag_uses.joins("inner join helpdesk_tickets ht on ht.account_id = helpdesk_tag_uses.account_id and ht.id = taggable_id and ht.spam = 0 and ht.deleted = 0").
              select(:tag_id, "count(*) as ticket_count").group(:tag_id).where("tag_id in (?) and taggable_type = 'Helpdesk::Ticket'", tag_ids)
    end
  end

  def self.contacts_count(tag_ids=[])
    Sharding.run_on_replica do
      Account.current.tag_uses.joins("inner join users u on u.account_id = helpdesk_tag_uses.account_id and u.id = taggable_id and u.deleted = 0").
              select(:tag_id, "count(*) as contact_count").group(:tag_id).where("tag_id in (?) and taggable_type = 'User'", tag_ids)
    end
  end

  def self.articles_count(tag_ids=[])
    Sharding.run_on_replica do
      tag_uses.select(:tag_id, "count(*) as article_count").group(:tag_id).where("tag_id in (?) and taggable_type = 'Solution::Article'", tag_ids)
    end
  end

  def collect_properties_v2(options = {})
    params = super(options)
    update_central_properties_polymorphic_key(params) if destroyed? && taggable_type == Archival::ArchivalConstants::ARCHIVAL_MAPPING_CLASS
    params
  end

  private
  	def set_account_id
    	self.account_id = tags.account_id
    end

    def self.tag_uses
      WorkspaceStrategies::Scoper::Base.new(mod: :tag_uses, workspace: Workspace.current).call
    end

    def update_taggables
      return if taggable_type.eql?("User".freeze)
      taggable.generate_event_id
      taggable.send_to_esv2(true)
      taggable.send(:push_to_central_v2)
    end

    def send_tag_update_on_first_workspace_use
      return if tag_already_used_in_workspace?
      tags.send(:push_to_central_v2)
    end

    def send_tag_update_if_workspace_changed
      return unless previous_changes.include?('workspace_id')
      tags.send(:push_to_central_v2)
    end

    def tag_already_used_in_workspace?
      Helpdesk::TagUse.where(account_id: account_id, tag_id: tag_id, workspace_id: workspace_id)
                      .where.not(id: id)
                      .exists?
    end

    def set_workspace_id
      if taggable_type.eql?('User')
        self.workspace_id = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      else
        self.workspace_id = taggable.workspace_id
      end
    end

    def update_counter_cache
      return if RequestStore.store[:bulk_tag_update]
      if !new_record? && tag_id_changed?
        Helpdesk::Tag.decrement_counter_cache(:tag_uses_count, tag_id_was)
        Helpdesk::Tag.increment_counter_cache(:tag_uses_count, tag_id)
      elsif new_record?
        Helpdesk::Tag.increment_counter_cache(:tag_uses_count, tag_id)
      end
    end

    def decrement_counter_cache
      return if RequestStore.store[:bulk_tag_update]
      Helpdesk::Tag.decrement_counter_cache(:tag_uses_count, tag_id)
    end

  def clear_tags_cache
    return if RequestStore.store[:bulk_tag_update]
    workspace.clear_tags_from_cache
  end
end
