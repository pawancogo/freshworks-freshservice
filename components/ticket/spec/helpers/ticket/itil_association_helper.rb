# frozen_string_literal: true

module Ticket
  module ItilAssociationHelper
    PAGE = 1
    PER_PAGE = 30
    PROBLEM_ATTRS = %w()
    CHANGE_ATTRS = %w(updated_at risk approval_status change_type planned_start_date planned_end_date)
    DATE_ATTRS = %w(updated_at planned_start_date planned_end_date)

    def response_pattern(root_name, itil_models)
      {
        "#{root_name}": build_body(itil_models),
        meta: build_meta,
        requesters: build_requester(itil_models)
      }
    end

    def build_body(itil_models)
      itil_models.map do |model|
        data = {
          'id' => model.display_id,
          'human_display_id' => model.human_display_id,
          'subject' => model.subject,
          'created_at' => model.created_at.utc.strftime('%Y-%m-%dT%H:%M:%SZ'),
          'status' => model.status,
          'status_name' => model.status_name,
          'priority_name' => model.priority_name,
          'priority' => model.priority,
          'requester_id' => model.requester_id
        }
        data['group_id'] = model.group_id unless model.class.to_s.eql?('Itil::Problem')
        data['owner_id'] = model.owner_id unless model.class.to_s.eql?('Itil::Problem')
        data['impact'] = model.impact unless model.class.to_s.eql?('Itil::Problem')
        data['category'] = model.category unless model.class.to_s.eql?('Itil::Problem')
        data['sub_category'] = model.sub_category unless model.class.to_s.eql?('Itil::Problem')
        data['item_category'] = model.item_category unless model.class.to_s.eql?('Itil::Problem')
        data.merge!(module_specific_data(model))
      end
    end

    def module_specific_data(model)
      is_problem = model.class.to_s.eql?('Itil::Problem')
      attrs = is_problem ? PROBLEM_ATTRS : CHANGE_ATTRS
      data_hash = attrs.each_with_object({}) do |key, data_hsh|
        data_hsh[key] = key.in?(DATE_ATTRS) ? model.send(key).try(:utc).try(:strftime, '%Y-%m-%dT%H:%M:%SZ') : model.send(key)
      end
      if is_problem
        data_hash['due_by'] = model.due_by.utc.strftime('%Y-%m-%dT%H:%M:%SZ')
        data_hash['permissions'] = { can_detach_association: current_user.has_problem_permission?(model) }
      else # change
        data_hash['permissions'] = { can_detach_association: current_user.has_change_permission?(model) }
      end
      data_hash['workspace_id'] = model.workspace_id
      data_hash
    end

    def build_meta
      {
        has_next: response.headers['Link'].present?
      }
    end

    def build_requester(itil_models)
      itil_models.map do |model|
        {
          'email': model.requester&.email,
          'id': model.requester_id,
          'name': model.requester&.display_name
        }
      end
    end
  end
end
