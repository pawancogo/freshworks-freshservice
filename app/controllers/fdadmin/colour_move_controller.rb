# frozen_string_literal: true

module Fdadmin
  class ColourMoveController < Fdadmin::DevopsMainController
    include ::InfraConcerns::SupremeoneStatusUpdate

    skip_before_action :check_freshops_subdomain
    before_action :check_freshops_non_live_subdomain

    def move_jobs
      other_colour_config = SIDEKIQ_UI_CONFIG[SIDEKIQ_UI_CONFIG['other_colour_sidekiq']]
      other_colour_datastore = Redis.new(host: other_colour_config['host'], port: other_colour_config['port'], password: other_colour_config['password'])
      other_colour_conn = Redis::Namespace.new(SIDEKIQ_UI_CONFIG['other_colour_sidekiq'], redis: other_colour_datastore)
      other_colour_pool = ConnectionPool.new(size: 1, timeout: SIDEKIQ_CLIENT_CONFIG['timeout']) { other_colour_conn }
      other_colour_client = Sidekiq::Client.new(other_colour_pool)
      Sidekiq::Queue.new(params[:queue]).each do |job|
        args = assign_args({}, job)
        other_colour_client.push(args)
        job.delete
      end
      make_api_supremeone_webhook('successful', args[:webhook_id])
      render json: { message: 'Jobs moved to other colour' }
    rescue => e
      Rails.logger.error("Error while migrating #{params[:queue]} jobs to other colour: \n#{e.message}\n#{e.backtrace.join("\n")}")
      make_api_supremeone_webhook('failed', args[:webhook_id])
      render json: { error: 'Failed to migrate jobs' }, status: :internal_server_error
    end

    def move_jobs_multiple
      # Fetch queues to be migrated
      queues_to_be_migrated = params[:queues]
      # Log the queues being migrated
      Rails.logger.info("Migrating queues: #{queues_to_be_migrated}")
      GlobalSidekiqWorker.enqueue(QueuesColourMoveWorker, queues: queues_to_be_migrated, webhook_id: params[:webhook_id])
      render json: { message: 'Jobs enqueued for migration' }
          rescue => e
            Rails.logger.error("Error while enqueuing: \n#{e.message}\n#{e.backtrace.join("\n")}")
            render json: { error: 'Failed to migrate jobs' }, status: :internal_server_error
    end

    private

    def assign_args(args, job)
      args['args'] = job.args
      args['account_id'] = job.item['account_id'] if job.item['account_id']
      args['class'] = Object.const_get(job.klass)
      args['at'] = job.at.to_i if job.at rescue false
      args['belongs_to_account'] = job.item['belongs_to_account']
      args['uuid'] = job.item['uuid']
      args['ori_que'] = job.item['ori_que']
      args['sz'] = job.item['sz']
      args['traceparent'] = job.item['traceparent']
      args['enqueueing_class'] = job.item['enqueueing_class']
      args
    end
  end
end
