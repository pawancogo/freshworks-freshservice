# encoding: utf-8
#Well, it is not a sexy name, but everything else is taken by business_time plugin.

class BusinessCalendar < ApplicationRecord

  self.primary_key = :id
  
  include MemcacheKeys
  include ::SupportPortalCacheUpdation
  include Workspace::ModelMethods
  include ::InstanceManagementConcerns::SandboxConcern
  include ::InstanceManagementConcerns::ApiNameGenerator
  include ::InstanceManagement::ConfigurationConcern
  include ::UtilityConcerns::CentralService

  serialize :business_time_data
  serialize :holiday_data
  
  after_find :set_business_time_data
  after_create :set_business_time_data
  
  #business_time_data has working days and working hours inside.
  #for now, a sporadically structured hash is used.
  #can revisit this data model later...
  belongs_to_account
  belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id
  has_many :groups, class_name: 'Group', inverse_of: :business_calendar
  has_many :business_calendar_policies, dependent: :destroy, inverse_of: :business_calendar
  has_many :work_schedules

  before_create :set_default_version, :valid_working_hours?

  handle_record_not_unique(index: 'index_on_acc_id&name&ws_id', message: { name: :taken })
  validate :validate_name_uniqueness, on: [:create, :update]
  validate :check_bh_limit, on: :create

  after_save :destroy_associated_policies, if: :deleted?
  after_commit :clear_cache, on: :update
  after_commit :sync_ocs_business_calendar, on: [:update, :destroy], if: :sync_ocs_default_or_group_business_calendar?
  after_commit :handle_after_commit_callbacks, on: [:update, :destroy]
  after_commit :update_api_name, on: [:update], if: :deleted?

  accepts_nested_attributes_for :business_calendar_policies
  validates_presence_of :time_zone, :name

  scope :default, -> { where(is_default: true) }
  scope :order_by_position, -> { order(:is_default, :position) }
  scope :non_default, -> { where(is_default: false) }
  scope :active, -> { where(deleted: false) }

  xss_sanitize only: [:name, :description]

  handle_sandbox_operation
  populate_api_name api_name_generator: ->(instance) { api_name_formator(instance.name) }

  #needed for upgrading business_time_data - Abhinav
  BUSINESS_TIME_INFO = [:fullweek, :weekdays] 
  WORKING_HOURS_INFO = [:beginning_of_workday, :end_of_workday]

  central_publishable central_target: :business_hour, blueprint: BusinessCalendarBlueprint

  #migration code ends

  TIME_LIST =[  "1:00" , "1:30" , "2:00" , "2:30" , "3:00" , 
                "3:30" , "4:00" , "4:30" , "5:00" , "5:30" ,
                "6:00" , "6:30" , "7:00" , "7:30" , "8:00" , 
                "8:30" , "9:00" , "9:30" , "10:00" , "10:30" , 
                "11:00" ,"11:30" ,"12:00", "12:30" 
              ]

  HR_24_TIME_LIST =[  "0:00" , "0:30" , "1:00" , "1:30" , "2:00" , "2:30" , "3:00" ,
                      "3:30" , "4:00" , "4:30" , "5:00" , "5:30" , "6:00" , "6:30" , 
                      "7:00" , "7:30" , "8:00" , "8:30" , "9:00" , "9:30" , "10:00" , 
                      "10:30" , "11:00" ,"11:30" ,"12:00", "12:30", "13:00", "13:30", 
                      "14:00", "14:30", "15:00", "15:30", "16:00", "16:30", "17:00", 
                      "17:30", "18:00" ,"18:30" ,"19:00", "19:30", "20:00", "20:30", 
                      "21:00", "21:30", "22:00", "22:30", "23:00", "23:30"
                    ]

  HOLIDAYS_SEED_DATA =[ ["Jan 16", "Birthday of Martin Luther King Jr"], 
                        ["Feb 20", "Washington’s Birthday"], 
                        ["May 28", "Memorial Day"],
                        ["Jul 04", "Independence Day"],
                        ["Sep 03", "Labor Day"],
                        ["Oct 08", "Columbus Day"],
                        ["Nov 11", "Veterans Day"],
                        ["Nov 22", "Thanksgiving Day"],
                        ["Dec 25", "Christmas Day"],
                        ["Jan 01", "New Year’s Day"]  ]
   
  DEFAULT_SEED_DATA = {
    :working_hours => { 1 => {:beginning_of_workday => "8:00 am", :end_of_workday => "5:00 pm"},
                        2 => {:beginning_of_workday => "8:00 am", :end_of_workday => "5:00 pm"},
                        3 => {:beginning_of_workday => "8:00 am", :end_of_workday => "5:00 pm"},
                        4 => {:beginning_of_workday => "8:00 am", :end_of_workday => "5:00 pm"},
                        5 => {:beginning_of_workday => "8:00 am", :end_of_workday => "5:00 pm"}
                      },
    :weekdays => [1, 2, 3, 4, 5],
    :fullweek => false
  }  

  WEEKDAY_HUMAN_LIST = [ "sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]

  WEEKDAY_ABBREVIATED_LIST = { 0 => 'Su', 1 => 'M', 2 => 'T', 3 => 'W', 4 => 'Th', 5 => 'F', 6 => 'Sa' }
  
  acts_as_list scope: [:account_id, :workspace_id] # need to clean this up - Mohana

  alias_attribute :title, :name

  # setting correct timezone and business_calendar based on the context of the ticket getting updated
  # skip_matching_evaluation(true) -> in central push event matching calendar evaulation is not required for a ticket
  def self.execute(group, evaluate_on = nil, skip_matching_evaluation = false)
    _curr_time_zone = Time.zone
    set_time_zone(group, evaluate_on, skip_matching_evaluation)

    yield
  rescue => e
    NewRelic::Agent.notice_error(e)
  ensure
    Thread.current[TicketConstants::BUSINESS_HOUR_CALLER_THREAD] = nil
    Time.zone = _curr_time_zone
  end

  def self.set_time_zone(group, evaluate_on = nil, skip_matching_evaluation = false)
    account = Account.current
    Thread.current[TicketConstants::BUSINESS_HOUR_CALLER_THREAD] = group

    if evaluate_on.is_a?(Helpdesk::Ticket) && sla_in_business_hours?(evaluate_on)
      set_business_calendar_matching_time_zone_on_ticket(evaluate_on, account, skip_matching_evaluation)
    else
      set_calendar_hour_time_zone(evaluate_on, group, account)
    end
  rescue => e
    NewRelic::Agent.notice_error(e)
  end

  def self.set_account_time_zone(account=Account.current)
    Time.zone = account.time_zone    
  end

  def self.set_group_time_zone(group)
    Time.zone = group.business_calendar.time_zone
  end
 
  def self.set_user_time_zone
    Time.zone = User.current.time_zone  
  end
  # setting correct timezone and business_calendar based on the context of the ticket ends here

  def self.matching_calendar(evaluate_on)
     return matching_calendar_by_policies(evaluate_on)
  end

  def self.matching_calendar_by_policies(evaluate_on)
    current_tenant = evaluate_on.workspace
    if evaluate_on.account.features_included?(:multiple_business_hours)
      Workspace.ws_execution_rules_order(current_tenant.business_calendar_policies.ticket).each do |policy|
        condition_data = policy.condition_data.deep_symbolize_keys
        return policy.business_calendar if condition_data.blank? # as we're not mandating conditions, we have to support this.
        type_of_condition = condition_data.keys.first
        return policy.business_calendar if RuleEngine::NestedCondition.new(evaluate_on, type_of_condition.to_sym).process_block(condition_data[type_of_condition])
      end
    end
    current_tenant.business_calendar.default.first
  end

  def beginning_of_workday day
    business_hour_data[:working_hours][day][:beginning_of_workday]
  rescue StandardError => e
    Rails.logger.error "Business Hours : #{id} : #{account_id}  : Error while trying to fetch start of work: #{e.inspect} #{e.backtrace.join("\n\t")}"
    '12:00 am'
  end
  
  def end_of_workday day
    business_hour_data[:working_hours][day][:end_of_workday]
  rescue StandardError => e
    Rails.logger.error "Business Hours : #{id} : #{account_id}  : Error while trying to fetch end of work: #{e.inspect} #{e.backtrace.join("\n\t")}"
    '12:00 am'
  end

  def weekdays
    business_hour_data[:weekdays]
  end
  
  def fullweek
    business_hour_data[:fullweek]
  end

  def holidays(year = nil, options = {})
    return [] if holiday_data.nil?
    calendar_holidays =[]
    holiday_data.each do |holiday|
      begin
        calendar_holidays << (options[:api_v2] ? { holiday_date: Date.parse(holiday[0]).iso8601.sub(/^\d+{4}/, '-'), holiday_name: holiday[1] } : Date.parse("#{holiday[0]} #{year}"))
      rescue StandardError => e
        Rails.logger.error "Business Hours : #{id} : #{account_id} : Error while trying to fetch hoilday list: #{e.inspect} #{e.backtrace.join("\n\t")}"
        next
      end
    end
    calendar_holidays
  end

  def working_hours(options={})
    working_hours = business_hour_data[:working_hours]
    working_hours = business_hour_data[:working_hours].deep_dup.each_with_object({}){ |(day, hours), hash| hash[WEEKDAY_HUMAN_LIST[day]] = hours.each { |k,v| hours[k] = DateTime.parse(v).strftime("%H:%M") }} if options[:api_v2]
    working_hours
  end
  
  def self.config
    if multiple_business_hours_enabled?
      @business_hour_caller.business_calendar
    elsif Account.current
      key = DEFAULT_BUSINESS_CALENDAR % {:account_id => Account.current.id}
      MemcacheKeys.fetch(key) do
        where(account_id: Account.current.id).default.first
      end
    else
      BusinessTime::Config
    end
  end

  def clear_cache
    key = DEFAULT_BUSINESS_CALENDAR % {:account_id => Account.current.id}
    MemcacheKeys.delete_from_cache key if self.is_default
  end

  def business_hour_data
    business_time_data || DEFAULT_SEED_DATA
  end

  def condition_data
    value = read_attribute(:condition_data)
    JSON.parse(value) if value.is_a?(String)
  end

  #migration code starts here..
  def upgraded_business_time_data
    business_data = self.business_time_data
    business_time = BUSINESS_TIME_INFO.inject({}) {|h,v| h[v] = business_data[v]; h}
    business_time[:working_hours] = Hash.new
    business_time[:weekdays].each do |n|
      business_time[:working_hours][n] = WORKING_HOURS_INFO.inject({}) {|h,v| h[v] = business_data[v]; h}
    end
    self.version = 2
    return business_time
  end

  def set_business_time_data
    if (version == 1) 
      self.business_time_data = upgraded_business_time_data 
      self.save
    end
    self
  end
  #migrtation code ends..

  def trigger_sb_post_delete
    clear_cache
    handle_after_commit_callbacks
  end

  def trigger_sb_post_modify
    clear_cache
  end

  def trigger_sb_post_add
  end

  def abbreviated_workdays
    @abbreviated_weekdays ||= begin
      workdays = []
      weekdays.each do |i|
        workdays << WEEKDAY_ABBREVIATED_LIST[i]
      end
      workdays
    end
  end

  def push_business_calendar_to_route_iq
    push_to_central_v2(collect_properties_v2({payload_type: IntelligentAssignment::Public::Constants::SYNC_PAYLOAD_TYPES[:business_calendar]}))
  end

  def central_v2_operation
    if transaction_include_any_action?([:create])
      :create
    elsif deleted? or destroyed?
      :destroy
    else
      :update
    end
  end

  alias_method :action, :central_v2_operation

  def business_hours_data
    {}
  end

  def business_time_data_with_offset
    return business_time_data unless BaseRedis.get_key(Redis::RedisKeys::BUSSINESS_RULES_OFFSET_DATA)
    btd = business_time_data.deep_dup
    btd[:working_hours].tap do |h|
      h.each do |k, v|
        h[k][:beginning_of_workday_with_offset] = time_with_offset(v[:beginning_of_workday])
        h[k][:end_of_workday_with_offset] = time_with_offset(v[:end_of_workday])
      end
    end
    btd
  end

  private

  def time_with_offset(time)
    Time.zone.parse(time).strftime("%H:%M#{get_formatted_offset}")
  end
  def get_formatted_offset
    ActiveSupport::TimeZone[time_zone].formatted_offset
  end
  def followed_by_oncall_groups?
    groups.where.not(ocs_schedule_id: nil).exists?
  end

  def sync_ocs_business_calendar
    action = (transaction_include_any_action?([:destroy]) || marked_as_deleted?) ? :destroy : :update
    Ocs::Worker::BusinessCalendarWorker.enqueue({action: action, business_calendar_id: id})
  end

  def handle_after_commit_callbacks
    ::BusinessHour::CallbacksHandler.new(business_calendar: self, action: action).execute
  end

  def marked_as_deleted?
    previous_changes.include?('deleted') && deleted
  end

  def sync_ocs_default_or_group_business_calendar?
    Account.current.oncall_scheduling_enabled? && (followed_by_oncall_groups? || is_default)
  end

    def valid_working_hours?
      if (version != 1) && !weekdays.blank?
        weekdays.each do |n|
          errors.add(:base,"Enter a valid Time") if (Time.zone.parse(beginning_of_workday(n))  >
             Time.zone.parse(end_of_workday(n)))
        end
      else
        errors.add(:base,"Atleast one working day must be checked")
      end
    end

    def set_default_version
      self.version = 2
    end

    def self.multiple_business_hours_enabled?
      @business_hour_caller = Thread.current[TicketConstants::BUSINESS_HOUR_CALLER_THREAD]
      Account.current.features_included?(:multiple_business_hours) &&
       @business_hour_caller && 
       @business_hour_caller.business_calendar
    end

    def self.sla_in_business_hours?(evaluate_on)
      return false unless evaluate_on.present? && evaluate_on.is_a?(Helpdesk::Ticket) && evaluate_on.sla_policy.present?
      sla_detail = evaluate_on.sla_policy.sla_details.find_by(priority: evaluate_on.priority)
      sla_detail.override_bhrs ? false : true
    end

    def self.set_business_calendar_matching_time_zone_on_ticket(ticket, account, skip_matching_evaluation)
      calendar = (skip_matching_evaluation && ticket.business_calendar_id) ? ticket.business_hour : matching_calendar(ticket)
      Time.zone = calendar.time_zone.presence || set_account_time_zone(account)
      ticket.business_calendar_id = calendar.id
    end

    def self.set_calendar_hour_time_zone(evaluate_on, group, account)
      if group.nil? || group.business_calendar.nil? || (evaluate_on.present? && evaluate_on.is_a?(Helpdesk::Ticket))
        set_account_time_zone(account)
      else
        set_group_time_zone(group)
      end
    end

  def destroy_associated_policies
    business_calendar_policies.destroy_all
  end

  def update_api_name
    remove_configuration
    update_column(:api_name, nil)
  end

  def check_bh_limit
    return if Workspace.current.safe_send(:ws_business_calendars).count <= BusinessCalendarConstants::MAX_BH_LIMIT # local ws' business calendar is considered here
    errors.add(:base, I18n.t('maximum_limit_msg', mod: 'Business Hours'))
    throw(:abort)
  end
end
