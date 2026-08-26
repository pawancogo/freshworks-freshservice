# encoding: utf-8
class Helpdesk::Tag < ApplicationRecord
  
  self.primary_key = :id
  
  include Search::ElasticSearchIndex

  
  after_commit :clear_cache

  self.table_name =  "helpdesk_tags"
  
  xss_sanitize only: [:name], plain_sanitizer: [:name]

  belongs_to_account

  has_many :tag_uses, class_name: 'Helpdesk::TagUse', dependent: :destroy

  has_many :tickets, class_name: 'Helpdesk::Ticket', source: :taggable, source_type: "Helpdesk::Ticket", 
    through: :tag_uses

  has_many :users, class_name: 'User', source: :taggable, source_type: "User", through: :tag_uses

  has_many :contacts, -> { where(helpdesk_agent: false, deleted: false) }, class_name: 'User',
    source: :taggable, source_type: "User", through: :tag_uses

  has_many :solution_articles, class_name: 'Solution::Article', source: :taggable, source_type: "Solution::Article",
    through: :tag_uses

  scope :with_taggable_type, lambda { |taggable_type|
    where(["helpdesk_tag_uses.taggable_type = ?", taggable_type]).includes(:tag_uses)
  }
  
  scope :most_used, lambda { |num|
    limit(num).order('tag_uses_count DESC')
  }

  scope :sort_tags, lambda  { |sort_type| 
    order(SORT_SQL_BY_KEY[(sort_type).to_sym] || SORT_SQL_BY_KEY[:activity_desc]) 
  }

  scope :tag_search, lambda { |keyword| 
    where(["name like ?","#{keyword}%"]) if keyword.present? 
  }

  scope :by_type, lambda { |type|
    where("helpdesk_tag_uses.taggable_type = ?", type)
  }

  after_commit :update_taggable_es, on: [:update, :destroy]

  include Itil::SaveModelChanges
  include ::UtilityConcerns::CentralService
  include FsRabbitMq::Publisher
  include ::SearchConcerns::EsIndex
  include ::InstanceManagementConcerns::SandboxConcern
  central_publishable central_target: :tag, blueprint: Helpdesk::TagBlueprint

  SORT_FIELDS = [
    [ :activity_desc, 'Most Used',    "tag_uses_count DESC"  ],
    [ :activity_asc,  'Least Used',   "tag_uses_count ASC"  ],
    [ :name_asc,      'Name (a..z)',  "name ASC"  ],
    [ :name_desc,     'Name (z..a)',  "name DESC"  ]
  ]

  SORT_FIELD_OPTIONS = SORT_FIELDS.map { |i| [i[1], i[0]] }
  SORT_SQL_BY_KEY = Hash[*SORT_FIELDS.map { |i| [i[0], i[2]] }.flatten]

  validates_presence_of :name
  validates_length_of :name, :in => (1..50)
  handle_sandbox_operation
  
  def nickname
    name
  end

  def uses_count
    self.tag_uses_count.blank? ? 0: self.tag_uses_count
  end

  def tag_size(biggest = 1)
    min = -20
    max = 50

    font_size = 100
    font_size += (self.uses_count / biggest * (max-min) ) + min if biggest > 1 and self.uses_count > 0
    
    font_size
  end

  def to_param
    id ? "#{id}-#{name.downcase.gsub(/[^a-z0-9]+/i, '-')}" : nil
  end

  def to_s
    return name
  end
  
  def to_liquid
    @helpdesk_tag_drop ||= (Helpdesk::TagDrop.new self)
  end

  def ticket_count
    tickets.visible.size
  end

  def to_esv2_json
    as_json(root: false,
            # tailored_json: true,
            only: [:name, :tag_uses_count, :account_id ],
            methods: [:workspace_ids]
           ).to_json
  end

  def trigger_sb_post_create_callbacks
    update_es_index
    trigger_sb_changes
  end

  def trigger_sb_post_update_callbacks
    update_taggable_es
    trigger_sb_changes
  end

  def trigger_sb_changes
    clear_cache
  end

  def trigger_sb_central_changes
    collect_model_changes_v2
    push_to_central_v2
  end

  def update_taggable_es
    return if previous_changes.include?(:tag_uses_count) || !(previous_changes.any? || destroyed?)
    args = {tag_id: self.id}
    args[:destroyed] = true if self.destroyed?
    SidekiqWorker.enqueue(TaggableEsUpdate, args) if tag_uses_count.present? && tag_uses_count > 0
  end

  def workspace_ids
    Sharding.run_on_replica { ActiveRecord::Base.execute("select distinct workspace_id from helpdesk_tag_uses where tag_id = ? and account_id = ?", id, Account.current.id).collect { |item| item[0] }.compact }
  end

  def self.decrement_counter_cache(column, tag_id)
    tag = Account.current.tags.find_by(id: tag_id)
    return unless tag
    Account.current.skip_tag_callbacks? ? tag.update_columns(column => tag.send(column).to_i - 1) : tag.decrement!(column)
  end

  def self.increment_counter_cache(column, tag_id)
    tag = Account.current.tags.find_by(id: tag_id)
    return unless tag
    Account.current.skip_tag_callbacks? ? tag.update_columns(column => tag.send(column).to_i + 1) : tag.increment!(column)
  end

  private
  def clear_cache
    key = MemcacheKeys.key(:account_tags, self.account_id)
    MemcacheKeys.delete_from_cache(key)
  end

end
