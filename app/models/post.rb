class Post < ApplicationRecord

  self.primary_key = :id
  validates_presence_of :user_id, :body_html, :topic

  belongs_to_account

  belongs_to :user
  belongs_to :topic, class_name: 'Itil::Announcement', inverse_of: :posts

  has_many :activities, class_name: 'Helpdesk::Activity', as: 'notable'

  has_many :yammer_feed, class_name: "Integrations::YammerFeed", as: 'local_integratable'

  scope :published, -> { where(published: true, trash: false) }

  scope :by_user, lambda { |user|
    where(["posts.user_id = ? and posts.user_id != topics.user_id", user.id ])
    .joins(:topic)
  }

  has_many_attachments
  has_many_cloud_files
  
  xss_sanitize only: [:body_html],  post_sanitizer: [:body_html]

  attr_accessor :request_params, :portal

  before_create :set_default
  before_save :set_body_content
  
  after_create :update_cached_fields, :monitor_topic

  before_destroy :create_activity_for_destroy
  after_destroy :update_cached_fields

  after_commit :post_to_yammer, on: :create

  def self.per_page() 
    25 
  end

  def self.filter(_per_page = self.per_page, _page = 1)
    paginate :per_page => _per_page, :page => _page
  end

  def to_liquid
    @post_drop ||= PostDrop.new self
  end

  def to_s
    topic.title
  end

  def original_post?
    topic.posts.first == self
  end

  def send_monitorship_emails
    self.topic.monitorships.active_monitors.includes(:portal, :user).find_each(batch_size: 200) do |monitorship|
      next if monitorship.user.email.blank? or (self.user_id == monitorship.user_id)
      PostMailer.monitor_email(monitorship.user.email, self, self.user, monitorship.portal, *monitorship.sender_and_host).deliver_custom
    end
  end

  def posted_by
    user.display_name
  end

  def user_avatar
    user.avatar_url_with_expiry(:thumb)
  end

  def post_to_yammer
    return unless account.installed_app_data(:yammer)
    if self.native && self.topic.public? && self.topic.active?
      if topic_body?
        SidekiqWorker.enqueue(Integrations::YammerFeedWorker, {account_id: account.id, 
          action: false,body: self.body, parent_body: self.user.name << " announced " << self.topic.title,
          parent_id: self.id, module: self.class.name.downcase.pluralize, tree: false })
      else
        SidekiqWorker.enqueue(Integrations::YammerFeedWorker, {account_id: account.id, action: false,
          body: self.user.name << " replied " << self.body,topic_id: self.topic.first_post.id,parent_id: self.id, 
          module: self.class.name.downcase.pluralize, tree: false })
      end
    end
  end

  private

    def topic_body?
      self.topic.first_post.id == self.id
    end

    def set_default
      self.published = 1
    end

    def set_body_content
      self.body = Helpdesk::HtmlSanitizer.plain(body_html) unless body_html.empty?
    end

    def create_activity_for_destroy
      generate_activity('delete_post')
    end

    def monitor_topic
      monitorship = topic.monitorships.find_by(user_id: user.id)
      topic.monitorships.create(user_id: user.id, active: true) unless monitorship
    end

    def update_cached_fields
      self.topic.update_cached_post_fields(self)
    end

    def generate_activity(type)
      self.activities.create(
        description: "itil.activities.announcement.#{type}.long",
        short_descr: "itil.activities.announcement.#{type}.short",
        account: self.account,
        user: self.user,
        activity_data: { 
          path: Rails.application.routes.url_helpers.itil_announcement_path(self.topic_id),
          url_params: {
            id: self.topic_id,
            path_generator: 'itil_announcement_path'
          },
          title: self.to_s
        }
      )
    end

end
