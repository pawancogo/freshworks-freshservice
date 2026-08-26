class Itil::Announcement < ApplicationRecord

  self.primary_key = :id
  self.table_name = 'topics'

  include FormatDates
  include ::SupportPortalCacheUpdation
  include Workspace::NonArchivedScope
  include Portal::WorkspaceScope

  VISIBILITY = [
    [ :everyone,  1 ], # "All Requesters + Agents"
    [ :agents_only, 2 ], # "All Agents"
    [ :grouped_visibility, 3 ], # "Agent Groups, Requester Groups or Departments"
    [ :requesters_only, 4 ],
    [ :none, 5 ]
  ]
  enum grouped_visibility_options: { all_requesters: 1, all_agents: 2 }
  FILTERS = %w(active scheduled archived all unread)
  VISIBILITY_BY_KEY = Hash[VISIBILITY.map { |i| [i[1], i[0]] }]
  VISIBILITY_BY_SYMBOL = Hash[VISIBILITY]

  belongs_to_account
  belongs_to :user
  belongs_to :last_post, class_name: "Post", foreign_key: 'last_post_id'
  belongs_to :replied_by_user, foreign_key: "replied_by", class_name: "User"
  belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id
  has_one :recent_post, -> { where(published: true).order("#{Post.table_name}.id DESC") },
    class_name: 'Post', foreign_key: 'topic_id', inverse_of: :topic
  has_one :first_post, -> { where(published: true).order("#{Post.table_name}.id ASC") },
    class_name: 'Post', foreign_key: 'topic_id', inverse_of: :topic

  has_many :monitorships, as: :monitorable, class_name: "Monitorship", dependent: :destroy
  has_many :monitors, -> { where(["#{Monitorship.table_name}.active = ?", true]) }, 
    through: :monitorships, source: :user

  has_many :activities, class_name: 'Helpdesk::Activity', as: 'notable'

  has_many :posts, -> { order("#{Post.table_name}.created_at") }, :dependent => :delete_all, 
    :foreign_key => 'topic_id', inverse_of: :topic

  has_many :accessibles, class_name: "Itil::ItemAccessMapping", foreign_key: "item_id", dependent: :delete_all

  has_many :requester_groups, class_name: "Itil::RequesterGroup", through: :accessibles

  has_many :visible_workspaces, class_name: 'Workspace', through: :accessibles

  has_many :departments, class_name: "Itil::Department", through: :accessibles

  has_many :groups, class_name: "Group", through: :accessibles
  alias_method :agent_groups, :groups

  scope :public_announcements, -> { where(visibility: VISIBILITY_BY_SYMBOL[:everyone]) }

  scope :visible_to, ->(user = nil) {
    user ? merge(visible_in_portal.visible_announcements(user)) : merge(visible_in_portal.public_announcements)
  }
  # using mysql NOW() to avoid writing lambda scopes
  # NOW() uses system timezone by default - on dev, it would be chennai
  # MYSQL - SET GLOBAL time_zone = '+00:00'; Then restart the server.

  scope :active_announcements, -> { 
    where("planned_start_date <= NOW() AND (planned_end_date > NOW() OR planned_end_date IS NULL)")
    .order("planned_start_date DESC") 
  }

  scope :scheduled_announcements, -> { 
    where("planned_start_date > NOW()").order("planned_start_date ASC")
  }

  scope :unread_active_announcements, lambda{ |read_ids| 
        if read_ids.empty?
          where("planned_start_date <= NOW() AND (planned_end_date > NOW() 
          OR planned_end_date IS NULL)")
          .order("planned_end_date") 
        else
          where("planned_start_date <= NOW() AND (planned_end_date > NOW() 
          OR planned_end_date IS NULL) AND id not in (?)",read_ids)
          .order("planned_end_date") 
        end
  }

  scope :archived_announcements, -> { 
    where("planned_end_date <= NOW()").order("planned_start_date DESC")
  }

  scope :visible_announcements, lambda { |user|
    user.agent? ? merge(agent_visible_announcements(user)) : merge(requester_visible_announcements(user))
  }

  scope :agent_visible_announcements, -> (user) { merge(Itil::Announcement::AgentVisibilityQuery.new(user: user).call) }
  scope :requester_visible_announcements, -> (user) { merge(Itil::Announcement::RequesterVisibilityQuery.new(user: user).call) }

  scope :visible_in_portal, -> { where(visible_in_portal: true) }
  # 0: active, 1: scheduled
  scope :dashboard_announcements, -> { 
    select("*, CASE WHEN planned_start_date > NOW() THEN 1 ELSE 0 END as active")
    .where("planned_end_date > NOW() OR planned_end_date is NULL")
    .order("active, replied_at DESC")
  }

  scope :newest, -> { order('replied_at DESC') }

  # scope :by_user, lambda { |user| 
  #   where(user_id: user.id) 
  # }

  scope :published, -> { where(published: true) }

  scope :esm_applicable, lambda { |workspace_id = nil|
                         if workspace_id.present? && workspace_id.to_i > 0
                           where(workspace_id: workspace_id.to_i)
                         else
                           where(workspace: WorkspaceStrategies::Helpers::Announcement.fetch('allowed_workspaces'))
                         end
                       }

  attr_writer :planned_start_date_date, :planned_start_date_time, :planned_end_date_date, :planned_end_date_time, :skip_format_date_time
  attr_accessor :resend_email, :body_html, :highlight_title
  before_validation :form_dates, :clear_end_date, unless: -> { @skip_format_date_time } # if it is public api, @skip_format_date_time is true

  validate :date_validation
  validates_presence_of :user, :title

  before_save :set_workspace_id, if: -> { workspace_id.nil? }
  before_create :set_default

  before_save :set_default_start_date
  before_save :handle_grouped_visibility_change

  before_destroy :create_activity_for_destroy

  # verify if after_commit hack is needed
  after_commit :before_enqueue, :create_activity, on: :create
  after_commit :remove_job, on: :destroy
  after_commit :enqueue_job, on: [:create, :update]
  # after_commit :clear_unread_announcements_cache

  xss_sanitize only: [:title],  plain_sanitizer: [:title]

  def handle_grouped_visibility_change
    return unless visibility_changed_from_grouped_visibility?
    self.grouped_visibility_options = nil
    accessibles.delete_all
  end

  def agent_group_accessibles=(ids)
    update_accessibles(ids || [], :agent_group)
  end

  def group_accessibles=(ids)
    update_accessibles(ids || [], :requester_group)
  end

  def department_accessibles=(ids)
    update_accessibles(ids || [], :itil_department)
  end

  def workspace_accessibles=(ids)
    update_accessibles(ids || [], :workspace)
  end

  def update_accessibles(accessible_ids, type)
    accessible_type = Itil::ItemAccessMapping::ACCESSIBLE_VALUE_BY_SYMBOL[type]
    to_insert = accessible_ids
    if persisted?
      existing = accessibles.where(accessible_type: accessible_type).pluck(:accessible_id)
      to_delete = existing - accessible_ids
      accessibles.where('accessible_type = ? and accessible_id in (?)', accessible_type, to_delete).delete_all if to_delete.present?
      to_insert = accessible_ids - existing
    end
    to_insert.each do |accessible_id|
      accessible_scoper = accessibles.build
      accessible_scoper.accessible_id = accessible_id
      accessible_scoper.accessible_type = accessible_type
    end
  end

  def additional_config=(new_config = {})
    self[:additional_config] = additional_config.deep_merge(new_config).to_json
  end

  def additional_config
    JSON.parse(self[:additional_config] || '{}').with_indifferent_access
  end

  def slack_configs
    additional_config[:slack] || {}
  end

  def email_all_audience?
    additional_config[:email_all_audience].nil? || additional_config[:email_all_audience]
  end

  def slack_enabled?
    additional_config.dig(:slack, :enabled)
  end

  def archived?
  	return false if planned_end_date.nil?
  	planned_end_date <= Time.zone.now
  end

  def active?
  	planned_start_date <= Time.zone.now && (planned_end_date.nil? || planned_end_date > Time.zone.now )
  end

  def was_active?
    planned_start_date_was <= Time.zone.now && (planned_end_date_was.nil? || planned_end_date_was > Time.zone.now )
  end

  def scheduled?
  	planned_start_date > Time.zone.now
  end

  def group_visible?
    visibility == VISIBILITY_BY_SYMBOL[:grouped_visibility]
  end

  def public?
    visibility == VISIBILITY_BY_SYMBOL[:everyone]
  end

  def visible_to
    VISIBILITY_BY_KEY[visibility]
  end

  def enqueue_job
    if enqueue_now?
      args = get_args('send_announcement_email')
      SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
    end
    if in_next_clock_run?
      args = get_args('post_to_yammer')
      SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
      args = get_args('clear_portal_cache')
      SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
    end
  end

  def remove_job
    scheduled_set = Sidekiq::ScheduledSet.new
    # rubocop:disable  Style/BlockDelimiters
    is_deleted = scheduled_set.select { |x|
      x.args[0]["announcement_id"]  == self.id  && x.item["account_id"] == self.account_id && 
      (x.klass.eql?("Itil::Announcements::SendAnnouncementEmail".freeze) || x.klass.eql?("Itil::Announcements::PostToYammer".freeze))
      }.map(&:delete)
    # rubocop:enable  Style/BlockDelimiters
    return if is_deleted[0]
    args = get_args('post_to_yammer', 'deque_job')
    SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
    args = get_args('send_announcement_email', 'deque_job')
    SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
  end

    def new?
      posts_count < 2
    end

    def reply_count
      [posts_count - 1, 0].max
    end

    def last_page
      [(posts_count.to_f / Post.per_page).ceil.to_i, 1].max
    end

    def update_cached_post_fields(post)
      # these fields are not accessible to mass assignment
      # remaining_post = post.frozen? ? recent_post : post
      # ASK WHY WE ARE CHECKING THIS
      if self.recent_post
        self.update_columns(replied_at: recent_post.created_at, replied_by: recent_post.user_id, 
          last_post_id: recent_post.id, posts_count: posts.published.count)
      # else
        # self.destroy
      end
    end

  # Added for portal customisation
  def to_liquid
    @announcement_drop ||= Itil::AnnouncementDrop.new self
  end

  def self.filter(_per_page = self.per_page, _page = 1)
    paginate per_page: _per_page, page: _page
  end

  def to_s
    title
  end

  def monitoring?(user)
    monitorships.where(user_id: user.id, active: true).exists?
  end

  def posted_by
    user.display_name
  end

  def user_avatar
    user.avatar_url_with_expiry(:thumb)
  end

  def as_blueprint(view: :support_show)
    Itil::AnnouncementBlueprint.render_as_json(self, view: view )
  end

  def self.as_blueprint(view: :support_index)
    Itil::AnnouncementBlueprint.render_as_json(where(nil), view: view )
  end

  def audience
    Itil::Announcement::Audience.new(announcement: self).call
  end

  def everyone
    Itil::Announcement::Audience.new(announcement: self).everyone
  end

  def agents_in_audience
    audience.technicians
  end

  def requesters_in_audience
    audience.contacts
  end

  private

  def set_workspace_id
    self.workspace_id = WorkspaceStrategies::Helpers::Announcement.fetch('default_workspace_id')
  end

  def visibility_changed_from_grouped_visibility?
    visibility_changed? && visibility_was == VISIBILITY_BY_SYMBOL[:grouped_visibility]
  end

  def set_default
    self.replied_at = Time.now.utc
    self.posts_count = 1
    self.published = 1
  end

  def clear_end_date
    self.planned_end_date = nil if @planned_end_date_date.blank? && @planned_end_date_time.blank? && self.planned_end_date.present?
  end

  def enqueue_now?
    (slack_enabled? || send_email) && (in_next_clock_run? || send_email_servicebot_announcements)
  end

  def send_email_servicebot_announcements
    # update operation or create operation when start time is less than current time
    !id_previously_changed? || planned_start_date <= Time.zone.now
  end

  def in_next_clock_run?
    @in_next_clock_run ||= begin
      utc_start = planned_start_date.utc
      utc_now = Time.now.utc
      utc_start <= next_run_time(utc_now) && utc_start > utc_now
    end
  end

  def before_enqueue
    # hack for sending emails when announcement is created with start_date less than current_time
    # posting to yammer will automatically be taken care of in the Post callback
    # clearing portal cache will also be taken care of through support portal observer
    self.resend_email = true if planned_start_date <= Time.zone.now
  end

  def next_run_time(utc_now)
    utc_now + 1.week
  end

  def create_activity
    generate_activity('new_topic')
  end

  def create_activity_for_destroy
    generate_activity('delete_topic', User.current)
  end

  def generate_activity(type, user = self.user)
    self.activities.create(
      description: "itil.activities.announcement.#{type}.long",
      short_descr: "itil.activities.announcement.#{type}.short",
      account: self.account,
      user: user,
      activity_data: { 
        path: Rails.application.routes.url_helpers.itil_announcement_path(self),
        url_params: { 
          id: self.id,
          path_generator: 'itil_announcement_path'
        },
        title: h(self.to_s)
      }
      )
  end

  def get_args(job_name, required_action = 'enque_job')
    args = {method: required_action.freeze , id: id  , partition: KairosWrapper::LOW_RPM, webhook_params: {account_id: account.id , to_invoke: job_name}}
    args[:scheduled_time] = planned_start_date.iso8601 if required_action.eql?('enque_job')
    args
  end

  # def clear_unread_announcements_cache
  #   self.account.clear_unread_announcements_cache
  # end

end
