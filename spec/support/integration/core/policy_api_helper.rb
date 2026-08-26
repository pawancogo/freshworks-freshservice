# frozen_string_literal: true

require_relative '../base_api_helper'

# Policy API Helper
#
# Generic helper for policy API operations used in request specs
# (type: :request). Covers every policy type exposed by the unified
# PoliciesController:
#
#   /api/_/ws/:workspace_id/xla-policies
#   /api/_/ws/:workspace_id/risk-policies
#
# It is deliberately kept out of the policy component's spec helpers so that
# cross-component integration specs (ticket, xla_score) can consume it without
# pulling the policy component's full test harness.
#
# Usage:
#
#   RSpec.describe 'XLA policy matching', type: :request do
#     include Integration::Core::TicketApiHelper
#     include Integration::Core::PolicyApiHelper
#
#     let(:admin) { User.find_by(email: 'sample@freshservice.com') }
#     let(:headers) do
#       { 'Content-Type' => 'application/json',
#         'Authorization' => generate_authorization_header(admin) }
#     end
#
#     it 'binds matching XLA policy to created ticket' do
#       policy_id = create_policy!(
#         policy_type: :xla,
#         headers: headers,
#         condition_data: { all: [condition_rule(name: 'priority', value: '4')] }
#       )
#       create_ticket(subject: 'match', priority: 4, headers: headers)
#       ticket = Helpdesk::Ticket.last.reload
#       expect(ticket.xla_detail&.xla_policy_id).to eq(policy_id)
#     end
#   end
#
# The helper exposes two creation paths:
#
#   * create_policy_via_api / create_policy!  -- full HTTP round-trip
#     (contract validation, controller callbacks, blueprint rendering). Use
#     this when the test actually exercises the policy API.
#
#   * create_policy_via_factory                -- direct FactoryBot insert.
#     Use this for setup-heavy matching tests where the API layer is not
#     under test.
module Integration
  module Core
    module PolicyApiHelper
      include Integration::BaseApiHelper

      POLICY_SLUGS = {
        xla: 'xla-policies',
        risk: 'risk-policies'
      }.freeze

      FACTORY_NAMES = {
        xla: :xla_policy,
        risk: :risk_policy
      }.freeze

      POLICY_MODEL_CLASSES = {
        xla: 'Policy::Ticket::XlaPolicy',
        risk: 'Policy::Change::RiskPolicy'
      }.freeze

      # ══════════════════════════════════════════════════════════════════
      #  PATH HELPERS
      # ══════════════════════════════════════════════════════════════════

      def policy_base_path(policy_type: :xla, workspace_id: nil)
        ws_id = resolve_workspace_id(workspace_id)
        "/api/_/ws/#{ws_id}/#{POLICY_SLUGS.fetch(policy_type)}"
      end

      def policy_resource_path(id, policy_type: :xla, workspace_id: nil)
        "#{policy_base_path(policy_type: policy_type, workspace_id: workspace_id)}/#{id}"
      end

      def policy_toggle_path(id, policy_type: :xla, workspace_id: nil)
        "#{policy_resource_path(id, policy_type: policy_type, workspace_id: workspace_id)}/toggle"
      end

      def policy_reorder_path(policy_type: :xla, workspace_id: nil)
        "#{policy_base_path(policy_type: policy_type, workspace_id: workspace_id)}/reorder"
      end

      # ══════════════════════════════════════════════════════════════════
      #  API CRUD
      # ══════════════════════════════════════════════════════════════════

      # Full HTTP create. Returns parsed response body.
      def create_policy_via_api(policy_type: :xla, workspace_id: nil, headers: {}, **overrides)
        payload = build_payload(policy_type: policy_type, **overrides)
        post policy_base_path(policy_type: policy_type, workspace_id: workspace_id),
             params: payload.to_json, headers: json_headers(headers)
        parse_response_body
      end

      # Create + raise on non-201. Returns the numeric policy id.
      def create_policy!(policy_type: :xla, workspace_id: nil, headers:, **overrides)
        body = create_policy_via_api(policy_type: policy_type,
                                     workspace_id: workspace_id,
                                     headers: headers, **overrides)
        raise "policy create failed: #{response.status} - #{response.body}" unless response.status == 201
        body&.dig('policy', 'id')
      end

      def update_policy_via_api(id:, policy_type: :xla, workspace_id: nil, headers: {}, **attrs)
        put policy_resource_path(id, policy_type: policy_type, workspace_id: workspace_id),
            params: attrs.to_json, headers: json_headers(headers)
        parse_response_body
      end

      def toggle_policy_via_api(id:, policy_type: :xla, workspace_id: nil, headers: {})
        post policy_toggle_path(id, policy_type: policy_type, workspace_id: workspace_id),
             params: {}.to_json, headers: json_headers(headers)
        parse_response_body
      end

      def delete_policy_via_api(id:, policy_type: :xla, workspace_id: nil, headers: {})
        delete policy_resource_path(id, policy_type: policy_type, workspace_id: workspace_id),
               headers: json_headers(headers)
        nil
      end

      # Reorders policies to match `new_order` (array of policy records / ids).
      # The PoliciesController#reorder action expects a payload of the shape:
      #   { reorderlist: { "<id>" => <new_position>, ... },
      #     initial_items_position: { "<id>" => <current_position>, ... },
      #     reordered_items: [<id>, <id>, ...] }
      # We derive the payload from the initial and desired orders so test
      # sites only need to pass what they care about.
      def reorder_policies_via_api(new_order:, policy_type: :xla, workspace_id: nil, headers: {})
        ids = new_order.map { |p| p.respond_to?(:id) ? p.id : p }
        klass = POLICY_MODEL_CLASSES.fetch(policy_type).constantize
        current = klass.where(id: ids).index_by(&:id)
        reorderlist = {}
        idx = 0
        while idx < ids.size
          reorderlist[ids[idx].to_s] = idx + 1
          idx += 1
        end
        payload = {
          reorderlist: reorderlist,
          initial_items_position: ids.to_h { |id| [id.to_s, current[id]&.position || 0] },
          reordered_items: ids
        }
        post policy_reorder_path(policy_type: policy_type, workspace_id: workspace_id),
             params: payload.to_json,
             headers: json_headers(headers)
        parse_response_body
      end

      def list_policies_via_api(policy_type: :xla, workspace_id: nil, headers: {})
        get policy_base_path(policy_type: policy_type, workspace_id: workspace_id),
            headers: json_headers(headers)
        parse_response_body
      end

      def show_policy_via_api(id:, policy_type: :xla, workspace_id: nil, headers: {})
        get policy_resource_path(id, policy_type: policy_type, workspace_id: workspace_id),
            headers: json_headers(headers)
        parse_response_body
      end

      # ══════════════════════════════════════════════════════════════════
      #  FACTORY BOT FAST PATH
      # ══════════════════════════════════════════════════════════════════

      # Directly inserts a policy (and its policy_detail / escalation rows) via
      # FactoryBot. Use for matching/ordering tests that do not exercise the
      # HTTP creation path but need many policies provisioned quickly.
      def create_policy_via_factory(policy_type: :xla, workspace_id: nil, **attrs)
        factory = FACTORY_NAMES.fetch(policy_type)
        ws_id = resolve_workspace_id(workspace_id)
        condition_data = attrs.delete(:condition_data) || minimal_condition_data
        action_data    = attrs.delete(:action_data)    || minimal_action_data
        escalations    = attrs.delete(:escalations)

        policy = FactoryBot.build(factory, { workspace_id: ws_id }.merge(attrs))
        policy.build_policy_detail(
          account_id: policy.account_id,
          condition_data: condition_data,
          action_data: normalize_action_data_for_db(action_data, policy_type: policy_type)
        )
        policy.build_escalation(account_id: policy.account_id, escalation_config: escalations) if escalations.present?
        policy.save!
        policy
      end

      # ══════════════════════════════════════════════════════════════════
      #  PAYLOAD BUILDERS
      # ══════════════════════════════════════════════════════════════════

      # Build a full create/update payload for the given policy_type.
      # Caller may override any attribute via keyword arguments.
      def build_payload(policy_type: :xla, name: nil, description: nil, active: true,
                        condition_data: nil, action_data: nil, escalations: nil,
                        **extra)
        base = {
          name: name || unique_policy_name,
          description: description || 'Integration test policy',
          active: active,
          condition_data: condition_data || minimal_condition_data
        }
        case policy_type
        when :xla
          base[:action_data] = action_data || minimal_action_data
          base[:escalations] = escalations || default_xla_escalations
        end
        base.merge(extra)
      end

      def unique_policy_name(prefix: 'Policy')
        "#{prefix} #{SecureRandom.hex(4)}"
      end

      # ══════════════════════════════════════════════════════════════════
      #  CONDITION DATA HELPERS
      # ══════════════════════════════════════════════════════════════════

      # Build a single condition rule. Defaults to `priority is <value>`
      # shape which works for most standard choicelist fields.
      # Build a single condition rule for `condition_data`.
      #
      # For most ticket fields the persisted shape is just
      # `{ name, operator, value, evaluate_on, field_type }`. Custom and
      # standard lookup conditions persist two extra keys — `getter` and
      # `data_source` — so the matcher knows which lookup table to read.
      # Example for a custom_lookup against the BO `bo_6206`:
      #
      #   condition_rule(
      #     name: 'lf_bigint_02', value: '2',
      #     field_type: 'custom_lookup', getter: 'lookup_fields',
      #     data_source: 'bo_6206'
      #   )
      def condition_rule(name:, value:, operator: 'is', evaluate_on: 'ticket',
                         field_type: 'choicelist_not_empty', getter: nil,
                         data_source: nil)
        rule = { name: name, operator: operator, value: value,
                 evaluate_on: evaluate_on, field_type: field_type }
        rule[:getter] = getter if getter
        rule[:data_source] = data_source if data_source
        rule
      end

      # Wrap a list of rules under an `all` or `any` matcher.
      def conditions_wrapper(rules, match: :all)
        { match => Array(rules) }
      end

      # Minimal condition that matches tickets with priority urgent (4).
      def minimal_condition_data(rules = nil, match: :all)
        rules ||= [condition_rule(name: 'priority', value: '4')]
        conditions_wrapper(rules, match: match)
      end

      # ══════════════════════════════════════════════════════════════════
      #  ACTION DATA HELPERS (XLA)
      # ══════════════════════════════════════════════════════════════════

      def minimal_action_data(weightages: { reliability: 100, quality: 0, effort: 0 })
        build_xla_action_data(weightages: weightages)
      end

      # Build a full action_data payload covering every theme that has a
      # positive weight. Each theme uses the helper-defined default theme
      # block (reliability_theme / quality_theme / effort_theme). Pass a
      # custom theme block via the same-named keyword to override.
      def build_xla_action_data(weightages: { reliability: 100, quality: 0, effort: 0 },
                                reliability: nil, quality: nil, effort: nil)
        themes = []
        themes << (reliability || reliability_theme) if weightages[:reliability].to_i > 0
        themes << (quality     || quality_theme)     if weightages[:quality].to_i     > 0
        themes << (effort      || effort_theme)      if weightages[:effort].to_i      > 0
        themes << reliability_theme if themes.empty?

        {
          theme_weightages: weightages,
          conditions: { all: themes }
        }
      end

      # ── Theme block builders ────────────────────────────────────────────
      # Each theme block is shaped { theme_name: { metric: { deductions:
      # { any: [...] }, rewards: { any: [...] } } } } and is consumed by
      # `build_xla_action_data` (which sorts/normalizes via XlaActionDataNormalizer).
      def reliability_theme(rewards: nil, deductions: nil, metric: :due_by)
        rewards    ||= [score_entry(operator: 'lesser_than',
                                    field_type: 'resolution_time_bhrs',
                                    value: 60, score: 10)]
        deductions ||= [score_entry(operator: 'greater_than',
                                    field_type: 'resolution_time_bhrs',
                                    value: 100, score: -50)]
        { reliability: { metric => { deductions: { any: deductions }, rewards: { any: rewards } } } }
      end

      def quality_theme(rewards: nil, deductions: nil, metric: :avg_agent_response_time)
        rewards    ||= [score_entry(operator: 'lesser_than',
                                    field_type: 'avg_agent_response_time',
                                    value: 30, score: 10, unit: 'minutes')]
        deductions ||= [score_entry(operator: 'greater_than',
                                    field_type: 'avg_agent_response_time',
                                    value: 100, score: -20, unit: 'minutes')]
        { quality: { metric => { deductions: { any: deductions }, rewards: { any: rewards } } } }
      end

      def effort_theme(rewards: nil, deductions: nil, metric: :ticket_updates_by_requester)
        rewards    ||= [score_entry(operator: 'lesser_than',
                                    field_type: 'requester_update_frequency',
                                    value: 3, score: 10)]
        deductions ||= [score_entry(operator: 'greater_than',
                                    field_type: 'requester_update_frequency',
                                    value: 5, score: -10)]
        { effort: { metric => { deductions: { any: deductions }, rewards: { any: rewards } } } }
      end

      # Canonical score-rule entry (matches what XlaActionDataNormalizer
      # writes to the DB and what XlaScoreComputationService consumes).
      def score_entry(operator:, value:, score:, field_type:, evaluate_on: 'ticket', unit: nil)
        entry = {
          operator:    operator,
          field_type:  field_type,
          evaluate_on: evaluate_on,
          value:       value,
          score:       score
        }
        entry[:unit] = unit if unit
        entry
      end

      def default_xla_escalations
        { '1' => { score: 100, agents_id: [-1], ag_list: [] } }
      end

      # ══════════════════════════════════════════════════════════════════
      #  WORKSPACE SCOPE HELPERS
      # ══════════════════════════════════════════════════════════════════

      def global_workspace_id
        Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      end

      def primary_workspace_display_id
        Workspace.primary_workspace_display_id
      end

      # ══════════════════════════════════════════════════════════════════
      #  CLEANUP HELPERS
      # ══════════════════════════════════════════════════════════════════

      # Delete all policies of a given type for the current account. Useful
      # in `before` blocks to reset state between tests that rely on a clean
      # policy list (e.g. ordering / precedence tests).
      def cleanup_policies!(policy_type: :xla, account: Account.current)
        klass = POLICY_MODEL_CLASSES.fetch(policy_type).constantize
        klass.unscoped.where(account_id: account.id).find_each do |p|
          p.policy_detail&.delete
          p.escalation&.delete if p.respond_to?(:escalation)
          p.delete
        end
      end

      private

      def resolve_workspace_id(workspace_id)
        workspace_id || Workspace.current&.display_id || Workspace.primary_workspace_display_id
      end

      def json_headers(headers)
        { 'Content-Type' => 'application/json', 'Accept' => 'application/json' }.merge(headers)
      end

      def normalize_action_data_for_db(action_data, policy_type:)
        return action_data unless policy_type == :xla

        data = action_data.deep_symbolize_keys
        return data unless data.dig(:conditions, :all).is_a?(Array)

        ::Policy::Policies::Ticket::XlaActionDataNormalizer.call(data)
      end
    end
  end
end
