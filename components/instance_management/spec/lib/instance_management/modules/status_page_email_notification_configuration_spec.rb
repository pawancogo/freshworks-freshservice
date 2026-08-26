# frozen_string_literal: true
require_relative('../../../spec_helper')

RSpec.describe InstanceManagement::Modules::StatusPageEmailNotificationConfiguration, instance_management: true do
  before do
    @account = @source_account
  end

  before(:each) do
    allow_any_instance_of(Account).to receive(:supported_languages).and_return(['cs'])
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:can_populate_configuration?).and_return(true)
  end

  describe '#local workspace' do
    before(:each) do
      @source_workspace = @source_account.workspaces.primary_workspace
    end

    include_examples :ConfigurationActions, { module_name: 'StatusPageEmailNotificationConfiguration', _partial_status: false, _partial_status: false, global: false, run_common_api_name_cases: false }
  end

  context 'configuration label for status page email notification' do
    before(:each) do
      @source_workspace = @source_account.workspaces.primary_workspace
    end

    it 'should return and verify config label with primary language for requester' do
      email_notification = fetch_visible_notification
      config = FactoryBot.create(
        :instance_configuration,
        entity_type: email_notification.class.name,
        entity_api_name: email_notification.api_name,
        module_type: 'StatusPageEmailNotificationConfiguration',
        title: email_notification.token
      )
      config_label = described_class.new.configuration_label(config)
      expect(config_label).to be_eql("#{I18n.t("itil.status_page.#{email_notification.token}")} (#{Account.current.language[0, 2].capitalize}) - #{I18n.t('email_notification.module_type.subscriber_requester_notification')}")
    end

    it 'should return and verify config label with secondary language for requester' do
      config = FactoryBot.create(
        :instance_configuration,
        entity_type: dynamic_notification_model.email_notification.class.name,
        entity_api_name: dynamic_notification_model.email_notification.api_name,
        module_type: 'StatusPageEmailNotificationConfiguration',
        title: dynamic_notification_model.email_notification.token
      )
      config_label = described_class.new.configuration_label(config)
      expect(config_label).to be_eql("#{I18n.t("itil.status_page.#{dynamic_notification_model.email_notification.token}")} (#{dynamic_notification_model.email_notification.dynamic_language[0, 2].capitalize}) - #{I18n.t('email_notification.module_type.subscriber_requester_notification')}")
    end

    it 'should return and verify config label with primary language for agent' do
      email_notification = @source_workspace.email_notifications.find_or_initialize_by(notification_type: Itil::EmailNotification::STATUS_PAGE_NEW_INCIDENT_PUBLISHED)
      email_notification.set_agent_notification
      config = FactoryBot.create(
        :instance_configuration,
        entity_type: email_notification.class.name,
        entity_api_name: email_notification.api_name,
        module_type: 'StatusPageEmailNotificationConfiguration',
        title: email_notification.token
      )
      config_label = described_class.new.configuration_label(config)
      expect(config_label).to be_eql("#{I18n.t("itil.status_page.#{email_notification.token}")} (#{Account.current.language[0, 2].capitalize}) - #{I18n.t('email_notification.module_type.agent_only')}")
    end

    it 'should return and verify config label with secondary language for agent' do
      config = FactoryBot.create(
        :instance_configuration,
        entity_type: dynamic_notification_model(true).email_notification.class.name,
        entity_api_name: dynamic_notification_model(true).email_notification.api_name,
        module_type: 'StatusPageEmailNotificationConfiguration',
        title: dynamic_notification_model(true).email_notification.token
      )
      config_label = described_class.new.configuration_label(config)
      expect(config_label).to be_eql("#{I18n.t("itil.status_page.#{dynamic_notification_model(true).email_notification.token}")} (#{dynamic_notification_model(true).email_notification.dynamic_language[0, 2].capitalize}) - #{I18n.t('email_notification.module_type.agent_only')}")
    end
  end

  context 'internal url' do
    before(:each) do
      @source_workspace = @source_account.workspaces.primary_workspace
    end

    it 'should return requester internal url for dynamic model for primary language' do
      email_notification = fetch_visible_notification
      instance_config = FactoryBot.create(
        :instance_configuration,
        entity_type: email_notification.class.name,
        entity_api_name: email_notification.api_name,
        module_type: 'StatusPageEmailNotificationConfiguration',
        title: email_notification.token,
        workspace_api_name: email_notification.workspace.api_name
      )
      internal_url = described_class.new.internal_url(instance_config)
      expect(internal_url).to be_eql("/ws/#{Workspace.current.display_id}/admin/email_notifications/#{email_notification.id}/edit/requester_template?notification_type=status_page#")
    end

    it 'should return requester internal url for dynamic model for secondary language' do
      instance_config = Account.current.instance_configurations.find_by(entity_api_name: dynamic_notification_model.email_notification.api_name)
      internal_url = described_class.new.internal_url(instance_config)
      expect(internal_url).to be_eql("/ws/#{Workspace.current.display_id}/admin/email_notifications/#{dynamic_notification_model.email_notification.id}/edit/requester_template?notification_type=status_page#cs")
    end

    it 'should return agent internal url for dynamic model for primary language' do
      email_notification = @source_workspace.email_notifications.find_or_initialize_by(notification_type: Itil::EmailNotification::STATUS_PAGE_NEW_INCIDENT_PUBLISHED)
      email_notification.set_agent_notification
      instance_config = FactoryBot.create(
        :instance_configuration,
        entity_type: email_notification.class.name,
        entity_api_name: email_notification.api_name,
        module_type: 'StatusPageEmailNotificationConfiguration',
        title: email_notification.token,
        workspace_api_name: email_notification.workspace.api_name
      )
      internal_url = described_class.new.internal_url(instance_config)
      expect(internal_url).to be_eql("/ws/#{Workspace.current.display_id}/admin/email_notifications/#{email_notification.id}/edit/agent_template?notification_type=status_page#")
    end

    it 'should return agent internal url for dynamic model for secondary language' do
      instance_config = Account.current.instance_configurations.find_by(entity_api_name: dynamic_notification_model(true).email_notification.api_name)
      internal_url = described_class.new.internal_url(instance_config)
      expect(internal_url).to be_eql("/ws/#{Workspace.current.display_id}/admin/email_notifications/#{dynamic_notification_model(true).email_notification.id}/edit/agent_template?notification_type=status_page#cs")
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

  def dynamic_notification_model(agent_template = false)
    dynamic_notification_template = FactoryBot.create(
      :dynamic_notification_template,
      language: DynamicNotificationTemplate::LANGUAGE_MAP[:cs],
      email_notification_id: fetch_visible_notification.id,
      category: agent_template ? DynamicNotificationTemplate::CATEGORIES[:agent] : DynamicNotificationTemplate::CATEGORIES[:requester]
    )
    dynamic_notification_template.email_notification.a_notification = agent_template
    dynamic_notification_template.email_notification.dynamic_language = DynamicNotificationTemplate::LANGUAGE_MAP_KEY[dynamic_notification_template.language]
    dynamic_notification_template
  end

  def scoper
    @source_workspace.email_notifications.status_page_notifications
  end

  def fetch_visible_notification
    scoper.find(&:visible_configuration?)
  end
end
