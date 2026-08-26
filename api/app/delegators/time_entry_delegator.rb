class TimeEntryDelegator < BaseDelegator
  validate :valid_user?, if: -> { @agent_id }
  validate :validate_task, if: -> { !errors.include?(:agent_id) && @task_display_id }
  validates :custom_field, custom_field: { custom_field: {
    validatable_custom_fields: proc { Account.current.time_sheet_form.custom_dropdown_fields },
    drop_down_choices: proc { Account.current.time_sheet_form.custom_dropdown_field_choices },
    required_attribute: :required
  }}

  def initialize(record, options)
    params = options[:action_params]
     @item = record
     if params.has_key?(:it_task_id)
       @task_display_id = params.delete(:it_task_id)
      @item.it_task_id = nil if @task_display_id.nil?
     end
     @parent = options[:parent]
     @agent_id = params[:user_id]
     check_params_set(params[:custom_field]) if ParamsHelper.hash_like?(params[:custom_field])
    super(record)
  end

  def validate_task
    task = @parent.itil_tasks.where(itil_tasks:{ display_id: @task_display_id}).first
    unless task
      errors.add(:task_id, :invalid_task, id: @task_display_id, module_type: @item.workable_type.demodulize, parent: @parent.display_id)
    else
      task_assignee = task.owner_id
      agent = @agent_id ? @agent_id : @item.user_id
      if !(task_assignee.nil? || agent == task_assignee)
         errors.add(:task_id, :invalid_task_assignee, id: @task_display_id, agent_id: agent)
      else
        # store task_id in time_sheet record
        @item.it_task_id = task.id
      end
    end
  end

  def valid_user?
    user = Account.current.agents_details_from_cache.find { |x| x.id == @agent_id } if @agent_id
    errors.add(:agent_id, message: :"can't be blank") unless user
  end
end
