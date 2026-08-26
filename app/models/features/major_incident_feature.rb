# frozen_string_literal: true

class MajorIncidentFeature < Features::Feature
  include ::ModelUtilitiesConcerns::ValidationErrors
  include Itil::OthersRedis

  after_commit :seed_fixture, :enable_frontend_flags, on: :create
  after_commit :restore_mi_tickets, :remove_data_drop_key, on: :create, if: :mi_drop_redis_key_exists?
  after_commit :clear_mi_feature_from_cache, on: [:create, :destroy]
  after_commit :process_downgrade, :clear_frontend_flags, on: :destroy

  def trigger_post_signup_callbacks
    enable_frontend_flags
  end

  private

  def seed_fixture
    return true if account.new_signup? || account.cloned_account?
    # Fixtures::MajorIncidentFixtureService will take care of non-esm and esm seed dependencies
    SidekiqWorker.enqueue(Ticket::MajorIncidentFixtureWorker, {})
  end

  def enable_frontend_flags
    additional_flags = %w[zoom_integration]
    account.append_flags(additional_flags)
    account.save!
  end

  def restore_mi_tickets
    MajorIncident::MiRestoreService.enqueue_restore_worker
  end

  def remove_data_drop_key
    # Remove data_drop_key added by subscription_actions on downgrade
    BaseRedis.remove_others_sorted_key(Itil::RedisKeys::MAJOR_INCIDENT_DATA_DROP, account.id)
  end

  def clear_frontend_flags
    account.clear_zoom_integration!
  end

  def clear_mi_feature_from_cache
    if transaction_include_any_action?([:create])
      clear_features_from_cache unless account.features_included?(:major_incident)
    else
      clear_features_from_cache
    end
  end

  # On downgrade - remove the picklist and soft-delete active MI tickets
  def process_downgrade
    SidekiqWorker.enqueue(Ticket::MajorIncidentDowngradeWorker, {})
  end

  def mi_drop_redis_key_exists?
    # Remove the below dev? check before commit
    # EnvHelper.dev? || sorted_key_exists(Itil::RedisKeys::MAJOR_INCIDENT_DATA_DROP, account.id)
    sorted_key_exists(Itil::RedisKeys::MAJOR_INCIDENT_DATA_DROP, account.id)
  end
end
