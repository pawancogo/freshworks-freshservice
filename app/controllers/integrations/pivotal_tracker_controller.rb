class Integrations::PivotalTrackerController < ApplicationController

  include Integrations::Marketplace::LayoutHelper

  skip_before_action :check_privilege, :verify_authenticity_token, only: [:pivotal_updates]
  before_action :check_app_installed?, only: [:pivotal_updates, :update_config, :get_performer_email]
  
  def tickets
    tkt = current_account.tickets.permissible(current_user)  
    @items = tkt.filter_records(params: params, filter: 'Helpdesk::Filters::CustomTicketFilter')
    respond_to do |format|
      format.xml {
        render :xml => construct_xml
      }
    end
  end

  def pivotal_updates
    if @installed_app && @installed_app["configs"][:inputs]["pivotal_update"] == "1"
      pivotal_updates = JSON(request.raw_post)
      exclude_arr = ["accepted_at", "updated_at","owner_ids","label_ids", "labels", "after_id", "owned_by_id", "before_id"]
      pivotal_values = pivotal_updates["changes"].first
      primary_resources = pivotal_updates["primary_resources"].first
      story_id = primary_resources["id"]
      project_id = pivotal_updates["project"]["id"]
      performer_name = pivotal_updates["performed_by"]["name"]
      performer_id = pivotal_updates["performed_by"]["id"]
      case pivotal_updates["kind"].to_sym
        when :story_update_activity
        if pivotal_values["kind"] == "label"
          old_labels_count = pivotal_updates["changes"].second["original_values"]["labels"]&.size.to_i
          new_labels_count = pivotal_updates["changes"].second["new_values"]["labels"]&.size.to_i
          label_action = new_labels_count > old_labels_count ? "added" : "removed"
          changes = "<div> #{performer_name} #{label_action} a label \"#{pivotal_values["name"]}\" for the story <a href=#{primary_resources["url"]} target=_blank > #{primary_resources["name"]}</a> </div>"
          add_note(project_id, story_id, changes, performer_id, performer_name)
        else
          changes = "<div> Story <a href=#{primary_resources["url"]} target=_blank > #{primary_resources["name"]}</a>
            updated with following changes:<br/><br/>"
          pivotal_values["original_values"].each do |key, value|
            if key == "deadline"
              value = Date.strptime((value.to_f / 1000).to_s, '%s') unless value == nil 
              pivotal_values["new_values"][key] = Date.strptime((pivotal_values["new_values"][key].to_f / 1000).to_s, '%s') unless pivotal_values["new_values"][key] == nil 
            end
            value = "none" if pivotal_values["original_values"][key] == nil
            pivotal_values["new_values"][key] = "none" if pivotal_values["new_values"][key] == nil
            changes += "#{key} changed from #{value} to #{pivotal_values["new_values"][key]} <br/>" unless exclude_arr.include?(key)
          end
          changes = "<div>#{pivotal_updates["message"]} for the story <a href=#{primary_resources["url"]} target=_blank > #{primary_resources["name"]}</a>" if pivotal_updates["highlight"] == "rejected"
          changes += "</div>"
          add_note(project_id, story_id, changes, performer_id, performer_name) if changes.include? "changed from" or changes.include? "rejected"
        end
        when :story_delete_activity
          pivotal_updates["primary_resources"].each do |resource|
            changes = "<div> story &quot;#{resource["name"]}&quot; deleted. </div>"
            add_note(project_id, resource["id"], changes, performer_id, performer_name)
            delete_integrated_resource(project_id, resource["id"])
          end
        when :story_move_into_project_activity
          pivotal_updates["primary_resources"].each do |resource|
            integrated_resource = Integrations::IntegratedResource.where('remote_integratable_id LIKE ?',"%/stories/#{resource["id"]}").first if integrated_resource.nil?
            integrated_resource["remote_integratable_id"] = "#{project_id}/stories/#{resource["id"]}"
            integrated_resource.save!
          end
        when :story_move_from_project_activity
          pivotal_updates["primary_resources"].each do |resource|
            changes = "<div> Story <a href=#{resource["url"]} target=_blank > #{resource["name"]}</a> moved from project 
            #{pivotal_updates["project"]["name"]}</div>" 
            add_note(project_id, resource["id"], changes, performer_id, performer_name)
            end
        when :task_create_activity, :task_update_activity, :comment_delete_activity, :comment_create_activity
          changes = "<div> #{pivotal_updates["message"]} for the story <a href=#{primary_resources["url"]} target=_blank > #{primary_resources["name"]}</a> </div>"
          add_note(project_id, story_id, changes, performer_id, performer_name)
        when :task_delete_activity
          changes = "<div> #{performer_name} deleted a task for the story <a href=#{primary_resources["url"]} target=_blank > #{primary_resources["name"]}</a> </div>"
          add_note(project_id, story_id, changes, performer_id, performer_name)
        else
          Rails.logger.debug "#{pivotal_updates["kind"]} case not handled"
      end
    end
    render_response
  end

  def update_config
    @installed_app["configs"][:inputs]["webhooks_applicationid"] = [] unless @installed_app["configs"][:inputs].include? "webhooks_applicationid"
    unless @installed_app["configs"][:inputs]["webhooks_applicationid"].include? params[:project_id] 
      @installed_app["configs"][:inputs]["webhooks_applicationid"].push(params[:project_id])
      @installed_app.save!
    end
    insert_integrated_resources
    note_msg = "<div>story <a href= #{params[:story_url]} target=_blank >#{params[:story_name]}</a> added to project
               #{params[:project_name]} as #{params[:story_type]} </div>"
    add_note(params[:project_id], params[:story_id], note_msg)
    render :json => { :pivotal_message => "success"}
  end

  private
    def construct_xml
      xml = ::Builder::XmlMarkup.new()
      xml.instruct!
      xml.external_stories(:type => "array") do 
        @items.each_with_index do |external_story|
          xml.external_story do
            xml.external_id(external_story["id"])
            xml.name(external_story["subject"])
            xml.description(external_story["description"])
            xml.requested_by(external_story.requester.name)
            xml.created_at(external_story["created_at"].strftime("%Y/%m/%d %H:%M:%S %Z"),:type => "datetime")
            xml.story_type("feature")
            xml.estimate(1, :type => "integer")
          end
        end
      end
    end


    def insert_integrated_resources
      resource = { "application_id" => params[:application_id], :integrated_resource => { :local_integratable_id => params[:ticket_id],
                 :remote_integratable_id => "#{params[:project_id]}/stories/#{params[:story_id]}",
                 :local_integratable_type => "issue-tracking", :account => current_account }}
      result = Integrations::IntegratedResource.createResource(resource)
    end

    def delete_integrated_resource(project_id, story_id)
      remote_integratable_id = "#{project_id}/stories/#{story_id}"
      resource = { :integrated_resource => { "remote_integratable_id" => remote_integratable_id, :account => current_account}}
      Integrations::IntegratedResource.delete_resource_by_remote_integratable_id(resource)
    end

    def add_note(project_id, story_id, msg, performer_id=nil, performer_name =nil, project_flag=nil)
      remote_integratable_id = "#{project_id}/stories/#{story_id}"
      integrated_resource = Integrations::IntegratedResource.find_by(remote_integratable_id: remote_integratable_id) if project_flag.nil?
      integrated_resource = Integrations::IntegratedResource.where('remote_integratable_id LIKE ?',"%/stories/#{story_id}").first if integrated_resource.nil?
      if current_user
        user_id = current_user.id
      else
        user = current_account.all_users.find_by(external_id: "PT - #{performer_id}")
        user = current_account.user_emails.user_for_email(get_performer_email(project_id, performer_id)) unless user
        user_id = get_user_id(user, performer_name, performer_id)
      end
      unless integrated_resource.nil?
        ticket_display_id = integrated_resource['local_integratable_id']
        @ticket = current_account.tickets.find_by(display_id: ticket_display_id)
        @perform_action_on_archive_tkt = true and return if current_account.ticket_archival? && @ticket.nil? && archived_ticket?(ticket_display_id)
        note = @ticket.notes.build(
            :note_body_attributes => {:body_html => msg },
            :private => true,
            :source => Helpdesk::Note::SOURCE_KEYS_BY_TOKEN["note"],
            :account_id => current_account.id,
            :user_id => user_id
          )
        note.save_note
      end
    end

    def get_user_id(user,performer_name, performer_id)
     if user
        user_params = {}
        user_params[:external_id] = "PT - #{performer_id}"
        UserUpdateService.new({user_params: user_params, user_id: user.id}).call
        user_id = user.id
      else
        user_id = create_user(performer_name, performer_id).id
      end
    end

    def create_user(name, id)
      user_params = { name: name, external_id: "PT - #{id}", active: true, helpdesk_agent: false }
      UserCreateService.new({user_params: user_params}).call
    end

    def get_performer_email(project_id, user_id)
      hrp = HttpRequestProxy.new
      params = { :domain => "https://www.pivotaltracker.com", :ssl_enabled => true, :rest_url => "services/v5/projects/#{project_id}/memberships", 
                 :custom_auth_header => {"X-TrackerToken" => @installed_app.configs[:inputs]['api_key'] }}
      requestParams = { :method => "get", :user_agent => "_" }
      response = hrp.fetch_using_req_params(params, requestParams)
      json_parsed = JSON(response[:text])
      json_parsed.each do |obj|
        return obj["person"]["email"] if  obj["person"]["id"] == user_id
      end
    end

    def archived_ticket?(display_id)
      run_on_replica { Account.current.archived_tickets.exists?(display_id: display_id) }
    end

    def render_response
      render json: {'error': ErrorConstants::ERROR_MESSAGES[:cant_perform_action_on_archived_ticket]}, status: :forbidden and return if @perform_action_on_archive_tkt
      render json: { pivotal_message: 'success'}
    end

    def check_app_installed?
      @installed_app = current_account.installed_applications.with_name("pivotal_tracker").first
      return render :json => { :pivotal_message => "Application not installed"} if @installed_app.nil?
    end
end