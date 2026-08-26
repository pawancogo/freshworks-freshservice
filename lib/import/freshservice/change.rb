module Import::Freshservice::Change

  include Import::Freshservice::ItilMethods

  class Attachments < Import::FdSax
    element :attachment_url, :as => :url
    element 'content-file-name', :as => :filename
  end
  
  class Comments < Import::FdSax
     element 'body-html', :as => :body_html
     element 'created-at', :as => :created_at
     element :deleted
     element :id
     element 'to-emails', :as => :to_emails
     element 'user-id', :as => :user_id
     element 'updated-at', :as => :updated_at
     elements 'attachment', :as => :attachments, :class => Attachments
  end

  class Task < Import::FdSax
    element 'closed-at', :as => :closed_at
    element 'created-at', :as => :created_at
    element :deleted
    element :description
    element 'display-id', :as => :display_id
    element 'due-date', :as => :due_date
    element 'notify-before', :as => :notify_before
    element 'owner-id', :as => :owner_id
    element 'start-date', :as => :start_date
    element :status
    element :title
    element 'updated-at', :as => :updated_at
    element 'user-id', :as => :requester_id
    element 'workspace-id', as: :workspace_id

  end

  class ChangeBody < Import::FdSax
    element "description-html", :as => :description_html
  end

  class ChangeImpact < Import::FdSax
    element 'user-id', :as => :user_id
    element "description-html", :as => :description_html
    elements "attachment", :as => :attachments, :class => Attachments
  end

  class ChangeReason < Import::FdSax
    element 'user-id', :as => :user_id
    element "description-html", :as => :description_html
    elements "attachment", :as => :attachments, :class => Attachments
  end

  class ChangeRolloutPlan < Import::FdSax
    element 'user-id', :as => :user_id
    element "description-html", :as => :description_html
    elements "attachment", :as => :attachments, :class => Attachments
  end

  class ChangeBackoutPlan < Import::FdSax
    element 'user-id', :as => :user_id
    element "description-html", :as => :description_html
    elements "attachment", :as => :attachments, :class => Attachments
  end

  class Change < Import::FdSax 
    element 'approval-type', :as => :approval_type
    element :deleted
    element 'requester-id', :as => :requester_id
    element 'owner-id', :as => :owner_id
    element 'group-id', :as => :group_id
    element :subject
    element 'change-body', :as => :change_body, :class => ChangeBody

    element 'planned-start-date', :as => :planned_start_date
    element 'planned-end-date', :as => :planned_end_date

    element "display-id" , :as => :display_id
    element "id" , :as => :import_id


    element "priority-name" , :as => :priority_name
    element "status-name" , :as => :status_name
    element "impact-name" , :as => :impact_name

    element 'risk-type', :as => :risk_type_name
    element 'change-type-name', :as => :change_type_name
    element 'approval-status-name', :as => :approval_status_name


    #element "group-name" , :as => :group_name
    element "department-name" , :as => :department_name
    element "company-name", :as => :department_name

    element "created-at" , :as => :created_at
    element "updated-at" , :as => :updated_at
    
    
    element :category 
    element "sub-category" , :as => :sub_category
    element "item-category" , :as => :item_category
    element 'workspace-id', as: :workspace_id

    element "change-impact", :as => :change_impact, :class => ChangeImpact
    element 'change-reason', :as => :change_reason, :class => ChangeReason
    element 'change-plan', :as => :change_plan, :class => ChangeRolloutPlan
    element 'backout-plan', :as => :backout_plan , :class => ChangeBackoutPlan


    elements "attachment", :as => :attachments, :class => Attachments
    
    elements "note", :as => :notes, :class => Comments
    elements 'itil-task', :as => :tasks, :class => Task
  
    
     
  end

