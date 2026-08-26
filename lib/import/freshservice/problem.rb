module Import::Freshservice::Problem
  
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

  class ProblemBody < Import::FdSax
    element "description-html", :as => :description_html
  end

  class ProblemImpact < Import::FdSax
    element 'user-id', :as => :user_id
    element "description-html", :as => :description_html
    elements "attachment", :as => :attachments, :class => Attachments
  end

  class ProblemSymptom < Import::FdSax
    element 'user-id', :as => :user_id
    element "description-html", :as => :description_html
    elements "attachment", :as => :attachments, :class => Attachments
  end

  class ProblemCause < Import::FdSax
    element 'user-id', :as => :user_id
    element "description-html", :as => :description_html
    elements "attachment", :as => :attachments, :class => Attachments
  end

  class Problem < Import::FdSax 
    element :deleted
    element 'requester-id', :as => :requester_id
    element 'owner-id', :as => :owner_id
    element 'group-id', :as => :group_id
    element :subject
    element 'problem-body', :as => :problem_body, :class => ProblemBody

    element 'due-by', :as => :due_by

    element "display-id" , :as => :display_id
    element "id" , :as => :import_id
    element "known-error" , :as => :known_error

    element "priority-name" , :as => :priority_name
    element "status-name" , :as => :status_name
    element "impact-name" , :as => :impact_name

    element "department-name" , :as => :department_name
    element "company-name", :as => :department_name

    element "created-at" , :as => :created_at
    element "updated-at" , :as => :updated_at
    
    
    element :category 
    element "sub-category" , :as => :sub_category
    element "item-category" , :as => :item_category
    element 'workspace-id', as: :workspace_id

    elements "attachment", :as => :attachments, :class => Attachments
    
    elements "note", :as => :notes, :class => Comments
    elements 'itil-task', :as => :tasks, :class => Task
  
    element "problem-impact", :as => :problem_impact, :class => ProblemImpact
    element 'problem-symptom', :as => :problem_symptom, :class => ProblemSymptom
    element 'problem-cause', :as => :problem_cause, :class => ProblemCause    
  end

def build_problem_params(requester_id)
  params = {} 
  params[:requester_id] = requester_id
  params[:import_id] = @problem_prop.import_id
  params[:owner_id] = @current_account.users.find_by(import_id: @problem_prop.owner_id).try(:id) if @problem_prop.owner_id
  params[:owner_id] ||= @alternate_user&.try(:id)
  params[:group_id] = @problem_group.id if @problem_group
  params[:subject] = @problem_prop.subject
  params[:problem_body_attributes] = {:description_html => convert_inline_images(@problem_prop.problem_body.description_html)}
  params[:status] = find_problem_status(@problem_prop.status_name)
  params[:priority] = find_problem_priority(@problem_prop.priority_name)
  params[:impact] = find_problem_impact(@problem_prop.impact_name)
  params[:known_error] = @problem_prop.known_error
  params[:due_by] = @problem_prop.due_by
  params[:created_at] = @problem_prop.created_at
  params[:updated_at] = @problem_prop.updated_at
  params[:department_id] = @current_account.departments.find_by(name: @problem_prop.department_name).try(:id) if @problem_prop.department_name
  if @problem_prop.category
    params[:category] =  @problem_prop.category
    params[:sub_category] =  @problem_prop.sub_category
    params[:item_category] =  @problem_prop.item_category
  end
  params[:workspace_id] = @problem_prop.workspace_id
  params
end


def build_problem_impact_params(impact_prop)
  params = {}
  params[:user_id] = @current_account.users.find_by(import_id: impact_prop.user_id).try(:id) if impact_prop.user_id
  params[:user_id] ||= @alternate_user&.try(:id)
  params[:description_html] = convert_inline_images(impact_prop.description_html)
  params
end

def build_problem_symptom_params(symptom_prop)
  params = {}
  params[:user_id] = @current_account.users.find_by(import_id: symptom_prop.user_id).try(:id) if symptom_prop.user_id
  params[:user_id] ||= @alternate_user&.try(:id)
  params[:description_html] = convert_inline_images(symptom_prop.description_html)
  params
end

def build_problem_cause_params(cause_prop)
  params =  {}
  params[:user_id] = @current_account.users.find_by(import_id: cause_prop.user_id).try(:id) if cause_prop.user_id
  params[:user_id] ||= @alternate_user&.try(:id)
  params[:description_html] = convert_inline_images(cause_prop.description_html)
  params
