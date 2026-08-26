# frozen_string_literal: true
class OffboardingFeature < Features::Feature
  include Itil::OthersRedis
  include ::FeatureConcerns::TicketSources
  include Reports::Freshvisuals::ConfigPublisher

  after_commit :seed_data, on: [:create]
  after_destroy_commit :remove_data

  WORKSPACE_FIXTUTRES = ['1140w_offboarding_templates.rb', '1130w_offboarding_email_notifications.rb']
  ACCOUNT_FIXTURES = ['1100w_employee_offboarding_forms.rb', '1110w_offboarding_asset_forms.rb', '1120w_offboarding_software_forms.rb']

  private

  def remove_data
    account.clear_offboarding_groups_from_cache
    account.clear_account_features_cache
  end

  def seed_data
    return true if account.new_signup? # do not seed again during signup
    remove_others_sorted_key(Itil::RedisKeys::OFFBOARDING_DATA_DROP, account.id) && return
    account.make_current unless Account.current == account
    return if account.employee_offboarding_form.present?
    enqueue_fixtures && seed_offboarding_source_type
  end

  def seed_offboarding_source_type
    return true if account.ticket_sources.find_by(choice_id: TicketConstants::SOURCE_KEYS_BY_TOKEN[:offboarding]).present? || account.cloned_account?
    field = account.ticket_sources.build(visible: true, field_type: Itil::FieldChoice::FIELD_TYPE[:ticket_source], value: 'offboarding')
    field.choice_id = TicketConstants::SOURCE_KEYS_BY_TOKEN[:offboarding]
    field.position = Helpdesk::TicketSource.default_sources.last.position + 1
    field.default = true
    field.save!
  end

  def enqueue_fixtures
    SidekiqWorker.enqueue(PopulateWorkspaceData, { account_id: account.id, fixture_path: Workspace::WORKSPACE_PATHS,
                                                     workspace_level_filter: WORKSPACE_FIXTUTRES, account_level_filter: ACCOUNT_FIXTURES })
  end

  def source_token
    :offboarding
  end
end
