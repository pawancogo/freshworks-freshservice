# frozen_string_literal: true
require 'spec_helper'
require Rails.root.join('components/csat/spec/helpers/csat/survey_serv_helper')

RSpec.describe WorkspaceDeletion, type: :worker do

  include ::Csat::SurveyServHelper
  include ApiV2Helper

  before_all do
    @primary_ws = Workspace.primary_workspace
    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
  end

  before do
    @account.make_current
  end

  context 'delete csat_survey' do
    before(:each) do
      allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(true))
      allow_any_instance_of(User).to receive(:privilege?).and_call_original
    end

    it 'when deleting ws should delete all surveys' do
      workspace = create_workspace
      workspace.state = 2
      workspace.save
      proxy_instance = instance_double(Csat::Proxy)
      allow(proxy_instance).to receive(:call).and_return(
        fd_response_builder(status: 200, body: JSON.parse(surveys_list.to_json)),
        proxy_obj(status: 202)
      )
      allow(Csat::Proxy).to receive(:new).and_return(proxy_instance)
      WorkspaceDeletion.new.perform({ current_account_id: @account.id, workspace_id: workspace.id, acts_as_tenant: true })
    end

    it 'return when csat_survey flag is diabled' do
      allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(false))
      workspace = create_workspace
      workspace.state = 2
      workspace.save
      proxy_instance = instance_double(Csat::Proxy)
      allow(proxy_instance).to receive(:call).and_return(
        fd_response_builder(status: 200, body: JSON.parse(surveys_list.to_json)),
        proxy_obj(status: 400)
      )
      allow(Csat::Proxy).to receive(:new).and_return(proxy_instance)
      WorkspaceDeletion.new.perform({ current_account_id: @account.id, workspace_id: workspace.id, acts_as_tenant: true })
    end

    it 'return when no survey present in global ws' do
      workspace = create_workspace
      workspace.state = 2
      workspace.save
      proxy_instance = instance_double(Csat::Proxy)
      allow(proxy_instance).to receive(:call).and_return(
        proxy_obj(status: 200, body: { 'surveys' => [] }),
        proxy_obj(status: 202)
      )
      allow(Csat::Proxy).to receive(:new).and_return(proxy_instance)
      WorkspaceDeletion.new.perform({ current_account_id: @account.id, workspace_id: workspace.id, acts_as_tenant: true })
    end

    it 'return when there is issue while bulk delete' do
      workspace = create_workspace
      workspace.state = 2
      workspace.save
      proxy_instance = instance_double(Csat::Proxy)
      allow(proxy_instance).to receive(:call).and_return(
        fd_response_builder(status: 200, body: JSON.parse(surveys_list.to_json)),
        proxy_obj(status: 400)
      )
      allow(Csat::Proxy).to receive(:new).and_return(proxy_instance)
      WorkspaceDeletion.new.perform({ current_account_id: @account.id, workspace_id: workspace.id, acts_as_tenant: true })
    end
  end

  describe 'perform' do
    let(:worker) { described_class.new }

    it 'returns when workspace is blank' do
      expect(worker).not_to receive(:update_eob_eof_email_templates)
      worker.perform({ current_account_id: @account.id, workspace_id: Workspace.maximum(:id) + 1, acts_as_tenant: true })
    end

    it 'clears cache' do
      workspace = create_workspace
      workspace.state = 2
      workspace.save
      expect(MemcacheKeys).to receive(:delete_from_cache).at_least(:once)
      worker.perform({ current_account_id: @account.id, workspace_id: workspace.id, acts_as_tenant: true, clear_cache: true })
    end

    it 'calls sandbox destroy' do
      workspace = create_workspace
      workspace.state = 2
      workspace.save
      allow_any_instance_of(Account).to receive(:has_sandbox?).and_return(true)
      allow_any_instance_of(Account).to receive(:sandbox_account_id).and_return(4)
      expect(worker).to receive(:perform_single_workspace_destroy)
      worker.perform({ current_account_id: @account.id, workspace_id: workspace.id, acts_as_tenant: true })
    end

    it 'handles exceptions and continues processing' do
      workspace = create_workspace
      workspace.state = 2
      workspace.save
      allow(worker).to receive(:destroy_workspace).and_raise(StandardError.new('Test error'))
      # Should still attempt to clear cache even after exception
      expect(@account).to receive(:clear_account_additional_settings_from_cache)
      worker.perform({ current_account_id: @account.id, workspace_id: workspace.id, acts_as_tenant: true })
    end

    context 'with exception handling' do
      let(:workspace) { create_workspace }
      let(:test_exception) { StandardError.new('Test exception message') }
      let(:test_backtrace) { %w[line1 line2 line3] }

      before do
        workspace.state = 2
        workspace.save
        test_exception.set_backtrace(test_backtrace)
      end

      it 'processes error handling pipeline when exception occurs during workspace deletion' do
        allow(worker).to receive(:destroy_workspace).and_raise(test_exception)
        expect(worker).to receive(:destroy_workspace)
        expect(@account).to receive(:clear_account_additional_settings_from_cache)
        worker.perform({ current_account_id: @account.id, workspace_id: workspace.id, acts_as_tenant: true })
      end

      it 'continues execution and clears cache even after exception' do
        allow(worker).to receive(:destroy_workspace).and_raise(test_exception)
        expect(@account).to receive(:clear_account_additional_settings_from_cache)
        expect(@account).to receive(:clear_workspaces_from_cache)
        expect(@account).to receive(:clear_ws_logo_from_cache)
        expect(User).to receive(:reset_current_user)
        worker.perform({ current_account_id: @account.id, workspace_id: workspace.id, acts_as_tenant: true })
      end
    end
  end

  describe '#clear_users_cache' do
    let(:worker) { described_class.new }
    let(:workspace) { create_workspace }
    let(:user1) { double('User1') }
    let(:user2) { double('User2') }
    let(:users) { [user1, user2] }

    before do
      allow(workspace).to receive(:users).and_return(users)
    end

    it 'clears workspace privileges & tcp filters from cache for each user' do
      allow(user1).to receive(:clear_privileged_workspaces_cache)
      allow(user2).to receive(:clear_privileged_workspaces_cache)
      allow(user1).to receive(:clear_workspace_privileges_from_cache)
      allow(user2).to receive(:clear_workspace_privileges_from_cache)
      expect(worker).to receive(:clear_tpcr_filters).with(user1)
      expect(worker).to receive(:clear_tpcr_filters).with(user2)

      worker.send(:clear_users_cache, workspace)
    end
  end

  describe '#update_eob_eof_email_templates' do
    let(:worker) { described_class.new }
    let(:workspace) { create_workspace(false, 'Test Workspace', Workspace::TEMPLATE_TYPE[:hr], 42) }
    let(:primary_email_config) { double('EmailConfig', id: 100) }
    let(:email_template1) { double('EmailTemplate1') }
    let(:email_template2) { double('EmailTemplate2') }
    let(:email_template3) { double('EmailTemplate3') }
    let(:email_notifications) { [email_template1, email_template2, email_template3] }

    before do
      allow(@account).to receive(:primary_email_config).and_return(primary_email_config)
      email_notifications_relation = double('EmailNotifications')
      allow(@account).to receive(:email_notifications).and_return(email_notifications_relation)
      allow(email_notifications_relation).to receive(:where).with(
        notification_type: Itil::EmailNotificationConstants::EMP_ONBOARDING_OFFBOARDING_NOTIFICATION,
        workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
      ).and_return(email_notifications)
    end

    context 'when email template has matching workspace_id in options' do
      let(:template_options) { { 'workspace_id' => workspace.display_id, 'from_email' => 50 } }
      let(:updated_options) { { 'workspace_id' => Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, 'from_email' => primary_email_config.id } }

      before do
        allow(email_template1).to receive(:options).and_return(template_options)
        allow(email_template1).to receive(:options=)
        allow(email_template1).to receive(:save!)
        allow(email_template2).to receive(:options).and_return({})
        allow(email_template3).to receive(:options).and_return({})
      end

      it 'processes matching template successfully' do
        # Should update options and save the template that matches the workspace
        expect(email_template1).to receive(:options=).with(hash_including(
          'workspace_id' => Workspace::PRIMARY_WORKSPACE_DISPLAY_ID,
          'from_email' => primary_email_config.id
        ))
        expect(email_template1).to receive(:save!)
        worker.send(:update_eob_eof_email_templates, workspace)
        expect(email_template1.options['from_email']).to eq(Account.current.primary_email_config.id)
        expect(email_template1.options['workspace_id']).to eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      end

      it 'saves the updated email template' do
        expect(email_template1).to receive(:save!)
        worker.send(:update_eob_eof_email_templates, workspace)
      end
    end

    context 'when processing multiple email templates' do
      let(:matching_options1) { { 'workspace_id' => workspace.display_id, 'from_email' => 50 } }
      let(:matching_options2) { { 'workspace_id' => workspace.display_id, 'from_email' => 60 } }
      let(:non_matching_options) { { 'workspace_id' => 999, 'from_email' => 70 } }

      before do
        allow(email_template1).to receive(:options).and_return(matching_options1)
        allow(email_template1).to receive(:options=)
        allow(email_template1).to receive(:save!)
        allow(email_template2).to receive(:options).and_return(matching_options2)
        allow(email_template2).to receive(:options=)
        allow(email_template2).to receive(:save!)
        allow(email_template3).to receive(:options).and_return(non_matching_options)
      end

      it 'processes only templates with matching workspace_id' do
        expect(email_template1).to receive(:save!)
        expect(email_template2).to receive(:save!)
        expect(email_template3).not_to receive(:save!)
        worker.send(:update_eob_eof_email_templates, workspace)
      end

      it 'updates from_email to primary config ID for matching templates' do
        expect(email_template1).to receive(:options=).with(hash_including('from_email' => primary_email_config.id))
        expect(email_template2).to receive(:options=).with(hash_including('from_email' => primary_email_config.id))
        worker.send(:update_eob_eof_email_templates, workspace)
      end

      it 'updates workspace_id to primary workspace display ID for matching templates' do
        expect(email_template1).to receive(:options=).with(hash_including('workspace_id' => Workspace::PRIMARY_WORKSPACE_DISPLAY_ID))
        expect(email_template2).to receive(:options=).with(hash_including('workspace_id' => Workspace::PRIMARY_WORKSPACE_DISPLAY_ID))
        worker.send(:update_eob_eof_email_templates, workspace)
      end
    end

    it 'queries email notifications with correct parameters' do
      # Mock all email templates to have empty options so the method completes without errors
      allow(email_template1).to receive(:options).and_return({})
      allow(email_template2).to receive(:options).and_return({})
      allow(email_template3).to receive(:options).and_return({})
      email_notifications_relation = instance_double('ActiveRecord::Relation')
      expect(@account).to receive(:email_notifications).and_return(email_notifications_relation)
      expect(email_notifications_relation).to receive(:where).with(
        notification_type: Itil::EmailNotificationConstants::EMP_ONBOARDING_OFFBOARDING_NOTIFICATION,
        workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
      ).and_return([email_template1, email_template2, email_template3])
      worker.send(:update_eob_eof_email_templates, workspace)
    end
  end

  private

  def create_workspace(primary = false, name = Faker::Name.name, template_type = Workspace::TEMPLATE_TYPE[:hr], display_id = FactoryBot.generate(:workspace_helper_display_id))
    @account.workspaces.create(
    { name: name,
      state: 1,
      template_type: template_type,
      display_id: display_id,
      primary: primary
    })
  end

  def proxy_obj(status:, body: nil)
    Faraday::Response.new(status: status, body: body)
  end
end
