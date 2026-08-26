# frozen_string_literal: true

module ActivitiesLog
  module Services
    class ChangeRiskPolicyActivityService
      def initialize(payload, transformer)
        @transformer = transformer
        @payload = ((payload.is_a?(Hash) && payload.present?) ? payload : {}).with_indifferent_access
      end

      attr_reader :payload

      def change_risk_field_updated_content_line
        line = I18n.t(
          'change_activities.change_risk_policy_updated_title',
          policy_link: change_risk_policy_link(current_policy)
        )
        line
      end

      def build_risk_delta_lines
        risk_activity_lines = []
        if (r = @payload[:risk])
          risk_old, risk_new = r[0], r[1]
          from_lv = Itil::ChangeConstants.translate_risk_type_name(risk_old)
          to_lv = Itil::ChangeConstants.translate_risk_type_name(risk_new)
          risk_activity_lines << I18n.t('change_activities.change_risk_policy_risk_level_delta', from: @transformer.bold_tag(from_lv), to: @transformer.bold_tag(to_lv))
        end

        if (rs = @payload[:risk_score])
          new_score = rs[1]
          risk_activity_lines << I18n.t('change_activities.change_risk_policy_risk_score_delta', risk_score: @transformer.bold_tag(new_score.to_s))
        end

        unless @payload[:profile_score].nil?
          score_display = @payload[:profile_score]
          pol = current_policy
          rp = pol[:risk_profile]
          profile_link = change_risk_profile_link(rp.with_indifferent_access, pol[:workspace_id])
          score_row = I18n.t('change_activities.change_risk_policy_automatic_score', profile_link: profile_link, automatic_score: score_display)
          risk_activity_lines << score_row
        end

        risk_activity_lines
      end

      private

      def current_policy
        @current_policy ||= @payload[:policy].with_indifferent_access
      end

      def change_risk_policy_link(pol)
        @transformer.generate_link(
          type: :change_risk_policy,
          id: pol[:id],
          name: pol[:name],
          workspace_id: pol[:workspace_id]
        )
      end

      def change_risk_profile_link(profile, workspace_id)
        @transformer.generate_link(
          type: :change_risk_profile,
          id: profile[:id],
          name: profile[:name],
          workspace_id: workspace_id
        )
      end
    end
  end
end
