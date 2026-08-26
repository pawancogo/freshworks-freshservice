class Cmdb::ContractRenewal < ApplicationRecord
	
	include Contract::ContractConstants
  # include FsRabbitMq::Publisher
  include Itil::ApprovalReminderMethods
  include ::UtilityConcerns::CentralService
    
  self.table_name = "cmdb_contract_renewals"
  self.primary_key = :id

	concerned_with :contract_renewal_custom_reports
	include ::Cmdb::ContractRenewal::ContractRenewalCustomReports
	
  belongs_to_account
	belongs_to :contract, class_name: 'Cmdb::Contract', inverse_of: :current_data
  belongs_to :requester, class_name: 'User'
  belongs_to :approver, class_name: 'User'
  belongs_to :delegatee, class_name: 'User', foreign_key: :delegatee_id
  
	has_many :renewal_items, class_name: 'Cmdb::ContractRenewalItem', foreign_key: :renewal_id, dependent: :destroy
	accepts_nested_attributes_for :renewal_items, allow_destroy: true

	attr_accessor :cntr_type, :disable_email, :renewal_schedule

	delegate :human_display_id, :contract_number, :name, :description, :to_emails, :notify_before, :contract_type, 
    :license_type, :license_type_hash, :application_id, :d42_application_id, :display_id, :vendor_id, :d42_vendor_id, :notify_expiry, :expiry_notified,
           :contract_type_hash, :auto_renew, :send_to_esv2_and_central, to: :contract, allow_nil: true

	validate :is_parent_cancelled?, if: :future?
	validate :check_end_date, if: :current?, on: :update
	validate :renewal_items_contract_type
	validate :renewal_items_limit, if: :software_contract?
	validate :default_renewal_item_deletion, if: :software_contract?, on: :update
	validate :assigning_deactivated_agent?, if: -> { User.current }

  before_save :set_end_date, :set_status, :set_cost
  before_save :check_and_update_license_count, if: -> { !Account.current.itam_powered_from_device42? && software_contract? }
  before_save :collect_custom_field_changes
  before_create :set_requester
  before_create :set_history_type
  before_create :populate_cf_defaults, if: :future?
  after_update :send_to_esv2_and_central, if: :saved_change_to_status?
  before_save :set_delegatee_id, if: :delegate_required?
  after_save :send_notification, if: :saved_change_to_status?
  after_save :create_or_update_renewal_item, :set_line_item_allocation_type, if: :software_contract?
  after_save :update_application_contract_value, if: -> { !Account.current.itam_powered_from_device42? && software_contract? }
  after_destroy :update_application_contract_value, if: -> { !Account.current.itam_powered_from_device42? && software_contract? }
  after_commit :check_approval_reminders, :trigger_parent_contract, if: :is_status_changed?

	alias_attribute :responder_id, :requester_id
  include Itil::SaveModelChanges

	# ["create", "update", "destroy"].each { |action|
	# 	skip_callback :commit, :after, "publish_#{action}_contract_to_rabbitmq".to_sym
	# }

	scope :approved, -> { 
    where(status: STATUS_KEYS_BY_TOKEN[:approved], history_type: [HISTORY_KEYS_BY_TOKEN[:current], 
      HISTORY_KEYS_BY_TOKEN[:future]]) 
  }
	scope :active, -> {
    where(status: STATUS_KEYS_BY_TOKEN[:active], history_type: HISTORY_KEYS_BY_TOKEN[:current])
  }
  scope :expired, -> {
    where(status: STATUS_KEYS_BY_TOKEN[:expired], history_type: HISTORY_KEYS_BY_TOKEN[:current])
  }

  scope :pending, -> {
    where(status: STATUS_KEYS_BY_TOKEN[:pending], history_type: [HISTORY_KEYS_BY_TOKEN[:current], 
      HISTORY_KEYS_BY_TOKEN[:future]])
  }
	
	has_custom_fields class_name: 'Cmdb::ContractTypeFieldData', discard_blank: false

  central_publishable central_target: :contract_renewal, blueprint: Contract::ContractRenewalBlueprint

  include ::Itil::Activities

	def custom_form
    @custom_form ||= ( contract ? contract.type : Account.current.contract_type_by_id(cntr_type.to_i))
	end

	def custom_field_aliases
		custom_form ? ( @custom_field_aliases ||= custom_form.contract_fields.map(&:name) ) : []
	end

  def custom_field_hash_v2
    fields = custom_form&.fields || []
    fields.each_with_object([]) do |cf, arr|
      arr.push({
        name: cf.name,
        column_name: cf.column_name,
        label: cf.label,
        value: custom_field["#{cf.name}"],
        type: cf.field_type.to_s
      })
    end
  end

	%w(draft pending approved rejected expired active cancelled pending_esign decline_esign esigned).each do |status|
		define_method("#{status}?") { |arg=nil| self.status == STATUS_KEYS_BY_TOKEN[status.to_sym] }
	end

	%w(history current future).each do |history|
		define_method("#{history}?") { |arg=nil| self.history_type == HISTORY_KEYS_BY_TOKEN[history.to_sym] }
	end

	%w(renewal extension).each do |type|
		define_method("#{type}?") { |arg=nil| self.renewal_type == RENEWAL_TYPE_TOKEN_OPTIONS[type.to_sym] }
	end

	%w(requester approver).each do |user|
		define_method("#{user}_name") { |arg=nil| self.send(user).try(:name) }
	end

	def approve
		return false unless has_valid_attr?
		self.errors.add(:base, 'Unable to set status.....') and return false unless process_approval
		action = ((self.approved?) ? "approved" : ((self.active?) ? "approved and activated" : "approved and set as expired" ))
		send_mailer(action)
		true
	end

	def reject reason = nil
		return false unless has_valid_attr?
		self.errors.add(:base, "Reason for rejection is blank.") and return false if reason.blank?
    	self.comments = reason
    	self.approval_processed_at = Time.zone.now
    	self.status = STATUS_KEYS_BY_TOKEN[:rejected]
    	self.save ? (send_mailer(:rejected) and return true) : (return false)
	end

	def esign_reject(comment_info = nil)
		self.errors.add(:base, "Contract's current status modified.") and return false if self.status != STATUS_KEYS_BY_TOKEN[:pending_esign]
		self.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:decline_esign]
		self.comments = comment_info[:reason]
		self.save ? (send_mailer(:decline_esign, comment_info[:decliner_name]) and return true) : (return false)
	end

  	def as_json(options={})
  		options[:methods] = methods_for_as_json unless options.has_key?(:methods)
  		options[:except] = [:account_id,:contract_id,:history_type,:approval_processed_at]
  		json_str = super(options)
  		json_str["contract_renewal"]
  	end
  	
	def renewal_type_name
		I18n.t(RENEWAL_TYPE_OPTIONS[self.renewal_type]) if self.renewal_type
	end

	def type_name
		self.renewal_type ? (self.renewal? ? "Contract Renewal " : "Contract Extension ") : "Contract "
	end

	def status_name
		self.future? ? renewal_status_name : I18n.t(STATUS_KEYS_BY_KEY[self.status])
	end

	def generate_activity_hash
		return {} if self.destroyed? || ( self.cancelled? && self.future? ) || self.disable_email
		parent_cntr = self.contract
	  	{ 	initial: {owner: User.current || account.system_user_from_cache, log_for: parent_cntr,
           					:activity_data => { :title => "'#{parent_cntr.to_s}'" } }.merge(self.approver_id ? get_en_string : get_no_approver_string),
		  	status: {owner: User.current || account.system_user_from_cache,
		    				:activity_data => { :title => "'#{parent_cntr.to_s}'", 'status' => status_name, 'type' => activity_renewal_type}.merge(
		    				delegator_or_delegatee_status?(self.status) ? {'eval_args' => {'delegator_name' => ['delegator_name', {'delegator_id' => self.approver_id}] } } : {}),
		    				:log_for => parent_cntr }.merge(get_status(self)) }
  	end
  	def expired_by_date?
  		self.end_date.nil? ? false : self.end_date.to_date < Time.zone.now.to_date
  	end
  	def active_by_date?
  		self.start_date.nil? || self.start_date < Time.zone.now
  	end
  	def process_approval(status_arg = nil, is_docusign_request = false)
  		status = status_arg || (expired_by_date? ? STATUS_KEYS_BY_TOKEN[:expired] : (active_by_date? ? STATUS_KEYS_BY_TOKEN[:active] : STATUS_KEYS_BY_TOKEN[:approved]))
  		begin
			ActiveRecord::Base.transaction do
				self.status = status
				self.disable_email = true if self.approved? && is_docusign_request
				notify_before = contract.notify_before? ? contract.notify_before : 0
      			future_notify = (end_date.to_date - notify_before) > Time.zone.now.to_date if end_date.present? # to set expiry_notified = false only when ( end date - contract is a future date)
      	if active? && contract.expiry_notified && future_notify
					self.contract.expiry_notified = false 
					self.contract.save!
				end
				if !(self.approved? || self.esigned?) && self.future?
					self.current_sibling.history_type = HISTORY_KEYS_BY_TOKEN[:history]
					self.current_sibling.status = STATUS_KEYS_BY_TOKEN[:expired]
					self.current_sibling.save!
					self.history_type = HISTORY_KEYS_BY_TOKEN[:current]
				end
				self.approval_processed_at = Time.zone.now unless status_arg
				self.save!
			end
		rescue => err
			self.status = STATUS_KEYS_BY_TOKEN[:pending]
			self.history_type = HISTORY_KEYS_BY_TOKEN[:future]
			NewRelic::Agent.notice_error(err)
			return false
		end
		return true
	end

	def cancel_renewal
		begin
			ActiveRecord::Base.transaction do
				self.status = STATUS_KEYS_BY_TOKEN[:cancelled]
				renewal_obj = self.future_sibling
				if renewal_obj && renewal_obj.approved?
					renewal_obj.status = STATUS_KEYS_BY_TOKEN[:cancelled] 
					renewal_obj.save!
				end
				self.save!
			end
		rescue => err
			NewRelic::Agent.notice_error(err)
			return false
		end
		return true
	end

	%w(current future).each do |type|
		define_method("#{type}_sibling") do |arg=nil|
			instance_variable_get("@#{type}_sibling") || instance_variable_set("@#{type}_sibling",
				Cmdb::ContractRenewal.where(["history_type = ? and contract_id = ? and account_id = ? ", 
					HISTORY_KEYS_BY_TOKEN[type.to_sym], contract_id, account_id]).first) if history_type != HISTORY_KEYS_BY_TOKEN[type.to_sym]
		end
	end

	def to_liquid
    	@renewal_drop ||= Contract::ContractRenewalDrop.new self
  	end

  	def url_protocol
  		account.url_protocol
  	end

  	def renewal_status_name
		status = STATUS_KEYS_BY_TOKEN.key(self.status).to_s
		renewal_type = RENEWAL_TYPE_TOKEN_OPTIONS.key(self.renewal_type).to_s
		I18n.t("cmdb.renewal_type.#{renewal_type}.#{status}")
	end

	def delegatee_name
  		self.delegatee.name if self.delegatee_id
  	end

  	def send_notification
  		return unless notifiable?
		email_notification = contract.workspace.email_notifications.find_by(notification_type: Itil::EmailNotificationConstants::CONTRACT_SUBMIT_NOTIFICATION)
		Itil::Notifier.send_with_sidekiq(:contract_submit_notification, self, email_notification)
		Itil::Notifier.send_with_sidekiq(:contract_submit_notification_delegatee, self) if delegatee_id
	end

	def notifiable?
		pending? && approver && approver.agent?
	end

	def parse_model_changes(_changes)
		_changes[:approver_name] = [Enrichment::Constant::DONT_CARE_VALUE, _changes[:approver_name]] if _changes[:approver_name]
		_changes[:approver_id] = [Enrichment::Constant::DONT_CARE_VALUE.to_i, _changes[:approver_id]] if _changes[:approver_id]
    _changes[:delegatee_id] = [Enrichment::Constant::DONT_CARE_VALUE, delegatee_id] if delegatee_id
    (_changes[:total_cost] = _changes[:cost].last.to_f.round(2)) and _changes.delete(:cost) if _changes[:cost] && (_changes[:cost].last.present? || _changes[:cost].first.present?)
    _changes[:license_count] = _changes[:license_count].last if _changes[:license_count]
    _changes[:status] = _changes[:status].map { |sts| construct_status_change(sts) } if _changes[:status]
    _changes[:approved_date] = _changes[:approval_processed_at] if _changes[:approval_processed_at]
    _changes
	end

	def status_hash
    { id: status, name: STATUS_TOKENS_BY_KEY[status] }
	end

	def renewal_items_hash_v2
      renewal_items.map do |renewal_item|
				payload = {
					id: renewal_item.id,
					item_name: renewal_item.name,
					pricing_model: PRICING_MODEL_TOKEN_BY_KEYS[renewal_item.pricing_model],
					cost: renewal_item.cost.to_f,
					comments: renewal_item.comments,
					count: renewal_item.item_count,
					created_at: renewal_item.created_at,
					updated_at: renewal_item.updated_at
				}
				if renewal_item.item_count.nil?
					payload[:count] = "unlimited"
				end
				payload
			end
	end

	def push_deleted_contract_type_fields_to_central(deleted_custom_fields)
		params = collect_properties_v2
		params[:event_uuid] = generate_event_id
		custom_field_model_changes = deleted_custom_fields.each_with_object({}) { |deleted_field, result|  result[deleted_field['column_name']] = [Enrichment::Constant::DONT_CARE_VALUE, nil] }
		params[:central_changes][:model_changes] = { custom_fields: custom_field_model_changes }
		central_obj = FreshpipeServices::PushToCentral.new(:central_v2)
		central_obj.build_payload(params)
		central_obj.payload[:payload][:model_properties][:custom_fields].concat(deleted_custom_fields)
		central_obj.payload[:skip_payload_building] = true
		central_obj.perform(central_obj.payload)
	end

	def approval_privilege?
	   [approver_id, delegatee_id].include?(User.current.id)
	end

  	private

    def construct_status_change(status_id)
      return Enrichment::Constant::DONT_CARE_VALUE unless status_id
      { id: status_id, name: STATUS_TOKENS_BY_KEY[status_id] }
    end

	def is_parent_cancelled?
		self.errors.add(:base, "Parent contract has been terminated! ") if self.current_sibling.cancelled?
	end

	def check_end_date
		self.errors.add(:base, I18n.t("cmdb.contract.invalid_end_date")) if self.end_date_changed? && self.future_sibling && self.future_sibling.start_date && ((self.end_date.blank?) || (self.end_date.present? && self.end_date > self.future_sibling.start_date))
	end

	def renewal_items_contract_type
		errors.add(:base, I18n.t('cmdb.contract.invalid_type_for_line_items')) if !software_contract? && renewal_items.present?
	end

	def renewal_items_limit
		errors.add(:base, I18n.t("cmdb.contract.maximum_line_items_reached")) if renewal_items.reject(&:marked_for_destruction?).size > MAXIMUM_ALLOWED_RENEWAL_ITEMS
	end

	def default_renewal_item_deletion
		errors.add(:base, I18n.t("cmdb.contract.cannot_delete_default_line_item")) if renewal_items.detect { |item| item.marked_for_destruction? && item.allocation_type == ALLOCATION_TYPE.key(:limit_users) }
	end

	def set_requester
		self.requester = (User.current || account.system_user_from_cache) if !requester
	end

	def set_line_item_allocation_type
		renewal_items.first.update_attribute(:allocation_type, ALLOCATION_TYPE.key(:limit_users)) if renewal_items.present?
	end

	def has_valid_attr?
		self.errors.add(:base, I18n.t('cmdb.contract.status_modified')) and return false if self.status != STATUS_KEYS_BY_TOKEN[:pending]
		self.errors.add(:base, I18n.t('cmdb.contract.unauthorized_user')) and return false if [self.approver_id,self.delegatee_id].exclude?(User.current.id)
		true
	end

	def get_en_string
		status = self.expired? ? "expired_" : ""
		renewal_type = self.renewal_type ? RENEWAL_TYPE_TOKEN_OPTIONS.key(self.renewal_type).to_s : "new_item"
		{ 	:description => "itil.activities.contract.#{status}#{renewal_type}.long", 
			:short_desc => "itil.activities.contract.#{status}#{renewal_type}.short" }
	end

	# Extension without approver will be directly extended, so modified the activity log accordingly.
	def get_no_approver_string
		status = self.renewal_type ? "approved_#{RENEWAL_TYPE_TOKEN_OPTIONS.key(self.renewal_type).to_s}" : "new_item"
		{ 	:description => "itil.activities.contract.#{status}.long",
			:short_desc => "itil.activities.contract.#{status}.short" }
	end

	def get_status(renewal)
		status = STATUS_KEYS_BY_TOKEN.key(renewal.status).to_s
		delegator_or_delegatee_status?(renewal.status) ? status.concat('_delegatee') : ''
		{ 	:description => "itil.activities.contract.#{status}.long", 
			:short_desc => "itil.activities.contract.#{status}.short" }
	end

	def delegator_or_delegatee_status?(status)
		([STATUS_KEYS_BY_TOKEN[:approved],STATUS_KEYS_BY_TOKEN[:active],STATUS_KEYS_BY_TOKEN[:rejected]].include?(status) && (User.current.try(:id) == self.delegatee_id))
	end

  	def set_end_date
		self.end_date = end_date.end_of_day if model_changes.include?(:end_date) &&  end_date.present?
  	end

  	def set_status
  		self.status ||= STATUS_KEYS_BY_TOKEN[:draft]
  		if self.current? && self.draft?
			self.status = (expired_by_date? ? STATUS_KEYS_BY_TOKEN[:expired] : ((active_by_date? && self.approver_id.nil?) ? STATUS_KEYS_BY_TOKEN[:active] : STATUS_KEYS_BY_TOKEN[:draft]))
		end
  	end

	def populate_cf_defaults
		fhash = {}
		chash = self.current_sibling ? self.current_sibling.flexifield.try(:attributes) : nil
		# populate values for all custom fields from current_data
		fields_to_populate = custom_form.contract_fields.map(&:column_name)
		fields_to_populate -= custom_form.contract_renewal_fields.map(&:column_name) if renewal? && !renewal_schedule

		fields_to_populate.each {|f| fhash[f] = chash[f] }
		flexifield.attributes= fhash
	end

	def set_history_type
		self.history_type ||= HISTORY_KEYS_BY_TOKEN[:current]
	end

  def collect_model_changes
    begin
      @model_changes ||= {}
      @model_changes[:custom_fields] = @custom_field_changes
      super()
      @central_changes.merge!({ approver_id: approver&.id, approver_name: approver&.name })
      if transaction_include_any_action?([:update])
        if status_changed? and [Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:approved], Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:rejected]].include?(self.status) and ( !self.delegatee_id.blank?  && self.account.features_included?(:delegate_approvals) )
          @central_changes.update({
            :delegatee => {
              id: self.delegatee_id,
              name: self.delegatee.name
            }
          })
        end
      end
    rescue => e
      NewRelic::Agent.notice_error(e)
      @central_changes = nil
    end
  end

  def collect_custom_field_changes
    @custom_field_changes = {}.tap do |hsh|
      flexifield.changes.except('account_id', 'contract_type_id').each do |ff_col_name, ff_changes|
        hsh[to_ff_alias(ff_col_name)] = ff_changes
      end
    end
  end

	def send_mailer(action, recipient_name=nil)
		if :decline_esign.eql? action
			Itil::Notifier.send_with_sidekiq(:docusign_contract_notification, self, recipient_name)
		else
			email_notification = contract.workspace.email_notifications.find_by(notification_type: Itil::EmailNotificationConstants::CONTRACT_APPROVAL_NOTIFICATION)
			Itil::Notifier.send_with_sidekiq(:contract_approval_notification, self, email_notification, action.to_s)
		end
	end

	def activity_renewal_type
		return I18n.t('cmdb.contract.default') if self.cancelled? && self.current?
		self.renewal_type ? I18n.t(RENEWAL_TYPE_OPTIONS[self.renewal_type]) : I18n.t('cmdb.contract.default')
	end

	def set_delegatee_id
		self.delegatee_id = Itil::Delegation.current_delegation(self.approver_id).try(:delegatee_id)
  	end

  	def delegate_required?
		self.status == STATUS_KEYS_BY_TOKEN[:pending] && self.approver_id && !self.delegatee_id && account.features_included?(:delegate_approvals)
  	end  	

  	def methods_for_as_json
			methods_for_json = [:approver_name, :requester_name, :status_name, :renewal_type_name, :delegatee_name, :custom_field]
			methods_for_json << :renewal_items if software_contract?
			methods_for_json
  	end

  	def set_cost
  		self.cost = 0 unless self.cost
  	end

    def is_status_changed?
      model_changes.key?(:status)
    end

	def assigning_deactivated_agent?
		if approver_id_changed? && self.approver_id && self.account.deactivated_agents_from_cache.detect { |agent| agent.user_id == self.approver_id }.present?
			self.errors.add(:approver_id, I18n.t("js_translations.deactivation.agent_msg"))
		end
	end

	def software_contract?
		contract_type == TYPE_KEYS_BY_TOKEN[:software]
	end

	def check_and_update_license_count
		renewal_item = renewal_items.first
		new_license_count = license_count_changed? ? license_count : renewal_item&.item_count
		errors.add(:base, I18n.t('js_translations.cmdb.license_count_less_than_allocated_error_msg', users_count: contract.allocated_users_count)) and return false if new_license_count && new_license_count < contract.allocated_users_count
		self.license_count = new_license_count unless license_count_changed?
		return unless renewal_item && license_count_changed? && !renewal_item.new_record? # in auto_renew renewal_item is newly built with existing data
		renewal_item.item_count = new_license_count
		renewal_item.save
	end

	def create_or_update_renewal_item
		renewal_item = renewal_items.first
		return if renewal_item
		renewal_item = renewal_items.new
		renewal_item.pricing_model = PRICING_MODEL_KEYS_BY_TOKEN[:fixed]
		renewal_item.cost = cost
		renewal_item.item_count = license_count
		renewal_item.save
	end

  def trigger_parent_contract
    # to capture is_renewed property of contract
    contract.update({ updated_at: Time.now.utc }) if renewal? && model_changes[:status].last == STATUS_KEYS_BY_TOKEN[:approved]
	end

	def update_application_contract_value
		contract.cmdb_application&.update_contract_value
	end
end
