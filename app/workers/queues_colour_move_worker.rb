# frozen_string_literal: true

class QueuesColourMoveWorker < BaseWorker
  include Fdadmin
  include ::InfraConcerns::SupremeoneStatusUpdate
  sidekiq_options queue: :internal_jobs

  def perform(args)
    begin
      initialize_dependencies
      process_queues(args[:queues], args[:webhook_id])
      send_success_webhook(args[:webhook_id])
    rescue => e
      handle_error(e, args[:webhook_id])
    end
  end

  private

  def initialize_dependencies
    other_colour_config = SIDEKIQ_UI_CONFIG[SIDEKIQ_UI_CONFIG['other_colour_sidekiq']]
    other_colour_datastore = Redis.new(
      host: other_colour_config['host'],
      port: other_colour_config['port'],
      password: other_colour_config['password']
    )
    other_colour_conn = Redis::Namespace.new(SIDEKIQ_UI_CONFIG['other_colour_sidekiq'], redis: other_colour_datastore)
    @other_colour_pool = ConnectionPool.new(size: 1, timeout: SIDEKIQ_CLIENT_CONFIG['timeout']) { other_colour_conn }
    @other_colour_client = Sidekiq::Client.new(@other_colour_pool)
    @colour_move_controller = Fdadmin::ColourMoveController.new
  end

  def process_queues(queues, webhook_id)
    queues.each do |queue|
      process_queue(queue, webhook_id)
    end
  end

  def process_queue(queue, webhook_id)
    Sidekiq::Queue.new(queue).each do |job|
      begin
        args = @colour_move_controller.send(:assign_args, {}, job)
        @other_colour_client.push(args)
        job.delete
      rescue => e
        handle_job_error(e, queue, webhook_id)
      end
    end
    Rails.logger.info("Jobs of queue #{queue} moved to other colour")
  end

  def handle_job_error(error, queue, webhook_id)
    Rails.logger.error("Error while migrating #{queue} jobs to other colour: \n#{error.message}\n#{error.backtrace.join("\n")}")
    make_api_supremeone_webhook('failed', webhook_id)
  end

  def handle_error(error, webhook_id)
    Rails.logger.error("Error while migrating jobs to other colour: \n#{error.message}\n#{error.backtrace.join("\n")}")
    make_api_supremeone_webhook('failed', webhook_id)
  end

  def send_success_webhook(webhook_id)
    make_api_supremeone_webhook('successful', webhook_id)
  end
end
