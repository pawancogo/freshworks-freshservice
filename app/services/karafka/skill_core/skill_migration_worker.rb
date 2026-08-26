# frozen_string_literal: true

module Karafka
  module SkillCore
    class SkillMigrationWorker < BaseWorker
      sidekiq_options queue: :skill_migration_queue, retry: 3

      def perform(job_args = {})
        Current::MigrationQueue.enable_migration_queue!
        job_args.deep_symbolize_keys!
        ticket_id = job_args[:ticket_id]
        skill_id = job_args[:skill_id]

        begin
          ticket = Account.current.tickets.find_by(id: ticket_id)
          push_migrated_ticket_to_central(ticket, skill_id)
        rescue => e
          Rails.logger.error "Exception in SkillMigrationWorker for ticket: #{ticket_id}, account_id: #{Account.current.id}, message: #{e.message}"
          raise e
        end
      end

      private

      def push_migrated_ticket_to_central(ticket, skill_id)
        begin
          central_options = {
            payload_type: 'ticket_sync'
          }

          model_properties = ticket.collect_properties_v2(central_options)
          model_properties[:central_changes][:model_changes] = collect_model_changes(skill_id)
          model_properties[:event_uuid] = UUIDTools::UUID.timestamp_create.hexdigest

          push_to_central(model_properties)
        rescue => err
          Rails.logger.error("Error occurred while pushing payload for skill migration - ticket #{ticket.id}, account - #{Account.current.id}, -> error #{err.inspect} -> backtrace #{err.backtrace}")
          raise err
        end
      end

      def push_to_central(model_properties)
        payload = { params: model_properties, version: 2 }
        payload[:params].deep_symbolize_keys!

        central_obj = FreshpipeServices::PushToCentral.new(:central_v2)
        central_obj.build_payload(payload[:params])

        central_obj.make_request
        FsLogger.central("euid:#{model_properties[:event_uuid]}-#{payload[:params][:payload_type]},ruid:#{Thread.current[:message_uuid]},a:#{Account.current.id},id:#{payload[:params][:central_properties][:id]},pl:#{payload[:params][:payload_type]}")
      end

      def collect_model_changes(skill_id)
        {
          skill_id: [
            Enrichment::Constant::DONT_CARE_VALUE,
            skill_id
          ]
        }
      end
    end
  end
end
