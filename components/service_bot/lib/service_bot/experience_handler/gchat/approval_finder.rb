# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Gchat
      module ApprovalFinder
        LOG_PREFIX = '[ServiceBot::ExperienceHandler::Gchat::ApprovalFinder]'

        def approval
          @_approval ||= begin
            primary = Account.current.approvals_writes_to_service? ? approval_from_service : approval_from_db
            primary || (Account.current.approvals_writes_to_service? ? approval_from_db : approval_from_service)
          end
        end

        def approval_id
          preserved_context[:approval_id]
        end

        def message_approval_ids_list
          Array(preserved_context[:message_approval_ids]).map(&:to_i).reject(&:zero?).presence
        end

        def preserved_context
          @_preserved_context ||= begin
            dialog_ctx = dialog_parameter_context
            if dialog_ctx[:approval_id].present?
              dialog_ctx
            else
              btn = button_action_value
              if btn.is_a?(Hash) && btn[:approval_id].present?
                btn
              else
                warn_missing_context!
                (private_metadata.presence || {}).with_indifferent_access
              end
            end
          end
        end

        def dialog_parameter_context
          dialog_parameter_sources.each do |parameters|
            parsed = parse_value_entry(parameters)
            return parsed if context_payload_valid?(parsed)
          end
          {}.with_indifferent_access
        rescue JSON::ParserError, TypeError
          {}.with_indifferent_access
        end

        def approval_from_db
          return unless approval_id

          ServiceBot::Approval::ServiceHandler.new(approval_id: approval_id).itildesk_approval
        end

        def approval_from_service
          return unless approval_id

          ServiceBot::Approval::ServiceHandler.new(approval_id: approval_id).approval
        end

        def private_metadata
          metadata = safe_dig(action_block_payload_hash, :view, :privateMetadata)
          metadata ? JSON.parse(metadata) : {}
        rescue JSON::ParserError
          {}
        end

        def button_action_value
          first = Array.wrap(actions).first
          return {} unless first.respond_to?(:[])

          value = first[:value]
          return {} unless value

          JSON.parse(value.to_s).with_indifferent_access
        rescue JSON::ParserError
          {}.with_indifferent_access
        end

        def actions
          action_block_payload_hash&.dig(:actions)
        end

        private

        def dialog_parameter_sources
          [
            indifferent_params.dig(:common, :parameters),
            safe_dig(action_block_payload_hash, :common, :parameters),
            safe_dig(action_block_payload_hash, :action, :parameters),
            safe_dig(action_block_payload_hash, :parameters)
          ].compact
        end

        def parse_value_entry(parameters)
          raw = extract_raw_value(parameters)
          return unless raw

          parsed = JSON.parse(raw.to_s)
          parsed.is_a?(Hash) ? parsed.with_indifferent_access : parsed
        end

        def extract_raw_value(parameters)
          return parameters[:value] if parameters.is_a?(Hash)

          entry = Array.wrap(parameters).find do |p|
            p.respond_to?(:[]) && p[:key].to_s == 'value'
          end
          entry && entry[:value]
        end

        def context_payload_valid?(parsed)
          parsed.is_a?(Hash) && parsed[:approval_id]
        end

        def action_block_payload_hash
          payload = indifferent_params.dig(:action_block, :payload)
          payload.respond_to?(:dig) ? payload : nil
        end

        def safe_dig(obj, *keys)
          return nil unless obj.respond_to?(:dig)

          obj.dig(*keys)
        end

        def indifferent_params
          @_indifferent_params ||=
            @params.respond_to?(:with_indifferent_access) ? @params.with_indifferent_access : @params
        end

        def warn_missing_context!
          Rails.logger.warn(
            "#{LOG_PREFIX} approval_context_missing action_id=#{indifferent_params[:action_id].inspect} " \
            "action_block_payload_class=#{indifferent_params.dig(:action_block, :payload).class.name} " \
            "common_parameters_present=#{indifferent_params.dig(:common, :parameters).present?}"
          )
        end
      end
    end
  end
end
