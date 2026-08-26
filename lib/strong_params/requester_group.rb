# frozen_string_literal: true
module StrongParams
  module RequesterGroup
    private

    def accessible_permit_keys
      [:name, :description, :filter_data, :manual_addition, :api_name, :requesters_list, :requester_ids, :workspace_id]
    end

    def permit_cname
      :itil_requester_group
    end

    def allowed_permit_action?
      [:create, :update].include?(action_name.to_sym)
    end

    def permit_params
      params[permit_cname] = params[permit_cname].except(:member_list).permit(*accessible_permit_keys)
    end
  end
end
