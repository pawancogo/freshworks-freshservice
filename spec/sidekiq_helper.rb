# frozen_string_literal: true
RSpec.configure do |config|

  config.before(:each) do
    Sidekiq::Worker.clear_all
  end

  # Adding sidekiq_testing_inline tag to avoid calling Sidekiq::Testing.inline!
  # without a block as it leaks setting to other tests.
  # https://github.com/sidekiq/sidekiq/wiki/Testing#testing-workers-inline
  config.around(:example, :sidekiq_testing_inline) do |example|
    Sidekiq::Testing.inline! { example.run }
  end

  config.around(:example, :sidekiq_testing_disable) do |example|
    Sidekiq::Testing.disable! { example.run }
  end
end
