# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Gchat
      module SolutionSuggestionsFeedback
        # Sync thank-you card posted to Google Chat when the user clicks the
        # +thumbs-up+ button on a solution-suggestions card.
        #
        # Lives in its own module so that the channel-agnostic
        # +ServiceBot::ExperienceHandler::SolutionSuggestionsFeedback+ class
        # only carries the cross-channel dispatch / shared logic. Slack and
        # MS Teams update the original card asynchronously via worker, so they
        # do not need an analogous helper -- this module is GChat-only because
        # GChat is a synchronous HTTP integration whose webhook expects a
        # well-formed JSON envelope in the response body.
        #
        # The host class must:
        #   * include +Gchat::ChannelContext+ (provides +channel_context+)
        #   * expose private +helpful?+ and +action_id+ helpers
        #   * have +@params+ assigned in +initialize+.
        module ThankYouMessage
          private

          # Entry point invoked from the host class' +#call+ as the return
          # value of the sync handler. Posts the thank-you card to GChat (DM
          # or channel scope based on +action_id+) on a helpful click; for
          # any other path returns the no-op envelope so GChat acks cleanly.
          def gchat_thank_you_response_or_empty
            return gchat_no_action_response unless @params[:channel_type].to_s == 'GCHAT' && helpful?

            post_thank_you_to_channel
            gchat_no_action_response
          end

          # GChat is a sync integration: returning bare +{}+ is rejected by the
          # platform. Wrap it in a +VIEW+ envelope so the click is acked
          # cleanly. Slack/MS Teams use async workers and can ignore the
          # response, hence the bare +{}+ on the non-GChat branch.
          def gchat_no_action_response
            return ServiceBot::ExperienceHandler::Gchat::ResponseWrapper.wrap({}) if @params[:channel_type].to_s == 'GCHAT'

            {}
          end

          def post_thank_you_to_channel
            ServiceBot::Actions::PostMessage.new(payload: thank_you_payload).call
          end

          def thank_you_payload
            factory = ServiceBot::Actions::MessagePayloadFactory.new(
              context: gchat_thank_you_context,
              template: :gchat_simple_message,
              template_params: { message: I18n.t('answer_bot.templates.thanks_for_feedback_msg') }
            )
            gchat_dm_feedback_action? ? factory.dm_payload : factory.channel_payload
          end

          # For DM-scope clicks we re-route +channel_thread_id+ as
          # +dm_thread_id+ so the thank-you threads under the DM message that
          # carried the thumbs button. Group-scope clicks keep the public
          # channel context untouched.
          def gchat_thank_you_context
            base_context = channel_context
            return base_context unless gchat_dm_feedback_action?

            base_context.merge(dm_thread_id: base_context[:channel_thread_id])
          end

          def gchat_dm_feedback_action?
            action_id.to_s.include?('_IN_DM_')
          end
        end
      end
    end
  end
end
