class OnboardingRequest < ApplicationRecord 
  include JwtUtil
  alias :jwtutil_generate_jwt_token :generate_jwt_token
  include OnboardingInvite
  include RedisDisplayId::Enabler
  include FormatDates
  include Support::EmployeeOnboarding::RequestHelper
  include Itil::ApprovalReminderMethods
  include SupportOnboardingFormservMethods
  include ::UtilityConcerns::CentralService
  include BusinessHoursCalculation
  include ::EobConcerns::CentralPublish
  include ::EobConcerns::ListViewMethods
  include LiquidTemplateSafeRenderer
  self.table_name = "onboarding_requests"
  self.primary_key = :id
  
  belongs_to_account 
  belongs_to :requester, class_name: 'User'
  belongs_to :ticket, class_name: 'Helpdesk::Ticket', foreign_key: 'ticket_id'
  has_many :actor_data, class_name: 'OnboardingData', as: :requestable, dependent: :destroy
  has_many :major_minor_tickets, class_name: 'Helpdesk::MajorMinorTicket', primary_key: :ticket_id, foreign_key: :major_ticket_id, inverse_of: :onboarding_requests
  has_many :child_tickets, class_name: 'Helpdesk::Ticket', through: :major_minor_tickets, source: :minor_ticket

  accepts_nested_attributes_for :actor_data
  alias_attribute :initiator, :requester_id
  attr_accessor :resp_changed_actor_id
  before_create :valid_actors
  
  enable_redis_display_id key_proc: Proc.new {"#{$redis_namespace}:#{Redis::RedisKeys.key(:onboarding_request_display_id, Account.current.id)}"}, 
                          column: :display_id
  
  after_commit :email_invite, on: :create
  before_save :validate_cancellation, if: :cancelled?
  before_create :set_delegatee_id, if: :delegate_required?
  before_create :set_created_by

  after_save :check_approval_reminders_eob

  after_commit :create_ticket, if: :all_responded?
  before_save :set_status_changed_at, :set_closed_at

  scope :visible_to_user, -> (current_user, created_by = nil) do
     return if created_by == CREATED_BY_ALL && current_user.admin_tasks
     where(requester_id: current_user.id)
  end

  scope :awaiting_information, lambda { |current_user, created_by = nil|
    where("ticket_id is null AND status = ?", STATUS[:awaiting]).visible_to_user(current_user, created_by)
  }
  scope :ticket_inprogress, lambda { |current_user, created_by = nil|
    where("ticket_id is not null AND status = ?", STATUS[:in_progress]).visible_to_user(current_user, created_by)
  }
  scope :ticket_closed, lambda { |current_user, created_by = nil|
    where("ticket_id is not null AND status = ?", STATUS[:closed]).visible_to_user(current_user, created_by)
  }

  scope :all_waiting, lambda {
    where("ticket_id is null AND status = ?", STATUS[:awaiting])
  }

  central_publishable central_target: :onboarding_request, blueprint: EmployeeOnboarding::RequestBlueprint, on: %i[create update destroy]

  class << self
    def as_blueprint(options = {})
      default_options = { root: :onboarding_requests }
      EmployeeOnboarding::RequestBlueprint.render_as_json(where(nil), default_options.merge(options))
    end
  end

  def actor_data_attributes=(attributes)
    actor_form_data = self.actor_data.build
    actor_form_data.actor_id = attributes[:actor_id]
    actor_form_data.field_data = attributes[:field_data]
    actor_form_data.item_data = attributes[:item_data]
  end

  STATUS.each do |status_name,status_id|
    define_method("#{status_name}?") do 
      status == status_id
    end
  end

  def actors_resp_status # added as the column is converted to Varchar(255)
    self[:actors_resp_status].to_i
  end
  # EOB GA - cleanup request_data getter setter

  def request_data
    @request_data ||= read_attribute(:request_data) ? read_attribute(:request_data).symbolize_keys : {}
  end
  
  def request_data=(def_fields)
    req_details = {}
    def_fields.each do |field|
      req_details.merge!(field) and next if field.key?(:actors)
      req_details[field[:name].to_sym] = format_field(field)[:value]
    end
    write_attribute(:request_data, req_details)
  end

  def placeholders_hash(actor_id = INITIATOR)
    return unless (filled_actor_data = filled_actor_data(actor_id))
    field_hash = filled_actor_data.field_info
    f_hash = {}
    field_hash.each do |field|
      f_hash[field[:name]] = field[:value]&.is_a?(Array) ? field[:value]&.join(', ') : sanitize_custom_url(field) if WHITELISTED_PLACEHOLDER_FIELD_TYPES.include?(field[:type])
    end
    filled_actor_data&.field_data.select do |data|
      data = data.with_indifferent_access
      data if data['type'].eql?(CustomFields::Constants::CUSTOM_FIELD_PROPS[:custom_date][:type]) && data['value'].present?
    end.each do |field|
      field = field.with_indifferent_access
      f_hash["#{field['name']}_iso"] = convert_date_to_iso(field)
    end
    filled_actor_data&.field_data&.select do |data|
      data = data.with_indifferent_access
      data if data['options_meta'].present?
    end.each do |field|
      field = field.with_indifferent_access
      field['options_meta'].select { |data| data if data['type'].eql?(CustomFields::Constants::CUSTOM_FIELD_PROPS[:custom_date][:type]) && data['value'].present? }.each do |sub_field|
        f_hash["#{sub_field['name']}_iso"] = convert_date_to_iso(sub_field)
      end
      field['options_meta'].select { |data| data if ServiceForm::LOOKUP_FIELD_KEYS.include?(data['type']) }.each do |sub_field|
        sub_field = sub_field.with_indifferent_access
        ids = sub_field['value']&.is_a?(Array) ? sub_field['value'].map(&:to_i) : sub_field['value']&.to_i
        f_hash["#{sub_field['name']}_id"] = ids&.is_a?(Array) ? ids&.join(', ') : ids
        f_hash["#{sub_field['name']}_email"] = Account.current.all_users.where(id: ids)&.pluck(:email)&.join(', ') if LookupFields::Constants::USER_LOOKUP_DATASOURCES.include?(sub_field['datasource']&.to_i) && ids.present?
      end
    end
    filled_actor_data&.field_data&.select { |data| data if ServiceForm::LOOKUP_FIELD_KEYS.include?(data[:type]) }.each do |field|
      field = field.with_indifferent_access
      ids = field['value']&.is_a?(Array) ? field['value'].map(&:to_i) : field['value']&.to_i
      f_hash["#{field['name']}_id"] = ids&.is_a?(Array) ? ids&.join(', ') : ids
      f_hash["#{field['name']}_email"] = Account.current.all_users.where(id: ids)&.pluck(:email)&.join(', ') if LookupFields::Constants::USER_LOOKUP_DATASOURCES.include?(field['datasource']&.to_i) && ids.present?
    end
    refactor_placeholders(f_hash)
  end

  def sanitize_custom_url(field)
    (field[:type] == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_url]) ? RailsFullSanitizer.sanitize(field[:value]) : field[:value]
  end

  def convert_date_to_iso(field)
    date_and_time = CustomDateTimeHandler.without_translation(option: field['options'], value: field['value'])
    return '' unless date_and_time.is_a?(Array)
    date = default_date_format(date_and_time[0])
    field_value = field['options'].eql?('date_only') ? date : Time.zone.parse("#{date} #{date_and_time[1]}")
    BaseDrop.new({}).date_in_iso(field_value)
  end

  def request_title(template_title = nil)
    return ticket.subject if ticket&.subject

    template_title ||= EmployeeOnboardingTemplate.parent_template.name
    render_placeholders_with_fallback(template_title, placeholders_hash)
  end

  def decorated_initator_data(lookup_meta)
    f_hash = {}
    data_hash = stakeholder_actor_data(INITIATOR).field_info_with_lookup_meta(lookup_meta)
    data_hash[:fields].each do |field|
      f_hash[field[:name]] = field[:value]
    end
    {fields: f_hash , lookup_values: data_hash[:lookup_values]}.compact
  end

  def fetch_request_fields
    f_hash = {}
    active_actor_ids.each do |actor_id|
      actor_onboarding_data = stakeholder_actor_data(actor_id)
      next if actor_onboarding_data.blank?
      data_hash = actor_onboarding_data.field_info_with_lookup_meta(true)
      lookup_values = data_hash[:lookup_values]
      data_hash[:fields].each do |field|
        next if actor_field?(field[:name]) || excluded_field_type?(field[:type])
        if [ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint], ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup]].include?(field[:type])
          value = lookup_values[field[:name]].blank? ? nil : get_request_field_value(field, lookup_values)
        else
          value = field[:value]
        end
        f_hash[field[:name]] = unescape_value(value)
      end
    end
    f_hash.compact
  end

  def unescape_value(field_value)
    if field_value.is_a?(Array)
      field_value.compact.map { |value| CGI.unescapeHTML(value) }
    elsif field_value.is_a?(String)
      CGI.unescapeHTML(field_value)
    else
      field_value
    end
  end

  # EOB GA - to cleanup
  def reporting_manager
    form_data = onb_form.form_data
    # request data retrieval will be removed in GA
    if form_data.key?(:approvals)
      rm_field = onb_form.reporting_manager_field
      if rm_field
        if rm_field.casecmp('initiator'.freeze).zero?
          account.users.find_by(id: requester_id)
        else
          val = initiator_data.value_by_field(rm_field)
          retrieval_attr = initiator_data.lookup_field?(rm_field) ? 'id' : 'email'
          account.users.find_by(retrieval_attr => val) # Std hash format a: val won't work here
        end
      end
    else
      reporting_manager_id = request_data[:reporting_manager].to_i
      account.users.find_by(id: reporting_manager_id)
    end
  end

  # EOB GA - to cleanup
  def department_id
    form_data = onb_form.form_data
    # form field name is used instead of dept_id
    # request data retrieval will be removed in GA
    if form_data.key?(:approvals)
      dept_field = onb_form.department_field
      initiator_data.value_by_field(dept_field) if dept_field
    else
      request_data[:department_name]
    end
  end

  def actors_details_hash
    request_data[:actors]
  end

  def form_filled?(actor_id) #true for invalid actors to block form submission invites
    actor = ACTORS_BY_KEY[actor_id]
    status = response_status(actor_id)
    form_filled_out = filled_actor_data(actor_id).present?
    return (status && !form_filled_out) ? nil : status
  end

  def initiator_data
    filled_actor_data(INITIATOR)
  end

  def to_liquid
    @onboarding_request ||= OnboardingRequestDrop.new(self)
  end

  def filled_actor_data(actor_id)
    actor_data.find_by(actor_id: actor_id)
  end

  def stakeholder_actor_data(actor_id)
    actor_data.detect { |data| data.actor_id.eql?(actor_id) }
  end

  #OR the existing bitmask with new
  def set_actor_resp_status(actor_id)
    self.actors_resp_status |= get_dynamic_bit_mask_value(actor_id: actor_id)
    self.resp_changed_actor_id = actor_id
    self.save
  end

  def self.find_by_param(token,account)
    where(display_id: token, account_id: account.id).first || raise(ActiveRecord::RecordNotFound)
  end
  
  def to_param 
    display_id ? display_id.to_s : nil
  end
  
  def send_reminder(actor_id)
    send_email_invite(self, [actor_id], :reminder) unless form_filled?(actor_id)
  end

  def hr # need to removed during GA cleanup
    initiator
  end

  def actors_response_info
    actor_info_hash = get_actors_info
    onb_form.active_users.each_with_object({}) do |actor_hash, response_info|
      response_info[actor_hash[:name]] = {}
      response_info[actor_hash[:name]][:email] = actor_info_hash[actor_hash[:id]].try(:[], :email)
      response_info[actor_hash[:name]][:name] =  actor_info_hash[actor_hash[:id]].try(:[], :name)
      response_info[actor_hash[:name]][:response_status] = api_response_status(actor_hash[:id])
    end
  end

  def onb_tkt_display_id
    ticket&.display_id
  end

  def email_form
    onb_form
  end

  def status_name
    I18n.t("support.employee_onboarding.index.onboarding_ticket_status.#{STATUS_BY_KEY[status]}")
  end

  def status_id
    status
  end

  def closeable_status?
    in_progress?
  end

  def cancellable_status?
    awaiting? || in_progress?
  end

  def custom_field_hash
    custom_fields_payload = []
    value_hash = construct_field_value_hash
    active_actor_ids.each do |actor_id|
      actor_form_data = account.employee_onboarding_form.actor_form(actor_id)
      custom_field_hash_util(actor_form_data.fields, value_hash, custom_fields_payload) if actor_form_data.present?
    end
    custom_fields_payload
  end

  def delegatee_id(actor_id)
    request_data[:actors].try(:[], actor_id.to_s).try(:[], "delegatee_id")
  end

  def stakeholders_info
    return [] unless awaiting_status?
    resp = []
    actors_hash = account.employee_onboarding_form.actors
    actor_onboarding_data = filled_actor_data(INITIATOR)
    process_active_actors(actors_hash, actor_onboarding_data, resp)
    resp
  end

  private

  def awaiting_status?
    STATUS_BY_KEY[status] == :awaiting
  end

  def process_active_actors(actors_hash, actor_onboarding_data, resp)
    (active_actor_ids - [INITIATOR]).each do |actor_id|
      approval_status = form_filled?(actor_id)
      next if approval_status.nil? || approval_status
      user_name = actors_hash[actor_id]
      process_actor_data(actor_id, user_name, actor_onboarding_data, resp, actors_hash)
    end
  end

  def process_actor_data(actor_id, user_name, actor_onboarding_data, resp, actors_hash)
    actor_result_hash = fetch_actor_details(actor_id, actor_onboarding_data, user_name)
    resp << {
      id: actor_id.to_i,
      actor_name: actors_hash[actor_id],
      created_at: created_at,
      user_details: actor_result_hash[:user_details],
      delegatee_details: actor_result_hash[:delegatee_details]
    }
  end

  def fetch_actor_details(actor_id, actor_onboarding_data, user_name)
    return { user_details: {id: nil, name: user_name}}  if actor_onboarding_data.blank?
    actor_value_hash = actor_onboarding_data.field_data.select { |data| data['name'].eql?("actor_#{actor_id}") }&.first
    return { user_details: {id: nil, name: user_name}} if actor_value_hash.blank?
    fetch_stakeholder_details(actor_value_hash, actor_id)
  end

  def fetch_stakeholder_details(actor_value_hash, actor_id)
    actor_result_hash = {}
    options = {}
    actors_hash_value_id = actor_value_hash['value'].to_s.match(/\A\d+\z/) ? actor_value_hash['value'].to_i : 0
    actors_id = (actors_hash_value_id > 0) ? actors_hash_value_id : account.all_users.find_by(email: actor_value_hash['value'])&.id
    return { user_details: { id: nil, name:  nil, email: actor_value_hash['value'], is_deleted: nil }} if actors_id.blank? # non-lookup external and non-lookup internal forgotten
    options[:stakeholder_id] = actors_id
    delegatee_id = request_data[:actors].try(:[], actor_id.to_s).try(:[], 'delegatee_id')
    options[:delegatee_id] = delegatee_id if delegatee_id.present?
    delegatee, stakeholder = user_records(options)
    # usr_info.present? will be false after 30 days of forgotton user and deactivated uses will still be available. ex User_name (Deactivated)
    { user_details: stakeholder, delegatee_details: delegatee }.each do |usr_info_key, usr_info|
      actor_result_hash[usr_info_key] = usr_info.present? ? { id: usr_info.id, name:  usr_info.deactivated_name_with_crown, email: usr_info.email, is_deleted: usr_info.deleted } : nil
    end
    actor_result_hash
  end

  def user_records(options = {})
    usr_hash = account.all_users.where(id: [options[:delegatee_id], options[:stakeholder_id]].compact).index_by(&:id)
    [usr_hash[options[:delegatee_id]], usr_hash[options[:stakeholder_id]]]
  end

  def api_response_status(actor_id) # this dont need to change
    if filled_actor_data(actor_id).present?
      I18n.t('general.completed')
    elsif response_status(actor_id)
      I18n.t('general.auto_approved')
    else
      I18n.t('general.pending')
    end
  end
  
  def response_status(actor_id)
    bitmask = get_dynamic_bit_mask_value(actor_id: actor_id)
    actor_id ? actors_resp_status & bitmask != 0 : true
  end

  def get_dynamic_bit_mask_value(actor_id:)
      2**(actor_id - 1)
  end

  def actors_bit_mask_sum(actors)
    actors.map { |actor_id| 2**(actor_id - 1) }.inject(0, :|)
  end
  
  def all_responded?
    return true if in_progress?
    bit_mask_sum = (actors_bit_mask_sum(active_actor_ids))
    actors_resp_status & bit_mask_sum == bit_mask_sum
  end

  def validate_cancellation
    errors.add(:base, I18n.t('support.employee_onboarding.flash_msg.cancel_validate')) and return false unless status_was.in?(CANCELLABLE_STATUS)
  end

  def valid_actors
    no_form_bitmask = ACTORS_BOOLEAN_BITMASK[:initiator]
    @valid_actors  = []
    actors = active_actor_ids - [INITIATOR]
    actors.each do |actor_id|
      @valid_actors.push(actor_id)
    end
    self.actors_resp_status = no_form_bitmask
  end

  # Function to accomodate future refatoring of the raw hash for Placeholders usage
  def refactor_placeholders(placholder_hash)
    placholder_hash["date_of_joining"] = placholder_hash.delete("doj")
    placholder_hash['date_of_joining_iso'] = placholder_hash.delete("doj_iso") if placholder_hash['doj_iso'].present?
    placholder_hash
  end

  def onb_form
    @onb_form ||= account.employee_onboarding_form
  end

  def active_actor_ids
    @active_actors ||= onb_form.active_actor_ids
  end

  def email_invite
    send_email_invite self,@valid_actors if @valid_actors.present?
  end

  def create_ticket
    SidekiqWorker.enqueue(EmployeeOnboardingWorker, {onboarding_req_id: id }) unless ticket_id
  end

  def check_approval_reminders_eob
    if transaction_include_any_action?([:create]) || (saved_change_to_status? && status == FormService::EmpOnboardingConstants::STATUS[:cancelled])
      valid_actors if @valid_actors.blank?
      @valid_actors.each do |actor_id|
        check_approval_reminders({actor_id: actor_id})
      end
    elsif saved_change_to_actors_resp_status?
      check_approval_reminders({actor_id: resp_changed_actor_id})
    end
  end

  def delegate_required?
    account.features_included?(:delegate_approvals) && !account.skip_delegate_eob_eof?
  end

  def set_delegatee_id
    request_data[:actors].each do |actor_id, actor_data|
      next if actor_id.to_i == INITIATOR
      user_id = actor_data["value"].is_a?(Integer) ? actor_data["value"] : account.users.find_by(email: actor_data["value"])&.id
      delegatee_id = Itil::Delegation.current_delegation(user_id)&.delegatee_id if user_id.present?
      actor_data["delegatee_id"] = delegatee_id if delegatee_id
    end
  end

  def construct_field_value_hash
    field_value_hash = {}
    active_actor_ids.each do |actor_id|
      actor_onboarding_data = filled_actor_data(actor_id)
      construct_field_value_hash_util(actor_onboarding_data.field_data, field_value_hash) if actor_onboarding_data.present?
    end
    field_value_hash
  end

  def set_status_changed_at
    self.status_changed_at = Time.zone.now if status_changed_at.blank? || changes.key?(:status)
  end

  def set_closed_at
    self.closed_at = Time.zone.now if changes.key?(:status) && changes[:status][1] == STATUS[:closed]
  end

  def set_created_by
    self.created_by = User.current.id
  end

  def collect_model_changes_v2
    super()
    status_changes = @central_changes[:status]
    if status_changes.present?
      from_status = STATUS_NAMES[STATUS_BY_KEY[status_changes[0]]]
      to_status = STATUS_NAMES[STATUS_BY_KEY[status_changes[1]]]
      @central_changes[:status] = [from_status, to_status]
    end
    @central_changes.except!(:request_data)
    @central_changes.except!(:actors_resp_status)
  end
end
