class Cmdb::Contract < ApplicationRecord

  include Search::ElasticSearchIndex
  include Itil::SaveModelChanges
  include Contract::ContractConstants
  include Cmdb::AssetScope
  include ::UtilityConcerns::CentralService
  include Workspace::NonArchivedScope
  include ::SearchConcerns::Esv2CentralSync
  # include FsRabbitMq::Publisher
  require_dependency "itil/custom_reports/common/contract_custom_reports"
  include ::Itil::CustomReports::Common::ContractCustomReports

  self.table_name = :cmdb_contracts
  self.primary_key = :id

  serialize :to_emails

  attr_accessor :item_added, :highlight_name, :highlight_description

  alias_attribute :contract_number, :contract_id

  belongs_to_account
  belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id
  belongs_to :product, class_name: 'Itil::Product'
  belongs_to :cmdb_application, class_name: 'Cmdb::Application', foreign_key: :application_id
  belongs_to :vendor, class_name: 'Itil::Vendor'
  belongs_to :location, class_name: "Cmdb::Location"
  belongs_to :type, class_name: 'Cmdb::ContractType', foreign_key: :contract_type, primary_key: :contract_type_id
  belongs_to :group, :class_name => "Group"

  has_many :application_users, class_name: 'Cmdb::ApplicationUser', dependent: :nullify
  has_many :activities, class_name: 'Helpdesk::Activity', as: 'notable', dependent: :nullify
  has_many :contract_items, class_name: "Cmdb::ContractItem", dependent: :destroy, inverse_of: :contract
  has_many :config_items, -> { where('cmdb_config_items.deleted = false AND cmdb_config_items.disabled = false') }, class_name: 'Cmdb::ConfigItem',
           through: :contract_items, source: :item

  has_one :current_data, -> { where(history_type: HISTORY_KEYS_BY_TOKEN[:current]) }, class_name: "Cmdb::ContractRenewal", inverse_of: :contract

  has_one :renewal, -> {
    where(history_type: HISTORY_KEYS_BY_TOKEN[:future], status: [STATUS_KEYS_BY_TOKEN[:pending],
                                                                 STATUS_KEYS_BY_TOKEN[:approved], STATUS_KEYS_BY_TOKEN[:pending_esign], STATUS_KEYS_BY_TOKEN[:esigned]])
  }, class_name: "Cmdb::ContractRenewal"

  has_one :rejected_renewal, -> {
    where(history_type: HISTORY_KEYS_BY_TOKEN[:future], status: [STATUS_KEYS_BY_TOKEN[:rejected],
                                                                 STATUS_KEYS_BY_TOKEN[:decline_esign]])
  }, class_name: "Cmdb::ContractRenewal"

  has_one :current_renewal, -> { where(history_type: HISTORY_KEYS_BY_TOKEN[:future]) }, class_name: "Cmdb::ContractRenewal"

  has_many :renewals, -> { order("id desc") }, class_name: "Cmdb::ContractRenewal", dependent: :destroy

  has_many :purchase_order_association, -> { where(module_id: Pom::PurchaseOrderAssociation::MODULE_TYPES[:contract]) }, class_name: "Pom::PurchaseOrderAssociation", foreign_key: :item_id, dependent: :destroy
  has_many :purchase_orders, class_name: 'Pom::PurchaseOrder', through: :purchase_order_association

  accepts_nested_attributes_for :current_data

  delegate :requester , :responder_id , :status, :status=, :approver, :delegatee, :start_date, :end_date, :cost, :comments,
           :approver_id, :requester_id, :delegatee_id, :license_count, :license_key,  :custom_field, to: :current_data, allow_nil: true

  has_many_itil_attachments
  has_many_cloud_files

  unhtml_it :description

  before_validation :set_workspace

  validates_presence_of :name, :contract_id, :contract_type
  validates_presence_of :vendor_id, unless: Proc.new { Account.current.itam_powered_from_device42? }
  validates_presence_of :d42_vendor_id, if: Proc.new { Account.current.itam_powered_from_device42? }

  validates_numericality_of :notify_before, greater_than: 0, less_than_or_equal_to: 365, message: I18n.t('itil.contract.invalid_notify_before'), if: Proc.new{ notify_expiry }
  validate :check_for_software_license_fields, unless: :software_contract?
  validates_uniqueness_of :contract_id, scope: [:account_id], case_sensitive: false, message: "with same Contract Number already exists."
  validate :duration
  validates :start_date, :end_date, presence: true, if: Proc.new { |contract| contract.auto_renew? }
  before_save :remove_invalid_group_id, if: :workspace_id_changed?
  before_save :validate_contract_type, if: :contract_type_changed?
  before_save :validate_approver, :sanitize_and_validate_to_emails, :sanitize_contract_fields
  before_save :validate_vendor, if: Proc.new { Account.current.itam_powered_from_device42? ? d42_vendor_id_changed? : vendor_id_changed? }
  before_save :validate_software_license_fields, if: :software_contract?
  before_save :reset_notification
  before_save :validate_workspace, :validate_group
  before_update :block_type_change, if: :contract_type_changed?
  before_update :check_for_users, if: :application_id_changed?

  after_commit :reload_item, on: :create
  after_commit :mark_application_for_resync, unless: -> { Account.current.itam_powered_from_device42? }
  after_commit :update_application_user_es, on: :update, if: -> { !Account.current.itam_powered_from_device42? && name_changed }
  xss_sanitize only: [:name, :description_html, :contract_id], html_sanitize: [:description_html], html_amp_sanitize: [:name, :contract_id]

  concerned_with :license
  include ::Cmdb::Contract::License

  central_publishable central_target: :contract, blueprint: Contract::ContractBlueprint

  include ::Itil::Activities
  include ::SearchConcerns::EsIndex
  # ["create", "update", "destroy"].each { |action|
  #   skip_callback :commit, :after, "publish_#{action}_contract_to_rabbitmq".to_sym
  # }

  scope :software, -> { where(contract_type: TYPE_KEYS_BY_TOKEN[:software]) }
  scope :active, -> { joins(:current_data).merge(Cmdb::ContractRenewal.active) }
  scope :expired, -> { joins(:current_data).merge(Cmdb::ContractRenewal.expired) }

  def approve
    self.current_data.approve
  end

  def reject reason=nil
    self.current_data.reject(reason)
  end

  def workspace
    Workspace.current_workspace(workspace_id)
  end

  def cancel
    if status != STATUS_KEYS_BY_TOKEN[:active]
      errors.add(:base, "Contract's current status modified.")
      throw(:abort)
    end
    unless current_data.cancel_renewal
      errors.add(:base, 'Unable to set status.....')
      throw(:abort)
    end
    true
  end

  def self.find_by_param(token, account, inclusion = [])
    where(display_id: token, account_id: account.id).includes(inclusion).first || raise(ActiveRecord::RecordNotFound)
  end

  def human_display_id
    "CNTR-#{display_id}"
  end

  def url_protocol
    account.url_protocol
  end

  def to_liquid
    @cmdb_contract_drop ||= Contract::ContractDrop.new self
  end

  def to_param
    display_id ? display_id.to_s : nil
  end

  def to_s
    begin
      "#{name} (##{human_display_id})"
    rescue ActiveRecord::MissingAttributeError
      "#{id}"
    end
  end

  def get_max_id
    max_id = account.cmdb_contracts.maximum(:display_id)
    max_id ? "CNTR-#{max_id+1}" : "CNTR-1"
  end

  def get_available_license_count
    ((respond_to?(:used_count) && used_count) ? (license_count - used_count) : license_count) if license_count
  end

  def contract_items_attributes=(req_attr)
    # Handle new format for itam_powered_from_device42
    if Account.current.itam_powered_from_device42?
      associated_item_ids = contract_items.pluck(:item_id, :item_type).map { |item_id, item_type| [item_id, item_type] }
      req_attr.stringify_keys!
      # Process all *_ids attributes dynamically
      req_attr.each do |attr_key, attr_value|
        next unless attr_key.end_with?('_ids') && attr_value.present?

        # Extract item type from key (e.g., 'device_ids' -> 'device')
        item_type_key = attr_key.chomp('_ids').to_sym
        item_type = Cmdb::ContractItem::ITEM_TYPE[item_type_key]

        ids = (attr_value.is_a?(Array) ? attr_value : attr_value.split(',')).uniq.reject(&:blank?).map(&:to_i)
        existing_associations = associated_item_ids.filter_map { |id, type| id if type == item_type }
        ids_to_add = ids - existing_associations

        ids_to_add.each do |id|
          contract_items.build(item_id: id, item_type: item_type)
          self.item_added = true
        end
      end
    else
      item_ids = req_attr['item_ids'].split(',').uniq.reject(&:blank?).map(&:to_i)
      associated_item_ids = contract_items.pluck(:item_id)
      assets_to_add = (item_ids - associated_item_ids)

      assets_to_add.each do |req_id|
        contract_items.build(item_id: req_id)
        self.item_added = true
      end
    end
  end


  def product_name
    product.try(:name)
  end

  def cmdb_application
    if Account.current.itam_powered_from_device42?
      Itam::SoftwareComponent.find(d42_application_id) if d42_application_id
    else
      super
    end
  end

  def vendor
    if Account.current.itam_powered_from_device42?
      Itam::Vendor.find(d42_vendor_id)
    else
      super
    end
  end

  def vendor_name
    vendor.try(:name) || '--'
  end

  def vendor_email
    vendor.try(:email) || '--'
  end

  def software_name
    cmdb_application.try(:name) || '--'
  end

  def asset_ids
    config_items.map(&:display_id)
  end

  def attached_cis
    self.config_items.select("name").map(&:name)
  end

  def allocated_users_count
    application_users.count
  end

  def as_json(options = {},deep = true)
    return super(options) unless options[:tailored_json].blank?
    options[:methods] = methods_for_as_json
    options[:except] = [:account_id,:description_html]
    options[:methods].concat([:asset_ids,:attachments,:current_data]) if deep
    super(options)
  end

  def to_esv2_json
    as_json(root: false,
            tailored_json: true,
            methods: [:product_name, :vendor_name, :attached_cis, :current_status, :type_name, :renewal_status, :status, :renewal_status_name, :human_display_id, :requester_id],
            only: es_attributes).to_json
  end

  def indexed_attributes
    [ :name, :description, :contract_id, :product_id, :vendor_id, :contract_type]
  end

  def activity_data_hash
    @data_hash ||= begin
      data_hash_value = generate_activity_hash
      data_hash_value
    end
  end

  def generate_activity_hash
    { :destroyed => { :owner => User.current, :description => 'itil.activities.contract.deleted.long',
                      :short_desc => 'itil.activities.contract.deleted.short',:activity_data =>{'name' => self.to_s }}}
  end

  def current_status
    I18n.t(STATUS_KEYS_BY_KEY[status])
  end

  def associated_cis?
    if Account.current.itam_powered_from_device42?
      contract_items.where(item_type: Cmdb::ContractItem::D42_ITEM_TYPES.values).exists?
    else
      config_items.exclude_archived_ws.present?
    end
  end

  def type_name
    type.name
  end

  delegate :name, to: :workspace, prefix: true

  def get_path
    "/cmdb/contracts/#{self.display_id}"
  end

  def notification_editable?
    return false unless self.end_date
    return true if [ STATUS_KEYS_BY_TOKEN[:pending], STATUS_KEYS_BY_TOKEN[:approved], STATUS_KEYS_BY_TOKEN[:active] ].include?(self.status)
    return true if (self.status == STATUS_KEYS_BY_TOKEN[:expired] && self.renewal && !self.renewal.new_record? && (self.renewal.pending? || self.renewal.approved?) )
    return false
  end

  def attachments_allowed?
    self.status == STATUS_KEYS_BY_TOKEN[:approved] || ( self.current_renewal && self.current_renewal.approved? )
  end

  def is_renewable?
    [STATUS_KEYS_BY_TOKEN[:expired], STATUS_KEYS_BY_TOKEN[:active]].include?(self.status) && !self.renewal
  end

  def current_renewal_object
    @renewal_obj ||= current_renewal
  end

  def current_data_users
    current_data ? [current_data.requester, current_data.approver, current_data.delegatee].compact : []
  end

  def renewal_status
    current_renewal_object && !current_data.cancelled? ? current_renewal_object.status : nil
  end

  def renewal_status_name
    @renewal_obj && !current_data.cancelled? ? @renewal_obj.status_name : nil
  end

  %w(software warranty).each do |type|
    define_method("#{type}_contract?") do
      contract_type.eql?(TYPE_KEYS_BY_TOKEN[type.to_sym])
      end
    end

  def contract_type_hash
    { id: contract_type, name: type_name }
  end

  def license_type_hash
    { id: license_type, name: LICENSE_TYPE_VALUES[license_type] } if license_type
  end

  def central_v2_target
    :cmdb_contract
  end

  def parse_model_changes(_changes)
    _changes[:id] = [Enrichment::Constant::DONT_CARE_VALUE, id] if _changes[:id]
    _changes[:contract_number] = _changes.delete(:contract_id) if _changes[:contract_id]
    _changes[:display_id] = [Enrichment::Constant::DONT_CARE_VALUE, display_id] if _changes.key?(:display_id)
    _changes[:contract_type] = [Enrichment::Constant::DONT_CARE_VALUE, contract_type_hash] if _changes[:contract_type]
    _changes.delete(:to_emails) if _changes[:to_emails] && _changes[:to_emails].first.nil? && _changes[:to_emails].last.blank?
    parse_software_type_fields(_changes)
    _changes
  end

  def set_workspace
    self[:workspace_id] = Workspace.primary_workspace_display_id if self[:workspace_id].blank?
  end

  private

  def es_index_fields_changed?
    item_added || (indexed_attributes & model_changes.keys).any?
  end

  def reload_item
    self.reload if display_id.nil?
  end

  def reset_notification
    self.expiry_notified = false if self.current_data.end_date_changed?
    if !notify_expiry || (!notify_before || to_emails.blank?) || !self.end_date
      self.notify_expiry = false
      self.notify_before = nil
      self.to_emails = nil
    end
  end

  def es_attributes
    [:workspace_id, :account_id, :name, :description, :contract_id, :created_at, :updated_at, :contract_type, :display_id, :group_id]
  end

  def methods_for_as_json
    [:product_name,:type_name,:vendor_name,:license_type_name]
  end

  def collect_model_changes
    begin
      @model_changes ||= {}
      @model_changes[:display_id] = Enrichment::Constant::DONT_CARE_VALUE if transaction_include_any_action?([:create]) # display id cannot be changed by user and assigned only during creation
      super()
    rescue => e
      NewRelic::Agent.notice_error(e)
      @central_changes = nil
    end
  end

  def parse_software_type_fields(_changes)
    _changes[:license_type] = _changes[:license_type].map { |val| name_value_for_attribute(:license_type, val) } if _changes[:license_type]
    _changes[:billing_cycle] = _changes[:billing_cycle].map { |val| name_value_for_attribute(:billing_cycle, val) } if _changes[:billing_cycle]
  end

  def name_value_for_attribute(key, value_id)
    return Enrichment::Constant::DONT_CARE_VALUE unless value_id
    case key
    when :license_type
      LICENSE_TYPE_VALUES[value_id]
    when :billing_cycle
      value_id
    end
  end

  def check_for_software_license_fields
    if Account.current.itam_powered_from_device42?
      errors.add(:base, I18n.t('cmdb.contract.no_application_id')) if d42_application_id
    else
      errors.add(:base, I18n.t('cmdb.contract.no_application_id')) if application_id
    end
  end

  def validate_approver
    if type.approval_required and !approver_id
      errors.add(:base, I18n.t('cmdb.contract.approver_required'))
      throw(:abort)
    end
  end

  def validate_software_license_fields
    return unless (application_id_changed? || d42_application_id_changed?) && application_validation
    errors.add(:base, I18n.t('cmdb.contract.invalid_application_id'))
    throw(:abort)
  end

  def application_validation
    if Account.current.itam_powered_from_device42?
      d42_application_id.nil?
    else
      application_id.nil? || cmdb_application.nil? || cmdb_application.status_id != Cmdb::Application::STATUS_CODES.key(:managed)
    end
  end

  def validate_vendor
    return unless Account.current.itam_powered_from_device42? ? d42_vendor_id.nil? : (vendor_id.nil? || vendor.nil?)
    errors.add(:base, I18n.t('cmdb.contract.invalid_vendor_id'))
    throw(:abort)
  end

  def validate_contract_type
    if account.cmdb_contract_types_from_cache.map(&:contract_type_id).exclude?(contract_type)
      errors.add(:base, I18n.t('cmdb.contract.invalid_contract_type'))
      throw(:abort)
    end
  end

  def validate_workspace
    return if workspace.try(:visible?)
    errors.add(:base, I18n.t('validation.invalid_workspace'))
    throw(:abort)
  end

  def validate_group
    return unless group_id.present? && !workspace.groups.where(id: group_id).exists?
    errors.add(:base, I18n.t('cmdb.contract.invalid_group_id'))
    throw(:abort)
  end

  def remove_invalid_group_id
    return if workspace.groups_from_cache.detect { |grp| grp.id == group_id }.present?
    self.group_id = nil
  end

  def sanitize_and_validate_to_emails
    if to_emails_changed? && to_emails.present?
      to_emails.each_with_index do |email,ind|
        email = RailsFullSanitizer.sanitize(email)
        to_emails[ind] = email
        unless email.match(URI::MailTo::EMAIL_REGEXP)
          errors.add(:base, I18n.t('cmdb.contract.invalid_emails'))
          throw(:abort)
        end
      end
    end
  end

  def duration
    self.errors.add(:base, I18n.t('cmdb.contract.duration_error')) if self.start_date && self.end_date && self.start_date > self.end_date
  end

  def block_type_change
    errors.add(:base, I18n.t('cmdb.contract.invalid_contract_type'))
    throw(:abort)
  end

  def check_for_users
    if allocated_users_count > 0
      errors.add(:base, I18n.t('cmdb.contract.cannot_edit_software'))
      throw(:abort)
    end
  end

  def mark_application_for_resync
    if transaction_include_any_action?([:update])
      return if previous_changes[:application_id].blank? # checking if application_id changed in the transaction
      previous_application = Cmdb::Application.where(id: previous_changes[:application_id].first)[0]
      previous_application&.mark_for_resync
    end
    cmdb_application&.mark_for_resync
  end

  def update_application_user_es
    SidekiqWorker.enqueue(AssociatedEntitiesCentralPush, { klass_name: 'Cmdb::ApplicationUser', exec_method_name: :push_to_central_v2, options: {conditions: {contract_id: id}} })
  end

  def name_changed
    @model_changes&.include?(:name)
  end

  def sanitize_contract_fields
    %w(name contract_id).each do |field|
      value = send(field)
      sanitized_value = value.try(:gsub, '\u0000', '')
      send("#{field}=", sanitized_value)
    end
  end
end
