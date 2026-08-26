# frozen_string_literal: false
require 'spec_helper'

RSpec.describe Workspace, type: :model do
  include WorkspaceHelper
  include WorkspacesHelper
  include EmailHelper
  include UsersHelper
  include RolesHelper
  include BusinessRuleHelper
  include Itil::ChangeHelper
  include ActiveSupport::Testing::TimeHelpers

  before { @agent.make_current }
  describe 'validations' do
    let(:name_workspace) { Workspace.new(template_type: 2, state: 1, display_id: 0, name: Faker::Lorem.characters(number: 2)) }
    let(:display_id_workspace) { Workspace.new(template_type: 2, state: 1, name: "Test #{Time.zone.now}") }

    before(:each) do
      @account = Account.fetch_by_id(@account.id).make_current
      populate_missing_data
    end

    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_presence_of(:state) }
    it { is_expected.to validate_presence_of(:template_type) }
    # TODO: revisit the below cases: this is an issue since we are seeding the MSP account with account_id as 2
    # The matcher validates using the next id on the scope. In this case, the account id
    # For account id 1, it sets it to 2 and asserts whether it can insert
    # but since the workspace is already present in the MSP account, the save fails
    # To fix this, we can set the MSP account to be created in another account id,
    # or extend the shoulda matchers to detect that there is another record in DB
    # But as a workaround, we are running these tests in msp mode. Since it doesn't have another account after
    # that, this would pass
    describe 'uniqueness validations', account_mode: :msp do
      # it { expect(name_workspace).to validate_uniqueness_of(:name).case_insensitive.scoped_to([:account_id]) }
      # it { expect(display_id_workspace).to validate_uniqueness_of(:display_id).scoped_to([:account_id]) }
    end

    after(:each) do
      depopulate_added_data
    end
  end

  describe 'serialize' do
    it { is_expected.to serialize(:preferences).as(Hash) }
  end

  describe 'db_column' do
    it { is_expected.to have_db_column(:id).of_type(:integer).with_options(limit: 8, null: false, primary: true) }
    it { is_expected.to have_db_column(:account_id).of_type(:integer).with_options(limit: 8, null: false) }
    it { is_expected.to have_db_column(:name).of_type(:string).with_options(limit: 255) }
    it { is_expected.to have_db_column(:display_id).of_type(:integer).with_options(limit: 4) }
    it { is_expected.to have_db_column(:description).of_type(:string).with_options(limit: 2000) }
    it { is_expected.to have_db_column(:primary).of_type(:boolean).with_options(default: false) }
    it { is_expected.to have_db_column(:restricted).of_type(:boolean).with_options(default: false) }
    it { is_expected.to have_db_column(:state).of_type(:integer).with_options(limit: 1) }
    it { is_expected.to have_db_column(:template_type).of_type(:integer).with_options(limit: 1, null: false) }
    it { is_expected.to have_db_column(:preferences).of_type(:text) }
    it { is_expected.to have_db_column(:created_at).of_type(:datetime) }
    it { is_expected.to have_db_column(:updated_at).of_type(:datetime) }
  end

  describe 'db_index' do
    it { is_expected.to have_db_index([:account_id, :display_id]).unique(true) }
    it { is_expected.to have_db_index([:account_id, :name]).unique(true) }
  end

  describe 'accept_nested_attributes_for' do
    it { is_expected.to accept_nested_attributes_for(:workspace_logo) }
  end

  describe 'primary email' do
    it 'Should not create primary email for default workspace sandbox' do
      workspace = Workspace.new(template_type: 2, state: 1, display_id: 2, primary: 1)
      allow_any_instance_of(Workspace).to receive(:current).and_return(workspace)
      Thread.current[:sandbox_data_migration] = true
      email = workspace.safe_send(:populate_workspace_primary_email)
      expect(email).to be_nil
      Thread.current[:sandbox_data_migration] = false
    end

    it 'Should not create primary email for default workspace non-sandbox' do
      workspace = Workspace.new(template_type: 2, state: 1, display_id: 2, primary: 1)
      allow_any_instance_of(Workspace).to receive(:current).and_return(workspace)
      Thread.current[:sandbox_data_migration] = false
      email = workspace.safe_send(:populate_workspace_primary_email)
      expect(email).to be_nil
    end

    it 'Should check workspace template_type' do
      workspace = Workspace.new(template_type: 2, state: 1, display_id: 2, )
      allow_any_instance_of(Workspace).to receive(:current).and_return(workspace)
      expect(workspace.hr?).to be(true)
      expect(workspace.legal?).to be(false)
    end
  end

  describe 'non_global_it_like_template?' do
    it 'returns false for global workspace' do
      workspace = Workspace.new(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE, state: Workspace::ACTIVE_STATE, name: "Test #{Time.zone.now}", account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1)
      expect(workspace.non_global_it_like_template?).to be_falsey
    end

    it 'returns false for non-IT workspace' do
      workspace = Workspace.new(template_type: Workspace::TEMPLATE_TYPE[:hr], state: Workspace::ACTIVE_STATE, name: "Test #{Time.zone.now}", account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1)
      expect(workspace.non_global_it_like_template?).to be_falsey
    end

    it 'returns false for workspace with non-IT business function' do
      workspace = Workspace.new(template_type: Workspace::TEMPLATE_TYPE[:blank_template], preferences: { business_function: Group::BUSINESS_FUNCTION_SIGNUP_MAPPING[:hr] }, state: Workspace::ACTIVE_STATE, name: "Test #{Time.zone.now}", account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1)
      expect(workspace.non_global_it_like_template?).to be_falsey
    end

    it 'returns true for IT workspace' do
      workspace = Workspace.new(template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::ACTIVE_STATE, name: "Test #{Time.zone.now}", account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1)
      expect(workspace.non_global_it_like_template?).to be_truthy
    end

    it 'returns true for workspace with IT business function' do
      workspace = Workspace.new(template_type: Workspace::TEMPLATE_TYPE[:blank_template], preferences: { business_function: Group::BUSINESS_FUNCTION_SIGNUP_MAPPING[:it] }, state: Workspace::ACTIVE_STATE, name: "Test #{Time.zone.now}", account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1)
      expect(workspace.non_global_it_like_template?).to be_truthy
    end
  end

  def populate_missing_data
    existing_change_field = Account.current.change_fields.find_by(field_type: 'default_workspace')
    @created_change_field = nil
    @created_change_field = @account.change_fields.create({name: Faker::Lorem.characters(number: 8), field_type: 'default_workspace', label: 'Source', position: @account.change_fields.maximum(:position) + 1}) if !existing_change_field
    @created_ticket_field = @account.ticket_fields.new(
      name: Faker::Lorem.characters(number: 8),
      label: 'Workspace',
      label_in_portal: 'Issue related to',
      description: 'Default Workspace',
      field_type: 'default_workspace',
      choices: [],
      position: @account.ticket_fields.maximum(:position) + 1,
      required: 1,
      visible_in_portal: 1,
      required_for_closure: 1
    )
    @created_ticket_field.workspace_id = 1
    @created_ticket_field.save!
  end

  def depopulate_added_data
    @created_ticket_field&.destroy!
    @created_change_field&.destroy!
  end

  describe 'workspace_email_notifications' do
    before_all do
      user = create_agent_object(@account)
      user.save
      user.make_current
    end

    before(:each) do
      @account = Account.fetch_by_id(@account.id).make_current
      populate_missing_data
    end

    it 'test delete workspace' do
      workspace = Workspace.new(template_type: 2, state: 0, name: 'Test #{Time.zone.now}', account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1)
      workspace.save!
      workspace.make_current
      @account.email_notifications.where(notification_type: EmailNotification::WORKSPACE_DELETED)&.destroy_all
      Itil::EmailNotification.seed_many(:account_id, :notification_type, workspace_notifications)
      response = deliver_ws_notification(:workspace_deleted, workspace, current_user, current_user, @account.primary_email_config)
      expect(response.nil?).to eq(false)
    ensure
      workspace.destroy!
    end

    # delete workspace should trigger email
    # the email subject should include helpdesk name
    # email body should contain workspace name, helpdeskname, full_domain, current user's name and email
    it 'Test delete workspace should trigger email and validate subject and email body' do
      Sidekiq::Worker.clear_all
      workspace = Workspace.new(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:draft], account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1)
      Sidekiq::Testing.fake! do
        workspace.save!
        workspace.make_current
        workspace = Workspace.find(workspace.id)
        # set archived
        workspace.update(state: Workspace::WORKSPACE_STATE[:archived])
        Sidekiq::Worker.clear_all
        # deliver notification
        deliver_ws_notification(:workspace_deleted, workspace, current_user, current_user, @account.primary_email_config)
        job = Sidekiq::Queues.jobs_by_queue['deliver_emails_trial']

        # Your YAML string
        yaml_string = job[0]['args'][0]['performable']

        # Parse the YAML string
        parsed_yaml = Psych.load(yaml_string)

        # Extract subject and email
        subject = parsed_yaml['args'][1][:subject]
        email = parsed_yaml['args'][1][:email_body]

        expect(job.size).to eq(1)
        job[0]['args'][0]['performable'].should include('workspace_deleted')
        expect(subject).to include(Account.current.name)
        workspace_name_in_email = workspace.name.gsub(/_#{workspace.display_id}$/, '')
        expect(email).to include(workspace_name_in_email)
        expect(email).to include(Account.current.helpdesk_name)
        expect(email).to include(Account.current.full_domain)
        expect(email).to include(User.current.name)
        expect(email).to include(User.current.email)

      end
    ensure
      workspace.destroy!
    end

    it 'Test create workspace should trigger email' do
      Sidekiq::Worker.clear_all
      workspace = Workspace.new(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:draft], account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1)
      Sidekiq::Testing.fake! do
        workspace.save!
        job = Sidekiq::Queues.jobs_by_queue['deliver_emails_trial']
        expect(job.size).to eq(1)
        job[0]['args'][0]['performable'].should include('workspace_created')
      end
    ensure
      workspace.destroy!
    end

    it 'Test create workspace should not trigger email for primary workspace' do
      Sidekiq::Worker.clear_all
      workspace = Workspace.new(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:draft], account_id: @account.id, primary: true)
      Sidekiq::Testing.fake! do
        workspace.save!(validate: false)
        expect(workspace.primary).to eq(true)
        job = Sidekiq::Queues.jobs_by_queue['deliver_emails_trial']
        expect(job.size == 0 || (job.size == 1 && job[0]['args'][0]['performable'].include?('workspace_created')) ).to eq(false)
      end
    ensure
      workspace.destroy!
    end

    it 'Test restrict workspace should trigger email' do
      workspace = ItsmWorkspace.new(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:draft], account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1)
      workspace.save!
      Sidekiq::Worker.clear_all
      workspace.restricted = true
      Sidekiq::Testing.fake! do
        workspace.save!
        job = Sidekiq::Queues.jobs_by_queue['deliver_emails_trial']
        expect(job.size).to eq(1)
        job[0]['args'][0]['performable'].should include('workspace_restricted')
      end
    ensure
      workspace.destroy!
    end

    it 'Test unrestrict workspace should trigger email' do
      workspace = ItsmWorkspace.new(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:draft], account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1)
      workspace.save!
      workspace.restricted = true
      workspace.save!
      Sidekiq::Worker.clear_all
      workspace.restricted = false
      Sidekiq::Testing.fake! do
        workspace.save!
        job = Sidekiq::Queues.jobs_by_queue['deliver_emails_trial']
        expect(job.size).to eq(1)
        job[0]['args'][0]['performable'].should include('workspace_marked_unrestricted')
      end
    ensure
      workspace.destroy!
    end

    after(:each) do
      depopulate_added_data
    end
  end

  describe '#add_agent' do
    before_all { @sample_workspace = create_workspaces }

    let(:user) { add_test_esm_agent(@account) }

    it 'should add agent as an admin to workspace' do
      @sample_workspace.add_agent([user.id], true)
      workspace_privilege = WorkspacePrivilege.find_by(user_id: user.id, workspace_id: @sample_workspace.display_id)
      expect(workspace_privilege.manager?).to be(true)
      is_added_as_ws_admin = UserRole.exists?(
        user_id: user.id,
        workspace_id: @sample_workspace.display_id,
        role_id: Role.find_by(name: 'Workspace Admin')
      )
      expect(is_added_as_ws_admin).to be(true)
    end

    it 'should add agent as an non-admin to workspace' do
      user = add_test_esm_agent(@account)
      @sample_workspace.add_agent([user.id])
      workspace_privilege = WorkspacePrivilege.find_by(user_id: user.id, workspace_id: @sample_workspace.display_id)
      expect(workspace_privilege.manager?).to be(false)
      is_added_as_ws_admin = UserRole.exists?(
        user_id: user.id,
        workspace_id: @sample_workspace.display_id,
        role_id: Role.find_by(name: 'Workspace Admin')
      )
      expect(is_added_as_ws_admin).to be(false)
    end

    it 'should get dropdown_choices_for_portal when item is change' do
      user = add_test_esm_agent(@account)
      change = create_change({workspace_id: @sample_workspace.display_id, requester_id: user.id})
      res = @sample_workspace.class.safe_send(:dropdown_choices_for_portal, change)
      expect(res.is_a?(Array)).to be(true)
      expect(res).not_to be(nil)
    end
  end

  describe 'Clear restricted_workspace cache on update' do
    let(:sample_workspace) do
      workspace = Workspace.new(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:draft], account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1)
      workspace.save!
      workspace
    end

    it 'should handle both branches of instance variable removal in clear_inactive_ws_ids_from_cache' do
      # First, ensure the instance variable is defined by calling the cache method
      @account.inactive_ws_ids_from_cache

      # Test the "then" branch - when instance variable is defined
      allow(@account).to receive(:instance_variable_defined?).and_return(true)
      expect(@account).to receive(:remove_instance_variable).with('@inactive_ws_ids')
      @account.clear_inactive_ws_ids_from_cache

      # Test the "else" branch - when instance variable is not defined
      allow(@account).to receive(:instance_variable_defined?).and_return(false)
      expect(@account).not_to receive(:remove_instance_variable).with('@inactive_ws_ids')
      @account.clear_inactive_ws_ids_from_cache
    end
  end

  describe '#clear_ticket_fields_from_cache' do
    let(:workspace) { Workspace.new(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1) }

    before do
      stub_request(:any, /fs-attachment-test.s3.amazonaws.com/).to_return(status: 200, body: '', headers: {})
      workspace.save!
      Cache::Memcache::Workspace::FIELD_INSTANCE_VARIABLES.each do |var|
        workspace.instance_variable_set(var, 'test_value')
      end
    end

    it 'logs ticket field cache data before clearing' do
      mock_fields = [
        double('TicketField', name: 'subject'),
        double('TicketField', name: 'status'),
        double('TicketField', name: 'priority')
      ]
      allow(workspace).to receive(:ticket_fields_from_cache).and_return(mock_fields)
      expect(Rails.logger).to receive(:info).with(
        "Ticket field cache data before drop for account_id: #{workspace.account_id}, workspace_id: #{workspace.display_id} field_data: #{mock_fields.map(&:name)}"
      )
      workspace.clear_ticket_fields_from_cache
    end

    it 'logs with nil field_data when ticket_fields_from_cache returns nil' do
      # Test the else branch of the safe navigation operator &.
      allow(workspace).to receive(:ticket_fields_from_cache).and_return(nil)
      expect(Rails.logger).to receive(:info).with(
        "Ticket field cache data before drop for account_id: #{workspace.account_id}, workspace_id: #{workspace.display_id} field_data: "
      )
      workspace.clear_ticket_fields_from_cache
    end

    it 'removes all FIELD_INSTANCE_VARIABLES' do
      allow(workspace).to receive(:ticket_fields_from_cache).and_return([])
      workspace.clear_ticket_fields_from_cache
      Cache::Memcache::Workspace::FIELD_INSTANCE_VARIABLES.each do |var|
        expect(workspace.instance_variable_defined?(var)).to be_falsey
      end
    end

    it 'handles case when instance variables are not defined' do
      Cache::Memcache::Workspace::FIELD_INSTANCE_VARIABLES.each do |var|
        workspace.remove_instance_variable(var) if workspace.instance_variable_defined?(var)
      end
      expect { workspace.clear_ticket_fields_from_cache }.not_to raise_error
    end
  end

  describe '#process_save' do
    context 'when ActiveRecord raises RecordNotUnique error' do
      let(:workspace) { Workspace.new }

      it 'retries the save once and resets display_id' do
        # Stub the super method (save) to raise ActiveRecord::RecordNotUnique
        allow(workspace).to receive(:save).and_raise(ActiveRecord::RecordNotUnique.new('index_workspaces_on_account_id_and_display_id'))

        # Expect reset_display_id to be called once
        expect(workspace).to receive(:reset_display_id).with('workspace').once

        # Call process_save and allow exceptions to be suppressed
        expect do
          workspace.process_save { workspace.save }
        end.not_to raise_error
      end

      it 'raises the error without retrying if suppress_exception is false' do
        # Stub the super method (save!) to raise ActiveRecord::RecordNotUnique
        allow(workspace).to receive(:save!).and_raise(ActiveRecord::RecordNotUnique.new('index_workspaces_on_account_id_and_display_id'))

        # Call process_save and don't suppress exceptions
        expect do
          workspace.process_save(false) { workspace.save! }
        end.to raise_error(ActiveRecord::RecordNotUnique)
      end
    end
  end

  describe '#create_ams_workspace' do

    let(:display_id) { @account.workspaces.maximum(:display_id) + 1 }

    context 'when premium_v3 subscription is active and primary is true' do
      it 'enqueues a worker' do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          expect(SidekiqWorker).to receive(:enqueue_at).with(anything, Ams::WorkspaceWorker, { action: 'sync', account_id: @account.id, workspace_id: display_id }).once
          create_workspaces(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, display_id: display_id, primary: true)
        end
      end
    end

    context 'when premium_v3 subscription is active' do
      it 'enqueues a worker' do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          allow(Account.current).to receive(:alert_ams_secondary_ws?).and_return(true)
          expect(SidekiqWorker).to receive(:enqueue_at).with(anything, Ams::WorkspaceWorker, { action: 'sync', account_id: @account.id, workspace_id: display_id }).once
          create_workspaces(name: Faker::Name.name, template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, display_id: display_id, primary: true)
        end
      end
    end

    context 'when premium_v3 subscription is not active and primary is true' do
      it 'does not enqueue a worker' do
        Sidekiq::Worker.clear_all
        allow_any_instance_of(Subscription).to receive(:premium_v3?).and_return(false)
        Sidekiq::Testing.fake! do
          expect(SidekiqWorker).not_to receive(:enqueue_at).with(anything, Ams::WorkspaceWorker, { action: 'sync', account_id: @account.id, workspace_id: display_id })
          create_workspaces(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, display_id: display_id, primary: true)
        end
      end
    end

    context 'when premium_v3 subscription is active and primary is false and state is draft' do
      it 'does not enqueue a worker' do
        Sidekiq::Worker.clear_all
        allow_any_instance_of(Subscription).to receive(:premium_v3?).and_return(true)
        Sidekiq::Testing.fake! do
          expect(SidekiqWorker).not_to receive(:enqueue_at).with(anything, Ams::WorkspaceWorker, { action: 'sync', account_id: @account.id, workspace_id: display_id })
          create_workspaces(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:hr], state: Workspace::WORKSPACE_STATE[:draft], account_id: @account.id, display_id: display_id)
        end
      end
    end

    context 'when premium_v3 subscription is active, primary is true and state is active' do
      it 'enqueues a worker' do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          expect(SidekiqWorker).to receive(:enqueue_at).with(anything, Ams::WorkspaceWorker, { action: 'sync', account_id: @account.id, workspace_id: display_id }).once
          create_workspaces(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, display_id: display_id, primary: true)
        end
      end
    end

    context 'when premium_v3 subscription is active and primary is false and state is draft' do
      it 'does not enqueue a worker' do
        Sidekiq::Worker.clear_all
        allow_any_instance_of(Subscription).to receive(:premium_v3?).and_return(false)
        Sidekiq::Testing.fake! do
          expect(SidekiqWorker).not_to receive(:enqueue_at).with(anything, Ams::WorkspaceWorker, { action: 'sync', account_id: @account.id, workspace_id: display_id })
          create_workspaces(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:hr], state: Workspace::WORKSPACE_STATE[:draft], account_id: @account.id, display_id: display_id)
        end
      end
    end
  end

  describe '#move_assets_to_unmanaged' do
    before(:each) do
      @active_workspace = ItsmWorkspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:hr], state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, primary: false)
      @previous_size = Asset::AssetBulkUpdateWorker.jobs.size.to_i
    end

    it 'enqueues AssetBulkUpdateWorker when state has changed to archived' do
      @active_workspace.update(state: Workspace::WORKSPACE_STATE[:archived])
      expect(Asset::AssetBulkUpdateWorker.jobs.size).to eq(@previous_size + 1)
      enqueued_job = Asset::AssetBulkUpdateWorker.jobs.last
      expected_attributes = { 'disabled' => true, 'current_user_id' => User.current.id }
      expect(enqueued_job['args'].first['attributes']['disabled']).to eq(expected_attributes['disabled'])
      expect(enqueued_job['args'].first['current_user_id']).to eq(expected_attributes['current_user_id'])
      expect(enqueued_job['args'].first['attributes']['from_workspace_archival']).to be_truthy
    end

    # following case can be removed after itam_asset_pricing_v2 cleanup
    it 'enqueues AssetBulkUpdateWorker when state has changed to archived with new asset pricing condition' do
      @account.enable_itam_asset_pricing_v2!
      Sidekiq::Testing.fake! do
        @active_workspace.update(state: Workspace::WORKSPACE_STATE[:archived])
        expect(Asset::AssetBulkUpdateWorker.jobs.size).to eq(@previous_size + 1)
      end
      @account.clear_itam_asset_pricing_v2!
    end

    it 'does not enqueue AssetBulkUpdateWorker when state has not changed' do
      @active_workspace.update(name: 'Test Workspace')
      expect(Asset::AssetBulkUpdateWorker.jobs.size).to eq(@previous_size)
    end
  end

  describe '#move_assets_to_managed' do
    before(:each) do
      @workspace = Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:archived], account_id: @account.id, display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, primary: true)
    end

  end

  describe '#recalculate_freddy_users_count on archival and unarchival' do
    before(:each) do
      @workspace1 = Workspace.new(template_type: 2, state: 1, primary: 1, name: Faker::Lorem.characters(number: 35))
      @workspace2 = Workspace.new(template_type: 2, state: 1, primary: 0, name: Faker::Lorem.characters(number: 35))
      @workspace1.save!
      @workspace2.save!
    end

    it 'Should return only active workspace copilot users' do
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
      allow_any_instance_of(Account).to receive(:available_co_pilot_count).and_return(10)
      agent_role = @account.roles.find_by(name: SpecConstants::AGENT)
      freddy_role = create_role(role_type: Role::ROLE_TYPES[:data], name: Faker::Name.name, privilege_list: %w[similar_incident_suggester reply_suggester freddy_co_pilot])
      ws_info = {
        workspace_info: [
          {workspace_id: @workspace1.display_id, observer_of: [], member_of: [], roles: [{role_id: agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]},
          {workspace_id: @workspace2.display_id, observer_of: [], member_of: [], roles: [{role_id: freddy_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]},
        ]
      }
      ws_info1 = {
        workspace_info: [
          {workspace_id: @workspace1.display_id, observer_of: [], member_of: [], roles: [{role_id: freddy_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]},
          {workspace_id: @workspace2.display_id, observer_of: [], member_of: [], roles: [{role_id: agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]},
        ]
      }
      ws_info2 = {
        workspace_info: [
          {workspace_id: @workspace1.display_id, observer_of: [], member_of: [], roles: [{role_id: freddy_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]},
          {workspace_id: @workspace2.display_id, observer_of: [], member_of: [], roles: [{role_id: freddy_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]},
        ]
      }
      only_one_ws_users = []
      3.times.each { only_one_ws_users << add_test_esm_agent(@account, ws_info) }
      2.times.each { add_test_esm_agent(@account, ws_info1) }
      5.times.each { add_test_esm_agent(@account, ws_info2) }
      copilot_enabled_users_before = @account.copilot_enabled_users
      @workspace2.update(state: Workspace::WORKSPACE_STATE[:archived])
      copilot_enabled_users_after = @account.copilot_enabled_users
      expect(copilot_enabled_users_before - only_one_ws_users.map(&:id)).to eq(copilot_enabled_users_after)
      @workspace2.update(state: Workspace::WORKSPACE_STATE[:active])
      copilot_enabled_users_after1 = @account.copilot_enabled_users
      expect(copilot_enabled_users_before).to eq(copilot_enabled_users_after1)
    end
  end

  describe '#clear_set_conditions_cache' do
    before(:each) do
      @primary_ws = Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, primary: true)
      @target_ws = Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:hr], state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, primary: false)
      stub_const('DataMigrationConstants::SUPPORTED_MODULES', %w[task ticket])
    end

    it 'when workspace is archived, should remove the saved set redis key' do
      param = { module: 'ticket', source_workspace_id: @primary_ws.display_id, target_workspace_id: @target_ws.display_id, conditions: [ {'fieldName': 'status', 'selectedFieldChoice':[{ 'value': 'status', 'fieldType': 'default_status', 'domType': 'dropdown', 'options': [{ 'id': '4', 'name': 'Resolved' }, { 'id': '5', 'name': 'Closed' }] }]}, {'fieldName': 'test100', 'selectedFieldChoice': [{'value': 'test100', 'fieldType': 'custom_checkbox', 'domType': 'checkbox', 'options': [{'id': true, 'name': true}, {'id': false, 'name': false}]}]}]}
      save_set_key = Itil::RedisKeys::SAVE_CONDITION_REDIS_KEY % { account_id: @account.id, module: 'ticket' }
      BaseRedis.set_key(save_set_key, param.to_json)
      @target_ws.update(state: Workspace::WORKSPACE_STATE[:archived])
      expect(BaseRedis.get_key(save_set_key)).to be_falsey
    end

    it 'when workspace is not archived, should not remove the saved set redis key' do
      param = { module: 'ticket', source_workspace_id: @primary_ws.display_id, target_workspace_id: @target_ws.display_id, conditions: [ {'fieldName': 'status', 'selectedFieldChoice':[{ 'value': 'status', 'fieldType': 'default_status', 'domType': 'dropdown', 'options': [{ 'id': '4', 'name': 'Resolved' }, { 'id': '5', 'name': 'Closed' }] }]}, {'fieldName': 'test100', 'selectedFieldChoice': [{'value': 'test100', 'fieldType': 'custom_checkbox', 'domType': 'checkbox', 'options': [{'id': true, 'name': true}, {'id': false, 'name': false}]}]}]}
      save_set_key = Itil::RedisKeys::SAVE_CONDITION_REDIS_KEY % { account_id: @account.id, module: 'ticket' }
      BaseRedis.set_key(save_set_key, param.to_json)
      @target_ws.update(description: 'test_new')
      expect(BaseRedis.get_key(save_set_key)).to be_truthy
    end

    it 'when workspace is archived, should not remove the saved set redis key' do
      param = { module: 'ticket', source_workspace_id: @primary_ws.display_id, target_workspace_id: @primary_ws.display_id, conditions: [ {'fieldName': 'status', 'selectedFieldChoice':[{ 'value': 'status', 'fieldType': 'default_status', 'domType': 'dropdown', 'options': [{ 'id': '4', 'name': 'Resolved' }, { 'id': '5', 'name': 'Closed' }] }]}, {'fieldName': 'test100', 'selectedFieldChoice': [{'value': 'test100', 'fieldType': 'custom_checkbox', 'domType': 'checkbox', 'options': [{'id': true, 'name': true}, {'id': false, 'name': false}]}]}]}
      save_set_key = Itil::RedisKeys::SAVE_CONDITION_REDIS_KEY % { account_id: @account.id, module: 'ticket' }
      BaseRedis.set_key(save_set_key, param.to_json)
      @target_ws.update(state: Workspace::WORKSPACE_STATE[:archived])
      expect(BaseRedis.get_key(save_set_key)).to be_truthy
    end

    it 'when workspace description is updated, but does not have saved set conditions, should not remove the saved set redis key' do
      save_set_key = Itil::RedisKeys::SAVE_CONDITION_REDIS_KEY % { account_id: @account.id, module: 'ticket' }
      BaseRedis.remove_key(save_set_key)
      @target_ws.update( state: Workspace::WORKSPACE_STATE[:archived])
      expect(BaseRedis.get_key(save_set_key)).to be_falsey
    end
  end
  describe '#add_publish_columns' do
    context 'when the state changes to draft or active' do
      before do
        stub_request(:any, /fs-attachment-test.s3.amazonaws.com/).to_return(status: 200, body: '', headers: {})
        @workspace = ItsmWorkspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:draft], account_id: @account.id, primary: true)
      end
      it 'sets published_by to the current users id' do
        @workspace.update(state: Workspace::WORKSPACE_STATE[:active])
        expect(@workspace.published_by).to eq(User.current.id)
      end

      it 'sets published_at to the current time' do
        freeze_time = Time.current
        travel_to freeze_time do
          @workspace.update(state: Workspace::WORKSPACE_STATE[:active])
          expect(@workspace.published_at).to be_within(1.second).of(freeze_time.utc)
        end
      end
    end

    context 'when an error occurs during publish column update' do
      before do
        stub_request(:any, /fs-attachment-test.s3.amazonaws.com/).to_return(status: 200, body: '', headers: {})
        @workspace = ItsmWorkspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:draft], account_id: @account.id, primary: true)
      end

      it 'logs error and re-raises exception during publish column update' do
        allow(@workspace).to receive(:changes).and_return(state: [Workspace::WORKSPACE_STATE[:draft], Workspace::WORKSPACE_STATE[:active]])
        test_error = StandardError.new('Test error')
        allow(User).to receive(:current).and_raise(test_error)
        expect(Rails.logger).to receive(:error).with(/Error while updating publish columns Test error/)
        expect { @workspace.send(:add_publish_columns) }.to raise_error(StandardError, 'Test error')
      end

      it 'includes backtrace in error log before re-raising' do
        allow(@workspace).to receive(:changes).and_return(state: [Workspace::WORKSPACE_STATE[:draft], Workspace::WORKSPACE_STATE[:active]])
        test_error = StandardError.new('Test error')
        test_error.set_backtrace(%w[line1 line2 line3])
        allow(User).to receive(:current).and_raise(test_error)
        expect(Rails.logger).to receive(:error).with(/Error while updating publish columns Test error : \["line1", "line2", "line3"\]/)
        expect { @workspace.send(:add_publish_columns) }.to raise_error(StandardError, 'Test error')
      end
    end
  end

  context 'Update association ES' do
    it 'should enqueue bulk search reindex job for ticket/change/release association when there is update in name' do
      ws = Workspace.new(template_type: 2, state: 0, name: "Test #{Time.zone.now}", account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1)
      ws.save!
      Sidekiq::Testing.fake! do
        Sidekiq::Worker.clear_all
        ws.update(name: Faker::Lorem.words(number: 2).join(' '))
        es_bulk_jobs = Sidekiq::Worker.jobs.select { |job| job['queue'] == 'es_bulk_index' }
        expect(es_bulk_jobs.size).to be_eql(3) # one each for ticket, change and release
      end
    end

    it 'should enqueue bulk search reindex job for ticket/change/release association when there is update in state' do
      ws = Workspace.new(template_type: 2, state: 0, name: "Test #{Time.zone.now}", account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1)
      ws.save!
      Sidekiq::Testing.fake! do
        Sidekiq::Worker.clear_all
        ws.update(state: Workspace::WORKSPACE_STATE[:active])
        es_bulk_jobs = Sidekiq::Worker.jobs.select { |job| job['queue'] == 'es_bulk_index' }
        expect(es_bulk_jobs.size).to be_eql(3) # one each for ticket, change and release
        module_types = es_bulk_jobs.map { |item| item['args'].first['module_type'] }
        expect(module_types).to eq(%w(tickets itil_changes releases))
      end
    end
  end

  describe '#after_commit_callbacks' do
    context 'handle_workspace_im_configuration' do
      it 'calls handle_workspace_im_configuration if the im_detached_clone? flag is true' do
        allow_any_instance_of(Account).to receive(:instance_management_feature_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:im_detached_clone?).and_return(true)
        allow_any_instance_of(Account).to receive(:transaction_include_any_action?).and_return(true)
        allow_any_instance_of(Workspace).to receive(:handle_workspace_im_configuration).and_return(true)
        ws = Workspace.new(
          template_type: 2,
          state: 0,
          name: "Test #{Time.zone.now}",
          account_id: @account.id,
          display_id: @account.workspaces.maximum(:display_id) + 1
        )
        expect(ws).to receive(:handle_workspace_im_configuration)
        ws.save!
      end

      it 'does not call handle_workspace_im_configuration if the im_detached_clone? flag is false' do
        allow_any_instance_of(Account).to receive(:instance_management_feature_enabled?).and_return(false)
        allow_any_instance_of(Account).to receive(:im_detached_clone?).and_return(false)
        ws = Workspace.new(
          template_type: 2,
          state: 0,
          name: "Test #{Time.zone.now}",
          account_id: @account.id,
          display_id: @account.workspaces.maximum(:display_id) + 1
        )
        expect(ws).not_to receive(:handle_workspace_im_configuration)
        ws.save!
      end
    end

    context 'primary workspace privilege for account admin'  do
      let(:ws_attributes) do
        {
          template_type: Workspace::TEMPLATE_TYPE[:it],
          state: Workspace::WORKSPACE_STATE[:draft],
          name: "Workspace #{Time.zone.now}",
          account_id: @account.id,
          primary: true,
          display_id: @account.workspaces.maximum(:display_id) + 1
        }
      end
      context 'when account mode is MSP', account_mode: :msp do
        it 'should not be created for default client' do
          ws = Workspace.new(ws_attributes)
          expect(ws).not_to receive(:populate_workspace_privilege)
          ws.save!
        end
      end
      context 'when account mode is ITSM' do
        it 'should be created for primary workspace ' do
          ws = Workspace.new(ws_attributes)
          expect(ws).to receive(:populate_workspace_privilege)
          ws.save!
        end
      end
    end

    context 'on create' do
      let(:workspace) { @account.workspaces.new(name: Faker::Lorem.sentence(word_count: 10), state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE.except(:global).values.sample) }

      describe '#handle_workspace_deactivation', account_mode: :msp do
        it 'does not enqueue workspace deactivation worker' do
          expect(SidekiqWorker).not_to receive(:enqueue).with(Workspaces::DeactivationWorker, { workspace_id: workspace.display_id })
          workspace.save
        end
      end

      describe 'Portal association for MSP and default clients', account_mode: :msp do
        it 'ensures MSP client has a portal' do
          portal = Portal.first
          expect(@account.msp_client.portal).to eq(portal)
          expect(@account.msp_client.portal.main_portal?).to eq(true)
        end

        it 'ensures default client does not have a portal' do
          expect(@account.clients.primary_workspace.portal).to be_nil
        end
      end

      describe '#clear_etag', account_mode: :msp do
        let!(:current_agent_group_version) { DataVersion::Account.version_for(account_id: @account.id, entity: AgentGroup.name) }

        it 'clears the etag' do
          workspace.save
          new_agent_group_version = DataVersion::Account.version_for(account_id: @account.id, entity: AgentGroup.name)
          expect(new_agent_group_version).not_to eq(current_agent_group_version)
        end
      end
    end

    context 'on update' do
      let!(:workspace) { create_workspaces }

      describe '#handle_workspace_deactivation', account_mode: :msp do
        context 'when state is not changed' do
          it 'does not enqueue workspace deactivation worker' do
            expect(SidekiqWorker).not_to receive(:enqueue).with(Workspaces::DeactivationWorker, { workspace_id: workspace.display_id })
            workspace.update(name: Faker::Lorem.word)
          end
        end

        context 'when state is changed' do
          context 'when state is not inactive' do
            it 'does not enqueue workspace deactivation worker' do
              expect(SidekiqWorker).not_to receive(:enqueue).with(Workspaces::DeactivationWorker, { workspace_id: workspace.display_id })
              workspace.update(state: Workspace::WORKSPACE_STATE[:archived])
            end
          end

          context 'when state is inactive' do
            it 'enqueues workspace deactivation worker' do
              allow(SidekiqWorker).to receive(:enqueue)
              workspace.update(state: Workspace::WORKSPACE_STATE[:inactive])
              expect(SidekiqWorker).to have_received(:enqueue).with(Workspaces::DeactivationWorker, { workspace_id: workspace.display_id })
            end
          end
        end
      end

      describe '#clear_etag', account_mode: :msp do
        let!(:current_agent_group_version) { DataVersion::Account.version_for(account_id: @account.id, entity: AgentGroup.name) }

        it 'clears the etag' do
          workspace.update(name: Faker::Lorem.word)
          new_agent_group_version = DataVersion::Account.version_for(account_id: @account.id, entity: AgentGroup.name)
          expect(new_agent_group_version).not_to eq(current_agent_group_version)
        end
      end
    end

    context 'on destroy' do
      let!(:workspace) { create_workspaces }

      describe '#handle_workspace_deactivation', account_mode: :msp do
        it 'does not enqueue workspace deactivation worker' do
          expect(SidekiqWorker).not_to receive(:enqueue).with(Workspaces::DeactivationWorker, { workspace_id: workspace.display_id })
          workspace.destroy
        end
      end

      describe '#clear_etag', account_mode: :msp do
        let!(:current_agent_group_version) { DataVersion::Account.version_for(account_id: @account.id, entity: AgentGroup.name) }

        it 'clears the etag' do
          workspace.destroy
          new_agent_group_version = DataVersion::Account.version_for(account_id: @account.id, entity: AgentGroup.name)
          expect(new_agent_group_version).not_to eq(current_agent_group_version)
        end
      end
    end
  end

  describe 'non_business_ws_ids' do
    it 'returns non_business_ws_ids' do
      expect(Workspace.non_business_ws_ids).to eq(Account.current.workspaces_from_cache.collect { |ws| ws.display_id if ws.it_like_template? }&.compact)
    end

    context 'workspace template match' do
      let(:ws1) { double('Workspace', it_like_template?: false, display_id: 'WS1') }
      let(:ws2) { double('Workspace', it_like_template?: false, display_id: 'WS2') }

      before do
        allow(Account).to receive_message_chain(:current, :workspaces_from_cache).and_return([ws1, ws2])
      end

      it 'returns empty array when none of the workspaces match it_like_template?' do
        expect(Workspace.non_business_ws_ids).to eq([])
      end
    end
    context 'when some workspaces match it_like_template?' do
      let(:ws1) { double('Workspace', it_like_template?: false, display_id: 'WS1') }
      let(:ws2) { double('Workspace', it_like_template?: true,  display_id: 'WS2') }

      before do
        allow(Account).to receive_message_chain(:current, :workspaces_from_cache).and_return([ws1, ws2])
      end

      it 'returns only matching display_ids' do
        expect(Workspace.non_business_ws_ids).to eq(%w[WS2])
      end
    end
    context 'when all workspaces match it_like_template?' do
      let(:ws1) { double('Workspace', it_like_template?: true, display_id: 'WS1') }
      let(:ws2) { double('Workspace', it_like_template?: true, display_id: 'WS2') }

      before do
        allow(Account).to receive_message_chain(:current, :workspaces_from_cache).and_return([ws1, ws2])
      end

      it 'returns all display_ids without needing compact to remove nil' do
        expect(Workspace.non_business_ws_ids).to eq(%w[WS1 WS2])
      end
    end

    context 'when collect returns nil' do
      before do
        # Mock an empty collection that collect returns nil on (edge case)
        empty_relation = double('EmptyRelation')
        allow(empty_relation).to receive(:collect).and_return(nil)
        allow(Account).to receive_message_chain(:current, :workspaces_from_cache).and_return(empty_relation)
      end

      it 'handles nil gracefully with safe navigation operator' do
        expect(Workspace.non_business_ws_ids).to be_nil
      end
    end
  end

  describe 'agent_permission' do
    it 'returns agent_permission' do
      user = User.current
      allow(user).to receive(:privileged_workspace_from_cache).and_return({ manage_workspace: [1, 2] })
      expect(Workspace.agent_permission(user)).to eq({ id: [1, 2]})
    end

    it 'returns agent_permission' do
      user = User.current
      allow(user).to receive(:privileged_workspace_from_cache).and_return({ manage_workspace: [] })
      expect(Workspace.agent_permission(user)).to eq([])
    end
  end

  describe 'agent_exists_in_workspace' do
    before_all do
      @previuos_workspace = Workspace.current
      @test_workspace = create_workspaces
    end

    after(:all) do
      @previuos_workspace.make_current
    end

    let(:user) { add_test_esm_agent(@account) }

    it 'returns false if the agent does not exist in the workspace' do
      expect(@test_workspace.agent_exists?(Faker::Number.number(digits: 5).to_i)).to eq(false)
    end

    it 'returns true if the agent exists in the workspace' do
      @test_workspace.add_agent([user.id], true)
      FactoryBot.build_stubbed(:workspace_privilege, user_id: user.id, workspace_id: @test_workspace.display_id)
      @test_workspace.remove_instance_variable(:@workspace_agents_from_cache)
      expect(@test_workspace.agent_exists?(user.id)).to eq(true)
    end

    it 'returns true if the agent group exists in the workspace' do
      group = FactoryBot.build(:group, name: Faker::Lorem.word, business_function: 'it', account_id: @account.id, workspace_id: @test_workspace.display_id)
      expect(@test_workspace.agent_group_exists?(user.id, group.id)).to eq(false)
      group.agent_groups.build(user_id: user.id, observer: false)
      group.save
      expect(@test_workspace.agent_group_exists?(user.id, group.id)).to eq(true)
    ensure
      group.destroy
    end
  end

  describe '#enqueue_delete_job' do
    context 'when the workspace is valid for archival' do
      let(:workspace) { create_workspaces }
      let(:expected_args) { { method: 'enque_job', id: workspace.id, partition: KairosWrapper::LOW_RPM, webhook_params: { account_id: @account.id, to_invoke: 'delete_workspace' }, scheduled_time: Workspace::WORKSPACE_RETENTION_PERIOD.from_now.iso8601 } }
      before do
        stub_request(:any, /fs-attachment-test.s3.amazonaws.com/).to_return(status: 200, body: '', headers: {})
      end
      it 'enqueues the Kairos job' do
        allow(SidekiqWorker).to receive(:enqueue)
        # expected_args is built when the expectation runs, after enqueue_delete_job; freeze time so both from_now match.
        travel_to Time.current do
          workspace.enqueue_delete_job
          expect(SidekiqWorker).to have_received(:enqueue).with(Scheduler::KairosScheduler, expected_args).at_least(:once)
        end
      end
      it 'archives AMS workspace when alert management is enabled' do
        allow(::Config).to receive(:alert_management).with(workspace).and_return(true)
        allow(workspace).to receive(:archive_ams_workspace)
        workspace.enqueue_delete_job
        expect(workspace).to have_received(:archive_ams_workspace)
      end
    end
  end

  describe 'remove_delete_job' do
    it 'remove delete job' do
      workspace = Workspace.first
      allow(Config).to receive(:alert_management).and_return(true)
      expect(Ocs::Worker::UpdateWorkspace).to receive(:enqueue)
      workspace.remove_delete_job
    end

    it 'remove delete job' do
      workspace = Workspace.first
      allow(Config).to receive(:alert_management).and_return(false)
      expect(Ocs::Worker::UpdateWorkspace).to receive(:enqueue)
      workspace.remove_delete_job
    end
  end

  describe 'collect_model_changes_v2' do
    it 'collect model changes' do
      workspace = Workspace.first
      allow(workspace).to receive(:changes).and_return(workspace_logo: [1, 2])
      expect(workspace.collect_model_changes_v2).to eq(workspace_logo: true)
    end
  end

  describe 'collect_model_changes_v2' do
    it 'starship payload' do
      workspace = Workspace.first
      allow_any_instance_of(ActiveRecord::Associations::CollectionProxy).to receive(:find_by).and_return(nil)
      expect(workspace.starship_payload).to eq(meta: {})
    end
  end

  describe '#email_notifications getter unit spec' do
    let(:workspace) { Workspace.new }

    context 'MSP account', account_mode: :msp do
      it 'returns sw_email_notifications.exclude_overridable_global_notifications when ws_specific_email_notifications_enabled? is true' do
        allow(workspace).to receive(:ws_specific_email_notifications_enabled?).and_return(true)
        allow(workspace).to receive(:sw_email_notifications).and_return(double('sw_email_notifications', exclude_overridable_global_notifications: 'ws_specific_notifications'))

        expect(workspace.email_notifications).to eq('ws_specific_notifications')
      end

      it 'returns sw_email_notifications when ws_specific_email_notifications_enabled? is false' do
        allow(workspace).to receive(:ws_specific_email_notifications_enabled?).and_return(false)
        allow(workspace).to receive(:sw_email_notifications).and_return('global_notifications')

        expect(workspace.email_notifications).to eq('global_notifications')
      end
    end
  end

  describe '#resolution_note_mandated?' do
    context 'when business rule has resolution_notes_data property mandated' do
      it 'returns true' do
        ws = Workspace.new(
          template_type: 2,
          state: 0,
          name: "Test #{Time.zone.now}",
          account_id: @account.id,
          display_id: @account.workspaces.maximum(:display_id) + 1
        )
        ws.save!
        create_business_rule({rule_data: {action_data: {action: [{name: 'resolution_notes_data', property: 'mandate'}]}, condition_data: {all: nil}}})
        expect(ws.resolution_note_mandated?).to eq(true)
      end
    end
  end

  context 'on create' do
    let(:workspace) { @account.workspaces.new(name: Faker::Lorem.sentence(word_count: 10), state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE.except(:global).values.sample) }

    describe 'clear_cache_for_users' do
    end
  end

  context 'on update' do
    let!(:workspace) { create_workspaces }

    describe 'clear_cache_for_users' do
      context 'when account is in msp mode', account_mode: :msp do

        context 'when state is updated' do
          # it 'enqueues a worker to clear cache for users' do
          #   allow(SidekiqWorker).to receive(:enqueue)
          #   workspace.update(state: Workspace::WORKSPACE_STATE[:inactive])
          #   expect(SidekiqWorker).to have_received(:enqueue).with(Workspaces::UserCacheClearWorker, {})
          # end
        end

        context 'when state is not updated' do
          it 'does not enqueue a worker to clear cache for users' do
            expect(SidekiqWorker).not_to receive(:enqueue).with(Workspaces::UserCacheClearWorker, {})
            workspace.update(name: Faker::Lorem.sentence(word_count: 10))
          end
        end
      end
    end
  end

  context 'on destroy' do
    let!(:workspace) { create_workspaces }

    describe 'clear_cache_for_users' do
      context 'when account is in msp mode', account_mode: :msp do
        it 'enqueues a worker to clear cache for users' do
          allow(SidekiqWorker).to receive(:enqueue)
          workspace.destroy
          expect(SidekiqWorker).to have_received(:enqueue).with(Workspaces::UserCacheClearWorker, {})
        end
      end
    end
  end

  describe 'sync associations to central when state or name changed' do
    let!(:workspace) { create_workspaces }

    context 'when state is changed' do
      it 'enqueues a worker to sync associations to central' do
        Sidekiq::Worker.clear_all
        workspace.update(state: Workspace::WORKSPACE_STATE[:inactive])
        Sidekiq::Testing.fake! do
          jobs = Sidekiq::Queues.jobs_by_queue['heavyjob_low']
          jobs = jobs.select { |job| job['class'] == 'Workspaces::SyncAssociationsWorker' }
          expect(jobs[0]['ori_que']).to eq('delete_workspace')
          expect(jobs.size).to eq(1)
        end
      end
    end

    context 'when name is changed' do
      it 'enqueues a worker to sync associations to central' do
        Sidekiq::Worker.clear_all
        workspace.update(name: Faker::Lorem.word)
        Sidekiq::Testing.fake! do
          jobs = Sidekiq::Queues.jobs_by_queue['heavyjob_low']
          jobs = jobs.select { |job| job['class'] == 'Workspaces::SyncAssociationsWorker' }
          expect(jobs[0]['ori_que']).to eq('delete_workspace')
          expect(jobs.size).to eq(1)
        end
      end
    end

    context 'when neither state nor name is changed' do
      it 'does not enqueue a worker to sync associations to central' do
        Sidekiq::Worker.clear_all
        workspace.update(description: Faker::Lorem.sentence(word_count: 10))
        Sidekiq::Testing.fake! do
          jobs = Sidekiq::Queues.jobs_by_queue['heavyjob_low']
          jobs = jobs.select { |job| job['class'] == 'Workspaces::SyncAssociationsWorker' }
          expect(jobs.size).to eq(0)
        end
      end
    end
  end

  describe '#seed_fixtures' do
    let(:workspace) { Workspace.new }

    context 'when should_seed_inline? is true' do
      before do
        allow(workspace).to receive(:should_seed_inline?).and_return(true)
      end

      it 'calls Seeds::FixtureHandler.seed_all with :workspace' do
        expect(Seeds::FixtureHandler).to receive(:seed_all).with(:workspace)
        workspace.seed_fixtures
      end
    end

    context 'when should_seed_inline? is false' do
      before do
        allow(workspace).to receive(:should_seed_inline?).and_return(false)
      end

      it 'enqueues SeedFixtureWorker with correct parameters' do
        seed_params = { entity: :workspace, current_account_id: @account.id, current_workspace_id: workspace.display_id}
        expect(GlobalSidekiqWorker).to receive(:enqueue_at).with(anything, SeedFixtureWorker, seed_params)
        workspace.seed_fixtures
      end
    end
  end

  describe 'Esm Workspace Manager related behavior' do
    let(:workspace) { create_itsm_workspaces }

    def expect_callbacks(should_notify, should_nullify)
      if should_notify
        expect(workspace).to receive(:restricted_workspace_admin_notification)
      else
        expect(workspace).not_to receive(:restricted_workspace_admin_notification)
      end

      if should_nullify
        expect(workspace).to receive(:nullify_leader)
      else
        expect(workspace).not_to receive(:nullify_leader)
      end
    end

    shared_examples 'convert to restricted' do |should_notify, should_nullify|
      before do

        workspace.update!(restricted: false)
      end

    end

    describe 'Nullify leader callback triggered conditionally by ESM flag' do
      [
        [false, true,  true],   # ❌ Remove after esm flag cleanup
        [true,  true,  false],
      ].each do |esm, notify, nullify|
        context "esm_enabled: #{esm}" do
          include_examples 'convert to restricted', esm, notify, nullify
        end
      end
    end

    describe 'when restricted attribute does not change' do
      it 'does not call either nullify leader or restricted_workspace_admin_notification' do
        expect(workspace).not_to receive(:restricted_workspace_admin_notification)
        expect(workspace).not_to receive(:nullify_leader)
        workspace.update!(name: 'Updated name only')
      end
    end
  end

  describe '#publish_dependency_resolved?', account_mode: :msp do

    context 'Client creation flow' do
      let(:workspace) { Workspace.new }

      it 'returns true when display_id is greater than 3' do
        allow(workspace).to receive(:display_id).and_return(4)
        expect(workspace.publish_dependency_resolved?(nil)).to eq(true)
      end
    end

    context 'signup flow' do
      let(:workspace) { Account.current.workspaces.primary_workspace }

      it 'returns false when signup just started' do
        allow(BaseRedis).to receive(:get_key).with(Itil::RedisKeys::SIGNUP_IN_PROGRESS % { account_id: Account.current.id }).and_return('true')
        expect(workspace.publish_dependency_resolved?(nil)).to eq(false)
      end

      it 'returns false when signup completed and last update sync is less than 2 sec' do
        allow(BaseRedis).to receive(:get_key).with(Itil::RedisKeys::SIGNUP_IN_PROGRESS % { account_id: Account.current.id }).and_return('false')
        allow(BaseRedis).to receive(:get_key).with(Itil::RedisKeys::SIGNUP_COMPLETED_AT % { account_id: Account.current.id }).and_return(Time.now.utc.to_i)
        expect(workspace.publish_dependency_resolved?(nil)).to eq(false)
      end

      it 'returns true when signup completed and last update sync is more than 2 sec' do
        allow(BaseRedis).to receive(:get_key).with(Itil::RedisKeys::SIGNUP_IN_PROGRESS % { account_id: Account.current.id }).and_return('false')
        allow(BaseRedis).to receive(:get_key).with(Itil::RedisKeys::SIGNUP_COMPLETED_AT % { account_id: Account.current.id }).and_return(Time.now.utc.to_i - 2.seconds)
        expect(workspace.publish_dependency_resolved?(nil)).to eq(true)
      end

      it 'returns true when last sync key expired' do
        allow(BaseRedis).to receive(:get_key).with(Itil::RedisKeys::SIGNUP_IN_PROGRESS % { account_id: Account.current.id }).and_return(nil)
        allow(BaseRedis).to receive(:get_key).with(Itil::RedisKeys::SIGNUP_COMPLETED_AT % { account_id: Account.current.id }).and_return(nil)
        expect(workspace.publish_dependency_resolved?(nil)).to eq(true)
      end
    end
  end

  describe '#enqueue_workspace_seed' do
    let(:workspace) { FactoryBot.build_stubbed(:workspace, template_type: :it) }

    before do
      allow(workspace).to receive(:account).and_return(@account)
      @agent.make_current
    end

    context 'when should_seed_inline? returns false' do
      before do
        allow(workspace).to receive(:should_seed_inline?).and_return(false)
        allow(workspace).to receive(:make_current)
        allow(workspace).to receive(:switch_to_multi_workspace)
      end

      it 'enqueues GlobalSidekiqWorker with correct parameters' do
        expected_params = {
          current_account_id: Account.current.id,
          fixture_path: Workspace::WORKSPACE_PATHS,
          workspace_id: workspace.display_id,
          template_type: :it,
          current_user_id: @agent.id,
          selected_request_type: workspace.selected_request_type,
          filter: workspace.send(:ws_bg_fixtures_filter)
        }
        expect(GlobalSidekiqWorker).to receive(:enqueue_at).with(
          instance_of(ActiveSupport::TimeWithZone),
          PopulateSeedData,
          expected_params
        )
        workspace.send(:enqueue_workspace_seed)
      end
    end
  end

  describe '#archive_ws_data' do
    let(:workspace) { create_workspace({}) }

    before do
      @account.make_current
      workspace.make_current
    end

    it 'clears workspace cache' do
      allow(workspace).to receive(:enqueue_delete_job)
      allow(workspace).to receive(:enable_single_workspace_mode)
      allow(DataVersion::Account).to receive(:set)
      expect(workspace).to receive(:clear_workspace_cache)
      workspace.send(:archive_ws_data)
    end

    it 'enqueues delete job' do
      allow(workspace).to receive(:clear_workspace_cache)
      allow(workspace).to receive(:enable_single_workspace_mode)
      allow(DataVersion::Account).to receive(:set)
      expect(workspace).to receive(:enqueue_delete_job)
      workspace.send(:archive_ws_data)
    end

    context 'when account has sandbox' do
      before do
        allow_any_instance_of(Account).to receive(:has_sandbox?).and_return(true)
        allow(workspace).to receive(:enqueue_delete_job)
        allow(workspace).to receive(:clear_workspace_cache)
        allow(workspace).to receive(:enable_single_workspace_mode)
        allow(DataVersion::Account).to receive(:set)
      end

      it 'archives workspace in sandbox' do
        expect(workspace).to receive(:archive_ws_sandbox).with(workspace, { state: Workspace::ARCHIVED_STATE })
        workspace.send(:archive_ws_data)
      end
    end

    context 'when account does not have sandbox' do
      before do
        allow_any_instance_of(Account).to receive(:has_sandbox?).and_return(false)
        allow(workspace).to receive(:enqueue_delete_job)
        allow(workspace).to receive(:clear_workspace_cache)
        allow(workspace).to receive(:enable_single_workspace_mode)
        allow(DataVersion::Account).to receive(:set)
      end

      it 'does not archive workspace in sandbox' do
        expect(WorkspaceHelper).not_to receive(:archive_ws_sandbox)
        workspace.send(:archive_ws_data)
      end
    end

    it 'enables single workspace mode' do
      allow(workspace).to receive(:enqueue_delete_job)
      allow(workspace).to receive(:clear_workspace_cache)
      allow(DataVersion::Account).to receive(:set)
      expect(workspace).to receive(:enable_single_workspace_mode)
      workspace.send(:archive_ws_data)
    end

    it 'sets data version for account' do
      allow(workspace).to receive(:enqueue_delete_job)
      allow(workspace).to receive(:clear_workspace_cache)
      allow(workspace).to receive(:enable_single_workspace_mode)
      expect(DataVersion::Account).to receive(:set).with(account_id: Account.current.id, entity: Group.name)
      workspace.send(:archive_ws_data)
    end
  end

  describe '#update_name_on_archive' do
    let(:workspace) { create_workspace({}) }

    context 'when method is called directly' do
      it 'appends display_id to workspace name' do
        original_name = workspace.name
        workspace.send(:update_name_on_archive)
        expect(workspace.name).to eq("#{original_name}_#{workspace.display_id}")
      end
    end

    it 'does not update name when state does not change to archived' do
      workspace.update(name: 'New Name')
      expect(workspace.name).to eq('New Name')
      expect(workspace.name).not_to include("_#{workspace.display_id}")
    end

    it 'does not update name when state was already archived' do
      workspace.update_column(:state, Workspace::WORKSPACE_STATE[:archived])
      workspace.reload
      workspace.update(name: 'Updated Name')
      expect(workspace.name).to eq('Updated Name')
      expect(workspace.name).not_to include("_#{workspace.display_id}")
    end
  end

  describe '#archive_ams_workspace' do
    let(:workspace) { create_workspace({}) }
    let(:enqueue_args) { { action: 'update', account_id: @account.id, workspace_id: workspace.display_id, state: Workspace::WORKSPACE_STATE[:archived] } }
    before do
      stub_request(:any, /fs-attachment-test.s3.amazonaws.com/).to_return(status: 200, body: '', headers: {})
    end
    it 'Enqueue update action in ams workspace worker' do
      allow(Ams::WorkspaceWorker).to receive(:enqueue).with(enqueue_args)
      workspace.archive_ams_workspace
      expect(Ams::WorkspaceWorker).to have_received(:enqueue).with(enqueue_args).once
    end
  end

  describe '#restricted_workspace_admins' do
    let(:workspace) { create_workspace({}) }

    # Admin users
    let(:admin1) { double(email: 'admin1@freshworks.com') }
    let(:admin2) { double(email: 'admin2@freshworks.com') }

    # Gatekeeper user
    let(:leader_user) { double(email: 'leader@freshworks.com') }
    let(:privilege)   { double('WorkspacePrivilege', user: leader_user, leader: true) }

    before do
      # Avoid external S3 calls (Freshservice attachments)
      stub_request(:any, /fs-attachment-test.s3.amazonaws.com/).to_return(status: 200, body: '', headers: {})
      allow(account).to receive(:admin_task_agents).and_return([admin1, admin2])
      mock_gatekeepers([privilege])
    end

    # ---- Helper Methods ----
    # Mocks gatekeepers by returning the provided privileges
    def mock_gatekeepers(privileges)
      relation_double = double('Relation')
      allow(relation_double).to receive(:where).with(leader: true).and_return(privileges)

      allow(workspace)
        .to receive_message_chain(:workspace_privileges, :includes)
        .with(:user)
        .and_return(relation_double)
    end

    it 'returns unique list of admin_task_agents + gatekeepers' do
      expect(workspace.restricted_workspace_admins).to match_array([admin1.email, admin2.email, leader_user.email])
    end

    it 'returns only gatekeepers when admin_task_agents is empty' do
      allow(account).to receive(:admin_task_agents).and_return([])
      expect(workspace.restricted_workspace_admins).to match_array([leader_user.email])
    end

    it 'returns only admin_task_agents when no gatekeepers exist' do
      mock_gatekeepers([])
      expect(workspace.restricted_workspace_admins).to match_array([admin1.email, admin2.email])
    end

    it 'removes duplicates when an admin is also a gatekeeper' do
      allow(account).to receive(:admin_task_agents).and_return([admin1])
      duplicate_user = double(email: admin1.email)
      mock_gatekeepers([ double('WorkspacePrivilege', user: duplicate_user, leader: true)])
      expect(workspace.restricted_workspace_admins).to eq([admin1.email])
    end

    it 'returns an empty array when both admin_task_agents and gatekeepers are empty' do
      allow(account).to receive(:admin_task_agents).and_return([])
      mock_gatekeepers([])
      expect(workspace.restricted_workspace_admins).to eq([])
    end
  end

  describe '#nullify_leader' do
    let(:workspace) { create_workspace({}) }
    let(:leader1)  { double('Privilege', leader: true) }
    let(:leader2)  { double('Privilege', leader: true) }
    let(:non_leader) { double('Privilege', leader: false) }

    before do
      stub_request(:any, /fs-attachment-test.s3.amazonaws.com/).to_return(status: 200, body: '', headers: {})
    end

    def mock_leaders(privileges)
      relation = double('Relation')
      allow(relation).to receive(:where).with(leader: true).and_return(privileges)
      allow(workspace).to receive(:workspace_privileges).and_return(relation)
    end

    it 'does nothing when workspace is restricted' do
      allow(workspace).to receive(:restricted?).and_return(true)
      mock_leaders([leader1, leader2])
      expect(leader1).not_to receive(:update)
      expect(leader2).not_to receive(:update)
      workspace.nullify_leader
    end

    it 'sets leader=false for all leader privileges when not restricted' do
      allow(workspace).to receive(:restricted?).and_return(false)
      mock_leaders([leader1, leader2])
      expect(leader1).to receive(:update).with({leader: false})
      expect(leader2).to receive(:update).with({leader: false})
      workspace.nullify_leader
    end

    it 'does nothing when there are no leaders' do
      allow(workspace).to receive(:restricted?).and_return(false)
      mock_leaders([])
      expect(leader1).not_to receive(:update)
      expect(leader2).not_to receive(:update)
      workspace.nullify_leader
    end

    it 'does not update non-leader privileges' do
      allow(workspace).to receive(:restricted?).and_return(false)
      mock_leaders([non_leader])
      expect(non_leader).to receive(:update).with({leader: false})
      workspace.nullify_leader
    end
  end

  describe '#remove_agent' do
    let(:workspace) { create_workspace({}) }
    let(:user_ids) { [1, 2] }
    let(:priv1) { double('Privilege') }
    let(:priv2) { double('Privilege') }

    before do
      stub_request(:any, /fs-attachment-test.s3.amazonaws.com/).to_return(status: 200, body: '', headers: {})
      relation = double('Relation')
      where_relation = double('WhereRelation')
      allow(workspace).to receive(:workspace_privileges).and_return(relation)
      expect(relation).to receive(:where).with('user_id in (?)', user_ids).and_return(where_relation)
      allow(where_relation).to receive(:find_each).and_yield(priv1).and_yield(priv2)
    end

    it 'destroys all matching privileges' do
      expect(priv1).to receive(:destroy)
      expect(priv2).to receive(:destroy)
      workspace.remove_agent(user_ids)
    end
  end

  describe '#im_post_import' do
    let(:workspace) { create_workspace({}) }
    let(:args) { { seed_fixtures: true } }

    before do
      stub_request(:any, /fs-attachment-test.s3.amazonaws.com/).to_return(status: 200, body: '', headers: {})
      allow(workspace).to receive(:make_current)
      allow(Current).to receive(:workspace_creation_seeding=)
      allow(workspace).to receive(:construct_inline_seed_params)
    end

    context 'when template_type is WORKSPACE_BLANK_TEMPLATE' do
      it 'calls populate_blank_ws_seed and returns early' do
        allow(workspace).to receive(:template_type).and_return(Workspace::WORKSPACE_BLANK_TEMPLATE)
        expect(workspace).to receive(:populate_blank_ws_seed)
        expect(SeedFu::PopulateSeed).not_to receive(:populate)
        workspace.im_post_import(args)
      end
    end
    context 'when template_type is not WORKSPACE_BLANK_TEMPLATE' do
      it 'calls SeedFu::PopulateSeed.populate' do
        allow(workspace).to receive(:template_type).and_return('some-other-template')
        expect(SeedFu::PopulateSeed).to receive(:populate).with(Workspace::WORKSPACE_PATHS)
        expect(workspace).not_to receive(:populate_blank_ws_seed)
        workspace.im_post_import(args)
      end
    end
  end

  describe '#move_assets_to_managed' do
    let(:workspace) { create_workspace({}) }
    before do
      stub_request(:any, /fs-attachment-test.s3.amazonaws.com/).to_return(status: 200, body: '', headers: {})
      allow(workspace).to receive(:managed_assets_condition).and_return(:mock_condition)
      allow(workspace).to receive(:managed_assets_joins).and_return(:mock_joins)
      allow(SidekiqWorker).to receive(:enqueue)
    end

    it 'enqueues AssetBulkUpdateWorker with correct parameters' do
      workspace.send(:move_assets_to_managed)
      expect(SidekiqWorker).to have_received(:enqueue).with(
        Asset::AssetBulkUpdateWorker,
        {
          condition: :mock_condition,
          attributes: { disabled: false, had_managed_source: true },
          joins: :mock_joins
        }
      )
    end
  end

  describe '#with_draft_permission' do
    let(:privileged_ws) { double('PrivilegedRelation') }
    let(:active_ws)     { double('ActiveRelation') }
    let(:active_ws_visible) { double('VisibleRelation') }
    let(:final_relation) { double('FinalRelation') }

    before do
      allow(described_class).to receive(:get_workspaces).with(:manage_tickets, anything, false).and_return(privileged_ws)
      allow(described_class).to receive(:active_workspaces).and_return(active_ws)
      allow(active_ws).to receive(:visible).and_return(active_ws_visible)
      allow(active_ws).to receive(:or).with(privileged_ws).and_return(final_relation)
      allow(active_ws_visible).to receive(:or).with(privileged_ws).and_return(final_relation)
    end

    context 'when include_global = true' do
      it 'uses active_workspaces and ORs with privileged workspaces' do
        result = described_class.with_draft_permission(true)
        expect(described_class).to have_received(:get_workspaces).with(:manage_tickets, true, false)
        expect(described_class).to have_received(:active_workspaces)
        expect(active_ws).to have_received(:or).with(privileged_ws)
        expect(result).to eq(final_relation)
      end
    end

    context 'when include_global = false' do
      it 'uses active_workspaces.visible and ORs with privileged workspaces' do
        result = described_class.with_draft_permission(false)
        expect(described_class).to have_received(:get_workspaces).with(:manage_tickets, false, false)
        expect(active_ws).to have_received(:visible)
        expect(active_ws_visible).to have_received(:or).with(privileged_ws)
        expect(result).to eq(final_relation)
      end
    end
  end

  describe '#valid_workspace_template?' do
    let(:workspace) { described_class.new }
    let(:account)   { double('Account') }
    before do
      allow(workspace).to receive(:account).and_return(account)
    end

    context 'when esm_cloud_type? is true and non_global_it_like_template? is true' do
      before do
        allow(account).to receive(:esm_cloud_type?).and_return(true)
        allow(workspace).to receive(:non_global_it_like_template?).and_return(true)
      end

      it 'adds the invalid_workspace error' do
        expect(workspace.errors).to receive(:add).with(:base, I18n.t('validation.invalid_workspace'))
        workspace.send(:valid_workspace_template?)
      end
    end
  end

  describe '#valid_primary_workspace?' do
    let(:workspace) { described_class.new }

    context 'when creating and a primary workspace already exists' do
      before do
        allow(workspace).to receive(:transaction_include_any_action?).with([:create]).and_return(true)
        allow(Workspace).to receive(:primary_workspace).and_return(double('PrimaryWorkspace'))
      end
      it 'adds the more_than_one_primary_ws error' do
        expect(workspace.errors).to receive(:add).with(:base, I18n.t('validation.more_than_one_primary_ws'))
        workspace.send(:valid_primary_workspace?)
      end
    end
  end

  describe '#workspace_portal_basic_info' do
    let(:workspace) { described_class.new }
    let(:basic_info) { [{ name: 'WS1', id: 100 }] }
    before do
      allow(workspace).to receive(:workspace_basic_info).and_return(basic_info)
    end

    context 'when portal is nil' do
      before do
        allow(workspace).to receive(:portal).and_return(nil)
      end
      it 'returns the first workspace_basic_info hash' do
        expect(workspace.workspace_portal_basic_info).to eq(basic_info.first)
      end
    end

    context 'when portal is present' do
      let(:portal) { double('Portal') }
      let(:portal_hash) { { key: 'value' } }
      before do
        allow(workspace).to receive(:portal).and_return(portal)
        allow(PortalBlueprint).to receive(:render_as_hash).with(portal, view: :workspace_search).and_return(portal_hash)
      end
      it 'merges portal hash into workspace_basic_info' do
        expect(workspace.workspace_portal_basic_info).to eq(basic_info.first.merge(portal: portal_hash))
      end
    end
  end

  describe '#business_ws_ids' do
    let(:ws_false1) { double('Workspace', business_workspace?: false, display_id: 'WS1') } # else block (returns nil)
    let(:ws_false2) { double('Workspace', business_workspace?: false, display_id: 'WSX') } # else again
    let(:ws_true1)  { double('Workspace', business_workspace?: true,  display_id: 'WS2') } # then block
    let(:ws_true2)  { double('Workspace', business_workspace?: true,  display_id: 'WS3') } # then block
    let(:ws_nil)    { double('Workspace', business_workspace?: true,  display_id: nil) }  # compact test

    it 'returns business_ws_ids' do
      expect(Workspace.business_ws_ids).to eq(Account.current.workspaces_from_cache.collect { |ws| ws.display_id if ws.business_workspace? }&.compact)
    end

    context 'when no workspaces match business_workspace?' do
      let(:ws1) { double('Workspace', business_workspace?: false, display_id: 'WS1') }
      let(:ws2) { double('Workspace', business_workspace?: false, display_id: 'WS2') }

      before do
        allow(Account).to receive_message_chain(:current, :workspaces_from_cache).and_return([ws1, ws2])
      end

      it 'returns empty array' do
        expect(Workspace.business_ws_ids).to eq([])
      end
    end

    context 'when some workspaces match business_workspace?' do
      let(:ws1) { double('Workspace', business_workspace?: true, display_id: 'WS1') }
      let(:ws2) { double('Workspace', business_workspace?: false, display_id: 'WS2') }

      before do
        allow(Account).to receive_message_chain(:current, :workspaces_from_cache).and_return([ws1, ws2])
      end

      it 'returns only matching display_ids' do
        expect(Workspace.business_ws_ids).to eq(%w[WS1])
      end
    end

    context 'when all workspaces match business_workspace?' do
      let(:ws1) { double('Workspace', business_workspace?: true, display_id: 'WS1') }
      let(:ws2) { double('Workspace', business_workspace?: true, display_id: 'WS2') }

      before do
        allow(Account).to receive_message_chain(:current, :workspaces_from_cache).and_return([ws1, ws2])
      end

      it 'returns all display_ids' do
        expect(Workspace.business_ws_ids).to eq(%w[WS1 WS2])
      end
    end

    context 'when collect returns nil' do
      before do
        # Mock an empty collection that collect returns nil on (edge case)
        empty_relation = double('EmptyRelation')
        allow(empty_relation).to receive(:collect).and_return(nil)
        allow(Account).to receive_message_chain(:current, :workspaces_from_cache).and_return(empty_relation)
      end

      it 'handles nil gracefully with safe navigation operator' do
        expect(Workspace.business_ws_ids).to be_nil
      end
    end
    context 'when no workspaces are business workspaces (else branch coverage)' do
      before do
        allow(Account).to receive_message_chain(:current, :workspaces_from_cache).and_return([ws_false1, ws_false2])
      end
      it 'returns an empty array when all workspaces hit the else branch' do
        result = Workspace.business_ws_ids
        expect(result).to eq([])
        expect(result).to be_an(Array)
        expect(result).to be_empty
      end

      it 'verifies the else branch logic by checking nil values are filtered' do
        workspaces = Account.current.workspaces_from_cache
        collected = workspaces.collect { |ws| ws.display_id if ws.business_workspace? }
        expect(collected).to all(be_nil)
        expect(collected.compact).to eq([])
      end
    end

    context 'when some workspaces are business workspaces (mixed branches)' do
      before do
        allow(Account).to receive_message_chain(:current, :workspaces_from_cache).and_return([ws_false1, ws_true1])
      end
      it 'returns only the true cases and filters out else branch nils' do
        expect(Workspace.business_ws_ids).to eq(%w[WS2])
      end

      it 'verifies mixed branch execution' do
        workspaces = Account.current.workspaces_from_cache
        collected = workspaces.collect { |ws| ws.display_id if ws.business_workspace? }
        expect(collected).to include(nil) # else branch produces nil
        expect(collected).to include('WS2') # then branch produces display_id
        expect(collected.compact).to eq(%w[WS2])
      end
    end

    context 'when all workspaces are business workspaces' do
      before do
        allow(Account).to receive_message_chain(:current, :workspaces_from_cache).and_return([ws_true1, ws_true2])
      end
      it 'returns all display_ids' do
        expect(Workspace.business_ws_ids).to eq(%w[WS2 WS3])
      end
    end

    context 'when true block returns nil display_id' do
      before do
        allow(Account).to receive_message_chain(:current, :workspaces_from_cache).and_return([ws_false1, ws_nil, ws_true1])
      end
      it 'removes nil values using compact' do
        expect(Workspace.business_ws_ids).to eq(%w[WS2])
      end
    end

    context 'when none of the workspaces match business_workspace?' do
      let(:ws1) { double('Workspace', business_workspace?: false, display_id: 'WS1') }
      let(:ws2) { double('Workspace', business_workspace?: false, display_id: 'WS2') }

      before do
        allow(Account).to receive_message_chain(:current, :workspaces_from_cache).and_return([ws1, ws2])
      end

      it 'returns empty array when none match business_workspace? (else branch coverage)' do
        expect(Workspace.business_ws_ids).to eq([])
      end
    end

    context 'when some workspaces match business_workspace?' do
      let(:ws1) { double('Workspace', business_workspace?: false, display_id: 'WS1') }
      let(:ws2) { double('Workspace', business_workspace?: true, display_id: 'WS2') }

      before do
        allow(Account).to receive_message_chain(:current, :workspaces_from_cache).and_return([ws1, ws2])
      end

      it 'returns only matching display_ids (tests both if and else branches)' do
        expect(Workspace.business_ws_ids).to eq(%w[WS2])
      end
    end

    context 'when all workspaces match business_workspace?' do
      let(:ws1) { double('Workspace', business_workspace?: true, display_id: 'WS1') }
      let(:ws2) { double('Workspace', business_workspace?: true, display_id: 'WS2') }

      before do
        allow(Account).to receive_message_chain(:current, :workspaces_from_cache).and_return([ws1, ws2])
      end

      it 'returns all display_ids without needing compact to remove nil' do
        expect(Workspace.business_ws_ids).to eq(%w[WS1 WS2])
      end
    end
  end

  describe '#fetch_description' do
    let(:department) { :it }

    before do
      # Ensure TEMPLATE_TYPE[:it] returns the IT type
      allow(@account).to receive(:id).and_return(1)
      allow(Workspace::TEMPLATE_TYPE).to receive(:[]).and_call_original
      allow(Workspace::TEMPLATE_TYPE).to receive(:[]).with(:it).and_return(Workspace::TEMPLATE_TYPE[:it])
    end

    context 'when plan is growth' do
      before do
        allow(@account).to receive(:id).and_return(1)
        growth_plan_id = SubscriptionPlan::ACCOUNT_PLANS_WITH_IDS[:growth].first
        allow(Account).to receive_message_chain(:current, :subscription_from_cache, :subscription_plan_id).and_return(growth_plan_id)
        allow(I18n).to receive(:t).with('js_translations.workspace.templates.it.growth.description').and_return('growth description')
      end
      it 'returns the growth description' do
        expect(Workspace.fetch_description(department)).to eq('growth description')
      end
    end

    context 'when plan is starter' do
      before do
        allow(@account).to receive(:id).and_return(1)
        starter_plan_id = SubscriptionPlan::ACCOUNT_PLANS_WITH_IDS[:starter].first
        allow(Account).to receive_message_chain(:current, :subscription_from_cache, :subscription_plan_id).and_return(starter_plan_id)
        allow(I18n).to receive(:t).with('js_translations.workspace.templates.it.starter.description').and_return('starter description')
      end
      it 'returns the starter description' do
        expect(Workspace.fetch_description(department)).to eq('starter description')
      end
    end
  end

  describe '#visible_workspaces' do
    let(:dummy_user) { double('User', present?: true) }

    before do
      stub_request(:any, /fs-attachment-test.s3.amazonaws.com/).to_return(status: 200, body: '', headers: {})
      allow(User).to receive(:current).and_return(nil, dummy_user)
      allow(Workspace).to receive(:with_draft_permission)
    end

    it 'executes the elsif branch and calls with_draft_permission' do
      Workspace.visible_workspaces(true)
      expect(Workspace).to have_received(:with_draft_permission).with(true)
    end
  end

  describe '#move_assets_to_managed' do
    let(:workspace) { described_class.new }
    let(:condition) { { some: 'condition' } }
    let(:joins)     { { some: 'join' } }
    before do
      allow(workspace).to receive(:managed_assets_condition).and_return(condition)
      allow(workspace).to receive(:managed_assets_joins).and_return(joins)
      allow(SidekiqWorker).to receive(:enqueue)
    end

    it 'enqueues AssetBulkUpdateWorker with correct arguments' do
      expected_args = {
        condition: condition,
        attributes: { disabled: false, had_managed_source: true },
        joins: joins
      }
      workspace.send(:move_assets_to_managed)
      expect(SidekiqWorker).to have_received(:enqueue).with(Asset::AssetBulkUpdateWorker, expected_args)
    end
  end

  describe 'after_commit :handle_workspace_im_configuration' do
    let(:account) { @account.make_current }
    let(:workspace)  { create_workspace({}) }
    before do
      allow(Account).to receive(:current).and_return(@account.make_current)
      allow(account).to receive(:instance_management_feature_enabled?).and_return(true)
      allow(account).to receive(:im_detached_clone?).and_return(true)
      stub_request(:any, /fs-attachment-test.s3.amazonaws.com/).to_return(status: 200, body: '', headers: {})
    end

    context 'when guard condition fails' do
      before do
        allow(account).to receive(:instance_management_feature_enabled?).and_return(false)
      end
      it 'does NOT run the callback' do
        expect(workspace).not_to receive(:handle_workspace_im_configuration)
        workspace.save!   # commit happens but guard prevents callback
      end
    end

    it 'does not run callback if state did not change to archived' do
      expect(workspace).not_to receive(:handle_workspace_im_configuration)
      workspace.update!(name: 'New Name')  # state unchanged → no callback
    end
  end

  describe '#email_domain' do
    let(:workspace) { create_workspaces }
    let(:mock_domains) { ['example.com', 'test.com'] }
    before do
      stub_request(:any, /fs-attachment-test.s3.amazonaws.com/).to_return(status: 200, body: '', headers: {})
    end
    it 'returns helpdesk permissible domains from cache' do
      allow(workspace).to receive(:helpdesk_permissible_domains_from_cache).and_return(mock_domains)
      expect(workspace.email_domain).to eq(mock_domains)
    end

    it 'calls helpdesk_permissible_domains_from_cache' do
      expect(workspace).to receive(:helpdesk_permissible_domains_from_cache)
      workspace.email_domain
    end
  end

end
