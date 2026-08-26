# frozen_string_literal: true

require 'spec_helper'
describe AuditLog::Transformers::EmailNotifications do
  include Rails.application.routes.url_helpers
  include Itil::RouteHelper
  include WorkspaceHelper
  shared_examples :email_notifications do |action|
    let(:case_inputs) { JSON.parse(File.read(Rails.root.join('spec', 'audit_log', 'email_notifications', 'input', "#{action}.json"))) }
    let(:expected_result) { JSON.parse(File.read(Rails.root.join('spec', 'audit_log', 'email_notifications', 'output', "#{action}.json"))) }

    it "should match the transformation" do
      email_notification_transformer = described_class.new(case_inputs.deep_symbolize_keys!)
      actual_result = email_notification_transformer.transform&.dig(:changes)
      if expected_result.is_a?(Array)
        expect(actual_result).to match_array(expected_result)
      else
        expect(actual_result).to eq(expected_result)
      end
    end
  end

  before do
    stub_const('AuditLog::Transformers::EmailNotifications::NOTIFICATION_ATTRIBUTES', %i[
      requester_notification
      agent_notification
      requester_subject_template
      agent_subject_template
      requester_template
      agent_template
      some_new_key
  ].freeze)
  end

  let(:ht_response) { JSON.parse(File.read(Rails.root.join('spec/audit_log/email_notifications/input/create_notification.json'))) }
  let(:email_notification_transformer) { described_class.new(ht_response.deep_symbolize_keys!) }

  describe "create" do
    it_behaves_like :email_notifications, 'create_notification'
    it_behaves_like :email_notifications, 'create_agent_requester_notification'
    it_behaves_like :email_notifications, 'create_ticket_approval_notification'
    it_behaves_like :email_notifications, 'create_release_closed_notification'
    it_behaves_like :email_notifications, 'create_project_task_reminder_notification'
    it_behaves_like :email_notifications, 'create_resolution_task_ola'
  end

  describe "multi workspace mode" do
    before do
      workspace = create_workspaces(template_type: Workspace::TEMPLATE_TYPE[:hr])
      allow(Workspace).to receive(:find_by).and_return(workspace)
      allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
      allow(Workspace).to(receive(:multi_workspace_mode?).and_return(true))
    end
    it_behaves_like :email_notifications, 'create_problem_notification'
  end

  describe "single workspace mode" do
    before do
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
    end
    it_behaves_like :email_notifications, 'create_workspace_notification'
  end

  describe "update" do
    before do
      allow_any_instance_of(Account).to receive(:features_included?).with(:fr_project).and_return(true)
      allow_any_instance_of(Account).to receive(:features_included?).with(:major_incident).and_return(false)
    end
    it_behaves_like :email_notifications, 'update_notification'
    it_behaves_like :email_notifications, 'disable_agent_notification'
  end

  describe 'library/methods' do

    it 'valid_email_notification? returns false when any condition is not met' do
      allow(email_notification_transformer).to receive(:get_token).and_return(nil)
      expect(email_notification_transformer.send(:valid_email_notification?)).to be false

      allow(email_notification_transformer).to receive(:get_module_name).and_return(nil)
      expect(email_notification_transformer.send(:valid_email_notification?)).to be false
    end

    it 'get_agent_notification_label should return the right label' do
      allow(email_notification_transformer).to receive(:get_module_name).and_return(:cmdb)
      expect(email_notification_transformer.send(:get_agent_notification_label)).to eq(I18n.t('itil.email_notifications.asset_notification'))
      allow(email_notification_transformer).to receive(:get_module_name).and_return(:contract)
      expect(email_notification_transformer.send(:get_agent_notification_label)).to eq(I18n.t('itil.email_notifications.contract_notification'))
      allow(email_notification_transformer).to receive(:get_module_name).and_return(:release)
      expect(email_notification_transformer.send(:get_agent_notification_label)).to eq(I18n.t('itil.email_notifications.agent_notification'))
      allow(email_notification_transformer).to receive(:get_module_name).and_return(:fr_project)
      expect(email_notification_transformer.send(:get_agent_notification_label)).to eq(I18n.t('itil.email_notifications.project_notification'))
    end

    it 'user_notification_header should return the right header' do
      allow(email_notification_transformer).to receive(:get_module_name).and_return(:status_page)
      expect(email_notification_transformer.send(:user_notification_header)).to eq(I18n.t('itil.email_notifications.subscriber_requester_notification'))
      allow(email_notification_transformer).to receive(:get_module_name).and_return(:release)
      expect(email_notification_transformer.send(:user_notification_header)).to eq(I18n.t('itil.email_notifications.user_notification'))
    end

    it 'get_requester_notification_label should return the right label' do
      allow(email_notification_transformer).to receive(:get_email_notification).and_return(double(visible_to_requester?: false, reply_template?: true))
      expect(email_notification_transformer.send(:get_requester_notification_label)).to eq(I18n.t('itil.email_notifications.reply_templates'))

      allow(email_notification_transformer).to receive(:get_email_notification).and_return(double(visible_to_requester?: false, reply_template?: false, cc_notification?: true))
      expect(email_notification_transformer.send(:get_requester_notification_label)).to eq(I18n.t('itil.email_notifications.sharer_or_cc_notification'))

      allow(email_notification_transformer).to receive(:get_email_notification).and_return(double(visible_to_requester?: false, reply_template?: false, cc_notification?: false))
      expect(email_notification_transformer.send(:get_requester_notification_label)).to eq(nil)
    end

    it 'notification_name should return the right name' do
      allow(email_notification_transformer).to receive(:get_notification_type).and_return(99)
      allow(email_notification_transformer).to receive(:get_email_notification).and_return(EmailNotification.new(notification_type: 99))
      expect(email_notification_transformer.send(:notification_name, notification_type: 99)).to eq(I18n.t("itil.ticket.ticket_approval"))
    end

    it 'get_notification_url should return the correct URL' do
      allow(email_notification_transformer).to receive(:get_email_notification).and_return(double(visible_to_requester?: true, visible_to_agent?: false, reply_template?: false, cc_notification?: false, project_task?: false, notification_type: 99))
      expect(email_notification_transformer.send(:get_notification_url)).to eq(resource_locator('edit_notification', :index, id: 1829, type: 'requester_template', notification_type: 'status_page'))

      allow(email_notification_transformer).to receive(:get_email_notification).and_return(double(visible_to_requester?: false, visible_to_agent?: true, reply_template?: false, cc_notification?: false, project_task?: false, notification_type: 99))
      expect(email_notification_transformer.send(:get_notification_url)).to eq(resource_locator('edit_notification', :index, id: 1829, type: 'agent_template', notification_type: 'status_page'))

      allow(email_notification_transformer).to receive(:get_email_notification).and_return(double(visible_to_requester?: false, visible_to_agent?: true, reply_template?: false, cc_notification?: false, project_task?: true, notification_type: 99))
      expect(email_notification_transformer.send(:get_notification_url)).to eq(resource_locator('edit_notification', :index, id: 1829, type: 'agent_template', notification_type: 'task'))

      allow(email_notification_transformer).to receive(:get_email_notification).and_return(double(visible_to_requester?: false, visible_to_agent?: false, reply_template?: true, cc_notification?: false, project_task?: false, notification_type: 99))
      expect(email_notification_transformer.send(:get_notification_url)).to eq(resource_locator('edit_notification', :index, id: 1829, type: 'reply_template', notification_type: 'status_page'))

      allow(email_notification_transformer).to receive(:get_email_notification).and_return(double(visible_to_requester?: false, visible_to_agent?: false, reply_template?: false, cc_notification?: true, project_task?: false, notification_type: 99))
      expect(email_notification_transformer.send(:get_notification_url)).to eq(resource_locator('edit_notification', :index, id: 1829, type: 'cc_notification', notification_type: 'status_page'))

      allow(email_notification_transformer).to receive(:get_module_name).and_return(:workspace)
      allow(email_notification_transformer).to receive(:get_email_notification).and_return(double(visible_to_requester?: false, visible_to_agent?: false, reply_template?: false, cc_notification?: false, project_task?: false, notification_type: 99))
      expect(email_notification_transformer.send(:get_notification_url)).to eq(resource_locator('edit_notification', :index, id: 1829, type: 'agent_template', notification_type: 'workspace'))

      allow(email_notification_transformer).to receive(:get_email_notification).and_return(double(visible_to_requester?: false, visible_to_agent?: false, reply_template?: false, cc_notification?: false, project_task?: false, notification_type: nil))
      allow(email_notification_transformer).to receive(:get_module_name).and_return(nil)
      expect(email_notification_transformer.send(:get_notification_url)).to eq(nil)
    end

    it 'should workspace is not available' do
      allow(::Workspace).to receive(:find_by).and_return(nil)
      actual_result = email_notification_transformer.transform
      expect(actual_result).to be_nil
    end

    context 'visible_notification?' do
      it 'should return false when notification is not visible in UI' do
        email_notification = Itil::EmailNotification.new(notification_type: EmailNotification::WORKSPACE_DELETED)
        expect(email_notification_transformer.visible_notification?(email_notification)).to be_falsey

        email_notification = Itil::EmailNotification.new(notification_type: Itil::EmailNotificationConstants::OCS_EP_NOTIFICATION)
        expect(email_notification_transformer.visible_notification?(email_notification)).to be_truthy

        email_notification = Itil::EmailNotification.new(notification_type: Itil::EmailNotificationConstants::OCS_EP_STAKEHOLDER_NOTIFICATION)
        expect(email_notification_transformer.visible_notification?(email_notification)).to be_truthy

        allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
        email_notification = Itil::EmailNotification.new(notification_type: EmailNotification::AGENT_REMOVED_FROM_WORKSPACE)
        expect(email_notification_transformer.visible_notification?(email_notification)).to be_truthy
      end
    end

  end
end
