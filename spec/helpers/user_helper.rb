# frozen_string_literal: true

# UsersHelper defined in - spec/support/users_helper.rb is bloated literally everywhere
# because of the mindless includes, it's included in the global namespace
# hence it cannot be reused for Spec related items.
# use this for user related helper methods for RSpec.

module UserHelper
  def check_forget_without_enqueuing_block_user
    # sidekiq fake/testing
    Sidekiq::Testing.disable! do
      queue = Sidekiq::ScheduledSet.new
      queue.clear

      yield

      # should enqueue only forget_user job
      # shouldn't enqueue block_user
      job_count = queue.scan('BlockUser').select { |job| job.klass == 'BlockUser' }.size
      expect(job_count).to be_eql(0)
    end
  end
end
