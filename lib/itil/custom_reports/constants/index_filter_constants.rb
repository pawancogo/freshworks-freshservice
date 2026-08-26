module Itil::CustomReports::Constants::IndexFilterConstants

  CHANGE_DATE_OPERATORS = [:created_at, :rs_assigned_at, :rs_planned_at, :rs_approved_at, :rs_release_at, :rs_review_at, :rs_closed_at]

  DATE_TYPE_VS_DATE_COLUMN = {
    "created_at" => "created_at",
    "planning_at" => "itil_change_states.planning_at",
    "assigned_at" => "itil_change_states.assigned_at",
    "approval_at" => "itil_change_states.approval_at",
    "pending_review_at" =>"itil_change_states.pending_review_at",
    "pending_release_at" => "itil_change_states.pending_release_at",
    "closed_at" =>"itil_change_states.closed_at"
  }

  MOD_NAME_VS_ID_COLUMN = {
    "ticket" => "helpdesk_tickets.id",
    "problem" => "itil_problems.id"
  }

  MOD_NAME_VS_MODEL_ASSOC_NAME = {
    "problem" => "itil_problems",
    "change" => "itil_changes",
    "incident" => "tickets"
  }

  MOD_NAME_VS_CUSTOM_FILTER = {
    "problem" => "Itil::Filters::CustomProblemFilter",
    "change" => "Itil::Filters::CustomChangeFilter"
  }

  ASSOC_IDS_FETCH_QUERY = {
    "change" => {
      "ticket" => "select id from itil_tickets where account_id = %{account_id} and change_id in (%{parent_mod_ids}) or change_cause_id in (%{parent_mod_ids})",
      "problem" => "select id from itil_problems where account_id = %{account_id} and change_id in (%{parent_mod_ids})"
    }
  }
end
