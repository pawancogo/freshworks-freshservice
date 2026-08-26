# frozen_string_literal: true

module Policy
  module Xla
    # Live XLA score API: builds the view object consumed by
    #   GET /tickets/:id/score                     (base payload)
    #   GET /tickets/:id/score?detailed_view=true  (base + detailed slice)
    #
    # Two-source strategy:
    #   * Fresh : `entity.compute_xla_score` -- pure business method on the
    #             PolicyConcerns::Xla concern. Returns the score hash when
    #             the entity is active AND the bound policy is live +
    #             active + has action_data; nil otherwise.
    #   * Stale : the persisted `xla_detail` row. Used whenever fresh
    #             compute returns nil (resolved ticket, deleted / inactive
    #             policy, ...).
    #
    # The detailed slice (pro tips) is dropped when the bound policy is not
    # currently renderable (deleted / inactive / no action_data).
    #
    # Entity-agnostic: touches the entity only via the PolicyConcerns::Xla
    # contract (xla_detail, compute_xla_score, cached_xla_policy_details,
    # xla_policy_config), so Change / Problem pick this up for free.
    #
    # The service NEVER raises to the caller. On any failure it logs and
    # returns an empty hash so the client always gets a well-formed JSON
    # body.
    class LiveScoreService
      include ::XlaConstants

      attr_reader :entity, :detailed_view

      def initialize(entity, detailed_view: false)
        @entity        = entity
        @detailed_view = detailed_view
        @payload       = {}
      end

      # Returns an OpenStruct consumed by LiveScoreBlueprint, or an empty
      # hash on failure (so the controller always gets a well-formed body).
      def call
        populate_score_payload
        populate_detailed_payload if detailed_view_allowed?
        build_view_object
      rescue StandardError => e
        Rails.logger.error(
          "[Xla] LiveScoreService failed for #{entity.class.name}##{entity.id}: " \
          "#{e.class}: #{e.message}"
        )
        {}
      end

      private

      # Merges the fresh-or-stale score hash into the running payload.
      # Early-outs when the entity has no xla_detail row -- nothing to render.
      def populate_score_payload
        return if entity.xla_detail.blank?

        @payload.merge!(fetch_score_data)
      end

      # Adds `detailed_parameters` + `protips_sub_attributes` to the payload.
      # Pro tips are strictly meta-driven, so this runs only when meta is
      # present (either live compute succeeded or a prior save persisted meta).
      def populate_detailed_payload
        @payload.merge!(
          ::XlaScore::ProTipsComputationService.new(
            meta:          @payload[:meta],
            action_data:   policy_details[:action_data],
            entity_active: entity_active?
          ).call
        )
      end

      # Gate for the detailed slice:
      #   * caller asked for it (?detailed_view=true)
      #   * bound policy is currently renderable (active + has action_data)
      #   * we have a meta blob to drive the pro-tips computation
      def detailed_view_allowed?
        detailed_view && policy_renderable? && @payload[:meta].present?
      end

      # Shapes the final view object consumed by LiveScoreBlueprint.
      def build_view_object
        return {} if @payload.blank?

        OpenStruct.new(
          xla_score:                    @payload[:xla_score].to_i,
          xla_score_level:              label_for(@payload[:xla_score_level]),
          xla_score_calculation_due_by: entity.xla_detail.xla_recal_due_by&.utc&.iso8601,
          **theme_blocks,
          detailed_parameters:          @payload[:detailed_parameters],
          protips_sub_attributes:       @payload[:protips_sub_attributes]
        )
      end

      # Fresh compute first; fall back to the persisted row so every caller
      # gets some answer. Both branches return the same shape:
      #   { xla_score:, <theme>_score:, <theme>_score_level:, ..., meta: }
      def fetch_score_data
        fresh_scores = entity.compute_xla_score
        return fresh_scores if fresh_scores.present?

        stale_scores = (XLA_SCORE_KEYS + XLA_SCORE_LEVEL_KEYS).index_with { |field| entity.send(field) }
        stale_scores.merge(meta: entity.xla_detail.meta || {})
      end

      # Per-theme block as defined by the API schema:
      #   { reliability: { score:, max_score:, score_level: }, ... }
      # When meta.theme_weightages is present, API validation guarantees a
      # numeric weight per theme; legacy xla_detail rows may have no meta —
      # then we emit no theme blocks.
      # Themes with zero weight are omitted from the payload.
      def theme_blocks
        weights = @payload.dig(:meta, :theme_weightages)
        return {} if weights.blank?

        THEMES.each_with_object({}) do |theme, result|
          weight = weights[theme]
          next if weight.zero?

          result[theme] = {
            score:       scale(@payload[:"#{theme}_score"], weight),
            max_score:   weight,
            score_level: label_for(@payload[:"#{theme}_score_level"])
          }
        end
      end

      # Raw 0..100 theme score -> weighted contribution, so the three theme
      # scores sum (roughly) to the composite xla_score.
      def scale(raw_score, weight)
        return 0 if raw_score.blank?

        ((raw_score.to_f * weight) / 100.0).round
      end

      def label_for(enum_value)
        SCORE_LEVEL_BY_VALUE[enum_value].to_s.upcase
      end

      def policy_renderable?
        policy_details[:active] && policy_details[:action_data].present?
      end

      # "Is the entity still alive for XLA purposes?" -- used by
      # ProTipsComputationService to collapse AT_RISK / BONUS_ELIGIBLE to
      # STABLE for terminal entities. Reuses the config's save-path gate;
      # outside a save transaction `resolved_now?` is always false, so this
      # collapses to "not in a terminal state".
      def entity_active?
        entity.xla_policy_config.should_compute_score?(entity)
      end

      def policy_details
        @policy_details ||= (entity.cached_xla_policy_details || {})
      end
    end
  end
end
