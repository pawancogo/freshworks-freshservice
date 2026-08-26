# frozen_string_literal: true

# Shared helpers, hooks, and lets for ticket XLA policy + escalation integration specs.
# Included by ticket_xla_policy_escalation_spec.rb, ticket_xla_policy_escalation_2_spec.rb,
# ticket_xla_policy_escalation_3_spec.rb, ticket_xla_policy_escalation_4_spec.rb (manual helpers:
# ticket_xla_policy_escalation_manual_shared_context.rb).

require_relative '../../integration_spec_helper'
require 'sidekiq/testing'
require_relative '../../../components/policy/spec/helpers/policy/xla_policy_helper'

module Spec
  module Integration
    module Ticket
      # Zeitwerk: maps to this file path. RSpec shared context and helpers are defined below.
      module TicketXlaPolicyEscalationSpecShared
      end
    end
  end
end

RSpec.shared_context 'ticket XLA policy escalation integration base' do
  include Policy::XlaPolicyHelper
  include Integration::Core::TicketApiHelper
  include WorkspacesHelper
  include UsersTestHelper
  include RolesHelper
  # After +create_ticket!+ / +update_ticket+ under +Sidekiq::Testing.fake!+, drain only
  # +Escalation::EscalationWorker+ (XLA breach path). Avoid +Sidekiq::Worker.drain_all+: it runs
  # +Admin::Dispatcher::TicketWorker+ → +Helpdesk::Dispatcher+, which expects +Account.current+
  # and breaks once the integration request clears thread locals. Anonymous module avoids Zeitwerk/Naming on a nested constant.
  prepend(Module.new do
    def create_ticket!(headers:, **attrs)
      super(headers: headers, **attrs).tap { xla_escalation_drain_sidekiq! }
    end

    def update_ticket(ticket_id:, bypass_mandatory: nil, headers: {}, **attrs)
      super(
        ticket_id: ticket_id,
        bypass_mandatory: bypass_mandatory,
        headers: headers,
        **attrs
      ).tap { xla_escalation_drain_sidekiq! }
    end
  end)

  # See prepend block above; also call +xla_escalation_drain_sidekiq!+ after non-ticket HTTP (e.g. SLA policy +put+) in fake mode.
  # +Escalation::Trigger.escalation_redis_key+ and +Escalation::Xla::Base+ use +Account.current+; restore it before
  # draining because integration requests clear thread-local account.
  def xla_escalation_drain_sidekiq!
    return unless Sidekiq::Testing.fake?

    acct = @integration_account
    return if acct.blank?

    loop do
      break if Escalation::EscalationWorker.jobs.empty?

      acct.make_current
      Workspace.primary_workspace&.make_current
      Escalation::EscalationWorker.drain
    end
  end

  let(:xla_breach_notification_type) { EmailNotification::TICKET_XLA_SCORE_BREACHED }
  let(:expected_xla_breach_template_list_name) do
    token = EmailNotification::TICKET_EMAIL_NOTIFICATION_TYPES[xla_breach_notification_type]
    I18n.t("itil.ticket.#{token}")
  end

  # Admin → Email Notifications (ticket): +scoper#ticket_notifications+ from DB, then
  # +Itil::EmailNotificationsController#agent_and_requester_notification+ → +@agent_notifications+ (see
  # +arrange_agent_notifications+ / +agent_ignore_notifications+ in +lib/email/notification_helper.rb+).
  def agent_ticket_notifications_from_email_admin_list(itil_workspace, notification_type: 'ticket')
    itil_workspace.make_current
    return [] unless WorkspaceStrategies::Helpers::EmailNotification.fetch('show_agent_notifications')

    scoper = WorkspaceStrategies::Helpers::EmailNotification.fetch('scoper', Workspace.current)
    e_notifications = scoper.send(:"#{notification_type}_notifications").includes(:dynamic_notification_templates)
    controller = Itil::EmailNotificationsController.new
    controller.instance_variable_set(:@notification_type, notification_type)
    controller.send(:agent_and_requester_notification, e_notifications)
    controller.instance_variable_get(:@agent_notifications) || []
  end

  def ticket_module_agent_notification_types_after_list_filter(itil_workspace)
    agent_ticket_notifications_from_email_admin_list(itil_workspace).map(&:notification_type)
  end

  def fetch_ticket(ticket_id:, include: nil, headers: {})
    get_ticket(ticket_id: ticket_id, include: include, headers: headers)
  end

  # +Helpdesk::Ticket+ for the v2 +display_id+ under the current integration account (no HTTP).
  def integration_ticket_for_display_id(display_id)
    ::Helpdesk::Ticket.find_by!(display_id: display_id, account_id: @integration_account.id)
  end

  # Persisted XLA score from +xla_detail+ (delegated on +Helpdesk::Ticket+; +reload+ picks up after_commit recompute).
  def ticket_xla_score(ticket)
    raise ArgumentError, 'expected Helpdesk::Ticket' unless ticket.is_a?(::Helpdesk::Ticket)

    ticket.reload
    s = ticket.xla_detail&.xla_score
    return if s.nil?

    Integer(s)
  end

  # String form of current XLA level (matches API +xla+ payload sense) for body substring expectations.
  def ticket_xla_status_for_expect(ticket)
    raise ArgumentError, 'expected Helpdesk::Ticket' unless ticket.is_a?(::Helpdesk::Ticket)

    ticket.reload
    return if ticket.xla_score_level.nil?

    ::XlaConstants::SCORE_LEVEL_BY_VALUE[ticket.xla_score_level]&.to_s
  end

  def xla_capture_escalation_params
    captured = []
    delivery = instance_double(ActionMailer::MessageDelivery)
    allow(delivery).to receive(:deliver_custom)
    allow(SlaNotifier).to receive(:escalation) do |_entity, _agent, params|
      captured << params.deep_dup
      delivery
    end
    captured
  end

  def integration_admin_user
    @integration_account.make_current
    admin_role = @integration_account.roles.account_admin_role
    @integration_account.users.joins(:user_roles).where(user_roles: { role_id: admin_role.id }).first ||
      add_test_agent(@integration_account, role: admin_role.id)
  end

  # Shared by +XLA policy + v2 ticket+ and manual escalation examples. Score path from 100: 1st reopen → 70, 2nd → 50
  # (+Policy::XlaPolicyHelper#xla_integration_reopen_rate_deductions+; full recalc, not cumulative −45/−45).
  def build_default_reopen_deduction_action_data
    build_action_data(
      reliability: 0,
      quality: 100,
      effort: 0,
      themes: [
        quality_theme(
          reopen_rate_rule(
            deductions: xla_integration_reopen_rate_deductions,
            rewards: []
          )
        )
      ]
    )
  end

  # One first reopen: 100 − 85 → 15, so a 4-level policy can breach levels 1–4 in a single transition.
  def build_single_reopen_85pt_drop_action_data
    build_action_data(
      reliability: 0,
      quality: 100,
      effort: 0,
      themes: [
        quality_theme(
          reopen_rate_rule(
            deductions: [
              {
                operator: 'greater_than', unit: 'count', field_type: 'reopen_count',
                evaluate_on: 'ticket', value: 0, score: -85
              }
            ],
            rewards: []
          )
        )
      ]
    )
  end

  def default_xla_condition_data
    { any: [{ name: 'workspace_id', operator: 'is', value: workspace_display_id.to_s, evaluate_on: 'ticket' }] }
  end

  let(:agent) { integration_admin_user }

  let(:api_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(agent)
    }
  end

  let(:workspace_display_id) { Workspace.primary_workspace.display_id }
  # 1–4: +xla_test_escalation_config+ levels; override per example.
  let(:xla_policy_escalation_levels) { 1 }

  before do
    @integration_account = make_account_current
    Workspace.primary_workspace&.make_current
    allow_any_instance_of(Account).to receive(:itsm_ticket_xla_policy?).and_return(true)
    stub_request(:any, /formserv-staging\.freshworksapi\.com/).to_rack(FakeFormserv)
    stub_request(:any, /freshidtest\.local\.dev/).to_rack(FakeFreshid)
    stub_request(:any, /central-staging\.freshworksapi\.com/).to_rack(FakeCentralServ) if EnvHelper.mock_central?
    stub_request(:any, /mailservice\.email-stag\.com/).to_rack(FakeEmailServ) if EnvHelper.mock_email?
    stub_request(:any, /lego-stage\.freshworksapi\.com/).to_rack(FakeLegoServ) if EnvHelper.mock_lego?
  end

  after do
    Sidekiq::Worker.clear_all
  end
end
