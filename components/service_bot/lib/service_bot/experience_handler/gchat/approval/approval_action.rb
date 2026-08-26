# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Gchat
      module Approval
        class ApprovalAction
          include ServiceBot::ExperienceHandler::Gchat::ApprovalFinder

          LOG_PREFIX = '[ServiceBot::ExperienceHandler::Gchat::Approval::ApprovalAction]'

          APPROVAL_ACTIONS = {
            'FS_SERVICE_BOT_GCHAT_APPROVAL_APPROVE_IN_DM' => :approved,
            'FS_SERVICE_BOT_GCHAT_APPROVAL_REJECT_IN_DM' => :rejected
          }.freeze

          REJECT_MODAL_TEMPLATE = :gchat_reject_modal

          def initialize(params:)
            @params = params
          end

          def call
            ServiceBot::ExperienceHandler::Gchat::ResponseWrapper.wrap(perform)
          end

          private

          def perform
            unless approval
              Rails.logger.warn(
                "#{LOG_PREFIX} approval_lookup_failed action_id=#{indifferent_params[:action_id].inspect} " \
                "approval_id=#{approval_id.inspect} user_id=#{User.current&.id.inspect}"
              )
              return failure_response
            end

            return reject_remark_required_response if reject_remark_missing?

            save_approval_in_service ? success_response : failure_response
          end

          def reject_remark_missing?
            action.eql?(:rejected) && remark.blank?
          end

          def reject_remark_required_response
            ServiceBot::Actions::MessagePayloadFactory.new(
              template: REJECT_MODAL_TEMPLATE,
              template_params: {
                submit_payload: { approval_id: approval.id, message_approval_ids: card_message_approval_ids },
                error_message: I18n.t('integrations.slack_template.remark_required')
              }
            ).gchat_experience_response.deep_symbolize_keys
          end

          def action
            APPROVAL_ACTIONS[indifferent_params[:action_id].to_s] || :approved
          end

          def success_response
            list_card_response(success: true)
          end

          def failure_response
            list_card_response(success: false)
          end

          def list_card_response(success:)
            ServiceBot::ExperienceHandler::Gchat::Approval::ApprovalListCardBuilder.new(
              message_approval_ids: card_message_approval_ids,
              acted_approval_id: approval_id,
              interaction: action,
              success: success
            ).build
          end

          def card_message_approval_ids
            message_approval_ids_list.presence || [approval_id.to_i].compact
          end

          def remark
            form_input_value('approval_remark')
          end

          def form_input_value(name)
            widget = form_input_widget(name)
            return nil unless widget

            val = widget.dig(:stringInputs, :value)
            val = val.first if val.is_a?(Array)
            val.is_a?(String) ? val.strip.presence : val
          end

          def form_input_widget(name)
            form_input_sources.each do |inputs|
              widget = inputs[name.to_s]
              return widget if widget
            end
            nil
          end

          def form_input_sources
            [
              indifferent_params.dig(:common, :formInputs),
              action_block_payload_hash&.dig(:common, :formInputs)
            ].compact.select { |inputs| inputs.is_a?(Hash) }
          end

          def save_approval_in_service
            @approval_resp = ::Approval::ApprovalActionService.call(
              params: {
                id: service_side_id,
                approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[action],
                remark: remark
              },
              options: { client_type: :private, view: :private_index },
              action: :update_approval
            )
            @approval_resp.success?
          end

          def service_side_id
            return approval.id if approval.is_a?(::Approval::Record::Base)

            approval.try(:service_id).presence || approval_id
          end
        end
      end
    end
  end
end