def build_change_params(requester_id)
  params = {} 
  params[:requester_id] = requester_id
  params[:owner_id] = @current_account.users.find_by(import_id: @change_prop.owner_id).try(:id) if @change_prop.owner_id
  params[:owner_id] ||= @alternate_user.try(:id)
  params[:group_id] = @change_group.id if @change_group
  params[:subject] = @change_prop.subject
  params[:change_body_attributes] = {:description_html => convert_inline_images(@change_prop.change_body.description_html)}
  params[:status] = find_change_status(@change_prop.status_name)
  params[:priority] = find_change_priority(@change_prop.priority_name)
  params[:impact] = find_change_impact(@change_prop.impact_name)
  params[:change_type] = find_change_type(@change_prop.change_type_name)
  params[:risk] = find_change_risk_type(@change_prop.risk_type_name)  
  params[:planned_start_date] = @change_prop.planned_start_date
  params[:planned_end_date] = @change_prop.planned_end_date

  params[:import_id] = @change_prop.import_id

  params[:created_at] = @change_prop.created_at
  params[:updated_at] = @change_prop.updated_at
  params[:department_id] = @current_account.departments.find_by(name: @change_prop.department_name).try(:id) if @change_prop.department_name
  if @change_prop.category
    params[:category] =  @change_prop.category
    params[:sub_category] =  @change_prop.sub_category
    params[:item_category] =  @change_prop.item_category
  end
  params[:workspace_id] = @change_prop.workspace_id
  params
end


def build_change_impact_params(impact_prop)
  params = {}
  params[:user_id] = @current_account.users.find_by(import_id: impact_prop.user_id).try(:id) if impact_prop.user_id
  params[:user_id] ||= @alternate_user&.try(:id)
  params[:description_html] = convert_inline_images(impact_prop.description_html)
  params
end

def build_change_reason_params(reason_prop)
  params = {}
  params[:user_id] = @current_account.users.find_by(import_id: reason_prop.user_id).try(:id) if reason_prop.user_id
  params[:user_id] ||= @alternate_user&.try(:id)
  params[:description_html] = convert_inline_images(reason_prop.description_html)
  params
end

def build_change_rollout_params(rollout_prop)
  params = {}
  params[:user_id] = @current_account.users.find_by(import_id: rollout_prop.user_id).try(:id) if rollout_prop.user_id
  params[:user_id] ||= @alternate_user&.try(:id)
  params[:description_html] = convert_inline_images(rollout_prop.description_html)
  params
end

def build_change_backout_params(backout_prop)
  params = {}
  params[:user_id] = @current_account.users.find_by(import_id: backout_prop.user_id).try(:id) if backout_prop.user_id
  params[:user_id] ||= @alternate_user&.try(:id)
  params[:description_html] = convert_inline_images(backout_prop.description_html)
  params
end

def build_change_note_params(note_prop)
  params = {}
  params[:user_id] = @current_account.users.find_by(import_id: note_prop.user_id).try(:id) if note_prop.user_id
  params[:user_id] ||= @alternate_user&.try(:id)
  params[:body_html] = convert_inline_images(note_prop.body_html)
  params[:to_emails] = note_prop.to_emails.scan( /\<.*?\>/) rescue nil
  params[:created_at] = note_prop.created_at
  params[:updated_at] = note_prop.updated_at
  params[:import_id] = note_prop.id
  params
end

def build_change_task_params(task_prop)
    params ={}
    params[:user_id] = @current_account.users.find_by(import_id: task_prop.requester_id).try(:id) if task_prop.requester_id.present?
    params[:user_id] ||= @alternate_user&.try(:id)
    params[:title] = task_prop.title
    params[:status] = task_prop.status.to_i
    params[:description] = task_prop.description
    params[:deleted] = task_prop.deleted
    params[:due_date] = task_prop.due_date
    params[:notify_before] = task_prop.notify_before.to_i
    params[:owner_id] = @current_account.users.find_by(import_id: task_prop.owner_id).try(:id) if task_prop.owner_id
    params[:owner_id] ||= @alternate_user&.try(:id)
    params[:start_date] = task_prop.start_date
    params[:created_at] = task_prop.created_at
    params[:updated_at] = task_prop.updated_at
    params[:closed_at] = task_prop.closed_at
    params[:workspace_id] = task_prop.workspace_id.to_i
    params
  end




