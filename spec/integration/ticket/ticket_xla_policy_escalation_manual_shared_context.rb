# frozen_string_literal: true

# Sidekiq fake (queue + explicit drain via +xla_escalation_drain_sidekiq!+ on ticket API), SlaNotifier spy,
# ticket lifecycle helpers, and XLA group DB helpers for manual XLA breach integration specs.
# Requires +include_context 'ticket XLA policy escalation integration base'+ first.
RSpec.shared_context 'ticket XLA manual breach example helpers' do
  around do |example|
    Sidekiq::Testing.fake! { example.run }
  end

  before do
    allow(SlaNotifier).to receive(:send_email).and_call_original
  end

  def manual_close_reopen!(public_id)
    close_ticket_only!(public_id)
    reopen_ticket_only!(public_id)
  end

  def close_ticket_only!(public_id)
    update_ticket(
      ticket_id: public_id,
      headers: api_headers,
      status: ::Ticket::TicketField::TicketStatus::CLOSED,
      resolution_notes: '<div>Closed for XLA integration test.</div>'
    )
  end

  def reopen_ticket_only!(public_id)
    update_ticket(
      ticket_id: public_id,
      headers: api_headers,
      status: ::Ticket::TicketField::TicketStatus::OPEN
    )
  end

  # XLA group scenarios (TC-61811672/73): create +Group+ / +AgentGroup+ with direct AR (+save(validate: false)+ / +create!+), not +create_group_with_agents+.
  # Use STI +Group+ (+type+ defaults to +'Group'+), not +Itil::Cab+: +Workspace#groups_from_cache+ loads
  # +Group.where(...).groups+ which is +where(type: 'Group')+ only — CAB rows are excluded, so escalation resolution sees no group.
  def clear_xla_escalation_group_caches!(account:, workspace_display_id:)
    Current.escalation_agent_group_list = nil
    ::Workspace.find_by(display_id: workspace_display_id, account_id: account.id)&.clear_workspace_groups_from_cache
  end

  def create_xla_group_with_member_user_ids_db!(account:, workspace_display_id:, name:, user_ids:)
    g = ::Group.new(
      account_id: account.id,
      name: name,
      workspace_id: workspace_display_id,
      observer_notification: false
    )
    g.save!
    user_ids.each do |uid|
      ::AgentGroup.create!(
        account_id: account.id,
        group_id: g.id,
        user_id: uid,
        workspace_id: workspace_display_id,
        observer: false
      )
    end
    clear_xla_escalation_group_caches!(account: account, workspace_display_id: workspace_display_id)
    g
  end
end
