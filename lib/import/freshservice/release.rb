module Import::Freshservice::Release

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

  class ReleaseBody < Import::FdSax
    element "description-html", :as => :description_html
  end

  class BuildPlan < Import::FdSax
    element 'user-id', :as => :user_id
    element "description-html", :as => :description_html
    elements "attachment", :as => :attachments, :class => Attachments
  end

  class TestPlan < Import::FdSax
    element 'user-id', :as => :user_id

    element "description-html", :as => :description_html
    elements "attachment", :as => :attachments, :class => Attachments
  end

  

  class Release < Import::FdSax 
    element :deleted
    element 'requester-id', :as => :requester_id
    element 'owner-id', :as => :owner_id
    element 'group-id', :as => :group_id
    element :subject
    element 'release-body', :as => :change_body, :class => ReleaseBody

    element 'planned-start-date', :as => :planned_start_date
    element 'planned-end-date', :as => :planned_end_date

    element 'work-start-date', :as => :work_start_date
    element 'work-end-date', :as => :work_end_date

    element "display-id" , :as => :display_id
    element "id" , :as => :import_id


    element "priority-name" , :as => :priority_name
    element "status-name" , :as => :status_name

    element 'rel-type-name', :as => :release_type_name

    element 'approval-status', :as => :approval_status

    element "department-name" , :as => :department_name
    element "company-name", :as => :department_name

    element "created-at" , :as => :created_at
    element "updated-at" , :as => :updated_at
    
    
    element :category 
    element "sub-category" , :as => :sub_category
    element "item-category" , :as => :item_category
    element 'workspace-id', as: :workspace_id

    element 'build-plan', :as => :build_plan, :class => BuildPlan
    element 'test-plan', :as => :test_plan , :class => TestPlan


    elements "attachment", :as => :attachments, :class => Attachments
    
    elements "note", :as => :notes, :class => Comments
    elements 'itil-task', :as => :tasks, :class => Task   
  end

def build_release_params(requester_id)
  params = {} 
  params[:requester_id] = requester_id
  params[:owner_id] = @current_account.users.find_by(import_id: @release_prop.owner_id).try(:id) if @release_prop.owner_id
  params[:owner_id] ||= @alternate_user&.try(:id)
  params[:group_id] = @release_group.id if @release_group
  params[:subject] = @release_prop.subject
  params[:release_body_attributes] = {:description_html => convert_inline_images(@release_prop.change_body.description_html)}
  params[:status] = find_release_status(@release_prop.status_name)
  params[:priority] = find_release_priority(@release_prop.priority_name)

  params[:release_type] = find_release_type(@release_prop.release_type_name)

  params[:planned_start_date] = @release_prop.planned_start_date
  params[:planned_end_date] = @release_prop.planned_end_date

  params[:work_start_date] = @release_prop.work_start_date
  params[:work_end_date] = @release_prop.work_end_date


  params[:import_id] = @release_prop.import_id

  params[:created_at] = @release_prop.created_at
  params[:updated_at] = @release_prop.updated_at
  params[:department_id] = @current_account.departments.find_by(name: @release_prop.department_name).try(:id) if @release_prop.department_name
  if @release_prop.category
    params[:category] =  @release_prop.category
    params[:sub_category] =  @release_prop.sub_category
    params[:item_category] =  @release_prop.item_category
  end
  params[:workspace_id] = @release_prop.workspace_id
  params
end




def build_plan_params(plan_prop)
  params = {}
  params[:user_id] = @current_account.users.find_by(import_id: plan_prop.user_id).try(:id) if plan_prop.user_id
  params[:user_id] ||= @alternate_user&.try(:id)
  params[:description_html] = convert_inline_images(plan_prop.description_html)
  params
end

def build_test_plan_params(test_plan_prop)
  params = {}
  params[:user_id] = @current_account.users.find_by(import_id: test_plan_prop.user_id).try(:id) if test_plan_prop.user_id
  params[:user_id] ||= @alternate_user&.try(:id)
  params[:description_html] = convert_inline_images(test_plan_prop.description_html)
  params
end

def build_release_note_params(note_prop)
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

