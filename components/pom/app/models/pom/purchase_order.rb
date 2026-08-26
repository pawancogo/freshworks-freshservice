class Pom::PurchaseOrder < ApplicationRecord

  include ::UtilityConcerns::CentralService
  include Itil::ApprovalModelHelper
  include RedisDisplayId::Enabler
  include Search::ElasticSearchIndex
  include Itil::SaveModelChanges
  include Itil::ApprovalHelperMethods
  include ActionView::Helpers::NumberHelper
  include Pom::CurrencyFormatter
  include Workspace::NonArchivedScope

  attr_accessor :highlight_name
  include Itil::ModelMethods

  self.table_name = "purchase_orders"

  concerned_with :pom_central_v2_methods
  include ::Pom::PurchaseOrder::PomCentralV2Methods

  before_create :set_user_id, :set_status

  after_save :overdue_reminder
  after_save :send_sr_notification, if: :saved_change_to_status_id?
  before_save :store_additional_dates, if: :status_id_changed?

  before_save :calculate_total_cost

  xss_sanitize only: [:name, :additional_data, :currency_code, :po_number], plain_sanitizer: [:name, :additional_data, :po_number]
  has_fields flexifield_classes: ["Pom::PurchaseOrderFieldData","Pom::PurchaseOrderTextFieldData"], form_id: "purchase_order_form_id"
  belongs_to_account
  belongs_to :vendor, class_name: "Itil::Vendor", foreign_key: :vendor_id
  belongs_to :department, class_name: "Itil::Department", foreign_key: :department_id
  belongs_to :user, class_name: "User", foreign_key: :user_id
  belongs_to :workspace, primary_key: 'display_id', class_name: 'Workspace'
  has_many :items, class_name: "Pom::PurchaseOrderItem", foreign_key: :purchase_order_id ,dependent: :destroy
  has_many_itil_attachments
  has_many_cloud_files

  [:ticket, :contract, :asset, :device, :part].each do |association_type|
    has_many "purchase_order_#{association_type}s".to_sym, -> { where(module_id: Pom::PurchaseOrderAssociation::MODULE_TYPES[association_type]) }, class_name: 'Pom::PurchaseOrderAssociation',
           foreign_key: :purchase_order_id, dependent: :destroy
    has_many "#{association_type}s".to_sym, class_name: Pom::PurchaseOrderAssociation::ASSOC_CLASS_NAMES[association_type], through: "purchase_order_#{association_type}s".to_sym
  end

  has_many :approvals, as: :approvable, class_name: 'Itil::Approval', dependent: :destroy
  has_many :archive_tickets, class_name: 'Helpdesk::ArchivedDB::Ticket', through: :purchase_order_tickets
  accepts_nested_attributes_for :items, allow_destroy: true
  ## address is renaming

  validates :name, presence: true

  scope :permissible, lambda { |user|
    workspace_ids = user.privileged_workspace_from_cache[:view_purchase_orders] || []
    where({workspace_id: workspace_ids})
  }

  before_save :shift_vendor_id_to_d42_column, if: -> { account.itam_powered_from_device42? }, prepend: true

  after_save :add_product_vendor_association, unless: -> { account.itam_powered_from_device42? }

  central_publishable central_target: :purchase_order, blueprint: Pom::PurchaseOrderBlueprint

  enum status_id: {approved: 5, cancelled: 10, closed: 15, open: 20, ordered: 25, partially_received: 30, pending_approval: 35, received: 40, rejected: 45}

  @@statuses = Pom::PurchaseOrder.status_ids

  PO_ACTIONS_BY_STATUS = {@@statuses[:approved] => {actions: [:status_update, :add_attachment, :delete_attachment, :associations, :add_approval], manual_next_eligible: [@@statuses[:ordered], @@statuses[:cancelled]], automatic_next_eligible: [@@statuses[:pending_approval]]},
                          @@statuses[:cancelled] => {actions: [:status_update], manual_next_eligible: [], automatic_next_eligible: []},
                          @@statuses[:closed] => {actions: [:add_attachment, :associations, :add_to_inventory], manual_next_eligible: [], automatic_next_eligible: []},
                          @@statuses[:open] => {actions: [:status_update, :vendor_update, :update, :add_attachment, :delete_attachment, :add_approval, :delete_approval, :associations], manual_next_eligible: [ @@statuses[:ordered], @@statuses[:cancelled]], automatic_next_eligible: [@@statuses[:pending_approval]]},
                          @@statuses[:ordered] => {actions: [:status_update, :update, :add_attachment, :delete_attachment, :associations], manual_next_eligible: [@@statuses[:cancelled]], automatic_next_eligible: [@@statuses[:partially_received], @@statuses[:received]]},
                          @@statuses[:partially_received] => {actions: [:add_attachment, :associations, :add_to_inventory], manual_next_eligible: [], automatic_next_eligible: [@@statuses[:received]]},
                          @@statuses[:pending_approval] => {actions: [:status_update, :add_attachment, :delete_attachment, :add_approval, :delete_approval, :associations], manual_next_eligible: [@@statuses[:cancelled]], automatic_next_eligible: [@@statuses[:rejected], @@statuses[:approved], @@statuses[:open]]},
                          @@statuses[:received] => {actions: [:status_update, :add_attachment, :associations, :add_to_inventory], manual_next_eligible: [@@statuses[:closed]], automatic_next_eligible: []},
                          @@statuses[:rejected] => {actions: [:status_update, :vendor_update, :update, :add_attachment, :delete_attachment, :associations, :add_approval], manual_next_eligible: [], automatic_next_eligible: [@@statuses[:pending_approval]]}, }

  # Instance method that adapts based on D42 flag - replaces dynamic constant
  def self.po_actions_by_status
    if ::Account.current&.itam_powered_from_device42?
      # For D42 accounts, replace add_to_inventory with associate_inventory
      self::PO_ACTIONS_BY_STATUS.deep_dup.tap do |d42_hash|
        d42_hash.each do |_status, config|
          if config[:actions].include?(:add_to_inventory)
            config[:actions] = config[:actions].map { |action| (action == :add_to_inventory) ? :associate_inventory : action }
          end
        end
      end
    else
      self::PO_ACTIONS_BY_STATUS
    end
  end

  def status_code
    @@statuses[self.status_id]
  end

  def flexifield_data
    flexifield_0
  end

  def flexifield_text
    flexifield_1
  end

  after_commit ->(obj) { obj.send_to_esv2 }, on: :create
  after_commit :check_and_update_es, on: :update
  after_commit ->(obj) { obj.send_to_esv2_worker("destroy") }, on: :destroy
  after_commit :update_approvals_to_cancelled_state, if: -> { :status_id_changed? && cancelled? }

  def eligible_status_change?(eligible_status_code)
    @@statuses[self.status_id] == eligible_status_code ||
        self.class.po_actions_by_status[@@statuses[status_id]][:manual_next_eligible].include?(eligible_status_code)
  end

  def eligible_status_automatic_change?(eligible_status_code)
    @@statuses[self.status_id] == eligible_status_code ||
        self.class.po_actions_by_status[@@statuses[status_id]][:automatic_next_eligible].include?(eligible_status_code)
  end

  def eligible_next_action?(next_action)
    self.class.po_actions_by_status[@@statuses[status_id]][:actions].include?(next_action)
  end

  def purchase_items
    software_items = items.where(item_type_id: Pom::PurchaseOrderItem::ITEM_TYPE[:software]).exclude_archived_ws({join_table: :software, association_name: 'cmdb_applications'})
    other_items = items.where(item_type_id: [Pom::PurchaseOrderItem::ITEM_TYPE[:product], Pom::PurchaseOrderItem::ITEM_TYPE[:other]])
    return software_items + other_items unless account.itam_powered_from_device42?
    d42_items = items.where(item_type_id: Pom::PurchaseOrderItem::DEVICE42_ITEM_TYPES)
    d42_items
  end

  enable_redis_display_id key_proc: -> {
    "#{$redis_namespace}:#{Redis::RedisKeys.key(:purchase_order_display_id, Account.current.id)}"
  }
  # additional data
  serialize :additional_data, Hash
  %w[shipping_address billing_same_as_shipping billing_address discount_percentage shipping_cost tax_percentage vendor_details currency_code conversion_rate currency_country ordered_date received_date cancelled_date approved_date rejected_date].each do |field|
    define_method field.to_s do
      additional_data[field]
    end
    define_method "#{field}=" do |value|
      additional_data[field] = value
    end
  end

  def custom_form
    @custom_form ||= account.purchase_order_form
  end
  
  def active_fields
    custom_form.active_fields
  end
  
  def items_total_cost
    cost = 0
    return cost if items.empty?
    self.items.each do |purchase_order_item|
      cost += purchase_order_item.calculate_total_cost_per_item unless purchase_order_item.marked_for_destruction?
    end
    cost
  end

  def custom_field_aliases
    @custom_field_aliases ||= begin
      custom_form.custom_fields.map(&:name)
    end
  end

  def custom_fields
    custom_fields_names = custom_field_aliases
    custom_field_hash = custom_field.each_with_object({}) { |(k, v), hash| hash[custom_name_mapping(k)] = v }
    custom_fields_names.each do |name|
      name = custom_name_mapping(name)
      custom_field_hash[name] = nil unless custom_field_hash.key?(name)
    end
    custom_field_hash
  end

  def email_config
    nil
  end


  def set_flexifield_form_id
    flexifield.form_id = @custom_form.id
  end

  def billing_address
    additional_data['billing_same_as_shipping'] ? additional_data['shipping_address'] : additional_data['billing_address']
  end

  def set_user_id
    self.user_id = User.current.id   if User.current
  end

  def human_display_id    
    po_number.to_s
  end
  
  def subject
    name
  end

  def to_liquid
    @po_drop ||= Pom::PurchaseOrderDrop.new self
  end

  def portal_host
    account.host
  end

  def responder
    User.find(self.user_id)
  end

  def set_status
    self.status_id = @@statuses[:open]
  end

  def set_approval_status(status, approval)
    return if [@@statuses[:cancelled], @@statuses[:closed]].include?(status_code)

    if status == Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved]
      new_status = @@statuses[:approved]
      update_approvals_in_peer_responded_state approvals.requested_approvals
    elsif status == Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected]
      new_status = @@statuses[:rejected]
      update_approvals_in_peer_responded_state approvals.requested_approvals
    elsif status == Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]
      if approval.level_id > 1
        non_cancelled_approvals = approvals.nth_level(approvals.active_approvals.last.level_id).select { |approval_it| approval_it.approval_status != Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled] }
        set_approval_status(get_approval_status(non_cancelled_approvals.last.approval_type, non_cancelled_approvals), approval)
        return
      else
        new_status = @@statuses[:open]
      end
    else
      new_status = @@statuses[:pending_approval]
    end
    raise "Invalid status change detected " unless eligible_status_automatic_change?(new_status)
    self.status_id = new_status and save! if @@statuses[status_id] != new_status
    return unless Itil::Approval.is_rejected_or_approved.include?(status)
    notification_type = Itil::EmailNotificationConstants::PURCHASE_ORDER_APPROVAL_STATUS_NOTIFICATION
    Itil::Notifier.send_with_sidekiq(:notify_approval_process, notification_type, self, approval)
  end

  def update_received_status(input_payload)
    new_status = @@statuses[:received]
    items.each do |purchase_order_item|
      received_quantity = input_payload[purchase_order_item.id]
      purchase_order_item.add_received_quantity(received_quantity) if received_quantity
      new_status = @@statuses[:partially_received] unless purchase_order_item.item_received?
    end
    raise "Invalid status change detected " unless eligible_status_automatic_change?(new_status)
    self.status_id = new_status and save! if @@statuses[status_id] != new_status
  end

  def approval_requested?
    if self.status_id == "pending_approval"
      true
    end
    false
  end

  def approval_status
    if status_id == "approved" || status_id == "ordered" || status_id == "received" || status_id == "partially_received"
      Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved]
    elsif status_id == "rejected"
      Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected]
    elsif status_id == "pending_approval"
      Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
    else
      Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:not_requested]
    end
  end

  def add_approvers_to_cc(member_emails)
    ##
  end

  def calculate_total_cost
    return 0 if items.empty?
    cost = items_total_cost
    tax_percentage = additional_data['tax_percentage'] || 0
    discount_percentage = additional_data['discount_percentage'] || 0
    shipping_cost = additional_data['shipping_cost'] || 0
    cost *= (1 - discount_percentage / 100.00)
    cost *=  (1 + tax_percentage / 100.00)
    cost += shipping_cost
    additional_data['converted_total_cost'] = cost.to_f.round(2)
    self.total_cost = cost.to_f / (conversion_rate || 1)
  end

  def converted_total_cost
    additional_data['converted_total_cost']
  end

  def currency_name
    currency = currency_symbol
    currency_arr = AccountConstants::CURRENCY_SYMBOLS.detect { |code| code[1] == currency.to_s }
    currency_arr.nil? ? currency_code : currency_arr[0]
  end

  def currency_symbol
    AccountConstants::CURRENCY_ISO.key(currency_code) || currency_code
  end

  def workspace
    Workspace.current_workspace(workspace_id)
  end

  delegate :name, to: :workspace, prefix: true

  def remind!
    return unless ordered?
    nofity_after_days = workspace.email_notifications.find_by(notification_type: Itil::EmailNotificationConstants::PURCHASE_ORDER_OVERDUE_NOTIFICATION).notification_settings.notify_after.abs
    return unless (self.expected_delivery_date + (nofity_after_days+1).day).future?
    ## -1 days to take care of the time zone and any kairos delay if happends
    self.overdue_notification = true
    self.save!
    Itil::Notifier.send_with_sidekiq(:purchase_order_overdue_notification, self)
  end
  
  def overdue_reminder
    return if expected_delivery_date.nil?
    if saved_change_to_status_id? && ordered?
      set_overdue_reminder
    elsif !saved_change_to_status_id? && saved_change_to_expected_delivery_date? && ordered?
      remove_overdue_reminder unless overdue_notification
      set_overdue_reminder
    elsif saved_change_to_status_id? && (closed? || cancelled? || received?) && !overdue_notification && saved_changes["status_id"]&.first == "ordered"
      remove_overdue_reminder
    end
  end


  def remove_overdue_reminder
    args = {method: "deque_job", id: id, partition: KairosWrapper::LOW_RPM, webhook_params: {to_invoke: "purchase_order_overdue_notification"} }
    SidekiqWorker.enqueue(Scheduler::KairosScheduler,args)
  end

  def set_overdue_reminder
    days = workspace.email_notifications.find_by(notification_type: Itil::EmailNotificationConstants::PURCHASE_ORDER_OVERDUE_NOTIFICATION).notification_settings.notify_after.abs
    args = {method: "enque_job", id: id, scheduled_time: (expected_delivery_date + days.day).iso8601, partition: KairosWrapper::LOW_RPM, webhook_params: {account_id: account.id, to_invoke: "purchase_order_overdue_notification"} }
    SidekiqWorker.enqueue(Scheduler::KairosScheduler,args)
  end

  def create_product_association(item, product)
    assoc_hash = Hash.new
    assoc_hash[:product_id] = product
    assoc_hash[:price] = item.cost / (conversion_rate || 1)
    assoc_hash[:vendor_id] = self.vendor_id
    assoc_hash[:quantity] = 1
    product_vendor = Itil::ProductVendor.new(assoc_hash)
    product_vendor.save
  end

  def add_product_vendor_association
    vendor = Itil::Vendor.find(self.vendor_id)
    order_items_ids = []
    self.items.each do |item|
      order_items_ids << item[:item_id] if item.item_type_id == 1
    end
    products = Itil::Product.where(id: order_items_ids).pluck("id")
    vendor_products = vendor.products.where(id: order_items_ids).pluck("id")
    vendor_products_absent =  products - vendor_products
    vendor_products_absent.each do |product|
      create_product_association(self.items.detect{|item| item.item_id == product},product)
    end
    vendor_products.each do |product|
      update_cost(self.items.detect{|item| item.item_id == product},product)
    end
  end

  def update_cost(item, product)
    price = item.cost / (conversion_rate || 1)
    product_vendor = Itil::ProductVendor.find_by(product_id: product, vendor_id: self.vendor_id)
    product_vendor.update(price: price)
  end

  def status
    @@statuses[self.status_id]
  end

  def delivery_date
    return expected_delivery_date.strftime("%F") unless expected_delivery_date.nil?
  end

  def vendor
    if account.itam_powered_from_device42?
      Itam::Vendor.find(d42_vendor_id)
    else
      super
    end
  end

  def vendor_name
    vendor.try(:name)
  end

  def department_name
    department.try(:name)
  end

  def item_names
    self.items.map(&:name)
  end

  def item_descriptions
    self.items.map(&:description).reject { |e| e.to_s.empty? }
  end

  def currency_separator
    currency_separator_for_country(currency_country)
  end

  def format_amount(amount)
    format_currency_with_country(amount, currency_country)
  end

  def to_esv2_json
    as_json(root: false, tailored_json: true, methods: [:status, :vendor_name, :item_names, :item_descriptions, :shipping_address, :billing_address], only: es_attributes).merge(custom_single_line_texts: field_attributes, delivery_date: delivery_date).to_json
  end

  def url_protocol
    account.url_protocol
  end

  def self.search(account_id, search_string, page, status_filter, uuid = nil, per_page = 30)
    page = page ? page.to_i : 1
    exact_match = SearchUtil.es_exact_match?(search_string)
    search_term = exact_match ? SearchUtil.es_filter_exact(search_string) : search_string
    params = {
        search_term: search_term,
        account_id: account_id,
        request_id: uuid || UUIDTools::UUID.timestamp_create.hexdigest,
        size: per_page,
        offset: per_page * (page.to_i - 1),
        sort_by: "created_at",
        sort_direction: "desc",
        from: per_page * (page.to_i - 1)
    }
    params[:po_status] = status_filter if status_filter
    params[:freshquery] = Search::Utils.build_freshquery({workspace_id: User.current.privileged_workspace_from_cache[:view_purchase_orders] || []})
    Search::V2::QueryHandler.new({
                                     account_id:   account_id,
                                     context:      "purchase_orders_global_search",
                                     exact_match:  exact_match,
                                     es_models:    { "purchaseorder" => { model: "Pom::PurchaseOrder" } },
                                     current_page: page,
                                     offset:       per_page * (page.to_i - 1),
                                     types:        ["purchaseorder"],
                                     es_params:    params
                                 }).query_results
    rescue => e
    NewRelic::Agent.notice_error(e)
    []
  end

  def update_approvals_to_cancelled_state
    approvals.requested_approvals.each do |approval|
      approval.cancel!
    end
  end

  def blueprint
    Pom::PurchaseOrderBlueprint
  end

  def send_sr_notification
    return unless tickets.present?
    if status == @@statuses[:ordered]
      email_notification = Itil::EmailNotificationConstants::PURCHASE_ORDER_ORDERED
    elsif status == @@statuses[:received]
      email_notification = Itil::EmailNotificationConstants::PURCHASE_ORDER_RECEIVED
    elsif status == @@statuses[:cancelled]
      email_notification = Itil::EmailNotificationConstants::PURCHASE_ORDER_CANCELLED
    end
    # no action required for Arroved, Rejected, Partly_received status transition or if notification disabled hence return..!
    return unless email_notification && workspace.email_notifications.find_by(notification_type: email_notification).agent_notification?
    tickets.unresolved.updated_in(1.month.ago).each do |sr|
      Itil::Notifier.send_with_sidekiq(:purchase_order_sr_notification, self, sr, email_notification) if sr.responder_id.present?
    end
  end

  def central_approval_status
    if approvals.any?
      approvable_approval_status(self)
    else
      Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:not_requested]
    end
  end

  def field_attributes
    custom_fields_str = es_custom_field_str
    custom_fields_dropdown = es_custom_field_dropdown
    value_array = []
    custom_field.each do |k, v|
      if custom_fields_str.include? k
        value_array.push(v)
      end
      if custom_fields_dropdown.include? k
        custom_form.custom_fields.select { |field| field.name == k }.map(&:choices)[0].each do |choice|
          value_array.push(choice.value.to_s) if choice.id == v.to_s
        end
      end
    end
    value_array
  end

  def skip_required_field_validation
    changes.key?(:status_id) && changes.count == 1
  end

  private

  def custom_name_mapping(name)
    (name.starts_with?('cf_') ? name[3..-1] : name)
  end

  def es_custom_field_str
    custom_form.custom_fields.select { |field| field.type == Pom::PurchaseOrderFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text] }.map(&:name)
  end

  def es_custom_field_dropdown
    custom_form.custom_fields.select { |field| field.type == Pom::PurchaseOrderFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown] }.map(&:name)
  end

  def es_attributes
    [:account_id, :name, :vendor_id, :user_id, :total_cost, :created_at, :updated_at, :po_number, :workspace_id, :d42_vendor_id]
  end

  def as_json(options = {}, deep = true)
    return super(options) unless options[:tailored_json].blank?
    super(options)
  end

  def indexed_attributes
    [:name, :vendor_details, :vendor_id, :status_id, :additional_data, :total_cost, :expected_delivery_date, :workspace_id, :d42_vendor_id]
  end

  def po_items_changed?
    items.each do |purchase_order_item|
      return true if purchase_order_item.search_attributes_updated?
    end
    false
  end

  def po_updated?
    (indexed_attributes & model_changes.keys).any? || po_items_changed? || self.flexifield_0.previous_changes.any? || self.flexifield_1.previous_changes.any?
  end

  def check_and_update_es
    send_to_esv2 if po_updated?
  end

  def update_approvals_in_peer_responded_state(approvals)
    approvals.each do |approval|
      approval.update_attribute(:approval_status, Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded])
      approval.save!
    end
  end

  def validate_required_fields?
    populate_vendor_id_to_bypass_formserv_validation if account.itam_powered_from_device42?
    skip_required_field_validation ? false : super
  end

  def populate_vendor_id_to_bypass_formserv_validation
    self.vendor_id = d42_vendor_id unless changes.key?(:vendor_id)
  end

  def store_additional_dates
    if status == @@statuses[:ordered]
      additional_data['ordered_date'] = updated_at
    elsif status == @@statuses[:received]
      additional_data['received_date'] = updated_at
    elsif status == @@statuses[:cancelled]
      additional_data['cancelled_date'] = updated_at
    elsif status == @@statuses[:approved]
      additional_data['approved_date'] = updated_at
    elsif status == @@statuses[:rejected]
      additional_data['rejected_date'] = updated_at
    end
  end

  def shift_vendor_id_to_d42_column
    return if vendor_id.blank?
    # For D42 accounts, shift vendor_id from payload to d42_vendor_id column
    self.d42_vendor_id = vendor_id
    self.vendor_id = nil
  end
end
