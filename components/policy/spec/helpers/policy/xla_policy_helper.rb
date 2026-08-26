# frozen_string_literal: true

module Policy
  module XlaPolicyHelper
    # =========================================================================
    # Score Entry Builders
    # =========================================================================

    def deduction(operator: 'greater_than', unit: 'percentage', value: 100, score: -50)
      { operator: operator, unit: unit, value: value, score: score }
    end

    def reward(operator: 'lesser_than', unit: 'percentage', value: 60, score: 10)
      { operator: operator, unit: unit, value: value, score: score }
    end

    # =========================================================================
    # Rule Builders — one per XLA_THEME_RULES entry
    # Each returns a { rule_name => { deductions: ..., rewards: ... } } hash.
    # Pass explicit arrays to override defaults; call with no args for sensible defaults.
    # =========================================================================

    def due_by_rule(deductions: nil, rewards: nil)
      {
        due_by: {
          deductions: { any: deductions || [deduction(operator: 'greater_than', unit: 'percentage', value: 100, score: -50)] },
          rewards: { any: rewards || [reward(operator: 'lesser_than', unit: 'percentage', value: 60, score: 10)] }
        }
      }
    end

    def avg_agent_response_time_rule(deductions: nil, rewards: nil)
      {
        avg_agent_response_time: {
          deductions: { any: deductions || [deduction(operator: 'greater_than', unit: 'minutes', value: 100, score: -20)] },
          rewards: { any: rewards || [reward(operator: 'less_than', unit: 'minutes', value: 30, score: 15)] }
        }
      }
    end

    def fr_due_by_rule(deductions: nil, rewards: nil)
      {
        fr_due_by: {
          deductions: { any: deductions || [deduction(operator: 'greater_than', unit: 'percentage', value: 100, score: -20)] },
          rewards: { any: rewards || [reward(operator: 'lesser_than', unit: 'percentage', value: 60, score: 10)] }
        }
      }
    end

    def reopen_rate_rule(deductions: nil, rewards: nil)
      {
        reopen_rate: {
          deductions: { any: deductions || [deduction(operator: 'greater_than', unit: 'count', value: 3, score: -20)] },
          rewards: { any: rewards || [reward(operator: 'lesser_than', unit: 'count', value: 2, score: 10)] }
        }
      }
    end

    # Reopen rate rows for XLA integration specs (quality-only theme): the engine re-evaluates from
    # the 100-point baseline, so 1st reopen applies only the +reopen_count > 0+ row (−30 → 70); 2nd reopen
    # matches both rows and yields 50. Pair with level thresholds in examples (e.g. 80, 55) accordingly.
    def xla_integration_reopen_rate_deductions
      [
        {
          operator: 'greater_than', unit: 'count', field_type: 'reopen_count',
          evaluate_on: 'ticket', value: 0, score: -30
        },
        {
          operator: 'greater_than', unit: 'count', field_type: 'reopen_count',
          evaluate_on: 'ticket', value: 1, score: -50
        }
      ]
    end

    def public_reassignment_rate_rule(deductions: nil, rewards: nil)
      {
        public_reassignment_rate: {
          deductions: { any: deductions || [deduction(operator: 'greater_than', unit: 'count', value: 5, score: -20)] },
          rewards: { any: rewards || [reward(operator: 'lesser_than', unit: 'count', value: 3, score: 10)] }
        }
      }
    end

    def resolution_note_rule(deductions: nil, rewards: nil)
      {
        resolution_note: {
          deductions: { any: deductions || [] },
          rewards: { any: rewards || [{ operator: 'is', value: 'added', score: 30 }] }
        }
      }
    end

    def ticket_updates_by_requester_rule(deductions: nil, rewards: nil)
      {
        ticket_updates_by_requester: {
          deductions: { any: deductions || [deduction(operator: 'greater_than', unit: 'count', value: 5, score: -10)] },
          rewards: { any: rewards || [reward(operator: 'less_than', unit: 'count', value: 3, score: 10)] }
        }
      }
    end

    def requester_response_count_rule(deductions: nil, rewards: nil)
      {
        requester_response_count: {
          deductions: { any: deductions || [deduction(operator: 'greater_than', unit: 'count', value: 10, score: -15)] },
          rewards: { any: rewards || [reward(operator: 'less_than', unit: 'count', value: 3, score: 10)] }
        }
      }
    end

    # =========================================================================
    # Theme Builders — wrap one or more rule hashes under their theme key
    # =========================================================================

    def reliability_theme(rules = due_by_rule)
      { reliability: rules }
    end

    def quality_theme(rules = avg_agent_response_time_rule)
      { quality: rules }
    end

    def effort_theme(rules = ticket_updates_by_requester_rule)
      { effort: rules }
    end

    # =========================================================================
    # Top-Level Composition
    # =========================================================================

    def build_action_data(reliability:, quality:, effort:, themes:)
      {
        theme_weightages: { reliability: reliability, quality: quality, effort: effort },
        conditions: { all: themes }
      }
    end

    # =========================================================================
    # Policy CRUD Helpers
    # =========================================================================

    def create_xla_policy(params = {})
      policy = FactoryBot.build(:xla_policy, params.except(:condition_data, :action_data, :escalations))

      ad = normalize_action_data_for_db(params[:action_data] || minimal_action_data)
      policy.build_policy_detail(account_id: policy.account_id,
                                 condition_data: params[:condition_data] || minimal_condition_data,
                                 action_data: ad)

      policy.build_escalation(account_id: policy.account_id, escalation_config: params[:escalations]) if params[:escalations].present?

      policy.save!
      policy
    end

    # =========================================================================
    # Path Helpers
    # =========================================================================

    def xla_base_path(workspace_id = nil)
      ws_id = workspace_id || Workspace.current.try(:display_id)
      "/api/_/ws/#{ws_id}/xla-policies"
    end

    def xla_policy_path(id, workspace_id = nil)
      "#{xla_base_path(workspace_id)}/#{id}"
    end

    def xla_toggle_path(id, workspace_id = nil)
      "#{xla_policy_path(id, workspace_id)}/toggle"
    end

    # =========================================================================
    # Payload Helpers
    # =========================================================================

    def full_xla_payload(overrides = {})
      {
        name: overrides[:name] || "XLA Policy #{SecureRandom.hex(4)}",
        description: overrides[:description] || 'Integration test policy',
        active: overrides.fetch(:active, true),
        condition_data: overrides[:condition_data] || default_condition_data,
        action_data: overrides[:action_data] || default_action_data,
        escalations: overrides[:escalations] || default_escalations
      }.merge(overrides.except(:name, :description, :active, :condition_data, :action_data, :escalations))
    end

    def minimal_xla_payload(overrides = {})
      {
        name: overrides[:name] || "XLA Policy #{SecureRandom.hex(4)}",
        description: overrides[:description] || '',
        active: overrides.fetch(:active, true),
        condition_data: overrides[:condition_data] || minimal_condition_data,
        action_data: overrides[:action_data] || minimal_action_data
      }.merge(overrides.except(:name, :description, :active, :condition_data, :action_data))
    end

    # =========================================================================
    # Data Defaults
    # =========================================================================

    def default_condition_data
      {
        any: [
          { name: 'requester_id', operator: 'is', value: '1', evaluate_on: 'ticket', field_type: 'choicelist_not_empty' },
          { name: 'ticket_type', operator: 'includes', value: ['Incident'], evaluate_on: 'ticket', field_type: 'choicelist_not_empty' },
          { name: 'source', operator: 'is_not', value: '1', evaluate_on: 'ticket', field_type: 'choicelist_not_empty' },
          { name: 'status', operator: 'is', value: '3', evaluate_on: 'ticket', field_type: 'choicelist_not_empty' },
          { name: 'urgency', operator: 'is_not', value: '2', evaluate_on: 'ticket', field_type: 'choicelist_not_empty' },
          { name: 'impact', operator: 'is_not', value: '2', evaluate_on: 'ticket', field_type: 'choicelist_not_empty' },
          { name: 'priority', operator: 'is_not', value: '2', evaluate_on: 'ticket', field_type: 'choicelist_not_empty' },
          { name: 'group_id', operator: 'is_not', value: '3', evaluate_on: 'ticket', field_type: 'dropdown_blank' },
          { name: 'category', operator: 'is_not', value: 'Hardware', evaluate_on: 'ticket', field_type: 'dropdown_blank' },
          { name: 'checkbox_1', operator: 'is', value: 'selected', evaluate_on: 'ticket', field_type: 'checkbox' },
          { name: 'number_1', operator: 'is_not', value: 90, evaluate_on: 'ticket', field_type: 'number' },
          { name: 'vip_user', operator: 'is', value: 'not_selected', evaluate_on: 'ticket', field_type: 'checkbox' },
          { name: 'location_id', operator: 'is_not', value: '1', evaluate_on: 'ticket', field_type: 'dropdown' },
          { name: 'requester_group_ids', operator: 'includes', value: %w[1 2], evaluate_on: 'ticket', field_type: 'multiselect_choicelist' }
        ]
      }
    end

    def minimal_condition_data
      { any: [{ name: 'priority', operator: 'is', value: '4', evaluate_on: 'ticket' }] }
    end

    def default_action_data
      build_action_data(
        reliability: 0, quality: 60, effort: 40,
        themes: [quality_theme(default_quality_rules), effort_theme(default_effort_rules)]
      )
    end

    def minimal_action_data(weightages: { reliability: 100, quality: 0, effort: 0 })
      build_action_data(
        reliability: weightages[:reliability], quality: weightages[:quality], effort: weightages[:effort],
        themes: [reliability_theme(due_by_rule)]
      )
    end

    def default_escalations
      { '1' => { score: 100, agents_id: [-1], ag_list: [] } }
    end

    # --- XLA test escalation config (1–4 policy levels) ---------------------------------
    # String keys + JSON-shaped inner keys match storage and +Escalation::Xla::Base#escalation_rule_for_level+.
    # +score+ = threshold: breach for that level when current XLA score is *below* this (see +calculate_breached_levels+).
    XLA_TEST_ESCALATION_PER_LEVEL = [
      { 'score' => 60, 'agents_id' => [-1], 'ag_list' => [] },
      { 'score' => 40, 'agents_id' => [-1, -2], 'ag_list' => [] },
      { 'score' => 30, 'agents_id' => [-1, -2], 'ag_list' => [] },
      { 'score' => 20, 'agents_id' => [-1, -2], 'ag_list' => [] }
    ].freeze

    # Named presets: use like +ESCALATION_1_LEVEL+ or +ESCALATION_2_LEVEL+ in specs (1–4 keys, respective data per level).
    ESCALATION_1_LEVEL = { '1' => XLA_TEST_ESCALATION_PER_LEVEL[0] }.freeze
    ESCALATION_2_LEVEL = { '1' => XLA_TEST_ESCALATION_PER_LEVEL[0], '2' => XLA_TEST_ESCALATION_PER_LEVEL[1] }.freeze
    ESCALATION_3_LEVEL = {
      '1' => XLA_TEST_ESCALATION_PER_LEVEL[0],
      '2' => XLA_TEST_ESCALATION_PER_LEVEL[1],
      '3' => XLA_TEST_ESCALATION_PER_LEVEL[2]
    }.freeze
    ESCALATION_4_LEVEL = {
      '1' => XLA_TEST_ESCALATION_PER_LEVEL[0],
      '2' => XLA_TEST_ESCALATION_PER_LEVEL[1],
      '3' => XLA_TEST_ESCALATION_PER_LEVEL[2],
      '4' => XLA_TEST_ESCALATION_PER_LEVEL[3]
    }.freeze

    # @param levels [Integer] how many levels to include, 1–4; default 1
    def xla_test_escalation_config(levels: 1)
      n = levels.to_i
      n = 1 if n < 1
      n = 4 if n > 4
      (1..n).each_with_object({}) do |i, h|
        h[i.to_s] = XLA_TEST_ESCALATION_PER_LEVEL[i - 1].merge({})
      end
    end

    # Ensures a TICKET_XLA_SCORE_BREACHED row for the workspace, +agent_notification+ true, same as workspace seed.
    def ensure_xla_breach_email_notification_for_workspace!(workspace_id:)
      existing = Itil::EmailNotification.find_by(
        account_id: Account.current.id,
        workspace_id: workspace_id,
        notification_type: EmailNotification::TICKET_XLA_SCORE_BREACHED
      )
      if existing
        existing.update!(agent_notification: true) unless existing.agent_notification?
        return existing
      end

      Itil::EmailNotification.create!(
        Seeds::Workspace::Itsm::EmailNotifications.xla_score_breached_notification_row(
          account_id: Account.current.id,
          workspace_id: workspace_id
        )
      )
    end

    def action_data_with_weightages(reliability, quality, effort)
      themes = []
      themes << reliability_theme(due_by_rule) if reliability > 0
      themes << quality_theme(avg_agent_response_time_rule) if quality > 0
      themes << effort_theme(ticket_updates_by_requester_rule) if effort > 0
      build_action_data(reliability: reliability, quality: quality, effort: effort, themes: themes)
    end

    private

    def default_quality_rules
      avg_agent_response_time_rule(
        deductions: [deduction(operator: 'greater_than', unit: 'minutes', value: 100, score: -150)],
        rewards: [reward(operator: 'less_than', unit: 'minutes', value: 30, score: 15)]
      ).merge(
        fr_due_by_rule(
          deductions: [deduction(operator: 'greater_than_or_equal', unit: 'percentage', value: 34, score: -20)],
          rewards: [reward(operator: 'lesser_than', unit: 'percentage', value: 34, score: 90)]
        ),
        reopen_rate_rule(
          deductions: [deduction(operator: 'greater_than', unit: 'count', value: 78, score: -20)],
          rewards: [reward(operator: 'lesser_than', unit: 'count', value: 88, score: 40)]
        ),
        public_reassignment_rate_rule(
          deductions: [deduction(operator: 'greater_than', unit: 'count', value: 23, score: -90)],
          rewards: [reward(operator: 'lesser_than', unit: 'count', value: 34, score: 30)]
        )
      )
    end

    def default_effort_rules
      ticket_updates_by_requester_rule(
        deductions: [deduction(operator: 'greater_than', unit: 'count', value: 56, score: -30)],
        rewards: [reward(operator: 'lesser_than', unit: 'count', value: 55, score: 30)]
      ).merge(
        requester_response_count_rule(
          deductions: [deduction(operator: 'greater_than', unit: 'count', value: 90, score: -30)],
          rewards: [reward(operator: 'lesser_than', unit: 'count', value: 55, score: 30)]
        )
      )
    end

    def normalize_action_data_for_db(action_data)
      data = action_data.deep_symbolize_keys
      return data unless data.dig(:conditions, :all).is_a?(Array)

      ::Policy::Policies::Ticket::XlaActionDataNormalizer.call(data)
    end
  end
end
