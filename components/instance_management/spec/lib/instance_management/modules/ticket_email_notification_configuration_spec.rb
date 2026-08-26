# frozen_string_literal: true
require_relative('../../../spec_helper')

RSpec.describe InstanceManagement::Modules::TicketEmailNotificationConfiguration, instance_management: true do
  include UsersHelper

  before do
    @account = @source_account
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:can_populate_configuration?).and_return(true)
  end

  before(:each) do
    allow_any_instance_of(Account).to receive(:supported_languages).and_return(['cs'])
  end

  include_examples :ConfigurationActions, { module_name: 'TicketEmailNotificationConfiguration', _partial_status: false, _partial_status: false, global: true, run_common_api_name_cases: false }

  describe '#local workspace' do
    before(:each) do
      @source_workspace = @source_account.workspaces.primary_workspace
    end

    it_should_behave_like :ConfigurationActions, { module_name: 'TicketEmailNotificationConfiguration', _partial_status: false, _partial_status: false, global: false, run_common_api_name_cases: false }

    it 'should check successful export for agent notification for dynamic model' do
      export_hash = described_class.new.export(dynamic_notification_model)
      expect(export_hash.keys - expected_keys).to eql([])
    end

    it 'should raise exception when unsupported language sync config happens in target account' do
      @target_account.make_current
      @target_workspace = @target_account.workspaces.primary_workspace
      export_hash = described_class.new.export(dynamic_notification_model)
      allow_any_instance_of(Account).to receive(:supported_languages).and_return([])
      import_config_item_in_target(described_class.new, dynamic_notification_model.email_notification.api_name, export_hash)
    rescue => e
      expect(e.message).to be_eql('This language does not exist in the target instance. It needs to be added before sync.')
    end

    it 'should raise exception when default language sync differs in source and target account' do
      @target_account.make_current
      @target_workspace = @target_account.workspaces.primary_workspace
      email_notification = fetch_visible_notification
      export_hash = described_class.new.export(email_notification)
      allow_any_instance_of(described_class).to receive(:primary_language).and_return([])
      import_config_item_in_target(described_class.new, email_notification.api_name, export_hash)
    rescue => e
      expect(e.message).to be_eql('Default languages differ between Source and Target Instance. Please ensure consistency before syncing.')
    end

    it 'should check import new ticket notifications with notify agent sync flow' do
      email_notification = scoper.find_by(notification_type: EmailNotification::NEW_TICKET)
      email_notification.update(agent_ids: [@account.users.first.id])
      email_notification.set_agent_notification
      export_hash = described_class.new.export(email_notification)
      @target_account.make_current
      @target_workspace = @target_account.workspaces.primary_workspace
      import_config_item_in_target(described_class.new, email_notification.api_name, export_hash)
      target_email_notification = @target_workspace.email_notifications.find_by(notification_type: EmailNotification::NEW_TICKET)
      expect(target_email_notification.agents.map(&:api_name)).to be_eql(email_notification.agents.map(&:api_name))
    end

    it 'should check import new ticket notifications with inline image' do
      email_notification = scoper.find_by(notification_type: EmailNotification::NEW_TICKET)
      req_email_notification = scoper.find_by(notification_type: EmailNotification::NEW_TICKET)
      attachment = inline_attachment
      image_content = "<img class='inline-image' src=#{inline_attachment.inline_url}> <img class='inline-image' src=#{attachment.inline_url}>"
      attachment.delete
      email_notification.agent_template = "#{email_notification.agent_template} image #{image_content}"
      email_notification.save(validate: false)
      email_notification.set_agent_notification
      req_email_notification.requester_template = "#{email_notification.requester_template} image #{image_content}"
      req_email_notification.save(validate: false)
      export_hash = described_class.new.export(email_notification)
      req_export_hash = described_class.new.export(req_email_notification)
      @target_account.make_current
      @target_workspace = @target_account.workspaces.primary_workspace
      mocked_adapter = double('Paperclip::IoAdapter', assignment?: false)
      allow(Paperclip.io_adapters).to receive(:for).and_return(mocked_adapter)
      import_config_item_in_target(described_class.new, email_notification.api_name, export_hash)
      import_config_item_in_target(described_class.new, req_email_notification.api_name, req_export_hash)
      target_email_notification = @target_workspace.email_notifications.find_by(notification_type: EmailNotification::NEW_TICKET)
      att = @account.attachments.find_by(content_file_name: 'index.jpeg')
      expect(target_email_notification.agent_template.include?(att.inline_url)).to be_truthy
      expect(target_email_notification.requester_template.include?(att.inline_url)).to be_truthy
    end
  end

  context 'configuration label for email notification' do
    before(:each) do
      @source_workspace = @source_account.workspaces.primary_workspace
    end

    it 'should return config label for email notification' do
      email_notification = fetch_visible_notification
      config = FactoryBot.create(
        :instance_configuration,
        entity_type: email_notification.class.name,
        entity_api_name: email_notification.api_name,
        module_type: 'TicketEmailNotificationConfiguration',
        title: email_notification.token
      )
      config_label = described_class.new.configuration_label(config)
      expect(config_label).to be_eql("#{I18n.t("itil.ticket.#{email_notification.token}")} (#{Account.current.language[0, 2].capitalize}) - #{I18n.t('email_notification.module_type.requester_only')}")
    end

    it 'should return config label for dynamic template notification' do
      config = FactoryBot.create(
        :instance_configuration,
        entity_type: dynamic_notification_model.email_notification.class.name,
        entity_api_name: dynamic_notification_model.email_notification.api_name,
        module_type: 'TicketEmailNotificationConfiguration',
        title: dynamic_notification_model.email_notification.token
      )
      config_label = described_class.new.configuration_label(config)
      expect(config_label).to be_eql("#{I18n.t("itil.ticket.#{dynamic_notification_model.email_notification.token}")} (#{dynamic_notification_model.email_notification.dynamic_language[0, 2].capitalize}) - #{I18n.t('email_notification.module_type.agent_only')}")
      "#{I18n.t("itil.ticket.#{dynamic_notification_model.email_notification.token}")} (#{dynamic_notification_model.email_notification.dynamic_language[0, 2].capitalize}) - #{I18n.t('email_notification.module_type.agent_only')}"
    end

    it 'should return config label for cc share email notification' do
      email_notification = @source_workspace.email_notifications.find_or_initialize_by(notification_type: EmailNotification::TICKET_SHARED_CC)
      config = FactoryBot.create(
        :instance_configuration,
        entity_type: email_notification.class.name,
        entity_api_name: email_notification.api_name,
        module_type: 'TicketEmailNotificationConfiguration',
        title: email_notification.token
      )
      config_label = described_class.new.configuration_label(config)
      expect(config_label).to be_eql("#{I18n.t("itil.ticket.#{email_notification.token}")} (#{Account.current.language[0, 2].capitalize}) - #{I18n.t('email_notification.module_type.cc_or_share_notification')}")
    end

    it 'should return config label for service request approval notification' do
      email_notification = @source_workspace.email_notifications.find_or_initialize_by(notification_type: Itil::EmailNotification::SERVICE_REQUEST_APPROVAL)
      config = FactoryBot.create(
        :instance_configuration,
        entity_type: email_notification.class.name,
        entity_api_name: email_notification.api_name,
        module_type: 'TicketEmailNotificationConfiguration',
        title: email_notification.token
      )
      config_label = described_class.new.configuration_label(config)
      expect(config_label).to be_eql("#{I18n.t('itil.ticket.ticket_approval')} (#{Account.current.language[0, 2].capitalize}) - #{I18n.t('email_notification.module_type.agent_only')}")
    end

    it 'should return config label for email notification when current user is set' do
      User.current = @agent
      email_notification = fetch_visible_notification
      config = FactoryBot.create(
        :instance_configuration,
        entity_type: email_notification.class.name,
        entity_api_name: email_notification.api_name,
        module_type: 'TicketEmailNotificationConfiguration',
        title: email_notification.token
      )
      config_label = described_class.new.configuration_label(config)
      expect(config_label).to be_eql("#{I18n.t("itil.ticket.#{email_notification.token}")} (#{Account.current.language[0, 2].capitalize}) - #{I18n.t('email_notification.module_type.requester_only')}")
    end

    it 'should return config label for email notification when current user is nil' do
      User.current = nil
      email_notification = fetch_visible_notification
      config = FactoryBot.create(
        :instance_configuration,
        entity_type: email_notification.class.name,
        entity_api_name: email_notification.api_name,
        module_type: 'TicketEmailNotificationConfiguration',
        title: email_notification.token
      )
      config_label = described_class.new.configuration_label(config)
      expect(config_label).to be_eql("#{I18n.t("itil.ticket.#{email_notification.token}")} (#{Account.current.language[0, 2].capitalize}) - #{I18n.t('email_notification.module_type.requester_only')}")
    end
  end

  context 'internal url' do
    before(:each) do
      @source_workspace = @source_account.workspaces.primary_workspace
    end

    it 'should return internal url for email notification model' do
      email_notification = fetch_visible_notification
      instance_config = FactoryBot.create(
        :instance_configuration,
        entity_type: email_notification.class.name,
        entity_api_name: email_notification.api_name,
        module_type: 'TicketEmailNotificationConfiguration',
        title: email_notification.token,
        workspace_api_name: email_notification.workspace.api_name
      )
      internal_url = described_class.new.internal_url(instance_config)
      expect(internal_url).to be_eql("/ws/#{Workspace.current.display_id}/admin/email_notifications/#{email_notification.id}/edit/requester_template?notification_type=ticket#")
    end

    it 'should return internal url for dynamic model' do
      instance_config = Account.current.instance_configurations.find_by(entity_api_name: dynamic_notification_model.email_notification.api_name)
      internal_url = described_class.new.internal_url(instance_config)
      expect(internal_url).to be_eql("/ws/#{Workspace.current.display_id}/admin/email_notifications/#{dynamic_notification_model.email_notification.id}/edit/agent_template?notification_type=ticket#cs")
    end

    it 'should return internal url for reply templates email notifications model' do
      email_notification = @source_workspace.email_notifications.find_by(notification_type: EmailNotification::DEFAULT_REPLY_TEMPLATE)
      instance_config = FactoryBot.create(
        :instance_configuration,
        entity_type: email_notification.class.name,
        entity_api_name: email_notification.api_name,
        module_type: 'TicketEmailNotificationConfiguration',
        title: email_notification.token,
        workspace_api_name: email_notification.workspace.api_name
      )
      internal_url = described_class.new.internal_url(instance_config)
      expect(internal_url).to be_eql("/ws/#{Workspace.current.display_id}/admin/email_notifications/#{email_notification.id}/edit/reply_template?notification_type=ticket#")
    end

    it 'should return internal url for cc share email notification', focus: true do
      email_notification = @source_workspace.email_notifications.find_by(notification_type: EmailNotification::TICKET_SHARED_CC)
      instance_config = Account.current.instance_configurations.find_by(entity_api_name: email_notification.api_name)
      instance_config ||= FactoryBot.create(
        :instance_configuration,
        entity_type: email_notification.class.name,
        entity_api_name: email_notification.api_name,
        module_type: 'TicketEmailNotificationConfiguration',
        title: email_notification.token,
        workspace_api_name: email_notification.workspace.api_name
      )
      internal_url = described_class.new.internal_url(instance_config)
      expect(internal_url).to be_eql("/ws/#{Workspace.current.display_id}/admin/email_notifications/#{email_notification.id}/edit/cc_notifications?notification_type=ticket#")
    end

    it 'should return fallback url when email notification model is not present' do
      email_notification = @source_workspace.email_notifications.find_by(notification_type: EmailNotification::DEFAULT_REPLY_TEMPLATE)
      instance_config = FactoryBot.create(
        :instance_configuration,
        entity_type: email_notification.class.name,
        entity_api_name: 'invalid_key::agent_only::en',
        module_type: 'TicketEmailNotificationConfiguration',
        title: email_notification.token,
        workspace_api_name: email_notification.workspace.api_name
      )
      internal_url = described_class.new.internal_url(instance_config)
      expect(internal_url).to be_eql("/ws/#{Workspace.current.display_id}/admin/email_notifications")
    end

    it 'should return internal url for config set visible configuration' do
      email_notification = @source_workspace.email_notifications.find_by(notification_type: EmailNotification::DEFAULT_REPLY_TEMPLATE)
      export_set = FactoryBot.create(:config_set, { workspace_id: @source_workspace.display_id, target_instance_id: @target_account.current_instance.id })
      FactoryBot.create(
        :instance_configuration,
        entity_type: email_notification.class.name,
        entity_api_name: email_notification.api_name,
        module_type: 'TicketEmailNotificationConfiguration',
        title: email_notification.token,
        workspace_api_name: email_notification.workspace.api_name
      )
      config_set_item = FactoryBot.create(:config_set_item,  {
        config_set_id: export_set.id,
        entity_id: email_notification.id,
        entity_type: email_notification.class.name,
        entity_api_name: email_notification.api_name,
        module_type: 'TicketEmailNotificationConfiguration',
        title: email_notification.token,
        workspace_api_name: email_notification.workspace.api_name
      })
      internal_url = described_class.new.internal_url(config_set_item)
      expect(internal_url).to be_eql("/ws/#{@source_workspace.display_id}/admin/email_notifications/#{email_notification.id}/edit/reply_template?notification_type=ticket#")
    end

    it 'should return fallback url for config set not visible configuration' do
      email_notification = @source_workspace.email_notifications.find_by(notification_type: EmailNotification::DEFAULT_REPLY_TEMPLATE)
      instance_config = FactoryBot.create(
        :instance_configuration,
        entity_type: email_notification.class.name,
        entity_api_name: email_notification.api_name,
        module_type: 'TicketEmailNotificationConfiguration',
        title: email_notification.token,
        workspace_api_name: email_notification.workspace.api_name,
        visible: false
      )
      internal_url = described_class.new.internal_url(instance_config)
      expect(internal_url).to be_eql("/ws/#{@source_workspace.display_id}/admin/email_notifications")
    end

    it 'should return fallback url for email notification not visible configuration' do
      email_notification = @source_workspace.email_notifications.find_by(notification_type: EmailNotification::DEFAULT_REPLY_TEMPLATE)
      export_set = FactoryBot.create(:config_set, { workspace_id: @source_workspace.display_id, target_instance_id: @target_account.current_instance.id })
      config_set_item = FactoryBot.create(:config_set_item,  {
        config_set_id: export_set.id,
        entity_id: email_notification.id,
        entity_type: email_notification.class.name,
        entity_api_name: email_notification.api_name,
        module_type: 'TicketEmailNotificationConfiguration',
        title: email_notification.token,
        workspace_api_name: @source_workspace.api_name
      })
      internal_url = described_class.new.internal_url(config_set_item)
      expect(internal_url).to be_eql("/ws/#{@source_workspace.display_id}/admin/email_notifications")
    end
  end

  it 'should verify email notification load using api name' do
    @source_workspace = @source_account.workspaces.primary_workspace
    email_notification = fetch_visible_notification
    expect(described_class.new.find_config_by_api_name(email_notification.api_name)).to be_eql(email_notification)
  end

  context 'inline image, fetch_attachment' do
    it 'should not update description if target url is invalid' do
      attachment = inline_attachment
      inline_images = { "#{attachment.inline_url}" => Helpdesk::AttachmentBlueprint.render_as_hash(attachment, view: :inline_export) }
      description = "#{Faker::Lorem.sentence} <img class='inline-image' src=#{attachment.inline_url}>"
      subject = described_class.new
      allow(subject).to receive(:fetch_attachment).and_return(nil)
      expect(subject.send(:update_inline_image_references, inline_images, description)).to eq(description)
    end

    it 'should return empty if invalid attachment is sent' do
      attachment_id = Time.now.to_i
      redis_key = ::Itil::RedisKeys::IM_INLINE_IMAGE_ATTACHMENT_KEY % { account_id: Account.current.id, source_attachment_id: attachment_id }
      subject = described_class.new
      BaseRedis.set_key_and_expiry(redis_key, attachment_id, 1.day.seconds.to_i)
      expect(subject.send(:fetch_attachment, attachment_id, nil)).to be_nil
    end

    it 'should return empty if attachment is not able to create' do
      attachment_id = Time.now.to_i
      subject = described_class.new
      allow_any_instance_of(Account).to receive_message_chain(:attachments, :create).and_return(false)
      expect(subject.send(:fetch_attachment, attachment_id, nil)).to be_nil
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
    @source_workspace.email_notifications.ticket_notifications
  end

  def fetch_visible_notification
    scoper.find(&:visible_configuration?)
  end

  def inline_attachment
    file = fixture_file_upload('index.jpeg', 'image/jpeg')
    attachment = @account.attachments.build({ content: file })
    attachment.description = 'private'
    attachment.attachable_type = 'Image Upload'
    attachment.save
    attachment
  end
end
