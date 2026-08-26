# frozen_string_literal: true
require_relative('../../../spec_helper')

RSpec.describe InstanceManagement::Modules::ContractEmailNotificationConfiguration, instance_management: true do
  before do
    @account = @source_account
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:can_populate_configuration?).and_return(true)
  end

  before(:each) do
    allow_any_instance_of(Account).to receive(:supported_languages).and_return(['cs'])
  end

  describe '#local workspace' do
    before(:each) do
      @source_workspace = @source_account.workspaces.primary_workspace
    end

    include_examples :ConfigurationActions, { module_name: 'ContractEmailNotificationConfiguration', _partial_status: false, _partial_status: false, global: false, run_common_api_name_cases: false }
  end

  context 'configuration label for asset email notification' do
    before(:each) do
      @source_workspace = @source_account.workspaces.primary_workspace
    end

    it 'should return and veriy config label' do
      email_notification = fetch_visible_notification
      config = FactoryBot.create(
        :instance_configuration,
        entity_type: email_notification.class.name,
        entity_api_name: email_notification.api_name,
        module_type: 'ContractEmailNotificationConfiguration',
        title: email_notification.token
      )
      config_label = described_class.new.configuration_label(config)
      expect(config_label).to be_eql("#{I18n.t("itil.contract.#{email_notification.token}")} (#{Account.current.language[0, 2].capitalize}) - #{I18n.t('email_notification.module_type.contract')}")
    end
  end

  private

  def successful_import_model
    fetch_visible_notification
  end

  def expected_keys
    %i[notification_toggle subject description options outdated language agents notification_settings inline_images]
  end

  def new_model_data_from_source
    dynamic_notification_model.email_notification
  end

  def dynamic_notification_model
    dynamic_notification_template = FactoryBot.create(
      :dynamic_notification_template,
      language: DynamicNotificationTemplate::LANGUAGE_MAP[:cs],
      email_notification_id: fetch_visible_notification.id
    )
    dynamic_notification_template.email_notification.set_agent_notification
    dynamic_notification_template.email_notification.dynamic_language = DynamicNotificationTemplate::LANGUAGE_MAP_KEY[dynamic_notification_template.language]
    dynamic_notification_template
  end

  def scoper
    @source_workspace.email_notifications.contract_notifications
  end

  def fetch_visible_notification
    scoper.find(&:visible_configuration?)
  end
end
