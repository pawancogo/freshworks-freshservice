class Itil::ChangeTemplatesController < Itil::FormTemplatesController

  before_action(except: [:accessible_templates, :search_templates]) { |c| c.safe_send(:require_workspace_feature, :itil_modules) }
  before_action :load_plan_templates, only: [:edit, :clone_template]
  after_action :associate_planning_attachments, only: [:create, :update]

  def mod_name
  	:change
  end

  protected

  def fetch_plan_attachments 
    return if params[module_type][:chn_planning_templates_attributes].blank?
    Workspace.current.change_planning_fields_from_cache.each do |plan_att|
      chn_plan_templates = params[module_type][:chn_planning_templates_attributes]
      next if chn_plan_templates[:"#{plan_att.name}_attributes"].blank?
      (chn_plan_templates[:"#{plan_att.name}_attributes"][:attachments_attributes] || []).each do |attach|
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
    templates = @item.chn_planning_templates
    Workspace.current.change_planning_fields_from_cache.each do |a|
      name = a.name
      object = templates.detect{|_temp| _temp.name == name }
      next if object.nil?
      associate_nest_attachments(object, params, name)
    end
  end

  def load_plan_templates
    @plan_templates = @item.chn_planning_templates.includes(:attachments).each_with_object({}) do |tmpl, hash|
      hash[tmpl.name.to_sym] = tmpl
    end
  end

  def default_date_fields
    ["planned_start_date", "planned_end_date"]
  end

  def scoper
    Workspace.current.change_templates
  end
end