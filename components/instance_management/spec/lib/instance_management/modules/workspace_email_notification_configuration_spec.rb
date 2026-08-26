# frozen_string_literal: true
require_relative('../../../spec_helper')

RSpec.describe InstanceManagement::Modules::WorkspaceEmailNotificationConfiguration, instance_management: true do
  before do
    @account = @source_account
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:can_populate_configuration?).and_return(true)
  end

  before(:each) do
    allow_any_instance_of(Account).to receive(:supported_languages).and_return(['cs'])
  end

  include_examples :ConfigurationActions, { module_name: 'WorkspaceEmailNotificationConfiguration', _partial_status: false, _partial_status: false, global: true, run_common_api_name_cases: false }

  context 'internal url' do
    before(:each) do
      @source_workspace = @source_account.workspaces.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE)
    end

    it 'should return internal url for email notification model' do
      email_notification = fetch_visible_notification
      instance_config = Account.current.instance_configurations.find_by(entity_api_name: email_notification.api_name)
      instance_config ||= FactoryBot.create(
        :instance_configuration,
        entity_type: email_notification.class.name,
        entity_api_name: email_notification.api_name,
        module_type: 'WorkspaceEmailNotificationConfiguration',
        title: email_notification.token,
        workspace_api_name: email_notification.workspace.api_name
      )
      internal_url = described_class.new.internal_url(instance_config)
      expect(internal_url).to be_eql("/ws/#{@source_workspace.display_id}/admin/email_notifications/#{email_notification.id}/edit/agent_template?notification_type=ticket#")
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
    @source_workspace.email_notifications.workspace_notifications
  end

  def fetch_visible_notification
    scoper.find(&:visible_configuration?)
  end
end
