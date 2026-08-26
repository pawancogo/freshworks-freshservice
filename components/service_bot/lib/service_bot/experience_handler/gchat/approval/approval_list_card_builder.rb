# frozen_string_literal: true

# Rebuilds the Google Chat approvals list card after approve/reject (UPDATE_MESSAGE).
# Card JSON lives in +app/views/service_bot/gchat_templates/gchat_approval_list_card.json.erb+
# (and partials under +gchat_templates/partials/+); this class is responsible for
# shaping the per-row view models and delegating the render to
# +ServiceBot::Actions::MessagePayloadFactory#gchat_experience_response+ -- the
# same path Slack approval handlers use via +HooksPayloadFactory+.
module ServiceBot
  module ExperienceHandler
    module Gchat
      module Approval
        class ApprovalListCardBuilder
          TICKET_CREATED_AT_FORMAT = ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Payload::TICKET_CREATED_AT_FORMAT
          TEMPLATE = :gchat_approval_list_card

          def initialize(message_approval_ids:, acted_approval_id:, interaction:, success:)
            @ids = Array(message_approval_ids).map(&:to_i).reject(&:zero?).uniq
            @acted_id = acted_approval_id.to_i
            @interaction = interaction # :approved | :rejected
            @success = success
            @ids = [@acted_id] if @ids.empty? && @acted_id.positive?
          end

          def build
            ServiceBot::Actions::MessagePayloadFactory.new(
              template: TEMPLATE,
              template_params: template_params
            ).gchat_experience_response.deep_symbolize_keys
          end

          private

          def template_params
            {
              count: @ids.size,
              message_approval_ids: @ids,
              approvals: @ids.map { |id| section_entry(id) }
            }
          end

          # Per-row view model consumed by +partials/_gchat_approval_section.json.erb+.
          # Shapes:
          #   { state: 'unavailable' }
          #   { state: 'actionable',  approval: { ... } }
          #   { state: 'completed',   chip: :approved | :rejected, approval: { ... } }
          def section_entry(approval_id)
            if @success && approval_id == @acted_id
              acted_entry(approval_id)
            else
              listing_entry(approval_id)
            end
          end

          def acted_entry(approval_id)
            approval = fetch_approval(approval_id)
            approval_view = approval ? approval_view_for(approval) : minimal_approval_view(approval_id)
            { state: 'completed', chip: acted_chip_token, approval: approval_view }
          end

          def listing_entry(approval_id)
            approval = fetch_approval(approval_id)
            return { state: 'unavailable' } unless approval

            approval_view = approval_view_for(approval)
            if actionable_approval?(approval)
              { state: 'actionable', approval: approval_view }
            else
              { state: 'completed', chip: chip_token_for_approval(approval), approval: approval_view }
            end
          end

          def minimal_approval_view(approval_id)
            {
              approval_id: approval_id,
              human_display_id: '—',
              subject: '—',
              created_at: '—',
              ticket_url: '',
              requested_for_name: nil,
              approval_requested_by: nil,
              assigned_to: '—'
            }
          end

          def acted_chip_token
            @interaction.eql?(:rejected) ? :rejected : :approved
          end

          def chip_token_for_approval(approval)
            status = approval.is_a?(Itil::Approval) ? approval.approval_status : approval.approval_status.to_i
            token = Itil::Approval::APPROVAL_KEYS_BY_TOKEN.key(status)
            token.eql?(:rejected) ? :rejected : :approved
          end

          def fetch_approval(approval_id)
            ServiceBot::Approval::ServiceHandler.new(approval_id: approval_id).itildesk_approval ||
              ServiceBot::Approval::ServiceHandler.new(approval_id: approval_id).approval
          end

          def approval_view_for(approval)
            list = Itil::ApprovalBlueprint.render_as_hash(
              Array.wrap(approval),
              view: :channel_detail,
              root: :approvals
            ).dig(:approvals) || []
            blueprint_data = list.first
            return minimal_approval_view(approval.try(:id)) unless blueprint_data

            format_gchat_approval_view(blueprint_data.deep_symbolize_keys, approval)
          end

          def format_gchat_approval_view(approval_hash, approval)
            created_at_val = approval.respond_to?(:created_at) ? approval.created_at : approval_hash[:created_at]
            created = format_created(created_at_val)
            assigned = assigned_to_for(approval_hash, approval)
            {
              approval_id: approval_hash[:approval_id] || approval.try(:id),
              human_display_id: approval_hash[:human_display_id],
              subject: approval_hash[:subject],
              created_at: created,
              ticket_url: approval_hash[:public_url].to_s,
              requested_for_name: approval_hash[:requested_for],
              approval_requested_by: approval_hash[:approval_requested_by],
              assigned_to: assigned
            }.compact
          end

          def format_created(created_at)
            return nil unless created_at

            time = created_at.is_a?(String) ? Time.zone.parse(created_at) : created_at
            time&.strftime(TICKET_CREATED_AT_FORMAT)
          end

          def assigned_to_for(approval_hash, approval)
            return approval_hash[:assigned_to] if approval_hash.key?(:assigned_to)
            return unless approval.respond_to?(:approvable) && approval.approvable.present?

            approval.approvable.respond_to?(:responder) ? approval.approvable.responder&.name : nil
          end

          def actionable_approval?(approval)
            return false unless approval

            !current_approval_status(approval).in?(Itil::Approval::APPROVED_OR_REJECTED_OR_CANCELLED)
          end

          # Resolves the approval-status integer to compare against
          # +Itil::Approval::APPROVED_OR_REJECTED_OR_CANCELLED+. Two flavours of
          # input:
          #   * +Itil::Approval+ (local DB) -> +approval_status+ is already an
          #     integer; +:peer_responded+ delegates to the nth-level lookup.
          #   * +Approval::Record::Base+ (microservice) -> +approval_status+
          #     comes back as a numeric String, so coerce with +.to_i+. Service
          #     records don't have the +:peer_responded+ multi-level state, so
          #     no nth-level branching is needed there.
          def current_approval_status(approval)
            return approval.approval_status.to_i unless approval.is_a?(Itil::Approval)

            if approval.approval_status.eql?(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded])
              approval.get_nth_level_approval_status(approval.approvable, approval.level_id)
            else
              approval.approval_status
            end
          end
        end
      end
    end
  end
end
