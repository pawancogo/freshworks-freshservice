# frozen_string_literal: true
module EnvHelper
  extend self

  def ci?
    ENV['CI'] && test?
  end

  def dev?
    Rails.env.development?
  end

  def test?
    Rails.env.test?
  end

  def dev_or_test?
    dev? || test?
  end

  def dev_or_ci?
    dev? || ci?
  end

  def staging?
    Rails.env.staging?
  end

  def skip_prometheus?
    ENV['SKIP_PROM_EXPORT'] || dev? || ci?
  end

  def mock_formserv?
    ci? && !ActiveRecord::Type::Boolean.new.cast(ENV['SKIP_MOCK_FORMSERV'])
  end

  def mock_central?
    ci? && !ActiveRecord::Type::Boolean.new.cast(ENV['SKIP_MOCK_CENTRAL'])
  end

  def mock_email?
    ci? && !ActiveRecord::Type::Boolean.new.cast(ENV['SKIP_MOCK_EMAIL'])
  end

  def load_test?
    Rails.env.staging? && AppConfig[:load_test_env]
  end

  def mock_kairos?
    ci? && !ActiveRecord::Type::Boolean.new.cast(ENV['SKIP_MOCK_KAIROS'])
  end

  def mock_lego?
    ci? && !ActiveRecord::Type::Boolean.new.cast(ENV['SKIP_MOCK_LEGO'])
  end

  def mock_analytics?
    ci? && !ActiveRecord::Type::Boolean.new.cast(ENV['SKIP_MOCK_ANALYTICS'])
  end

  def mock_status_page?
    ci? && !ActiveRecord::Type::Boolean.new.cast(ENV['SKIP_MOCK_STATUS_PAGE'])
  end

  def mock_journey?
    ci? && !ActiveRecord::Type::Boolean.new.cast(ENV['SKIP_MOCK_JOURNEY'])
  end

  def mock_fcm?
    ci? && !ActiveRecord::Type::Boolean.new.cast(ENV['SKIP_MOCK_FCM'])
  end

  def mock_surveyserv?
    ci? && !ActiveRecord::Type::Boolean.new.cast(ENV['SKIP_MOCK_SURVEYSERV'])
  end

  def mock_hypertrail?
    ci? && !ActiveRecord::Type::Boolean.new.cast(ENV['SKIP_MOCK_HYPERTRAIL'])
  end

  def sidekiq_layer?
    ENV['SIDEKIQ_LAYER']
  end

  def rpsec_debug_mode?
    return true if get_boolean_value(ENV['RSPEC_DEBUG'])
    return false if ci?
    test?
  end

  # podman setup helper
  def dev_container?
    get_boolean_value(ENV['DEV_CONTAINER'])
  end
  alias_method :marketplace_app_disabled?, :dev_container?
  alias_method :freshchat_integration_disabled?, :dev_container?

  private

  def get_boolean_value(value)
    ActiveRecord::Type::Boolean.new.cast(value)
  end
end
