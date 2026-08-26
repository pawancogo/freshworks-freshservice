class Itil::TimeSheet < Helpdesk::TimeSheet

    include ::Itil::Activities

    MODULE_HASH = {:ticket => "Helpdesk::Ticket", :problem => "Itil::Problem", :change => "Itil::Change", :release => "Itil::Release"}

    # Added as self method instead of named scope to avoid extra associations for problem, change, release and to avoid sub query
    def self.find_by_module(mod,criteria={},api_pagination=false,page=1,per_page=50)
      table_name = MODULE_HASH[mod.to_sym].constantize.table_name
      join_query = "INNER JOIN #{table_name} ON helpdesk_time_sheets.workable_id = #{table_name}.id AND 
        helpdesk_time_sheets.workable_type = '#{MODULE_HASH[mod.to_sym]}' AND 
        #{table_name}.account_id = helpdesk_time_sheets.account_id"
      conditions = "#{table_name}.deleted = 0"
      conditions << sanitize_sql_for_conditions([" AND #{table_name}.#{TicketConstants::DEPARTMENT_ID_COLUMN} in (?)", criteria[:departments]]) unless criteria[:departments].blank?
      conditions << sanitize_sql_for_conditions([" AND #{table_name}.group_id in (?)", criteria[:groups]]) unless criteria[:groups].blank?
      conditions << sanitize_sql_for_conditions([" AND #{table_name}.status in (?)", criteria[:status]]) unless criteria[:status].blank?
      if mod == "ticket"
        condition = Workspace::PermissibleQuery::Tickets.build(user)
        conditions << " AND " << condition if condition.present?
      end

      includes = (mod == "ticket") ? [workable: :department] : { workable: []}

      local_scoper = joins(join_query).where(conditions).includes(includes)
      local_scoper = local_scoper.paginate(page: page, per_page: per_page, total_entries: 50) if api_pagination
      local_scoper
    end

    def self.group_by_options
      [ [I18n.t('itil.time_sheets.reports.department') , :department_name], 
        [I18n.t('itil.time_sheets.reports.module') , :workable], 
        [I18n.t('helpdesk.time_sheets.agent') , :agent_name], 
        [I18n.t('helpdesk.time_sheets.executed_at') , :group_by_day_criteria],
        [I18n.t('helpdesk.time_sheets.group') , :group_name] ]
    end  

    def self.report_list
      { :workable => I18n.t('itil.time_sheets.reports.module'),
        :department_name => I18n.t('itil.time_sheets.reports.department'), 
        :agent_name =>  I18n.t('helpdesk.time_sheets.agent'), 
        :note =>  I18n.t('helpdesk.time_sheets.note'),
        :group_by_day_criteria =>I18n.t('helpdesk.time_sheets.executed_at'), 
        :hours => I18n.t('helpdesk.time_sheets.hours') ,
        :product_name => I18n.t('helpdesk.time_sheets.product'), 
        :group_name => I18n.t('helpdesk.time_sheets.group') }    
    end  

    def department_name
      workable.is_a?(Helpdesk::Ticket) ? 
        (workable.department ? workable.department.name : ((Account.current || account).features_included?(:msp_plugin) ? I18n.t('itil.time_sheets.reports.no_dept_msp') : I18n.t('itil.time_sheets.reports.no_dept'))) : ""
    end

    def group_name
      workable.group ? workable.group.name : I18n.t('itil.time_sheets.reports.no_group')
    end

    def module_name
      workable.class.name.demodulize
    end

   def create_new_activity
      #Method to override parent callback
   end

   def update_timer_activity
      #Method to override parent callback
   end

   def activity_data_hash
     @data_hash ||= generate_activity_hash
   end

   def model_changes
     @model_changes || {}
   end

   def activity_v1_callback_conditions?
     model_changes.key?(:timer_running)
   end

    def collect_properties_v2(options = {})
      params = super(options)
      params[:central_properties].merge!("problem_activities_flag":  Account.current.problem_activities_to_central? ? true : BaseRedis.key_exists?('problem_activity_' + Account.current.id.to_s) ? true : false)
      params
    end

  private
    def generate_activity_hash
    return {} unless workable
    {
    :initial => {
        :owner => User.current,
        :description => "activities.#{workable_name}.timesheet.new.long",
        :short_desc => "activities.#{workable_name}.timesheet.new.short",
        :activity_data => {'eval_args' => {"itil_comment_path" => ["itil_comment_path", {'parent_id' => workable.display_id, 'comment_id' => id,
          'parent_type' => workable_type, 'comment_type' => 'timesheet'}]}},
        :log_for => workable
      },
    :timer_running => {
        :owner => User.current,
        :description => (timer_running ? "activities.#{workable_name}.timesheet.timer_started.long" : "activities.#{workable_name}.timesheet.timer_stopped.long"),
        :short_desc => (timer_running ? "activities.#{workable_name}.timesheet.timer_started.short" : "activities.#{workable_name}.timesheet.timer_stopped.short" ),
        :activity_data => {'eval_args' => {"itil_comment_path" => ["itil_comment_path", {'parent_id' => workable.display_id, 'comment_id' => id,
          'parent_type' => workable_type, 'comment_type' => 'timesheet'}]}},
        :log_for => workable
      }
    }      
    end

    def class_name
      'Helpdesk::TimeSheet'.freeze
    end

end
