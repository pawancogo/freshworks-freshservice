# frozen_string_literal: true

module ServiceBot
  class A3TicketResolveWorker < BaseWorker
    sidekiq_options queue: :ai_agent_studio_ticket_resolve, retry: 3

    def perform(args)
      args = args.deep_symbolize_keys
      @a3_ticket_id = args[:a3_ticket_id]
      @status = args[:status]

      set_current_user(args)
      resolve_a3_ticket
    rescue StandardError => e
      Rails.logger.error(
        "A3TicketResolveWorker failed: a3_ticket_id=#{@a3_ticket_id}, " \
        "error=#{e.message}, backtrace=#{e.backtrace.first(5).join("\n")}"
      )
      raise
    end

    private

    def resolve_a3_ticket
      Rails.logger.info(
        "A3TicketResolveWorker processing: a3_ticket_id=#{@a3_ticket_id}, status=#{@status}"
      )

      IntegrationServices::Services::A3::Portal::TicketResolve.new(
        a3_ticket_id: @a3_ticket_id,
        status: @status
      ).call
    end
  end
end
