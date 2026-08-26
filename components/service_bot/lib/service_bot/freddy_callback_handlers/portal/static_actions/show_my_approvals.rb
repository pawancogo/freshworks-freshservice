# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Portal
      module StaticActions
        class ShowMyApprovals < BaseIntent
          DEFAULT_LIST_SIZE = 10

          private

          def template_name
            approvals.blank? ? :simple_message : :approvals_list
          end

          def template_params
            {
              message: message,
              approvals: approvals,
            }
          end

          def approvals
            @approvals ||= ServiceBot::Approval::ServiceHandler.new(options: { per_page: DEFAULT_LIST_SIZE }).pending_approvals_with_meta[:approvals]
          end

          def message
            approvals.blank? ? I18n.t('answer_bot.all_caught_up') : I18n.t('answer_bot.approvals_show_message', user_name: User.current.first_name(strip: true))
          end

          def mime_type
            approvals.blank? ? 'text/md' : 'card/approvals'
          end
        end
      end
    end
  end
end
