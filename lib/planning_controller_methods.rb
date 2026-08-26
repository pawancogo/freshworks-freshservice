
module PlanningControllerMethods

  def fetch_plan_attachments
    @planning_params = params[:itil_change].delete(:change_analysis_plans_attributes) if params[:itil_change][:change_analysis_plans_attributes].present?
    curr_workspace.change_planning_fields_from_cache.each do |plan_att|
      if plan_att.is_default_field?
        plan_details = params["itil_change"]
        next if plan_details[:"#{plan_att.name}_attributes"].blank?
        plan_info = plan_details[:"#{plan_att.name}_attributes"]
      else
        plan_details = @planning_params
        next if plan_details.blank? || plan_details[plan_att.name].blank?
        plan_info = plan_details[plan_att.name]
      end
      (plan_info[:attachments_attributes] || []).each do |attach|
        begin
          if attach[:content].is_a?(String) and Integer(attach[:content])
            attachment_obj = current_account.attachments.find(attach[:content])
            attach[:content] = attachment_obj.resource
          end
        rescue Exception => e
            NewRelic::Agent.notice_error(e)
            Rails.logger.error("Error while fetching item attachments using ID")
        end
      end
    end
  end

  def associate_planning_attachments
    plan_field_list = curr_workspace.change_planning_fields_from_cache
    @planning_params.each do |key, value|
      field = plan_field_list.detect{|f| f.name.eql?(key)}
      next if field.nil?

      if value[:description_html].present?
        chn_analysis_plan = @item.change_analysis_plans.new({field_id: field.id, description_html: value[:description_html] })
        chn_analysis_plan.user_id = User.current.id
        chn_analysis_plan.save
      end
    end
    plan_field_list.each do |a|
      name = a.name
      object = @item.safe_send(name)
      next if object.nil?
      associate_nest_attachments(object, params, name)
    end
  end

  private

  def curr_workspace
    ws_id = params.dig(:itil_change, :workspace_id).to_i
    Account.current.workspaces_from_cache_by_display_ids.fetch(ws_id, Account.current.workspaces_from_cache_by_display_ids[Workspace::PRIMARY_WORKSPACE_DISPLAY_ID])
  end
end
