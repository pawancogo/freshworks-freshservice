# frozen_string_literal: true
# This worker is used to migrated the existing jobs in the slow queue to actual queue to process the jobs in the regular concurrency.
class SlowQueueMigration < BaseWorker
  sidekiq_options queue: :random_jobs

  def perform(args)
    begin
      que = Sidekiq::Queue.new('slow_queue')
      # pausing the queue so that the jobs in slow_queue are not picked by worker during migration, so that the migration is not stopped intermittently
      que.pause!
      sleep(2)
      que.each do |job|
        ::Sidekiq::Client.push('queue' => job['args'][0].delete('src_queue'), 'class' => job['class'], 'args' => job['args'])
        job.delete
      end
    rescue Exception => e
      NewRelic::Agent.notice_error(e, { args: args })
      raise e
    ensure
      que.unpause!
    end
  end
end
