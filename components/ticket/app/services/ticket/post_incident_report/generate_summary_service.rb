# frozen_string_literal: true

module Ticket
  module PostIncidentReport
    # This service is used to generate the summary for the post incident report
    # It will call the ML service to generate the summary
    class GenerateSummaryService < ApplicationService
      attr_accessor :ticket, :args

      # This method will initialize the ticket and the args
      # It will also set the ticket_id in the context
      # It will also set the current user as the user who triggered the action
      # @param args [Hash] The arguments required to generate the summary
      # @option args [Integer] :ticket_id The ticket_id for which the summary needs to be generated
      # @option args [Integer] :current_user_id The current_user_id who triggered the action
      def initialize(args)
        @args = args
        @ticket = Helpdesk::Ticket.find_by(display_id: args[:ticket_id])
        args[:params][:context][:ticket_id] = args[:ticket_id]
        args[:params][:context].merge!(
          account_domain: current_portal&.portal_url || Account.current.full_domain,
          context_type: 'freddy_pir',
          user_id: args[:current_user_id]
        )
      end

      # Will be called from the worker to set the key in redis and process the request
      def call
        set_redis_key
        process_request
      end

      private

      def current_portal
        Portal.current&.main_portal ? nil : Portal.current
      end

      # This method will call the ML service to generate the summary
      # If the response is successful, it will return
      # If the response is not successful, it will remove the key from redis and send the error message
      def process_request
        response = MlServiceProxy.new(url: request_url, request_method: :post, body: construct_request_body, additional_headers: additional_headers).call
        return if response.success?

        # If the response is not successful, remove the key from redis to notify freddy_report_state and return the error message
        remove_redis_key

        # This is required to set the current user as the user who triggered the action
        User.find(args[:params][:context][:user_id]).make_current
        Rts::Sender.new(context: args[:params][:context], message: message(response)).call
      end

      def request_url
        "#{MlServiceConfig[:ml_base_path]}#{MlServiceConfig[:freddy_advice][:post_incident_report_summary_suggestion_path]}"
      end

      def message(response)
        response.body.is_a?(Hash) ? response.body.slice('generated_text', 'errors') : { 'generated_text' => nil, 'errors' => response.status }
      end

      def set_redis_key
        BaseRedis.set_key_and_expiry(pir_redis_key, true, PostIncidentReport::Constants::GENERATE_SUMMARY_EXPIRY)
      end

      def remove_redis_key
        BaseRedis.remove_key(pir_redis_key)
      end

      def pir_redis_key
        FreddyTicketConstants::REDIS_KEYS[:post_incident_report] % { account_id: Account.current.id, ticket_display_id: ticket.display_id }
      end

      def additional_headers
        {
          'account-id' => Account.current.id,
          'X-Request-Id' => Thread.current[:message_uuid]
        }
      end

      # This method will construct the request body for the ML service
      # It will upload the request body to S3 and assign the pre-signed URL to the request body
      # The pre-signed URL will be used by the ML service to fetch the request body
      def construct_request_body
        {
          incident_id: ticket.id,
          created_at: ticket.created_at,
          promoted_at: ticket.promoted_at,
          trigger_source: ticket.source_name,
          group: fetch_group,
          subject: ticket.subject,
          incident_additional_data: upload_s3_payload,
          summary_fields: Ticket::PostIncidentReport::Constants::SUMMARY_FIELDS,
          target_lang: args[:params][:target_lang],
          ticket_resolution_notes: ticket.resolution_notes ,
          ticket_summary: ticket.summary,
          context: args[:params][:context]
        }
      end

      # This method will fetch the conversations and impacted items from the ticket
      # It will upload the conversations and impacted items to S3 and return the pre-signed URL
      def upload_s3_payload
        request_body_in_s3 = {
          description: ticket.description,
          conversations: fetch_conversations,
          impacted_items: fetch_impacted_items
        }

        file_path = "pir/auto_gen/#{SecureRandom.uuid}.json"
        CloudAdapter::Storage.store(file_path, request_body_in_s3.to_json, S3_CONFIG[:temp_bucket])
        options = { expires_in: PostIncidentReport::Constants::PRESIGNED_URL_EXPIRY, secure: true }

        # url_for is used to generate a pre-signed URL
        # this internally use the AWS SDKS's presigner functionality
        CloudAdapter::Storage.url_for(file_path, S3_CONFIG[:temp_bucket], options)
      end

      # This method will fetch the conversations from the ticket
      def fetch_conversations
        conversations = []
        ticket.notes.conversations_for_summary.includes(:note_body, :user).find_each(batch_size: 100) do |note|
          note_content = note.note_body.body
          next if note_content.blank?

          conversations << {
            created_at: note.created_at,
            user_name: note.user.name,
            user_email: note.user.email,
            user_job_title: note.user.job_title,
            user_time_zone: note.user.time_zone,
            body: note_content,
            source: note.source_name,
            private: note.private
          }
        end
        conversations
      end

      def fetch_group
        return unless ticket.group_id

        group = Account.current.groups_from_cache.detect { |group| group.id == ticket.group_id }
        return unless group

        { id: group.id, name: group.name, description: group.description }
      end

      def fetch_impacted_items
        ticket.config_service_items.map { |item| { name: item.name, id: item.id, type: item.ci_type_id } }
      end
    end
  end
end