def save_change(change_xml, alternate_user = nil)
  @change_prop = Change.parse(change_xml)
  @change_prop.workspace_id = current_context.display_id
  @change_group = current_context.groups.find_by(import_id: @change_prop.group_id) if @change_prop.group_id
  @alternate_user = alternate_user
  custom_fields_hash = get_custom_hash(change_xml)
  # Impact, Reason, Plans & Tasks will get updated if the CHG already exist
  if create_change(custom_fields_hash)
     create_change_attachments 
     create_change_impact
     create_change_reason
     create_change_rollout_plan
     create_change_backout_plan
     create_change_notes
     create_change_tasks
     BaseRedis::SpamWatcher.incr_value_of_hash_key(import_status_hash('freshservice'), 'completed_changes')
  end
end


def create_change(custom_fields_hash)
  # check if the change deleted
  if @change_prop.deleted.eql?("true")
    FsLogger.import("Change Skipped due to marked as deleted with display-ID: #{@change_prop.display_id}")
    return false
  end

  #status specific import
  if !@filtered_chg_status.blank? && @filtered_chg_status.exclude?(@change_prop.status_name)
    FsLogger.import("Change with id #{@change_prop.display_id} skipped because the status of the change is not included in status specific import")
    return false 
  end

  # category specific import
  if @filtered_chg_category.present?
    if @change_prop.category.nil? || @filtered_chg_category.exclude?(@change_prop.category)
      FsLogger.import("Change with id #{@change_prop.display_id} skipped because the category of the change is not included in category specific import")
      return false
    end
  end

  #Group specific import
  unless @filtered_chg_groups.blank?
    if @change_group.nil? || @filtered_chg_groups.exclude?(@change_group.name)
      FsLogger.import("Change with id #{@change_prop.display_id} skipped because the group of the Change is not included in group specific import")
      return false
    end
  end

  # check requester is already present
  requester = @current_account.users.find_by(import_id: @change_prop.requester_id.to_i) || @alternate_user
  unless requester
    FsLogger.import("Change Skipped due to missing requester with id #{@change_prop.requester_id} for CHG #{@change_prop.display_id}")
    return false 
  end

  change_params = build_change_params(requester.id)
  @existing_change = @current_account.itil_changes.find_by(import_id: @change_prop.import_id)

  if @existing_change.present?
    unless delta_migration_enabled?(@current_account.id)
      FsLogger.import("Change skipped as it already exists with import_id: #{@change_prop.import_id}")
      return
    end
    @change = @existing_change
    @change.update(change_params)
    FsLogger.import("Change already exists with import_id: #{@change_prop.import_id} & updated as part of this FS Import")
  else
    @change = @current_account.itil_changes.new(change_params)
    display_id_exists = @current_account.itil_changes.find_by(display_id: @change_prop.display_id.to_i)
    @change.display_id = @change_prop.display_id unless display_id_exists
  end
  begin
    if @existing_change || @change.save_itil_module!
      begin
        if custom_fields_hash.present?
          ParamsHelper.convert_values_to_ids(@change, custom_fields_hash) # values to id conversion for multiselect fields.
          ParamsHelper.convert_lookup_values_to_ids(@change, custom_fields_hash) # single and multi lookup value to id conversion
          @change.update_attribute(:custom_field_attributes, custom_fields_hash)
        end
      rescue => e
        if e.message.include?("Mysql2::Error: Data too long")
          char_field_names = current_context.change_fields.custom_text_fields.map(&:name)
          custom_fields_hash.each do |field_name,field_value|
            custom_fields_hash[field_name] = field_value.truncate(255) if char_field_names.include?(field_name.to_s) && field_value.length > 255
          end
          @change.update_attribute(:custom_field_attributes,custom_fields_hash)
          FsLogger.import("Limit(255 chars) for custom text fields in change #{@change.import_id} was exceeded.So they are trimed to 255 chars")
        else
          FsLogger.import("Change Failed due to #{e.message} for change #{@change.import_id} when saving custom fields")
          return false
        end
      end
    end
  rescue => e
    FsLogger.import("Change with display_id #{@change_prop.display_id} could not be saved due to #{e.message}")
    return false
  end
  return true
end

def create_change_attachments
  @change_prop.attachments.each do |attachment|
    save_attachments(attachment.url, attachment.filename, :change, @change.id, @change)
  end
end

