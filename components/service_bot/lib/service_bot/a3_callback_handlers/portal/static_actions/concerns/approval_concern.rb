# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Portal
      module StaticActions
        module Concerns
          module ApprovalConcern
            extend ActiveSupport::Concern

            APPROVAL_PATHS = [
              [:output, :result, :approvals]
            ].freeze

            private

            def approvals
              @_approvals ||= Array.wrap(extract_approval_data).filter_map do |approval|
                approval.with_indifferent_access if approval.is_a?(Hash) && approval.present?
              end
            end

            def extract_approval_data
              body = response_body
              return [] unless body.is_a?(Hash)

              APPROVAL_PATHS.lazy.filter_map { |path| body.dig(*path) }.first
            end

            def response_body
              parse_json_body(system_action_annotation&.dig(:response, :body))
            end

            def approval_items
              approvals.map { |approval| transform_approval(approval) }
            end

            def transform_approval(approval)
              approvable = approval[:approvable].is_a?(Hash) ? approval[:approvable].with_indifferent_access : {}

              {
                id: approval[:id] || approval[:approval_id],
                title: approvable[:subject] || approvable[:title],
                type: approvable[:type] || approval[:approvable_type],
                display_id: approvable[:id],
                human_display_id: approvable[:human_display_id],
                approval_url: approval[:public_url] || approval[:approval_url],
                approval_status: approval[:approval_status] || approval[:status] || approval[:approval_status_hash],
                created_on: approval[:created_on] || approval[:created_at]
              }
            end

            def approvals_found_text
              user_name = User.current&.first_name(strip: true).to_s
              I18n.t('answer_bot.approvals_show_message', user_name: user_name)
            end

            def no_approvals_text
              I18n.t('answer_bot.all_caught_up')
            end

            def summary_text
              approvals.present? ? approvals_found_text : no_approvals_text
            end

            def mime_type
              approvals.present? ? 'card/approvals' : 'text/md'
            end

            def build_content
              {
                summary_text: summary_text,
                type: approvals_present_type,
                items: approval_items
              }
            end

            def approvals_present?
              approvals.present?
            end

            def approvals_present_type
              approvals_present? ? 'approvals' : 'message'
            end

            def tickets
              approvals
            end
          end
        end
      end
    end
  end
end
