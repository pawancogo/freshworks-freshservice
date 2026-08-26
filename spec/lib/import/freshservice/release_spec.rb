# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Import::Freshservice::Release, type: :model do
  include Itil::ReleaseHelper
  include Itil::ItilModuleHelper

  let(:mock_instance) { Object.new.extend(Import::Freshservice::Release) }
  setup :activate_authlogic

  it 'should truncate string fields which has more than 255 characters' do
    @evaluate_on = create_release({subject: 'Unit Testing'})
    custom_text_name = "#{Faker::Lorem.characters(number: 10)}_#{Account.current.id}"
    Itil::ReleaseField.create(name: custom_text_name, label: 'Custom field', description: 'Custom field', field_type: :custom_text, account_id: @account.id)
    requester = @evaluate_on.requester
    requester.import_id = requester.id
    requester.save!
    mock_instance.instance_variable_set(:@current_account, Account.current)
    allow(mock_instance).to receive(:get_custom_hash).and_return({custom_text_name => Faker::Lorem.characters})
    primary_workspace = Account.current.workspaces.primary_workspace
    allow(mock_instance).to receive(:current_context).and_return(primary_workspace)
    allow_any_instance_of(Itil::Release).to receive(:update_attribute).and_raise(StandardError.new('Mysql2::Error: Data too long'))
    release_xml = "<release><id type='integer'>#{@evaluate_on.id}</id><display-id type='integer'>#{@evaluate_on.display_id}</display-id><requester-id type='integer'>#{@evaluate_on.requester_id}</requester-id><subject>Test </subject><release-body type='Itil::ReleaseBody'><id type='integer'>#{@evaluate_on.id}</id><description>tets</description><description-html></description-html><account-id type='integer'>#{@account.id}</account-id></release-body><priority-name>Low</priority-name><status-name>Open</status-name><rel-type-name>Minor</rel-type-name><impact-name>Low</impact-name></release>"
    expect(mock_instance.safe_send(:save_release, release_xml)).to be_nil
  end

  it 'should skip release with invalid requester' do
    @evaluate_on = create_release({subject: 'Unit Testing'})
    mock_instance.instance_variable_set(:@current_account, Account.current)
    primary_workspace = Account.current.workspaces.primary_workspace
    allow(mock_instance).to receive(:current_context).and_return(primary_workspace)
    release_xml = "<release><id type='integer'>#{@evaluate_on.id}</id><display-id type='integer'>#{@evaluate_on.display_id}</display-id><requester-id type='integer'>100000</requester-id><subject>Test </subject><release-body type='Itil::ReleaseBody'><id type='integer'>#{@evaluate_on.id}</id><description>tets</description><description-html></description-html><account-id type='integer'>#{@account.id}</account-id></release-body><priority-name>Low</priority-name><status-name>Open</status-name><rel-type-name>Minor</rel-type-name><impact-name>Low</impact-name><custom_field></custom_field></release>"
    expect(mock_instance.safe_send(:save_release, release_xml)).to be_nil
  end

  it 'should have owner-id' do
    @evaluate_on = create_release({subject: 'Unit Testing'})
    mock_instance.instance_variable_set(:@current_account, Account.current)
    primary_workspace = Account.current.workspaces.primary_workspace
    allow(mock_instance).to receive(:current_context).and_return(primary_workspace)
    release_xml = "<release><id type='integer'>#{@evaluate_on.id}</id><display-id type='integer'>#{@evaluate_on.display_id}</display-id><requester-id type='integer'>100000</requester-id><subject>Test </subject><release-body type='Itil::ReleaseBody'><id type='integer'>#{@evaluate_on.id}</id><description>tets</description><description-html></description-html><account-id type='integer'>#{@account.id}</account-id></release-body><priority-name>Low</priority-name><status-name>Open</status-name><rel-type-name>Minor</rel-type-name><impact-name>Low</impact-name><custom_field></custom_field></release>"
    release_prop = Import::Freshservice::Release::Release.parse(release_xml)
    release_prop.owner_id = 1
    mock_instance.instance_variable_set(:@release_prop, release_prop)
    expect(mock_instance.safe_send(:build_release_params, @evaluate_on.requester.id)[:import_id]).to be_present
  end

  context 'Release Plan' do
    it 'Should create Release' do
      @evaluate_on = create_release({subject: 'Unit Testing'})
      custom_text_name = "#{Faker::Lorem.characters(number: 10)}_#{Account.current.id}"
      Itil::ReleaseField.create(name: custom_text_name, label: 'Custom field', description: 'Custom field', field_type: :custom_text, account_id: @account.id)
      requester = @evaluate_on.requester
      requester.import_id = requester.id
      requester.save!
      mock_instance.instance_variable_set(:@current_account, Account.current)
      allow(mock_instance).to receive(:get_custom_hash).and_return({custom_text_name => Faker::Lorem.characters})
      primary_workspace = Account.current.workspaces.primary_workspace
      allow(mock_instance).to receive(:create_release).and_return(true)
      mock_instance.instance_variable_set(:@release, @evaluate_on)
      allow(mock_instance).to receive(:current_context).and_return(primary_workspace)
      allow_any_instance_of(BaseRedis::SpamWatcher).to receive(:incr_value_of_hash_key).and_return(true)
      allow_any_instance_of(Itil::Release).to receive(:update_attribute).and_raise(StandardError.new('Mysql2::Error: Data too long'))
      release_xml = "<build-plan><id type='integer'>#{@evaluate_on.id}</id><display-id type='integer'>#{@evaluate_on.display_id}</display-id><requester-id type='integer'>#{@evaluate_on.requester.id}</requester-id><user-id type='integer'>#{@evaluate_on.requester.id}</user-id><subject>Test </subject><release-body type='Itil::ReleaseBody'><id type='integer'>#{@evaluate_on.id}</id><description>tets</description><description-html></description-html><account-id type='integer'>#{@account.id}</account-id></release-body><priority-name>Low</priority-name><status-name>Open</status-name><rel-type-name>Minor</rel-type-name><impact-name>Low</impact-name><custom_field></custom_field></build-plan>"
      expect(mock_instance.safe_send(:save_release, release_xml)).to be(1)
    end

    it 'Should create Release without user id' do
      @evaluate_on = create_release({subject: 'Unit Testing'})
      custom_text_name = "#{Faker::Lorem.characters(number: 10)}_#{Account.current.id}"
      Itil::ReleaseField.create(name: custom_text_name, label: 'Custom field', description: 'Custom field', field_type: :custom_text, account_id: @account.id)
      requester = @evaluate_on.requester
      requester.import_id = requester.id
      requester.save!
      mock_instance.instance_variable_set(:@current_account, Account.current)
      allow(mock_instance).to receive(:get_custom_hash).and_return({custom_text_name => Faker::Lorem.characters})
      primary_workspace = Account.current.workspaces.primary_workspace
      allow(mock_instance).to receive(:create_release).and_return(true)
      mock_instance.instance_variable_set(:@release, @evaluate_on)
      allow(mock_instance).to receive(:current_context).and_return(primary_workspace)
      allow_any_instance_of(BaseRedis::SpamWatcher).to receive(:incr_value_of_hash_key).and_return(true)
      allow_any_instance_of(Itil::Release).to receive(:update_attribute).and_raise(StandardError.new('Mysql2::Error: Data too long'))
      release_xml = "<build-plan><id type='integer'>#{@evaluate_on.id}</id><display-id type='integer'>#{@evaluate_on.display_id}</display-id><requester-id type='integer'>#{@evaluate_on.requester.id}</requester-id><subject>Test </subject><release-body type='Itil::ReleaseBody'><id type='integer'>#{@evaluate_on.id}</id><description>tets</description><description-html></description-html><account-id type='integer'>#{@account.id}</account-id></release-body><priority-name>Low</priority-name><status-name>Open</status-name><rel-type-name>Minor</rel-type-name><impact-name>Low</impact-name><custom_field></custom_field></build-plan>"
      expect(mock_instance.safe_send(:save_release, release_xml)).to be(1)
    end
  end

  context 'Release Test Plan' do
    it 'Should create Release' do
      @evaluate_on = create_release({subject: 'Unit Testing'})
      custom_text_name = "#{Faker::Lorem.characters(number: 10)}_#{Account.current.id}"
      Itil::ReleaseField.create(name: custom_text_name, label: 'Custom field', description: 'Custom field', field_type: :custom_text, account_id: @account.id)
      requester = @evaluate_on.requester
      requester.import_id = requester.id
      requester.save!
      mock_instance.instance_variable_set(:@current_account, Account.current)
      allow(mock_instance).to receive(:get_custom_hash).and_return({custom_text_name => Faker::Lorem.characters})
      primary_workspace = Account.current.workspaces.primary_workspace
      allow(mock_instance).to receive(:create_release).and_return(true)
      mock_instance.instance_variable_set(:@release, @evaluate_on)
      allow(mock_instance).to receive(:current_context).and_return(primary_workspace)
      allow_any_instance_of(BaseRedis::SpamWatcher).to receive(:incr_value_of_hash_key).and_return(true)
      allow_any_instance_of(Itil::Release).to receive(:update_attribute).and_raise(StandardError.new('Mysql2::Error: Data too long'))
      release_xml = "<test-plan><id type='integer'>#{@evaluate_on.id}</id><display-id type='integer'>#{@evaluate_on.display_id}</display-id><requester-id type='integer'>#{@evaluate_on.requester.id}</requester-id><user-id type='integer'>#{@evaluate_on.requester.id}</user-id><subject>Test </subject><release-body type='Itil::ReleaseBody'><id type='integer'>#{@evaluate_on.id}</id><description>tets</description><description-html></description-html><account-id type='integer'>#{@account.id}</account-id></release-body><priority-name>Low</priority-name><status-name>Open</status-name><rel-type-name>Minor</rel-type-name><impact-name>Low</impact-name><custom_field></custom_field></test-plan>"
      expect(mock_instance.safe_send(:save_release, release_xml)).to be(1)
    end

    it 'Should create Release without user id' do
      @evaluate_on = create_release({subject: 'Unit Testing'})
      custom_text_name = "#{Faker::Lorem.characters(number: 10)}_#{Account.current.id}"
      Itil::ReleaseField.create(name: custom_text_name, label: 'Custom field', description: 'Custom field', field_type: :custom_text, account_id: @account.id)
      requester = @evaluate_on.requester
      requester.import_id = requester.id
      requester.save!
      mock_instance.instance_variable_set(:@current_account, Account.current)
      allow(mock_instance).to receive(:get_custom_hash).and_return({custom_text_name => Faker::Lorem.characters})
      primary_workspace = Account.current.workspaces.primary_workspace
      allow(mock_instance).to receive(:create_release).and_return(true)
      mock_instance.instance_variable_set(:@release, @evaluate_on)
      allow(mock_instance).to receive(:current_context).and_return(primary_workspace)
      allow_any_instance_of(BaseRedis::SpamWatcher).to receive(:incr_value_of_hash_key).and_return(true)
      allow_any_instance_of(Itil::Release).to receive(:update_attribute).and_raise(StandardError.new('Mysql2::Error: Data too long'))
      release_xml = "<test-plan><id type='integer'>#{@evaluate_on.id}</id><display-id type='integer'>#{@evaluate_on.display_id}</display-id><requester-id type='integer'>#{@evaluate_on.requester.id}</requester-id><subject>Test </subject><release-body type='Itil::ReleaseBody'><id type='integer'>#{@evaluate_on.id}</id><description>tets</description><description-html></description-html><account-id type='integer'>#{@account.id}</account-id></release-body><priority-name>Low</priority-name><status-name>Open</status-name><rel-type-name>Minor</rel-type-name><impact-name>Low</impact-name><custom_field></custom_field></test-plan>"
      expect(mock_instance.safe_send(:save_release, release_xml)).to be(1)
    end
  end

  context 'Release Notes' do
    it 'Should create Release' do
      @evaluate_on = create_release({subject: 'Unit Testing'})
      custom_text_name = "#{Faker::Lorem.characters(number: 10)}_#{Account.current.id}"
      Itil::ReleaseField.create(name: custom_text_name, label: 'Custom field', description: 'Custom field', field_type: :custom_text, account_id: @account.id)
      requester = @evaluate_on.requester
      requester.import_id = requester.id
      requester.save!
      mock_instance.instance_variable_set(:@current_account, Account.current)
      allow(mock_instance).to receive(:get_custom_hash).and_return({custom_text_name => Faker::Lorem.characters})
      primary_workspace = Account.current.workspaces.primary_workspace
      allow(mock_instance).to receive(:create_release).and_return(true)
      mock_instance.instance_variable_set(:@release, @evaluate_on)
      mock_instance.instance_variable_set(:@alternate_user, @account.users.first)
      allow(mock_instance).to receive(:current_context).and_return(primary_workspace)
      allow_any_instance_of(BaseRedis::SpamWatcher).to receive(:incr_value_of_hash_key).and_return(true)
      allow_any_instance_of(Itil::Release).to receive(:update_attribute).and_raise(StandardError.new('Mysql2::Error: Data too long'))
      release_xml = "<note><id type='integer'>#{@evaluate_on.id}</id><display-id type='integer'>#{@evaluate_on.display_id}</display-id><requester-id type='integer'>#{@evaluate_on.requester.id}</requester-id><user-id type='integer'>#{@evaluate_on.requester.id}</user-id><subject>Test </subject><release-body type='Itil::ReleaseBody'><id type='integer'>#{@evaluate_on.id}</id><description>tets</description><description-html></description-html><account-id type='integer'>#{@account.id}</account-id></release-body><priority-name>Low</priority-name><status-name>Open</status-name><rel-type-name>Minor</rel-type-name><impact-name>Low</impact-name><custom_field></custom_field></note>"
      expect(mock_instance.safe_send(:save_release, release_xml)).to be(1)
    end

    it 'Should create Release without user id' do
      @evaluate_on = create_release({subject: 'Unit Testing'})
      custom_text_name = "#{Faker::Lorem.characters(number: 10)}_#{Account.current.id}"
      Itil::ReleaseField.create(name: custom_text_name, label: 'Custom field', description: 'Custom field', field_type: :custom_text, account_id: @account.id)
      requester = @evaluate_on.requester
      requester.import_id = requester.id
      requester.save!
      mock_instance.instance_variable_set(:@current_account, Account.current)
      allow(mock_instance).to receive(:get_custom_hash).and_return({custom_text_name => Faker::Lorem.characters})
      primary_workspace = Account.current.workspaces.primary_workspace
      allow(mock_instance).to receive(:create_release).and_return(true)
      mock_instance.instance_variable_set(:@alternate_user, @account.users.first)
      mock_instance.instance_variable_set(:@release, @evaluate_on)
      allow(mock_instance).to receive(:current_context).and_return(primary_workspace)
      allow_any_instance_of(BaseRedis::SpamWatcher).to receive(:incr_value_of_hash_key).and_return(true)
      allow_any_instance_of(Itil::Release).to receive(:update_attribute).and_raise(StandardError.new('Mysql2::Error: Data too long'))
      release_xml = "<note><id type='integer'>#{@evaluate_on.id}</id><display-id type='integer'>#{@evaluate_on.display_id}</display-id><requester-id type='integer'>#{@evaluate_on.requester.id}</requester-id><subject>Test </subject><release-body type='Itil::ReleaseBody'><id type='integer'>#{@evaluate_on.id}</id><description>tets</description><description-html></description-html><account-id type='integer'>#{@account.id}</account-id></release-body><priority-name>Low</priority-name><status-name>Open</status-name><rel-type-name>Minor</rel-type-name><impact-name>Low</impact-name><custom_field></custom_field></note>"
      expect(mock_instance.safe_send(:save_release, release_xml)).to be(1)
    rescue => e
      puts "#{e}"
    end
  end

  context 'Release Tasks' do
    it 'Should create tasks - existing display id' do
      release = create_release({subject: 'Unit Testing'})
      task = create_task({taskable_type: release.class.name, taskable_id: release.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open]})
      release_xml = "<release><id type='integer'>#{release.id}</id><display-id type='integer'>#{release.display_id}</display-id><requester-id type='integer'>#{release.requester_id}</requester-id><subject>Test </subject><release-body type='Itil::releaseBody'><id type='integer'>#{release.id}</id><description>tets</description><description-html></description-html><account-id type='integer'>#{@account.id}</account-id></release-body><priority-name>Low</priority-name><status-name>Open</status-name><impact-name>Low</impact-name><release-type-name>Minor</release-type-name><risk-type>Low</risk-type>"
      release_xml += "<itil-tasks type='array'><itil-task type='Itil::ItTask'><id type='integer'>#{task.id}</id><display-id type='integer'>#{task.display_id}</display-id><owner-id type='integer'>#{task.owner_id}</owner-id><taskable-id type='integer'>#{task.taskable_id}</taskable-id><taskable-type>#{task.taskable_type}</taskable-type><notify-before type='integer'>#{task.notify_before}</notify-before><title>#{task.title}</title><description>#{task.description}</description><status type='integer'>#{task.status}</status><workspace-id type='integer'>#{task.workspace_id}</workspace-id></itil-task></itil-tasks></release>"
      release_prop = Import::Freshservice::Release::Release.parse(release_xml)
      mock_instance.instance_variable_set(:@current_account, Account.current)
      mock_instance.instance_variable_set(:@release, release)
      mock_instance.instance_variable_set(:@release_prop, release_prop)
      allow(mock_instance).to receive(:current_context).and_return(Account.current)
      mock_instance.safe_send(:create_release_tasks)
    end

    it 'Should create tasks - new display id' do
      release = create_release({subject: 'Unit Testing'})
      user = add_new_user(Account.current)
      task = create_task({taskable_type: release.class.name, taskable_id: release.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], user_id: user.id, owner_id: user.id})
      release_xml = "<release><id type='integer'>#{release.id}</id><display-id type='integer'>#{release.display_id}</display-id><requester-id type='integer'>#{release.requester_id}</requester-id><subject>Test </subject><release-body type='Itil::releaseBody'><id type='integer'>#{release.id}</id><description>tets</description><description-html></description-html><account-id type='integer'>#{@account.id}</account-id></release-body><priority-name>Low</priority-name><status-name>Open</status-name><impact-name>Low</impact-name><release-type-name>Minor</release-type-name><risk-type>Low</risk-type>"
      release_xml += "<itil-tasks type='array'><itil-task type='Itil::ItTask'><id type='integer'>#{task.id}</id><display-id type='integer'>1234</display-id><user-id type='integer'>#{user.id}</user-id><owner-id type='integer'>#{task.owner_id}</owner-id><taskable-id type='integer'>#{task.taskable_id}</taskable-id><taskable-type>#{task.taskable_type}</taskable-type><notify-before type='integer'>#{task.notify_before}</notify-before><title>#{task.title}</title><description>#{task.description}</description><status type='integer'>#{task.status}</status><workspace-id type='integer'>#{task.workspace_id}</workspace-id></itil-task></itil-tasks></release>"
      release_prop = Import::Freshservice::Release::Release.parse(release_xml)
      mock_instance.instance_variable_set(:@current_account, Account.current)
      mock_instance.instance_variable_set(:@release, release)
      mock_instance.instance_variable_set(:@release_prop, release_prop)
      allow(mock_instance).to receive(:current_context).and_return(Account.current)
      mock_instance.safe_send(:create_release_tasks)
    end

    it 'Should not create tasks when there are errors' do
      release = create_release({subject: 'Unit Testing'})
      user = add_new_user(Account.current)
      task = create_task({taskable_type: release.class.name, taskable_id: release.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], user_id: user.id, owner_id: user.id})
      release_xml = "<release><id type='integer'>#{release.id}</id><display-id type='integer'>#{release.display_id}</display-id><requester-id type='integer'>#{release.requester_id}</requester-id><subject>Test </subject><release-body type='Itil::releaseBody'><id type='integer'>#{release.id}</id><description>tets</description><description-html></description-html><account-id type='integer'>#{@account.id}</account-id></release-body><priority-name>Low</priority-name><status-name>Open</status-name><impact-name>Low</impact-name><release-type-name>Minor</release-type-name><risk-type>Low</risk-type>"
      release_xml += "<itil-tasks type='array'><itil-task type='Itil::ItTask'><id type='integer'>#{task.id}</id><display-id type='integer'>1234</display-id><user-id type='integer'>#{user.id}</user-id><owner-id type='integer'>#{task.owner_id}</owner-id><taskable-id type='integer'>#{task.taskable_id}</taskable-id><taskable-type>#{task.taskable_type}</taskable-type><notify-before type='integer'>#{task.notify_before}</notify-before><title>#{task.title}</title><description>#{task.description}</description><status type='integer'>12345</status><workspace-id type='integer'>#{task.workspace_id}</workspace-id></itil-task></itil-tasks></release>"
      release_prop = Import::Freshservice::Release::Release.parse(release_xml)
      mock_instance.instance_variable_set(:@current_account, Account.current)
      mock_instance.instance_variable_set(:@release, release)
      mock_instance.instance_variable_set(:@release_prop, release_prop)
      allow(mock_instance).to receive(:current_context).and_return(Account.current)
      mock_instance.safe_send(:create_release_tasks)
    end

    context 'when itsm_task_business_rule flag is enabled' do
      before do
        Account.current.enable_itsm_task_business_rule!
        User.current = nil
      end

      after do
        User.current = nil
      end

      it 'should create tasks with skip_validation: true when User.current is nil' do
        release = create_release({subject: 'Unit Testing'})
        user = add_new_user(Account.current)
        user.import_id = user.id
        user.save!

        release_xml = "<release><id type='integer'>#{release.id}</id><display-id type='integer'>#{release.display_id}</display-id><requester-id type='integer'>#{release.requester_id}</requester-id><subject>Test </subject><release-body type='Itil::releaseBody'><id type='integer'>#{release.id}</id><description>tets</description><description-html></description-html><account-id type='integer'>#{@account.id}</account-id></release-body><priority-name>Low</priority-name><status-name>Open</status-name><impact-name>Low</impact-name><release-type-name>Minor</release-type-name><risk-type>Low</risk-type>"
        release_xml += "<itil-tasks type='array'><itil-task type='Itil::ItTask'><display-id type='integer'>5678</display-id><user-id type='integer'>#{user.id}</user-id><owner-id type='integer'>#{user.id}</owner-id><taskable-id type='integer'>#{release.id}</taskable-id><taskable-type>#{release.class.name}</taskable-type><notify-before type='integer'>0</notify-before><title>Import Task</title><description>Test Description</description><status type='integer'>#{Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open]}</status><workspace-id type='integer'>#{release.workspace_id}</workspace-id></itil-task></itil-tasks></release>"

        release_prop = Import::Freshservice::Release::Release.parse(release_xml)
        mock_instance.instance_variable_set(:@current_account, Account.current)
        mock_instance.instance_variable_set(:@alternate_user, user)
        mock_instance.instance_variable_set(:@release, release)
        mock_instance.instance_variable_set(:@release_prop, release_prop)
        allow(mock_instance).to receive(:current_context).and_return(Account.current)

        # Verify TaskActionService is called with skip_validation: true
        expect(Task::TaskActionService).to receive(:call).with(
          hash_including(skip_validation: true)
        ).and_call_original

        # Should not raise NoMethodError: undefined method 'agent?' for nil
        expect { mock_instance.safe_send(:create_release_tasks) }.not_to raise_error
      end
    end
  end
end
