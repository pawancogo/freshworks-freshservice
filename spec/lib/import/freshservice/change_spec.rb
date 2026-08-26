# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Import::Freshservice::Change, type: :model do
  include Itil::ChangeHelper
  include Itil::ItilModuleHelper
  include WorkspaceHelper
  include NoteHelper

  let(:mock_instance) { Object.new.extend(Import::Freshservice::Change) }
  setup :activate_authlogic

  before_all do
    @current_account = @account.make_current
  end

  before(:each) do
    @account.clear_change_fields_from_cache
  end

  it 'import freshservice to Freshservice custom fields' do
    @evaluate_on = create_change({subject: 'Unit Testing'})
    Account.current.change_fields.all_custom_fields.destroy_all
    params = {status: 1, source: 1, change_type: 1, change_prop: @evaluate_on}
    lookup_field = create_change_lookup_field
    multi_lookup_field = create_change_multi_lookup_field
    user = add_new_user(Account.current)
    params[:custom_hash] = {"#{lookup_field.field_display_name}_#{Account.current.id}" => user.name, "#{multi_lookup_field.field_display_name}_#{Account.current.id}" => [user.name]}
    requester = @evaluate_on.requester
    @evaluate_on.owner_id = user.id
    requester.import_id = requester.id
    requester.save!
    mock_instance.instance_variable_set(:@change_prop, @evaluate_on)
    mock_instance.instance_variable_set(:@current_account, Account.current)
    allow(mock_instance).to receive(:get_custom_hash).and_return(params[:custom_hash])
    allow(mock_instance).to receive(:save_itil_module!).and_return(true)
    primary_workspace = Account.current.workspaces.primary_workspace
    allow(mock_instance).to receive(:current_context).and_return(primary_workspace)
    mock_instance.safe_send(:save_change, "<change><id type='integer'>#{@evaluate_on.id}</id><display-id type='integer'>#{@evaluate_on.display_id}</display-id><requester-id type='integer'>#{@evaluate_on.requester_id}</requester-id><owner-id type='integer'>#{@evaluate_on.owner_id}</owner-id><subject>Test </subject><change-body type='Itil::ChangeBody'><id type='integer'>#{@evaluate_on.id}</id><description>tets</description><description-html></description-html><account-id type='integer'>#{@account.id}</account-id></change-body><priority-name>Low</priority-name><status-name>Open</status-name><impact-name>Low</impact-name><change-type-name>Minor</change-type-name><risk-type>Low</risk-type></change>")

    mock_instance.safe_send(:save_change, "<change><id type='integer'>#{@evaluate_on.id}</id><display-id type='integer'>#{@evaluate_on.display_id}</display-id><requester-id type='integer'>#{@evaluate_on.requester_id}</requester-id><subject>Test </subject><change-body type='Itil::ChangeBody'><id type='integer'>#{@evaluate_on.id}</id><description>tets</description><description-html></description-html><account-id type='integer'>#{@account.id}</account-id></change-body><priority-name>Low</priority-name><status-name>Open</status-name><impact-name>Low</impact-name><change-type-name>Minor</change-type-name><risk-type>Low</risk-type></change>")
  end

  it 'should truncate string fields which has more than 255 characters' do
    @evaluate_on = create_change({subject: 'Unit Testing'})
    custom_text_name = "#{Faker::Lorem.characters(number: 10)}_#{Account.current.id}"
    Itil::ChangeField.create(name: custom_text_name, label: 'Custom field', description: 'Custom field', field_type: :custom_text, account_id: @account.id)
    @evaluate_on.owner_id = @evaluate_on.requester.id
    requester = @evaluate_on.requester
    requester.import_id = requester.id
    requester.save!
    @evaluate_on.change_impact
    mock_instance.instance_variable_set(:@current_account, Account.current)
    allow(mock_instance).to receive(:get_custom_hash).and_return({custom_text_name => Faker::Lorem.characters})
    primary_workspace = Account.current.workspaces.primary_workspace
    allow(mock_instance).to receive(:current_context).and_return(primary_workspace)
    allow_any_instance_of(Itil::Change).to receive(:update_attribute).and_raise(StandardError.new('Mysql2::Error: Data too long'))
    change_xml = "<change><id type='integer'>#{@evaluate_on.id}</id><display-id type='integer'>#{@evaluate_on.display_id}</display-id><owner-id type='integer'>#{@evaluate_on.owner_id}</owner-id><requester-id type='integer'>#{@evaluate_on.requester_id}</requester-id><subject>Test </subject><change-body type='Itil::ChangeBody'><id type='integer'>#{@evaluate_on.id}</id><description>tets</description><description-html></description-html><account-id type='integer'>#{@account.id}</account-id></change-body><priority-name>Low</priority-name><status-name>Open</status-name><impact-name>Low</impact-name><change-type-name>Minor</change-type-name><risk-type>Low</risk-type></change>"
    expect(mock_instance.safe_send(:save_change, change_xml)).to be_nil
  end

  it 'should create change with different type' do
    @evaluate_on = create_change({subject: 'Unit Testing'})
    custom_text_name = "#{Faker::Lorem.characters(number: 10)}_#{Account.current.id}"
    Itil::ChangeImpact.create(change_id: @evaluate_on.id, user_id: @evaluate_on.requester_id, account_id: @account.id)
    @evaluate_on.owner_id = @evaluate_on.requester.id
    requester = @evaluate_on.requester
    requester.import_id = requester.id
    requester.save!
    @evaluate_on.notes = []
    mock_instance.instance_variable_set(:@current_account, Account.current)
    allow(mock_instance).to receive(:get_custom_hash).and_return({custom_text_name => Faker::Lorem.characters})
    primary_workspace = Account.current.workspaces.primary_workspace
    allow(mock_instance).to receive(:create_change).and_return(true)
    mock_instance.instance_variable_set(:@change, @evaluate_on)
    allow(mock_instance).to receive(:current_context).and_return(primary_workspace)
    allow_any_instance_of(Itil::Change).to receive(:update_attribute).and_raise(StandardError.new('Mysql2::Error: Data too long'))
    # change-impact
    change_xml = "<change-impact><id type='integer'>#{@evaluate_on.id}</id><display-id type='integer'>#{@evaluate_on.display_id}</display-id><user-id type='integer'>#{requester.id}</user-id><requester-id type='integer'>#{@evaluate_on.requester_id}</requester-id><subject>Test </subject><change-body type='Itil::ChangeImpact'><id type='integer'>#{@evaluate_on.id}</id><description>tets</description><description-html><h2>Key Features</h2></description-html><account-id type='integer'>#{@account.id}</account-id></change-body><priority-name>Low</priority-name><status-name>Open</status-name><impact-name>Low</impact-name><change-type-name>Minor</change-type-name><risk-type>Low</risk-type></change-impact>"
    mock_instance.safe_send(:save_change, change_xml)
    # change-reason
    change_xml = "<change-reason><id type='integer'>#{@evaluate_on.id}</id><display-id type='integer'>#{@evaluate_on.display_id}</display-id><user-id type='integer'>#{requester.id}</user-id><requester-id type='integer'>#{@evaluate_on.requester_id}</requester-id><subject>Test </subject><change-body type='Itil::ChangeReason'><id type='integer'>#{@evaluate_on.id}</id><description>tets</description><description-html><h2>Key Features</h2></description-html><account-id type='integer'>#{@account.id}</account-id></change-body><priority-name>Low</priority-name><status-name>Open</status-name><impact-name>Low</impact-name><change-type-name>Minor</change-type-name><risk-type>Low</risk-type></change-reason>"
    mock_instance.safe_send(:save_change, change_xml)
    # change-plan
    change_xml = "<change-plan><id type='integer'>#{@evaluate_on.id}</id><display-id type='integer'>#{@evaluate_on.display_id}</display-id><user-id type='integer'>#{requester.id}</user-id><requester-id type='integer'>#{@evaluate_on.requester_id}</requester-id><subject>Test </subject><change-body type='Itil::ChangePlan'><id type='integer'>#{@evaluate_on.id}</id><description>tets</description><description-html><h2>Key Features</h2></description-html><account-id type='integer'>#{@account.id}</account-id></change-body><priority-name>Low</priority-name><status-name>Open</status-name><impact-name>Low</impact-name><change-type-name>Minor</change-type-name><risk-type>Low</risk-type></change-plan>"
    mock_instance.safe_send(:save_change, change_xml)
    # backout-plan
    change_xml = "<backout-plan><id type='integer'>#{@evaluate_on.id}</id><display-id type='integer'>#{@evaluate_on.display_id}</display-id><user-id type='integer'>#{requester.id}</user-id><requester-id type='integer'>#{@evaluate_on.requester_id}</requester-id><subject>Test </subject><change-body type='Itil::BackoutPlan'><id type='integer'>#{@evaluate_on.id}</id><description>tets</description><description-html><h2>Key Features</h2></description-html><account-id type='integer'>#{@account.id}</account-id></change-body><priority-name>Low</priority-name><status-name>Open</status-name><impact-name>Low</impact-name><change-type-name>Minor</change-type-name><risk-type>Low</risk-type></backout-plan>"
    mock_instance.safe_send(:save_change, change_xml)
  end

  it 'should create change without user_id in change prop' do
    @evaluate_on = create_change({subject: 'Unit Testing'})
    custom_text_name = "#{Faker::Lorem.characters(number: 10)}_#{Account.current.id}"
    Itil::ChangeImpact.create(change_id: @evaluate_on.id, user_id: @evaluate_on.requester_id, account_id: @account.id)
    requester = @evaluate_on.requester
    requester.import_id = requester.id
    requester.save!
    mock_instance.instance_variable_set(:@current_account, Account.current)
    allow(mock_instance).to receive(:get_custom_hash).and_return({custom_text_name => Faker::Lorem.characters})
    primary_workspace = Account.current.workspaces.primary_workspace
    allow(mock_instance).to receive(:create_change).and_return(true)
    mock_instance.instance_variable_set(:@change, @evaluate_on)
    allow(mock_instance).to receive(:current_context).and_return(primary_workspace)
    allow_any_instance_of(Itil::Change).to receive(:update_attribute).and_raise(StandardError.new('Mysql2::Error: Data too long'))
    # change-impact
    change_xml = "<change-impact><id type='integer'>#{@evaluate_on.id}</id><display-id type='integer'>#{@evaluate_on.display_id}</display-id><subject>Test </subject><change-body type='Itil::ChangeImpact'><id type='integer'>#{@evaluate_on.id}</id><description>tets</description><description-html><h2>Key Features</h2></description-html><account-id type='integer'>#{@account.id}</account-id></change-body><priority-name>Low</priority-name><status-name>Open</status-name><impact-name>Low</impact-name><change-type-name>Minor</change-type-name><risk-type>Low</risk-type></change-impact>"
    mock_instance.safe_send(:save_change, change_xml)
  end

  it 'should create change with different type and without user_id' do
    @evaluate_on = create_change({subject: 'Unit Testing'})
    custom_text_name = "#{Faker::Lorem.characters(number: 10)}_#{Account.current.id}"
    Itil::ChangeImpact.create(change_id: @evaluate_on.id, user_id: @evaluate_on.requester_id, account_id: @account.id)
    requester = @evaluate_on.requester
    requester.import_id = requester.id
    requester.save!
    mock_instance.instance_variable_set(:@current_account, Account.current)
    allow(mock_instance).to receive(:get_custom_hash).and_return({custom_text_name => Faker::Lorem.characters})
    primary_workspace = Account.current.workspaces.primary_workspace
    allow(mock_instance).to receive(:create_change).and_return(true)
    mock_instance.instance_variable_set(:@change, @evaluate_on)
    allow(mock_instance).to receive(:current_context).and_return(primary_workspace)
    allow_any_instance_of(Itil::Change).to receive(:update_attribute).and_raise(StandardError.new('Mysql2::Error: Data too long'))
    # change-impact
    change_impact_xml = "<change-impact><id type='integer'>#{@evaluate_on.id}</id><display-id type='integer'>#{@evaluate_on.display_id}</display-id>requester-id type='integer'>#{@evaluate_on.requester_id}</requester-id><subject>Test </subject><change-body type='Itil::ChangeImpact'><id type='integer'>#{@evaluate_on.id}</id><description>tets</description><description-html><h2>Key Features</h2></description-html><account-id type='integer'>#{@account.id}</account-id></change-body><priority-name>Low</priority-name><status-name>Open</status-name><impact-name>Low</impact-name><change-type-name>Minor</change-type-name><risk-type>Low</risk-type></change-impact>"
    mock_instance.safe_send(:save_change, change_impact_xml)
    # change-reason
    change_xml = "<change-reason><id type='integer'>#{@evaluate_on.id}</id><display-id type='integer'>#{@evaluate_on.display_id}</display-id><requester-id type='integer'>#{@evaluate_on.requester_id}</requester-id><subject>Test </subject><change-body type='Itil::ChangeReason'><id type='integer'>#{@evaluate_on.id}</id><description>tets</description><description-html><h2>Key Features</h2></description-html><account-id type='integer'>#{@account.id}</account-id></change-body><priority-name>Low</priority-name><status-name>Open</status-name><impact-name>Low</impact-name><change-type-name>Minor</change-type-name><risk-type>Low</risk-type></change-reason>"
    mock_instance.safe_send(:save_change, change_xml)
    # change-plan
    change_xml = "<change-plan><id type='integer'>#{@evaluate_on.id}</id><display-id type='integer'>#{@evaluate_on.display_id}</display-id><requester-id type='integer'>#{@evaluate_on.requester_id}</requester-id><subject>Test </subject><change-body type='Itil::ChangePlan'><id type='integer'>#{@evaluate_on.id}</id><description>tets</description><description-html><h2>Key Features</h2></description-html><account-id type='integer'>#{@account.id}</account-id></change-body><priority-name>Low</priority-name><status-name>Open</status-name><impact-name>Low</impact-name><change-type-name>Minor</change-type-name><risk-type>Low</risk-type></change-plan>"
    mock_instance.safe_send(:save_change, change_xml)
    # backout-plan
    change_xml = "<backout-plan><id type='integer'>#{@evaluate_on.id}</id><display-id type='integer'>#{@evaluate_on.display_id}</display-id><requester-id type='integer'>#{@evaluate_on.requester_id}</requester-id><subject>Test </subject><change-body type='Itil::BackoutPlan'><id type='integer'>#{@evaluate_on.id}</id><description>tets</description><description-html><h2>Key Features</h2></description-html><account-id type='integer'>#{@account.id}</account-id></change-body><priority-name>Low</priority-name><status-name>Open</status-name><impact-name>Low</impact-name><change-type-name>Minor</change-type-name><risk-type>Low</risk-type></backout-plan>"
    mock_instance.safe_send(:save_change, change_xml)

    mock_instance.safe_send(:save_change, change_impact_xml)
  end

  context 'Change Notes' do
    it 'Should create Notes' do
      change = create_change({subject: 'Unit Testing'})
      custom_text_name = "#{Faker::Lorem.characters(number: 10)}_#{Account.current.id}"
      note = create_note({notable_type: change.class.name, notable_id: change.id, user_id: change.requester_id})
      change_xml = "<note type='array'><itil-task type='Itil::Comments'><id type='integer'>#{note&.id}</id><display-id type='integer'>#{note&.id}</display-id><user-id type='integer'>#{note&.owner_id}</user-id><taskable-id type='integer'>#{note&.taskable_id}</taskable-id><taskable-type>#{note&.taskable_type}</taskable-type><notify-before type='integer'>#{note&.notify_before}</notify-before><title>#{note&.title}</title><description>#{note&.description}</description><status type='integer'>#{note&.status}</status><workspace-id type='integer'>#{note&.workspace_id}</workspace-id></itil-task></itil-tasks></note>"
      change_prop = Import::Freshservice::Change::Change.parse(change_xml)
      change_prop.requester_id = change.requester_id
      change_prop.owner_id = change.requester_id
      change_prop.notes = [note]
      mock_instance.instance_variable_set(:@current_account, Account.current)
      allow(mock_instance).to receive(:get_custom_hash).and_return({custom_text_name => Faker::Lorem.characters})
      primary_workspace = Account.current.workspaces.primary_workspace
      allow(mock_instance).to receive(:create_change).and_return(true)
      mock_instance.instance_variable_set(:@change, change)
      mock_instance.instance_variable_set(:@alternate_user, Account.current.users.first)
      mock_instance.instance_variable_set(:@change_prop, change_prop)
      allow(mock_instance).to receive(:current_context).and_return(primary_workspace)
      allow_any_instance_of(Itil::Change).to receive(:update_attribute).and_raise(StandardError.new('Mysql2::Error: Data too long'))
      mock_instance.safe_send(:create_change_notes)
    end

    it 'Should create Notes without user id' do
      change = create_change({subject: 'Unit Testing'})
      custom_text_name = "#{Faker::Lorem.characters(number: 10)}_#{Account.current.id}"
      note = create_note({notable_type: change.class.name, notable_id: change.id})
      change_xml = "<note type='array'><itil-task type='Itil::Comments'><id type='integer'>#{note&.id}</id><display-id type='integer'>#{note&.id}</display-id><notableble-id type='integer'>#{note&.taskable_id}</notableble-id><notableble-type>#{note&.taskable_type}</notableble-type><notify-before type='integer'>#{note&.notify_before}</notify-before><title>#{note&.title}</title><description>#{note&.description}</description><status type='integer'>#{note&.status}</status><workspace-id type='integer'>#{note&.workspace_id}</workspace-id></itil-task></itil-tasks></note>"
      change_prop = Import::Freshservice::Change::Change.parse(change_xml)
      change_prop.requester_id = change.requester_id
      change_prop.owner_id = change.requester_id
      change_prop.owner_id
      change_prop.notes = [note]
      mock_instance.instance_variable_set(:@current_account, Account.current)
      allow(mock_instance).to receive(:get_custom_hash).and_return({custom_text_name => Faker::Lorem.characters})
      primary_workspace = Account.current.workspaces.primary_workspace
      allow(mock_instance).to receive(:create_change).and_return(true)
      mock_instance.instance_variable_set(:@change, change)
      mock_instance.instance_variable_set(:@alternate_user, Account.current.users.first)
      mock_instance.instance_variable_set(:@change_prop, change_prop)
      allow(mock_instance).to receive(:current_context).and_return(primary_workspace)
      allow_any_instance_of(Itil::Change).to receive(:update_attribute).and_raise(StandardError.new('Mysql2::Error: Data too long'))
      mock_instance.safe_send(:create_change_notes)
    end
  end

  context 'Change Task' do

    it 'Should create tasks - existing display id' do
      change = create_change({subject: 'Unit Testing'})
      task = create_task({taskable_type: change.class.name, taskable_id: change.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open]})
      change_xml = "<change><id type='integer'>#{change.id}</id><display-id type='integer'>#{change.display_id}</display-id><requester-id type='integer'>#{change.requester_id}</requester-id><subject>Test </subject><change-body type='Itil::ChangeBody'><id type='integer'>#{change.id}</id><description>tets</description><description-html></description-html><account-id type='integer'>#{@account.id}</account-id></change-body><priority-name>Low</priority-name><status-name>Open</status-name><impact-name>Low</impact-name><change-type-name>Minor</change-type-name><risk-type>Low</risk-type>"
      change_xml += "<itil-tasks type='array'><itil-task type='Itil::ItTask'><id type='integer'>#{task.id}</id><display-id type='integer'>#{task.display_id}</display-id><owner-id type='integer'>#{task.owner_id}</owner-id><taskable-id type='integer'>#{task.taskable_id}</taskable-id><taskable-type>#{task.taskable_type}</taskable-type><notify-before type='integer'>#{task.notify_before}</notify-before><title>#{task.title}</title><description>#{task.description}</description><status type='integer'>#{task.status}</status><workspace-id type='integer'>#{task.workspace_id}</workspace-id></itil-task></itil-tasks></change>"
      change_prop = Import::Freshservice::Change::Change.parse(change_xml)
      mock_instance.instance_variable_set(:@current_account, Account.current)
      change_prop.requester_id = change.requester_id
      mock_instance.instance_variable_set(:@change, change)
      mock_instance.instance_variable_set(:@change_prop, change_prop)
      allow(mock_instance).to receive(:current_context).and_return(Account.current)
      mock_instance.safe_send(:create_change_tasks)
    end

    it 'Should create tasks - new display id' do
      change = create_change({subject: 'Unit Testing'})
      user = add_new_user(Account.current)
      task = create_task({taskable_type: change.class.name, taskable_id: change.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], user_id: user.id, owner_id: user.id})
      change_xml = "<change><id type='integer'>#{change.id}</id><display-id type='integer'>#{change.display_id}</display-id><requester-id type='integer'>#{change.requester_id}</requester-id><subject>Test </subject><change-body type='Itil::ChangeBody'><id type='integer'>#{change.id}</id><description>tets</description><description-html></description-html><account-id type='integer'>#{@account.id}</account-id></change-body><priority-name>Low</priority-name><status-name>Open</status-name><impact-name>Low</impact-name><change-type-name>Minor</change-type-name><risk-type>Low</risk-type>"
      change_xml += "<itil-tasks type='array'><itil-task type='Itil::ItTask'><id type='integer'>#{task.id}</id><display-id type='integer'>1234</display-id><user-id type='integer'>#{user.id}</user-id><owner-id type='integer'>#{task.owner_id}</owner-id><taskable-id type='integer'>#{task.taskable_id}</taskable-id><taskable-type>#{task.taskable_type}</taskable-type><notify-before type='integer'>#{task.notify_before}</notify-before><title>#{task.title}</title><description>#{task.description}</description><status type='integer'>#{task.status}</status><workspace-id type='integer'>#{task.workspace_id}</workspace-id></itil-task></itil-tasks></change>"
      change_prop = Import::Freshservice::Change::Change.parse(change_xml)
      change_prop.owner_id = change.requester_id
      change_prop.requester_id = change.requester_id
      mock_instance.instance_variable_set(:@current_account, Account.current)
      mock_instance.instance_variable_set(:@change, change)
      mock_instance.instance_variable_set(:@change_prop, change_prop)
      allow(mock_instance).to receive(:current_context).and_return(Account.current)
      mock_instance.safe_send(:create_change_tasks)
    end

    it 'Should not create tasks when there are errors' do
      change = create_change({subject: 'Unit Testing'})
      user = add_new_user(Account.current)
      task = create_task({taskable_type: change.class.name, taskable_id: change.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], user_id: user.id, owner_id: user.id})
      change_xml = "<change><id type='integer'>#{change.id}</id><display-id type='integer'>#{change.display_id}</display-id><requester-id type='integer'>#{change.requester_id}</requester-id><subject>Test </subject><change-body type='Itil::ChangeBody'><id type='integer'>#{change.id}</id><description>tets</description><description-html></description-html><account-id type='integer'>#{@account.id}</account-id></change-body><priority-name>Low</priority-name><status-name>Open</status-name><impact-name>Low</impact-name><change-type-name>Minor</change-type-name><risk-type>Low</risk-type>"
      change_xml += "<itil-tasks type='array'><itil-task type='Itil::ItTask'><id type='integer'>#{task.id}</id><display-id type='integer'>1234</display-id><user-id type='integer'>#{user.id}</user-id><owner-id type='integer'>#{task.owner_id}</owner-id><taskable-id type='integer'>#{task.taskable_id}</taskable-id><taskable-type>#{task.taskable_type}</taskable-type><notify-before type='integer'>#{task.notify_before}</notify-before><title>#{task.title}</title><description>#{task.description}</description><status type='integer'>12345</status><workspace-id type='integer'>#{task.workspace_id}</workspace-id></itil-task></itil-tasks></change>"
      change_prop = Import::Freshservice::Change::Change.parse(change_xml)
      change_prop.owner_id = change.requester_id
      change_prop.requester_id = change.requester_id
      mock_instance.instance_variable_set(:@current_account, Account.current)
      mock_instance.instance_variable_set(:@change, change)
      mock_instance.instance_variable_set(:@change_prop, change_prop)
      allow(mock_instance).to receive(:current_context).and_return(Account.current)
      mock_instance.safe_send(:create_change_tasks)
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
        change = create_change({subject: 'Unit Testing'})
        user = add_new_user(Account.current)
        user.import_id = user.id
        user.save!

        change_xml = "<change><id type='integer'>#{change.id}</id><display-id type='integer'>#{change.display_id}</display-id><requester-id type='integer'>#{change.requester_id}</requester-id><subject>Test </subject><change-body type='Itil::ChangeBody'><id type='integer'>#{change.id}</id><description>tets</description><description-html></description-html><account-id type='integer'>#{@account.id}</account-id></change-body><priority-name>Low</priority-name><status-name>Open</status-name><impact-name>Low</impact-name><change-type-name>Minor</change-type-name><risk-type>Low</risk-type>"
        change_xml += "<itil-tasks type='array'><itil-task type='Itil::ItTask'><display-id type='integer'>5678</display-id><user-id type='integer'>#{user.id}</user-id><owner-id type='integer'>#{user.id}</owner-id><taskable-id type='integer'>#{change.id}</taskable-id><taskable-type>#{change.class.name}</taskable-type><notify-before type='integer'>0</notify-before><title>Import Task</title><description>Test Description</description><status type='integer'>#{Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open]}</status><workspace-id type='integer'>#{change.workspace_id}</workspace-id></itil-task></itil-tasks></change>"

        change_prop = Import::Freshservice::Change::Change.parse(change_xml)
        change_prop.requester_id = change.requester_id
        mock_instance.instance_variable_set(:@current_account, Account.current)
        mock_instance.instance_variable_set(:@alternate_user, user)
        mock_instance.instance_variable_set(:@change, change)
        mock_instance.instance_variable_set(:@change_prop, change_prop)
        allow(mock_instance).to receive(:current_context).and_return(Account.current)

        # Verify TaskActionService is called with skip_validation: true
        expect(Task::TaskActionService).to receive(:call).with(
          hash_including(skip_validation: true)
        ).and_call_original

        # Should not raise NoMethodError: undefined method 'agent?' for nil
        expect { mock_instance.safe_send(:create_change_tasks) }.not_to raise_error
      end
    end
  end
end
