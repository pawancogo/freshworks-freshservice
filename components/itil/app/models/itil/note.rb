class Itil::Note < ApplicationRecord

  include Search::ElasticSearchIndex
  include Itil::SaveModelChanges
  include BusinessRulesObserver
  include Va::Observer::ItilObserverUtil
  include Va::Observer::CommonWorkflowUtil
  include ::UtilityConcerns::CentralService
  include ::SearchConcerns::EsIndex
  include Itil::Public::Concerns::AssociationUpdater
  include ItilWebhook::WebhookCentralConcern

	self.table_name = "itil_notes"
  self.primary_key = :id

  serialize :to_emails
  serialize :cc_emails

  attr_accessor :disable_observer

  unhtml_it :body
  xss_sanitize only: [:body_html],  html_sanitize: [:body_html]

  belongs_to_account
  belongs_to :notable, polymorphic: true
  belongs_to :user
  has_many_attachments
  has_many_cloud_files
  handle_associations_updated_at parent_entity: :notable, update_when: proc { notable.is_a?(Itil::Problem) }


  delegate :workspace, to: :notable
  
  include ::InfraConcerns::BigBrother
  def _bb_user_id
    user_id
  end

  def _bb_extras
    ",p=#{notable.display_id}"
  end

  def workspace
    notable.try(:workspace) || account
  end

  validates :private, exclusion: { in: [false] }, on: :create, if: :rfc_disabled?
  after_create :send_notification, :fire_create_event
  after_commit :trigger_observer, on: :create

  scope :newest_first, -> { where(deleted: false).order("created_at DESC") }
  scope :visible, -> { where(deleted: false) }
  scope :public_note, -> { where(private: 0, deleted: false) }
  scope :imported_notes, -> { where.not(import_id: nil) }

  delegate :deleted, :owner_id, :group_id, :requester_id, to: :notable, allow_nil: true, prefix: true

  central_publishable central_target: :itil_note, blueprint: Itil::NoteBlueprint
  webhook_publishable blueprint: Itil::NoteBlueprint, view: :detail, on: [:create]

  include ::Itil::Activities

  MOB_ESM_JSON = {
    only: [ :body, :body_html, :cc_emails, :created_at, :deleted, :id, :to_emails,
      :updated_at, :user_id],
    methods: [:notable_ws_info],
    include: {
      user: {
        only: [:id, :name],
        methods: [:avatar_url]
      },
      attachments: {
        only: [:id, :content_content_type, :content_file_name, :content_file_size]
      }
    }
  }

  MOB_JSON = {
    only: [ :body, :body_html, :cc_emails, :created_at, :deleted, :id, :to_emails, 
      :updated_at, :user_id],
    include: { 
      user: {
        only: [:id, :name],
        methods: [:avatar_url]
      },
      attachments: {
        only: [:id, :content_content_type, :content_file_name, :content_file_size]
      }
    }
  }

  MOB_SEARCH_JSON = {
    only: [ :body, :body_html, :id, :created_at, :notable_type],
    methods: [ :notable_attributes ]
  }

  def send_notification
    return if Current::StatusPage.fst_data_migration?

    send_watcher_notification
    notification_type = Itil::EmailNotification.const_get("NOTE_ADDED_NOTIFICATION_FOR_#{notable_type.demodulize.pluralize.upcase}")
    e_notification = workspace.email_notifications.find_by(notification_type: notification_type)
    return unless e_notification.requester_notification? || e_notification.agent_notification?
    to_emails_list = []
    self.to_emails.each do |to_email|
      to_emails_list << to_email if to_email =~ AccountConstants::EMAIL_REGEX
    end
    to_emails_list << notable.requester.email if e_notification.requester_notification? && !private? && notable.requester.has_email? && user.email != notable.requester.email
    to_emails_list << notable.owner.email if notable.is_a?(Itil::Change) && e_notification.agent_notification? && notable.owner&.has_email? && !to_emails_list.include?(notable.owner.email) && user.email != notable.owner.email
    Itil::Notifier.send_with_sidekiq(:notify_itil_comment, e_notification, notable , self , {notify_emails: to_emails_list, current_user_name: user.try(:name) }) unless to_emails_list.empty?
    return unless notable.is_a?(Itil::Change) && !private? && notable.cc_email[:cc_emails] && !notable.cc_email[:cc_emails].empty?
    cc_e_notification = workspace.email_notifications.find_by(notification_type: Itil::EmailNotification::CC_NOTE_ADDED_TO_CHANGES)
    Itil::Notifier.send_with_sidekiq(:notify_itil_comment, cc_e_notification, notable , self , { notify_emails: notable.cc_email[:cc_emails], current_user_name: user.try(:name) }) if cc_e_notification && cc_e_notification.requester_notification?
  end

  def send_watcher_notification
    user_condition = "users.deleted = 0 and user_id != #{user_id}"
    notable.watchers.joins(:user).where(user_condition).find_each do |watcher|
      Itil::WatcherNotifier.send_with_sidekiq(:notify_on_reply, notable, watcher, self)
    end
  end

  def to_esv2_json
    as_json(root: false,
            # tailored_json: true,
            only: [:account_id, :body, :created_at, :deleted, :updated_at, :private]
           ).merge(attachments: es_v2_attachments).to_json
  end

  def notable_ws_info
    WorkspaceBlueprint.render_as_hash(notable.workspace, view: :workspace_association)
  end

  def system_changes= args
    @actor ||= Enrichment::Actor.new({
      type: args[:automation][:type],
      id: 0,
      name: Enrichment::Constant::AUTOMATION_NAME_BY_TYPES[args[:automation][:type]]
    })
    @central_changes ||= {}
    @central_changes[:system_changes] ||= []
    @central_changes[:system_changes].push(args[:rule])
  end
  
  def cc_emails
    emails = read_attribute(:cc_emails)
    if (emails.is_a? Array) || (emails.is_a? String)
        emails
    else
        emails[:cc_emails] if emails.present?
    end    
  end

  def cc_emails=(emails)
    if emails.is_a? Array
        emails = { :cc_emails => emails, :dropped_cc_emails => []}
    end
    write_attribute(:cc_emails, emails)
  end

  def cc_emails_hash
    emails = read_attribute(:cc_emails)
    if emails.is_a?(Array) || emails.is_a?(String)  || emails.blank?
      {:cc_emails => emails, :dropped_cc_emails => []}
    else
      emails
    end
  end

  def as_json(options = nil)
    options = { except: exclude_for_as_json } unless options
    super options
  end

  def to_mob_json
    Workspace.multi_workspace_mode? ? as_json(MOB_ESM_JSON) : as_json(MOB_JSON) # ESM cleanup
  end

  def to_mob_json_search
    as_json(MOB_SEARCH_JSON)
  end

  def notable_attributes
    notable.to_mob_json_index
  end
  
  def to_liquid
    # { 
    #   "commenter" => user,
    #   "body"      => liquidize_body,
    #   "body_text" => body
    # }
    Itil::ItilModuleNoteDrop.new self
  end

  def trigger_observer
    @model_changes.merge!(note_hash)
    filter_observer_events if user_present?
    enqueue_itil_workflow_job if user_present?
  end

  def collect_properties_v2
    params = super
    if destroyed?
      params.merge!(associations: self.blueprint.render_as_hash(self, view: :central_associations))
    end
    params[:central_properties].merge!("problem_activities_flag":  Account.current.problem_activities_to_central? ? true : BaseRedis.key_exists?('problem_activity_' + Account.current.id.to_s) ? true : false)
    params
  end

  def rfc_disabled?
    notable_type == 'Itil::Change'.freeze && !Account.current.portal_config?(:request_for_change)
  end

  private

  def exclude_for_as_json
     [:account_id, :notable_id, :notable_type]
  end

  def generate_activity_hash
  return {} unless notable
  {
  :initial => {:owner => user, :description => 'itil.activities.note.long',
    :short_desc => 'itil.activities.note.short', :activity_data => {'eval_args' => {
      "itil_comment_path" => ["itil_comment_path", {'parent_id' => notable.display_id, 'comment_id' => id,
      'parent_type' => notable_type, 'comment_type' => 'note'}]}},
      :log_for => notable },
  :deleted => {:owner => User.current, :description => (
    deleted ? 'itil.activities.note.deleted.long' : 'itil.activities.note.restored.long'),
    :short_desc => (deleted ? 'itil.activities.note.deleted.short' : 
                  'itil.activities.note.restored.short'), :activity_data => {'eval_args' => {
      "itil_comment_path" => ["itil_comment_path", {'parent_id' => notable.display_id, 'comment_id' => id,
      'parent_type' => notable_type, 'comment_type' => 'note'}]}},
      :log_for => notable }
  }
  end

  def fire_create_event
    fire_event(:create) if !disable_observer && self.notable.integrated_resources.present?
  end

  def es_v2_attachments
    attachments.map(&:content_file_name)
  end

  def note_hash
    if notable_type == 'Itil::Change'.freeze
      private? ? { note: 'Added'.freeze, note_type: 'private'.freeze } : { note_type: 'public'.freeze }
    else
      { note: 'Added'.freeze }
    end
  end

  def get_parent_class_name
    notable.class.name
  end

  def get_parent_id
    notable_id
  end

  def push_parent_entity_changes_to_central
    notable.push_association_to_central( parent_entity_changes )
  end
end