end

def build_problem_note_params(note_prop)
  params = {}
  params[:user_id] = @current_account.users.find_by(import_id: note_prop.user_id).try(:id) if note_prop.user_id
  params[:user_id] ||= @alternate_user.try(:id)
  params[:body_html] = convert_inline_images(note_prop.body_html)
  params[:to_emails] = note_prop.to_emails.scan( /\<.*?\>/) rescue nil
  params[:created_at] = note_prop.created_at
  params[:updated_at] = note_prop.updated_at
  params[:import_id] = note_prop.id
  params
end

def build_problem_task_params(task_prop)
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




def save_problem(problem_xml, alternate_user = nil)
  @problem_prop = Problem.parse(problem_xml)
  @problem_prop.workspace_id = current_context.display_id
  @problem_group = current_context.groups.find_by(import_id: @problem_prop.group_id) if @problem_prop.group_id
  @alternate_user = alternate_user
  custom_fields_hash = get_custom_hash(problem_xml)
  # Impact, Symptom, Cause & Tasks will get updated if the PBM already exist
  if create_problem(custom_fields_hash)
     create_problem_attachments 
     create_problem_impact
     create_problem_symptom
     create_problem_cause
     create_problem_notes
     create_problem_tasks
     BaseRedis::SpamWatcher.incr_value_of_hash_key(import_status_hash('freshservice'), 'completed_problems')
  end
end


def create_problem(custom_fields_hash)
  # check if the problem is deleted
  if @problem_prop.deleted.eql?("true")
    FsLogger.import("Problem Skipped due to marked as deleted with display-ID: #{@problem_prop.display_id}")
    return false
  end

  #status specific import
  if !@filtered_pbm_status.blank? && @filtered_pbm_status.exclude?(@problem_prop.status_name)
    FsLogger.import("Problem with id #{@problem_prop.display_id} skipped because the status of the problem is not included in status specific import")
    return false 
  end

  # category specific import
  if @filtered_pbm_category.present?
    if @problem_prop.category.nil? || @filtered_pbm_category.exclude?(@problem_prop.category)
      FsLogger.import("Problem with id #{@problem_prop.display_id} skipped because the category of the problem is not included in category specific import")
      return false
    end
  end

  #Group specific import
  unless @filtered_pbm_groups.blank?
    if @problem_group.nil? || @filtered_pbm_groups.exclude?(@problem_group.name)
      FsLogger.import("Problem with id #{@problem_prop.display_id} skipped because the group of the problem is not included in group specific import")
      return false
    end
  end

  # check requester is already present
  requester = @current_account.users.find_by(import_id: @problem_prop.requester_id.to_i) || @alternate_user
  unless requester
    FsLogger.import("Problem Skipped due to missing requester with id #{@problem_prop.requester_id} for Problem #{@problem_prop.display_id}")
    return false 
  end

  problem_params = build_problem_params(requester.id)
  @existing_problem = @current_account.problems.find_by(import_id: @problem_prop.import_id)

  if @existing_problem.present?
    unless delta_migration_enabled?(@current_account.id)
      FsLogger.import("Problem skipped as it already exists with import_id: #{@problem_prop.import_id}")
      return
    end
    @problem = @existing_problem
    @problem.update(problem_params)
    FsLogger.import("Problem already exists with import_id: #{@problem_prop.import_id} & updated as part of this FS Import")
  else
    @problem = @current_account.problems.new(problem_params)
    display_id_exists = @current_account.problems.find_by(display_id: @problem_prop.display_id.to_i)
    @problem.display_id = @problem_prop.display_id unless display_id_exists
  end

  begin
    if @existing_problem || @problem.save_itil_module!
      begin
        @problem.update_attribute(:custom_field_attributes,custom_fields_hash) unless custom_fields_hash.blank?
      rescue => e
        if e.message.include?("Mysql2::Error: Data too long")
          char_field_names = current_context.problem_fields.custom_text_fields.map(&:name)
          custom_fields_hash.each do |field_name,field_value|
            custom_fields_hash[field_name] = field_value.truncate(255) if char_field_names.include?(field_name.to_s) && field_value.length > 255
          end
          @problem.update_attribute(:custom_field_attributes,custom_fields_hash)
          FsLogger.import("Limit(255 chars) for custom text fields in problem #{@problem.import_id} was exceeded.So they are trimed to 255 chars")
        else
          FsLogger.import("Problem Failed due to #{e.message} for problem #{@problem.import_id} when saving custom fields")
          return false
        end
      end
    end
  rescue => e
    FsLogger.import("Problem with display_id #{@problem_prop.display_id} could not be saved due to #{e.message}")
    return false
  end
  return true
