class Helpdesk::TimeSheet < ApplicationRecord
  self.primary_key = :id

  xss_sanitize  :only => [:note]
  # include Va::Observer::Util - already included in Va::Observer::TicketObserverUtil
  include Va::Observer::TicketObserverUtil
  include Va::Observer::CommonWorkflowUtil
  include ApplicationHelper
  include Mobile::Actions::TimeSheet
  include ::UtilityConcerns::CentralService


  self.table_name = "helpdesk_time_sheets"

  default_scope { order("executed_at DESC") }
  
  belongs_to :workable, polymorphic: true
  delegate :group_name, to: :workable

  belongs_to :user
  belongs_to_account
  belongs_to :it_task, class_name: "Itil::ItTask"
  delegate :id, to: :it_task, prefix: :task, allow_nil: true
  
  # if any validation is introduced, update_running_timer in api/time_entries_controller should also be changed accordingly.
  before_validation :set_default_values 

  before_save :collect_model_changes
  after_create :create_new_activity
  after_update :update_timer_activity , if: :saved_change_to_timer_running?
  before_save :update_observer_events
  after_commit :filter_observer_events, if: :user_present?
  after_commit :enqueue_workflow_job, unless: -> { Account.current.advanced_time_tracking? }

  has_fields flexifield_classes: ['Helpdesk::TimeSheetFieldData', 'Helpdesk::TimeSheetTextFieldData'], form_id: 'time_sheet_form_id'

  has_many :integrated_resources, 
    :class_name => 'Integrations::IntegratedResource',
    :as => 'local_integratable'
    
  scope :timer_active, -> { where(timer_running: true) }

  scope :created_at_inside, lambda { |start, stop|
    where([" helpdesk_time_sheets.executed_at >= ? and helpdesk_time_sheets.executed_at <= ?", start, stop])
  }
  scope :hour_billable, lambda {|hr_billable| where(billable: hr_billable) }
        
  scope :by_agent, lambda { |created_by|
    where(user_id: created_by) if created_by.present?
  }
  
  scope :by_group, lambda  { |group|
    where(helpdesk_tickets: { group_id: group }) if group.present?
  }

  scope :for_contacts, lambda{|contact_email|
    return where(nil) if contact_email.blank?
    joins("INNER JOIN `users` ON `helpdesk_time_sheets`.user_id = `users`.id")
    .where(users: {email: contact_email})
  }

  #************************** Archive scope ends here *****************************#

  FILTER_OPTIONS = { group_id: [], user_id: [], billable: true, executed_after: 0 }

  central_publishable central_target: :timesheet, blueprint: Helpdesk::TimeSheetBlueprint

  def self.billable_options
    { I18n.t('helpdesk.time_sheets.billable') => true, 
      I18n.t('helpdesk.time_sheets.non_billable') => false}
  end

  def self.group_by_options
    [ 
      [I18n.t('helpdesk.time_sheets.agent') , :agent_name], 
      [I18n.t('helpdesk.time_sheets.group') , :group_name],
      [I18n.t('helpdesk.time_sheets.ticket') , :workable], 
      [I18n.t('helpdesk.time_sheets.executed_at') , :group_by_day_criteria] 
    ]
  end                                                                                                                                               

  def self.report_list
    { :ticket => I18n.t('helpdesk.time_sheets.ticket'),
      :customer_name => I18n.t('helpdesk.time_sheets.customer'), 
      :agent_name =>  I18n.t('helpdesk.time_sheets.agent'), 
      :priority_name => I18n.t('helpdesk.time_sheets.priority'),
      :status_name => I18n.t('helpdesk.time_sheets.status'),
      :note =>  I18n.t('helpdesk.time_sheets.note'),
      :group_by_day_criteria =>I18n.t('helpdesk.time_sheets.executed_at'), 
      :hours => I18n.t('helpdesk.time_sheets.hours') ,
      :group_name => I18n.t('helpdesk.time_sheets.group'),
      :department_name => Account.current.try(:features_included?, :msp_plugin) ? 
        I18n.t('itil.time_sheets.reports.department_msp') : I18n.t('itil.time_sheets.reports.department') 
    }    
  end                    
  
  # Used by API v2
  def self.filter_records(filter_options = FILTER_OPTIONS, user = User.current, scope_on_parent = true)
    relation = scope_on_parent ? where(permissible_ticket_conditions(user)) : where("")
    filter_options.each_pair do |key, value|
      clause = filter_conditions(filter_options)[key.to_sym]
      relation = relation.where(clause[:conditions]).joins(clause[:joins]) if clause
    end
    relation
  end

  # Used by API v2
  def self.filter_conditions(filter_options=FILTER_OPTIONS)
    {
      billable: {
        conditions: { billable: filter_options[:billable].to_s.to_bool }
      },

      executed_after: {
        conditions: ['`helpdesk_time_sheets`.`executed_at` >= ?', filter_options[:executed_after].try(:to_time).try(:utc) ]
      },

      executed_before: {
        conditions: ['`helpdesk_time_sheets`.`executed_at` <= ?', filter_options[:executed_before].try(:to_time).try(:utc) ]
      },

      agent_id: {
        conditions: {user_id: filter_options[:agent_id]}
      }
    }
  end

  # Used by API v2
  def self.permissible_ticket_conditions(user)
    # Not spammed tickets only
    ticket_conditions = "`helpdesk_tickets`.spam =0"

    # get permissible tickets for the user.
    conditions =  user.agent? ? Helpdesk::Ticket.permissible_query(user) : [ "`helpdesk_tickets`.requester_id=?", user.id ]

    # Merge above two conditions.
    conditions[0] = conditions.present? ? "#{ticket_conditions} AND #{conditions[0]}"  : ticket_conditions 
    conditions
  end

  def hours 
    seconds = time_spent.to_f
    sprintf( "%0.02f", seconds/3600)
  end

  def billable_type
    billable ? I18n.t('helpdesk.time_sheets.billable') : I18n.t('helpdesk.time_sheets.non_billable')
  end

  def hhmm 
    seconds = time_spent
    hh = (seconds/3600).to_i
    mm = ((seconds % 3600) / 60).to_i

    hh.to_s.rjust(2,'0') + ":" + mm.to_s.rjust(2,'0')
  end

  def running_time
      time = time_spent.to_i  
      time += (Time.zone.now.to_time - start_time.to_time).abs.round if timer_running && start_time  
      time
  end

  def agent_name
    user.name
  end

  def task_title
    it_task.title
  end

  def task_display_id
    it_task.display_id
  end
  
  def ticket_display
    "#{workable.display_id} - #{workable.subject}"
  end
  
  def customer_name
    workable.requester.name
  end

  def priority_name
    workable.priority_name
  end

  def status_name
    workable.status_name
  end
  
  def group_by_day_criteria
    executed_at.to_date.to_fs(:db)
  end
  
  def stop_timer
     self.time_spent = running_time
     self.timer_running = false
     self.save
  end

  def as_json(options = {}, deep=true)
    if deep
      hash = {}
      hash[:agent_name] = self.agent_name
      hash[:timespent] = sprintf( "%0.02f", self.time_spent.to_f/3600) # converting to hours as in UI
      hash[:agent_email] = user.email
      hash[:custom_field] = custom_fields if !options[:skip_custom_fields]
      options[:except] = [:account_id,:workable_id,:time_spent]
      options[:root] =:time_entry
      itil_json_changes(options, hash)
    end
    json_hash = super(options)
    json_hash[:time_entry] = json_hash[:time_entry].merge(hash) if deep
    json_hash
  end

  def itil_json_changes(options, hash)
    module_id = "#{self.workable_type.demodulize.downcase}_id"
    hash[module_id.to_sym] = workable.display_id
    options[:except].push(:workable_type)
  end

  def to_xml(options = {})
    options[:indent] ||= 2
    xml = options[:builder] ||= ::Builder::XmlMarkup.new(:indent => options[:indent])
    xml.instruct! unless options[:skip_instruct]
    super(:builder => xml, :skip_instruct => true, :dasherize=>false, :except => 
      [:account_id,:workable_id,:time_spent],:root=>:time_entry) do |xml|
      xml.tag!(:ticket_id,workable.display_id)
      xml.tag!(:agent_name,agent_name)
      xml.tag!(:time_spent,sprintf( "%0.02f", self.time_spent.to_f/3600)) # converting to hours as in UI
      xml.tag!(:agent_email,user.email) 
      xml.tag!(:customer_name,self.customer_name)
      xml.tag!(:contact_email,workable.requester.email)
    end
  end

  def executed_at
    self[:executed_at].in_time_zone(user.time_zone)
  end

  def collect_properties_v2(options = {})
    params = super(options)
    if destroyed?
      params.merge!(associations: self.blueprint.render_as_hash(self, view: :central_associations))
    end
    params
  end

  def parse_model_changes(_changes)
    # account_id is in schema level
    # hours can be parsed from time_spent
    # user_name can be read from associated user
    # task details are available in associated task
    # revist this section and understand why we send certain things and ignore certain things
    _changes.keys.each do |key|
      case key
      when :hours, :task_display_id, :task_name
        _changes[key] = [Enrichment::Constant::DONT_CARE_VALUE, _changes[key]] unless _changes[key].nil?
      when :note
        _changes[key] = [Enrichment::Constant::DONT_CARE_VALUE, Enrichment::Constant::MODIFIED_FIELD]
      when :billable
        _changes[key] = _changes[key].map { |value| value.eql?(false) ? Enrichment::Constant::NONE : value }
      end
    end
    _changes.except(:account_id, :user_name, :time_sheet_action)
  end

  def set_flexifield_form_id
    flexifield.form_id = @custom_form.id
  end

  def custom_form
    @custom_form ||= account.time_sheet_form
  end

  def custom_field_aliases
    @custom_field_aliases ||= begin
      custom_form.custom_fields.map(&:name)
    end
  end

  def custom_field_name_to_field
    @custom_field_name_to_field ||= begin
      custom_form.custom_fields.each_with_object({}) { |field, hash| hash[field.column_name] = field }
    end
  end

  def custom_fields
    custom_form.custom_fields.each_with_object({}) do |cf, hash|
      hash[cf.name[3..-1]] = cf.date_only? ? custom_field[cf.name]&.to_date : custom_field[cf.name]
    end
  end

  def custom_field_hash_v2
    custom_form.custom_fields.each_with_object([]) do |cf, arr|
      arr.push({
        name: cf.name,
        column: cf.column_name,
        label: cf.label,
        value: cf.date_only? ? custom_field[cf.name]&.to_date : custom_field[cf.name],
        type: cf.field_type.to_s.sub('custom_', ''),
        api_name: cf.name[3..-1]
      })
    end
  end
  
  private

  def collect_model_changes
    @collected_model_changes ||= (
      begin
        @model_changes ||= {}
        super()
        @central_changes.symbolize_keys!

        if @central_changes.has_key?(:it_task_id)
          @central_changes[:task_name] = self.it_task.title
          @central_changes[:task_display_id] = self.it_task.human_display_id
        end

        if @central_changes.has_key?(:user_id)
          @central_changes[:user_name] = user.name
        end
        collect_custom_field_changes if flexifield.changed? || flexifield_1.changed?
        # used in change v2. can be moved to properties
        # better to not have these hacks when moving ticket to v2
        # we can handle older payloads via transformer
        @central_changes.delete(:note) if note_changed? && note_change.first.blank? && note_change.last.blank?
        if @central_changes.has_key?(:time_spent) && !@central_changes.has_key?(:timer_running)
          @central_changes[:hours] = self.hhmm
        end
      rescue => e
        NewRelic::Agent.notice_error(e)
        @central_changes = nil
      end
      # to set `@collected_model_changes` 
      # to make sure collect_model_changes executes only once
      true
    )
  end

  def collect_custom_field_changes
    @central_changes[:custom_fields] = []
    custom_field_changes = flexifield.changes.except(:account_id, :time_sheet_form_id)
    custom_field_changes.each do |field_name, field_values|
      field = custom_field_name_to_field[field_name]
      old_value, current_value = if field.field_type == :custom_dropdown
        fetch_choice_values(field, field_values)
      else
        [field_values.first, field_values.last]
      end
      old_value ||= Enrichment::Constant::NONE
      current_value ||= Enrichment::Constant::NONE
      changes = [old_value, current_value]
      @central_changes[:custom_fields].push({name: field.label, value: changes, api_name: field.name[3..-1]})
    end
    return unless flexifield_1.changed? && flexifield_1.changes[:blob].present?
    previous_blob = flexifield_1.changes[:blob].first ? flexifield_1.changes[:blob].first : {}
    previous_blob = JSON.parse(previous_blob) if previous_blob.is_a?(String)
    current_blob = flexifield_1.changes[:blob].last
    current_blob.each do |text_field_name, value|
      if (previous_blob[text_field_name].present? || value.present?) && (!value.eql? previous_blob[text_field_name])
        val = [Enrichment::Constant::DONT_CARE_VALUE, Enrichment::Constant::MODIFIED_FIELD]
        @central_changes[:custom_fields].push({name: custom_field_name_to_field[text_field_name].label, value: val, api_name: custom_field_name_to_field[text_field_name].name[3..-1]})
      end
    end
  end

  def update_timer_activity
      if timer_running
         workable.create_activity(User.current, 
          "activities.#{workable_name}.timesheet.timer_started.long", 
          { 'eval_args' => { 'timesheet_path' => [ 
                                'timesheet_path', 
                                { 'ticket_id' => workable.display_id, 'timesheet_id' => id }
                              ]
                          }
          },
          "activities.#{workable_name}.timesheet.timer_started.short")
        
      else
        workable.create_activity(User.current, 
          "activities.#{workable_name}.timesheet.timer_stopped.long", 
          {'eval_args' => {'timesheet_path' => [
                                'timesheet_path', 
                                {'ticket_id' => workable.display_id, 'timesheet_id' => id }
                              ]
                          }
          },
          "activities.#{workable_name}.timesheet.timer_stopped.short")
      end 
  end
  
  def create_new_activity
      workable.create_activity(User.current, "activities.#{workable_name}.timesheet.new.long", 
          {'eval_args' => {'timesheet_path' => ['timesheet_path', 
                                {'ticket_id' => workable.display_id, 'timesheet_id' => id}]}},
                                "activities.#{workable_name}.timesheet.new.short")
  end

  def set_default_values
    self.executed_at ||= self.created_at
  end

  def fetch_choice_values(field, choice_ids)
    # returns array of corresponding choice values
    choices_hash = field.choices.select { |choice| choice_ids.include?(choice.id.to_i) }.index_by { |choice| choice.id.to_i }
    choice_ids.map { |id| choices_hash[id]&.value }
  end

  # VA - Observer Rule

  def update_observer_events
    return unless workable_type.eql?('Helpdesk::Ticket')
    unless time_spent_change.nil?      
      from, to = time_spent_change
      if from == nil
        unless to == 0
          @model_changes.merge!({:time_sheet_action => :added})
        end
      elsif from == 0
        @model_changes.merge!({:time_sheet_action => :added})
      else
        @model_changes.merge!({:time_sheet_action => :updated})
      end 
    end
  end

  def workable_name
   workable_type.split("::").second.downcase.pluralize
  end

  # using string check as Project is not a valid AR model in FS
  def push_to_central_v2?
    !workable_type.eql?('Project')
  end
end
