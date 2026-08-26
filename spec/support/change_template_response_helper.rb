# frozen_string_literal: true

module Itil
  module ChangeTemplateResponseHelper
    def response_pattern(template, include_param = '')
      { change_template: change_template_response(template, include_param) }
    end

    def change_template_response(template, include_param)
      {
        id: template.id,
        name: template.name,
        description: template.description,
        template_data: template_data_response(template, include_param)
      }
    end

    def template_data_response(template, include_param)
      response = {}
      response.merge!(default_fields_response(template))
      response.merge!(date_field_response(template))
      response.merge!(change_response(template))
      pf_hash = planning_fields_response(template) if include_param.include?('planning_fields')
      response.merge!({ planning_fields: pf_hash }) if pf_hash.present?
      response
    end

    def default_fields_response(template)
      {
        agent_id: template.template_data[:agent_id],
        description: template.template_data[:description],
        planned_effort: template.template_data[:planned_effort],
        group_id: template.template_data[:group_id]&.to_i,
        priority: template.template_data[:priority]&.to_i,
        impact: template.template_data[:impact]&.to_i,
        status: template.template_data[:status]&.to_i,
        risk: template.template_data[:risk]&.to_i,
        change_type: template.template_data[:change_type]&.to_i,
        workspace_id: template.workspace_id
      }
    end

    def date_field_response(template)
      {
        planned_start_date: template.template_data[:planned_start_date],
        planned_end_date: template.template_data[:planned_end_date],
      }
    end

    def change_response(template)
      {
        subject: template.template_data[:subject],
        department_id: template.template_data[:department_id]&.to_i,
        department_name: template.template_data[:department_name],
        category: template.template_data[:category],
        sub_category: template.template_data[:sub_category],
        item_category: template.template_data[:item_category],
        custom_fields: custom_field_response(template),
        assets: assets_response(template),
        attachments: attachment_response(template),
        cloud_files: cloud_files_response(template)
      }
    end

    def custom_field_response(template)
      change = @account.itil_changes.new
      change.build_custom_field
      change.build_change_body
      change.workspace_id = template.workspace_id
      change.change_field_values = template.template_data
      change.custom_field_hash_api_v2(type_cast_num_to_str: true, ember_source: ember_source?)
    end

    def assets_response(template)
      template.config_items.map do |item|
        {
          'id': item.id,
          'created_at': item.created_at.utc.strftime('%Y-%m-%dT%H:%M:%SZ'),
          'updated_at': item.created_at.utc.strftime('%Y-%m-%dT%H:%M:%SZ'),
          'display_id': item.display_id,
          'name': item.name,
          'impact': {
            'id': item.impact,
            'name': Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_KEY[item.impact]
          }
        }
      end
    end

    def attachment_response(template)
      Helpdesk::AttachmentBlueprint.render_as_hash(template.attachments, view: :public_api)
    end

    def cloud_files_response(template)
      template.cloud_files.map do |item|
        {
          'id': item.id,
          'created_at': item.created_at.utc.strftime('%Y-%m-%dT%H:%M:%SZ'),
          'updated_at': item.created_at.utc.strftime('%Y-%m-%dT%H:%M:%SZ'),
          'attachment_url': item.url,
          'name': item.filename,
          'provider': item.provider
        }
      end
    end

    def planning_fields_response(template)
      planning_templates = template.chn_planning_templates.includes(:attachments)
      return if planning_templates.blank?
      planning_templates.each_with_object({}) do |pln_tmp, planning_fields_hash|
        default_planning = Itil::ChangeConstants::ANALYSIS_LIST.include?(pln_tmp.name.to_sym)
        planning_field_name = default_planning ? pln_tmp.name : pln_tmp.field_display_name
        planning_hash = {}
        planning_hash[planning_field_name] = {
            description: pln_tmp.data_description_html,
            attachments: attachment_response(pln_tmp)
        }
        if default_planning
          planning_fields_hash.merge!(planning_hash)
        else
          planning_fields_hash[:custom_fields] ||= {}
          planning_fields_hash[:custom_fields].merge!(planning_hash)
        end
      end
    end
  end
end