end

def create_problem_attachments
  @problem_prop.attachments.each do |attachment|
    save_attachments(attachment.url, attachment.filename, :problem, @problem.id, @problem)
  end
end

def create_problem_impact  
  impact_prop = @problem_prop.problem_impact
  if impact_prop
     p_im = @problem.build_problem_impact(build_problem_impact_params(impact_prop))
     if p_im.save
        impact_prop.attachments.each do |attachment|
          save_attachments(attachment.url, attachment.filename, :problem_impact, @problem.id, @problem)
        end
     else
      FsLogger.import("Problem Impact could not be saved for PRB- #{@problem.display_id} due to #{p_im.errors.messages.inspect}")
     end
  end
end

def create_problem_symptom
  symptom_prop = @problem_prop.problem_symptom
  if symptom_prop
     p_sym = @problem.build_problem_symptom(build_problem_symptom_params(symptom_prop))
     if p_sym.save
        symptom_prop.attachments.each do |attachment|
          save_attachments(attachment.url, attachment.filename, :problem_symptom, @problem.id, @problem)
        end
     else
      FsLogger.import("Problem Symptom could not be saved for PRB- #{@problem.display_id} due to #{p_sym.errors.messages.inspect}")
     end
  end
end

def create_problem_cause
  cause_prop = @problem_prop.problem_cause
  if cause_prop
     p_cause = @problem.build_problem_cause(build_problem_cause_params(cause_prop))
     if p_cause.save
        cause_prop.attachments.each do |attachment|
          save_attachments(attachment.url, attachment.filename, :problem_cause, @problem.id, @problem)
        end
     else
      FsLogger.import("Problem Cause could not be saved for PRB- #{@problem.display_id} due to #{p_cause.errors.messages.inspect}")
     end
  end
end

def create_problem_tasks
  @problem_prop.tasks.each do |task_prop|
    begin
      existing_task = @problem.itil_tasks.find_by(title: task_prop.title, status: task_prop.status, updated_at: task_prop.updated_at)
      existing_task.destroy if existing_task
      task_prop.workspace_id = @problem_prop.workspace_id  if task_prop.workspace_id.blank?
      task_display_id_exists = current_context.itil_tasks.find_by(display_id: task_prop.display_id)
      task_params = build_problem_task_params(task_prop)
      task_params[:display_id] = task_prop.display_id unless task_display_id_exists
      p_task = ::Task::TaskActionService.call(task_params: task_params, parent_obj: @problem, action: :create, skip_validation: true)
      Rails.logger.info "~~~ create_problem_tasks task_params -- #{task_params} - #{p_task.inspect}"
      unless p_task.success
        error_msg = p_task.item.present? ? p_task.item.errors&.messages.inspect : 'Task creation failed'
        FsLogger.import("Problem Task with display_id (#{task_prop.display_id}) could not be saved for PRB- #{@problem.display_id} due to #{error_msg}")
      end
    rescue => e
      FsLogger.import("Skipped creating problem task with display_id (#{task_prop.display_id}) for PRB- #{@problem.display_id} due to error: #{e.message}. Backtrace: #{e.backtrace.join("\n")}")
    end
  end
end


def create_problem_notes
  @problem_prop.notes.each do |note_prop|
    if @problem.notes.find_by(import_id: note_prop.id)
      FsLogger.import("Note Skipped as it already exists with import-id: #{note_prop.id} in problem: #{@problem.import_id} in ws: #{@problem_prop.workspace_id}")
      next
    end
    p_note = @problem.notes.new(build_problem_note_params(note_prop))
    if p_note.save
      note_prop.attachments.each do |attachment|
        save_attachments(attachment.url, attachment.filename, :itil_note, p_note.id) # Existing note's attachments will not get updated
      end
    else
      FsLogger.import("Problem Notes with id (#{note_prop.id}) could not be saved for PRB- #{@problem.display_id} due to #{p_note.errors.messages.inspect}")
    end
  end
end
end