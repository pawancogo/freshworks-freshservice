# frozen_string_literal: true
module Catalog::UserVisibilityHelper
  class << self
    def item_agent_vis_query_ws(user)
      [
        Catalog::ItemConstants::AGENT_VIS_QUERY_STR_WITH_WS,
        Catalog::GroupVisibility::GROUP_TYPE[:agent_group],
        user.groups.pluck(:group_id),
        Catalog::GroupVisibility::GROUP_TYPE[:agent_workspace],
        user.user_workspaces(:manage_tickets).map(&:display_id),
        Catalog::Category::AGENT_GROUP_VISIBILITY[:visible_to_all]
      ]
    end

    def item_requester_vis_query(user)
      [
        Catalog::ItemConstants::REQ_CAT_VIS_QUERY_STR,
        Catalog::GroupVisibility::GROUP_TYPE[:requester_group],
        user.requester_group_mappings.pluck(:group_id),
        Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:all_requesters]
      ]
    end

    def category_agent_vis_query_ws(user)
      [
        Catalog::Category::AGENT_VIS_QUERY_STR_WITH_WS,
        Catalog::GroupVisibility::GROUP_TYPE[:agent_group],
        user.groups.pluck(:group_id),
        Catalog::GroupVisibility::GROUP_TYPE[:agent_workspace],
        user.user_workspaces(:manage_tickets).map(&:display_id),
        Catalog::Category::AGENT_GROUP_VISIBILITY[:visible_to_all]
      ]
    end

    def category_requester_vis_query(user)
      [
        Catalog::Category::REQ_CAT_VIS_QUERY_STR,
        Catalog::GroupVisibility::GROUP_TYPE[:requester_group],
        user.requester_group_mappings.pluck(:group_id),
        Catalog::Category::REQUESTER_GROUP_VISIBILITY[:visible_to_all]
      ]
    end

    def category_agent_vis_query(user)
      category_agent_vis_query_ws(user)
    end

    def item_agent_vis_query(user)
      item_agent_vis_query_ws(user)
    end
  end
end
