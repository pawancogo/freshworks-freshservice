# frozen_string_literal: true
Authority::Authorization::PrivilegeList.build do
  edit_ticket_properties do
    resource :'itam/ticket_ci_association', only: [:associate, :disassociate], owned_by: { scoper: :tickets, find_by: :display_id }, visible_to: [:business_agent]
  end

  edit_releases do
    resource :'itam/release_ci_association', only: [:associate, :disassociate], owned_by: { scoper: :releases, find_by: :display_id, param_name: :release_id }
  end

  edit_changes do
    resource :'itam/change_ci_association', only: [:associate, :disassociate], owned_by: { scoper: :itil_changes, find_by: :display_id, param_name: :change_id }
  end

  edit_problems do
    resource :'itam/problem_ci_association', only: [:associate, :disassociate], owned_by: { scoper: :problems, find_by: :display_id, param_name: :problem_id }
  end

  manage_tickets do
    resource :'itam/ticket_ci_association', only: [:associated_cis, :find_replacement], visible_to: [:business_agent]
  end

  view_changes do
    resource :'itam/change_ci_association', only: [:associated_cis]
  end

  view_problems do
    resource :'itam/problem_ci_association', only: [:associated_cis]
  end

  view_releases do
    resource :'itam/release_ci_association', only: [:associated_cis]
  end

  manage_contracts do
    resource :'itam/contract_ci_association', only: [:associate]
  end

  manage_ci do
    resource :'itam/cmdb_request', only: [:destroy], visible_to: [:business_agent]
  end
end
