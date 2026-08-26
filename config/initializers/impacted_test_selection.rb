# frozen_string_literal: true
# Calling configure will inject sidekiq and rack middleware. This will be enabled in staging environment
# only when we are generating the impacted test map
if (Rails.env.staging? && ENV['GENERATE_IMPACTED_TEST_MAP'] == "true")
  Impacted::Test::Selection.configure do |config|
    database_name = Rails.env.development? ? 'impacted_test_selection' : ENV['POD_NAME']
    config.db_options = {
      database: database_name
    }
  end
end