def build_release_task_params(task_prop)
    params ={}
    params[:user_id] = @current_account.users.find_by(import_id: task_prop.requester_id).try(:id) if task_prop.requester_id.present?
    params[:user_id] ||= @alternate_user&.try(:id)
    params[:title] = task_prop.title
    params[:status] = task_prop.status.to_i
    params[:description] = task_prop.description
    params[:deleted] = task_prop.deleted
    params[:due_date] = task_prop.due_date
    params[:notify_before] = task_prop.notify_before.to_i
    params[:owner_id] = @current_account.users.find_by(import_id: task_prop.owner_id).try(:id) if task_prop.owner_id.present?
    params[:owner_id] ||= @alternate_user&.try(:id)
    params[:start_date] = task_prop.start_date
    params[:created_at] = task_prop.created_at
    params[:updated_at] = task_prop.updated_at
    params[:closed_at] = task_prop.closed_at
    params[:workspace_id] = task_prop.workspace_id.to_i
    params
end

def save_release(release_xml, alternate_user = nil)
  @release_prop = Release.parse(release_xml)
  @release_prop.workspace_id = current_context.display_id
  @release_group = current_context.groups.find_by(import_id: @release_prop.group_id) if @release_prop.group_id
  @alternate_user = alternate_user
  custom_fields_hash = get_custom_hash(release_xml)
  # Plans & Tasks will get updated if the REL already exist
  if create_release(custom_fields_hash)
     create_release_attachments
     create_release_build_plan
     create_release_test_plan
     create_release_notes
     create_release_tasks
     BaseRedis::SpamWatcher.incr_value_of_hash_key(import_status_hash('freshservice'), 'completed_releases')
  end
end

def create_release(custom_fields_hash)
  # check if the release deleted
  if @release_prop.deleted.eql?("true")
    FsLogger.import("Release Skipped as it is marked delted with display-ID: #{@release_prop.display_id}")
    return false
  end

  #status specific import
  if !@filtered_rel_status.blank? && @filtered_rel_status.exclude?(@release_prop.status_name)
    FsLogger.import("Release with id #{@release_prop.display_id} skipped because the status of the release is not included in status specific import")
    return false 
  end

  # category specific import
  if @filtered_rel_category.present?
    if @release_prop.category.nil? || @filtered_rel_category.exclude?(@release_prop.category)
      FsLogger.import("Release with id #{@release_prop.display_id} skipped because the category of the release is not included in category specific import")
      return false
    end
  end

  #Group specific import
  unless @filtered_rel_groups.blank?
    if @release_group.nil? || @filtered_rel_groups.exclude?(@release_group.name)
      FsLogger.import("Release with id #{@release_prop.display_id} skipped because the group of the Release is not included in group specific import")
      return false
    end
  end

  # check requester is already present
  requester = @current_account.all_users.find_by(import_id: @release_prop.requester_id.to_i) || @alternate_user
  unless requester
    FsLogger.import("Release Skipped due to missing requester with id #{@release_prop.requester_id} for Release #{@release_prop.display_id}")
    return  false 
  end

  release_params = build_release_params(requester.id)
  @existing_release = @current_account.releases.find_by(import_id: @release_prop.import_id)

  if @existing_release.present?
    unless delta_migration_enabled?(@current_account.id)
      FsLogger.import("Release skipped as it already exists with import_id: #{@release_prop.import_id}")
      return
    end
    @release = @existing_release
    @release.update(release_params)
    FsLogger.import("Release already exists with import_id: #{@release_prop.import_id} & updated as part of this FS Import")
  else
    @release = @current_account.releases.new(release_params)
    display_id_exists = @current_account.releases.find_by(display_id: @release_prop.display_id.to_i)
    @release.display_id = @release_prop.display_id unless display_id_exists
  end
  begin
    if @existing_release || @release.save_itil_module!
      begin
        @release.update_attribute(:custom_field_attributes,custom_fields_hash) unless custom_fields_hash.blank?
      rescue => e
        if e.message.include?("Mysql2::Error: Data too long")
          char_field_names = current_context.release_fields.custom_text_fields.map(&:name)
          custom_fields_hash.each do |field_name,field_value|
            custom_fields_hash[field_name] = field_value.truncate(255) if char_field_names.include?(field_name.to_s) && field_value.length > 255
          end
          @release.update_attribute(:custom_field_attributes,custom_fields_hash)
          FsLogger.import("Limit(255 chars) for custom text fields in release #{@release.import_id} was exceeded.So they are trimed to 255 chars")
        else
          FsLogger.import("Release Failed due to #{e.message} for release #{@release.import_id} when saving custom fields")
          return false
        end
      end
    end
  rescue => e
    FsLogger.import("Release with display_id #{@release_prop.display_id} could not be saved due to #{e.message}")
    return false
  end
  return true