def create_change_impact  
  impact_prop = @change_prop.change_impact
  if impact_prop
     c_im = @change.build_change_impact(build_change_impact_params(impact_prop))
     if c_im.save
        impact_prop.attachments.each do |attachment|
          save_attachments(attachment.url, attachment.filename, :change_impact, @change.id, @change)
        end
     else
      FsLogger.import("Change Impact could not be saved for CHN - #{@change.display_id} due to #{c_im.errors.messages.inspect}")
     end
  end
end

def create_change_reason
  reason_prop = @change_prop.change_reason
  if reason_prop
     c_res = @change.build_change_reason(build_change_reason_params(reason_prop))
     if c_res.save
        reason_prop.attachments.each do |attachment|
          save_attachments(attachment.url, attachment.filename, :change_reason, @change.id, @change)
        end
     else
      FsLogger.import("Change Reason could not be saved for CHN - #{@change.display_id} due to #{c_res.errors.messages.inspect}")
     end
  end

end

def create_change_rollout_plan
  rollout_prop = @change_prop.change_plan
  if rollout_prop
     c_rollout = @change.build_change_plan(build_change_rollout_params(rollout_prop))
     if c_rollout.save
        rollout_prop.attachments.each do |attachment|
          save_attachments(attachment.url, attachment.filename, :change_plan, @change.id, @change)
        end
     else
      FsLogger.import("Change Rollout Plan could not be saved for CHN - #{@change.display_id} due to #{c_rollout.errors.messages.inspect}")
     end
  end
end

def create_change_backout_plan
  backout_prop = @change_prop.backout_plan
  if backout_prop
     c_backout = @change.build_backout_plan(build_change_backout_params(backout_prop))
     if c_backout.save
        backout_prop.attachments.each do |attachment|
          save_attachments(attachment.url, attachment.filename, :backout_plan, @change.id, @change)
        end
     else
      FsLogger.import("Change Backout Plan could not be saved for CHN - #{@change.display_id} due to #{c_backout.errors.messages.inspect}")
     end
  end
end


def create_change_tasks
  @change_prop.tasks.each do |task_prop|
    begin
      existing_task = @change.itil_tasks.find_by(title: task_prop.title, status: task_prop.status, updated_at: task_prop.updated_at)
      existing_task.destroy if existing_task
      task_prop.workspace_id = @change_prop.workspace_id  if task_prop.workspace_id.blank?
      task_display_id_exists = current_context.itil_tasks.find_by(display_id: task_prop.display_id)
      task_params = build_change_task_params(task_prop)
      task_params[:display_id] = task_prop.display_id unless task_display_id_exists
      c_task = ::Task::TaskActionService.call(task_params: task_params, parent_obj: @change, action: :create, skip_validation: true)
      Rails.logger.info "~~~ create_change_tasks task_params -- #{task_params} - #{c_task.inspect}"
      unless c_task.success
        error_msg = c_task.item.present? ? c_task.item.errors&.messages.inspect : 'Task creation failed'
        FsLogger.import("Change Task with display_id (#{task_prop.display_id}) could not be saved for CHN - #{@change.display_id} due to #{error_msg}")
      end
    rescue => e
      FsLogger.import("Skipped creating change task with display_id (#{task_prop.display_id}) for CHN- #{@change.display_id} due to error: #{e.message}. Backtrace: #{e.backtrace.join("\n")}")
    end
  end 
end


def create_change_notes
  @change_prop.notes.each do |note_prop|
    if @change.notes.find_by(import_id: note_prop.id)
      FsLogger.import("Note Skipped as it already exists with import-id: #{note_prop.id} in change: #{@change.import_id} in ws: #{@change_prop.workspace_id}")
      next
    end
    c_note = @change.notes.new(build_change_note_params(note_prop))
    if c_note.save
      note_prop.attachments.each do |attachment|
        save_attachments(attachment.url, attachment.filename, :itil_note, c_note.id) # Existing note's attachments will not get updated
      end
    else
      FsLogger.import("Change Notes with id (#{note_prop.id}) could not be saved for CHN- #{@change.display_id} due to #{c_note.errors.messages.inspect}")
    end
  end
end


end