end


def create_release_attachments
  @release_prop.attachments.each do |attachment|
    save_attachments(attachment.url, attachment.filename, :release, @release.id, @release)
  end
end

def create_release_build_plan  
  build_plan_prop = @release_prop.build_plan
  if build_plan_prop
     rel_plan = @release.build_build_plan(build_plan_params(build_plan_prop))
     if rel_plan.save
        build_plan_prop.attachments.each do |attachment|
          save_attachments(attachment.url, attachment.filename, :build_plan, @release.id, @release)
        end
     else
      FsLogger.import("Release Build Plan could not be saved for REL - #{@release.display_id} due to #{rel_plan.errors.messages.inspect}")
     end
  end
end

def create_release_test_plan
  test_plan_prop = @release_prop.test_plan
  if test_plan_prop
     rel_test_plan = @release.build_test_plan(build_test_plan_params(test_plan_prop))
     if rel_test_plan.save
        test_plan_prop.attachments.each do |attachment|
          save_attachments(attachment.url, attachment.filename, :test_plan, @release.id, @release)
        end
     else
      FsLogger.import("Release Test Plan could not be saved for REL - #{@release.display_id} due to #{rel_test_plan.errors.messages.inspect}")
     end
  end

end


def create_release_tasks
  @release_prop.tasks.each do |task_prop|
    begin
      existing_task = @release.itil_tasks.find_by(title: task_prop.title, status: task_prop.status, updated_at: task_prop.updated_at)
      existing_task.destroy if existing_task
      task_prop.workspace_id = @release_prop.workspace_id  if task_prop.workspace_id.blank?
      task_display_id_exists = current_context.itil_tasks.find_by(display_id: task_prop.display_id)
      task_params = build_release_task_params(task_prop)
      task_params[:display_id] = task_prop.display_id unless task_display_id_exists
      r_task = ::Task::TaskActionService.call(task_params: task_params, parent_obj: @release, action: :create, skip_validation: true)
      Rails.logger.info "~~~ create_release_tasks task_params -- #{task_params} - #{r_task.inspect}"
      unless r_task.success
        error_msg = r_task.item.present? ? r_task.item.errors&.messages.inspect : 'Task creation failed'
        FsLogger.import("Release Task with display_id (#{task_prop.display_id}) could not be saved for REL- #{@release.display_id} due to #{error_msg}")
      end
    rescue => e
      FsLogger.import("Skipped creating release task with display_id (#{task_prop.display_id}) for REL- #{@release.display_id} due to error: #{e.message}. Backtrace: #{e.backtrace.join("\n")}")
    end
  end 
end


def create_release_notes
  @release_prop.notes.each do |note_prop|
    if @release.notes.find_by(import_id: note_prop.id)
      FsLogger.import("Note Skipped as it already exists with import-id: #{note_prop.id} in release: #{@release.import_id} in ws: #{@release_prop.workspace_id}")
      next
    end
    r_note = @release.notes.new(build_release_note_params(note_prop))
    if r_note.save
      note_prop.attachments.each do |attachment|
        save_attachments(attachment.url, attachment.filename, :itil_note, r_note.id) # Existing note's attachments will not get updated
      end
    else
      FsLogger.import("Release Notes with id (#{note_prop.id}) could not be saved for REL- #{@release.display_id} due to #{r_note.errors.messages.inspect}")
    end
  end
end
end
