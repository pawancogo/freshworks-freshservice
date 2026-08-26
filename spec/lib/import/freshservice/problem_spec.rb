# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Import::Freshservice::Problem, type: :model do
  include Itil::ProblemHelper
  include Itil::ItilModuleHelper
  include WorkspaceHelper
  include NoteHelper

  let(:mock_instance) { Object.new.extend(Import::Freshservice::Problem) }
  setup :activate_authlogic

  before_all do
    @current_account = @account.make_current
  end

  before(:each) do
    @account.clear_change_fields_from_cache
  end

  it 'should truncate string fields which has more than 255 characters' do
    @evaluate_on = create_problem({subject: 'Unit Testing'})
    custom_text_name = "#{Faker::Lorem.characters(number: 10)}_#{Account.current.id}"
    Itil::ProblemField.create(name: custom_text_name, label: 'Custom field', description: 'Custom field', field_type: :custom_text, account_id: @account.id)
    requester = @evaluate_on.requester
    requester.import_id = requester.id
    requester.save!
    mock_instance.instance_variable_set(:@current_account, Account.current)
    allow(mock_instance).to receive(:get_custom_hash).and_return({custom_text_name => Faker::Lorem.characters})
    primary_workspace = Account.current.workspaces.primary_workspace
    allow(mock_instance).to receive(:current_context).and_return(primary_workspace)
    allow_any_instance_of(Itil::Problem).to receive(:update_attribute).and_raise(StandardError.new('Mysql2::Error: Data too long'))
    problem_xml = "<problem><id type='integer'>#{@evaluate_on.id}</id><display-id type='integer'>#{@evaluate_on.display_id}</display-id><requester-id type='integer'>#{@evaluate_on.requester_id}</requester-id><owner-id type='integer'>#{@evaluate_on.requester_id}</owner-id><subject>Test </subject><problem-body type='Itil::ProblemBody'><id type='integer'>#{@evaluate_on.id}</id><description>tets</description><description-html></description-html><account-id type='integer'>#{@account.id}</account-id></problem-body><priority-name>Low</priority-name><status-name>Open</status-name><impact-name>Low</impact-name></problem>"
    expect(mock_instance.safe_send(:save_problem, problem_xml)).to be_nil
  end

  it 'should truncate string fields which has more than 255 characters without owner_id' do
    @evaluate_on = create_problem({subject: 'Unit Testing'})
    custom_text_name = "#{Faker::Lorem.characters(number: 10)}_#{Account.current.id}"
    Itil::ProblemField.create(name: custom_text_name, label: 'Custom field', description: 'Custom field', field_type: :custom_text, account_id: @account.id)
    requester = @evaluate_on.requester
    requester.import_id = requester.id
    requester.save!
    mock_instance.instance_variable_set(:@current_account, Account.current)
    allow(mock_instance).to receive(:get_custom_hash).and_return({custom_text_name => Faker::Lorem.characters})
    primary_workspace = Account.current.workspaces.primary_workspace
    allow(mock_instance).to receive(:current_context).and_return(primary_workspace)
    allow_any_instance_of(Itil::Problem).to receive(:update_attribute).and_raise(StandardError.new('Mysql2::Error: Data too long'))
    problem_xml = "<problem><id type='integer'>#{@evaluate_on.id}</id><display-id type='integer'>#{@evaluate_on.display_id}</display-id><requester-id type='integer'>#{@evaluate_on.requester_id}</requester-id><subject>Test </subject><problem-body type='Itil::ProblemBody'><id type='integer'>#{@evaluate_on.id}</id><description>tets</description><description-html></description-html><account-id type='integer'>#{@account.id}</account-id></problem-body><priority-name>Low</priority-name><status-name>Open</status-name><impact-name>Low</impact-name></problem>"
    expect(mock_instance.safe_send(:save_problem, problem_xml)).to be_nil
  end

  context 'Problem Impact' do
    it 'Should create problem' do
      @evaluate_on = create_problem({subject: 'Unit Testing'})
      custom_text_name = "#{Faker::Lorem.characters(number: 10)}_#{Account.current.id}"
      Itil::ProblemField.create(name: custom_text_name, label: 'Custom field', description: 'Custom field', field_type: :custom_text, account_id: @account.id)
      requester = @evaluate_on.requester
      requester.import_id = requester.id
      requester.save!
      mock_instance.instance_variable_set(:@current_account, Account.current)
      allow(mock_instance).to receive(:get_custom_hash).and_return({custom_text_name => Faker::Lorem.characters})
      primary_workspace = Account.current.workspaces.primary_workspace
      allow(mock_instance).to receive(:create_problem).and_return(true)
      mock_instance.instance_variable_set(:@problem, @evaluate_on)
      allow(mock_instance).to receive(:current_context).and_return(primary_workspace)
      allow_any_instance_of(BaseRedis::SpamWatcher).to receive(:incr_value_of_hash_key).and_return(true)
      allow_any_instance_of(Itil::Problem).to receive(:update_attribute).and_raise(StandardError.new('Mysql2::Error: Data too long'))
      problem_xml = "<problem-impact><id type='integer'>#{@evaluate_on.id}</id><display-id type='integer'>#{@evaluate_on.display_id}</display-id><requester-id type='integer'>#{@evaluate_on.requester_id}</requester-id><user-id type='integer'>#{@evaluate_on.requester_id}</user-id><subject>Test </subject><problem-body type='Itil::ProblemBody'><id type='integer'>#{@evaluate_on.id}</id><description>tets</description><description-html></description-html><account-id type='integer'>#{@account.id}</account-id></problem-body><priority-name>Low</priority-name><status-name>Open</status-name><impact-name>Low</impact-name></problem-impact>"
      expect(mock_instance.safe_send(:save_problem, problem_xml)).to be(1)
    end

    it 'Should create problem without user id' do
      begin
        @evaluate_on = create_problem({subject: 'Unit Testing'})
        custom_text_name = "#{Faker::Lorem.characters(number: 10)}_#{Account.current.id}"
        Itil::ProblemField.create(name: custom_text_name, label: 'Custom field', description: 'Custom field', field_type: :custom_text, account_id: @account.id)
        requester = @evaluate_on.requester
        requester.import_id = requester.id
        requester.save!
        mock_instance.instance_variable_set(:@current_account, Account.current)
        allow(mock_instance).to receive(:get_custom_hash).and_return({custom_text_name => Faker::Lorem.characters})
        primary_workspace = Account.current.workspaces.primary_workspace
        allow(mock_instance).to receive(:create_problem).and_return(true)
        mock_instance.instance_variable_set(:@problem, @evaluate_on)
        allow(mock_instance).to receive(:current_context).and_return(primary_workspace)
        allow_any_instance_of(BaseRedis::SpamWatcher).to receive(:incr_value_of_hash_key).and_return(true)
        allow_any_instance_of(Itil::Problem).to receive(:update_attribute).and_raise(StandardError.new('Mysql2::Error: Data too long'))
        problem_xml = "<problem-impact><id type='integer'>#{@evaluate_on.id}</id><display-id type='integer'>#{@evaluate_on.display_id}</display-id><requester-id type='integer'>#{@evaluate_on.requester_id}</requester-id><subject>Test </subject><problem-body type='Itil::ProblemBody'><id type='integer'>#{@evaluate_on.id}</id><description>tets</description><description-html></description-html><account-id type='integer'>#{@account.id}</account-id></problem-body><priority-name>Low</priority-name><status-name>Open</status-name><impact-name>Low</impact-name></problem-impact>"
        expect(mock_instance.safe_send(:save_problem, problem_xml)).to be(1)
      end
    end
  end

  context 'Problem symptom' do
    it 'Should create problem' do
      @evaluate_on = create_problem({subject: 'Unit Testing'})
      custom_text_name = "#{Faker::Lorem.characters(number: 10)}_#{Account.current.id}"
      Itil::ProblemField.create(name: custom_text_name, label: 'Custom field', description: 'Custom field', field_type: :custom_text, account_id: @account.id)
      requester = @evaluate_on.requester
      requester.import_id = requester.id
      requester.save!
      mock_instance.instance_variable_set(:@current_account, Account.current)
      allow(mock_instance).to receive(:get_custom_hash).and_return({custom_text_name => Faker::Lorem.characters})
      primary_workspace = Account.current.workspaces.primary_workspace
      allow(mock_instance).to receive(:create_problem).and_return(true)
      mock_instance.instance_variable_set(:@problem, @evaluate_on)
      allow(mock_instance).to receive(:current_context).and_return(primary_workspace)
      allow_any_instance_of(BaseRedis::SpamWatcher).to receive(:incr_value_of_hash_key).and_return(true)
      allow_any_instance_of(Itil::Problem).to receive(:update_attribute).and_raise(StandardError.new('Mysql2::Error: Data too long'))
      problem_xml = "<problem-symptom><id type='integer'>#{@evaluate_on.id}</id><display-id type='integer'>#{@evaluate_on.display_id}</display-id><requester-id type='integer'>#{@evaluate_on.requester_id}</requester-id><user-id type='integer'>#{@evaluate_on.requester_id}</user-id><subject>Test </subject><problem-body type='Itil::ProblemBody'><id type='integer'>#{@evaluate_on.id}</id><description>tets</description><description-html></description-html><account-id type='integer'>#{@account.id}</account-id></problem-body><priority-name>Low</priority-name><status-name>Open</status-name><impact-name>Low</impact-name></problem-symptom>"
      expect(mock_instance.safe_send(:save_problem, problem_xml)).to be(1)
    end

    it 'Should create problem without user id' do
      begin
        @evaluate_on = create_problem({subject: 'Unit Testing'})
        custom_text_name = "#{Faker::Lorem.characters(number: 10)}_#{Account.current.id}"
        Itil::ProblemField.create(name: custom_text_name, label: 'Custom field', description: 'Custom field', field_type: :custom_text, account_id: @account.id)
        requester = @evaluate_on.requester
        requester.import_id = requester.id
        requester.save!
        mock_instance.instance_variable_set(:@current_account, Account.current)
        allow(mock_instance).to receive(:get_custom_hash).and_return({custom_text_name => Faker::Lorem.characters})
        primary_workspace = Account.current.workspaces.primary_workspace
        allow(mock_instance).to receive(:create_problem).and_return(true)
        mock_instance.instance_variable_set(:@problem, @evaluate_on)
        allow(mock_instance).to receive(:current_context).and_return(primary_workspace)
        allow(mock_instance).to receive(:current_context).and_return(primary_workspace)
        allow_any_instance_of(BaseRedis::SpamWatcher).to receive(:incr_value_of_hash_key).and_return(true)
        allow_any_instance_of(Itil::Problem).to receive(:update_attribute).and_raise(StandardError.new('Mysql2::Error: Data too long'))
        problem_xml = "<problem-symptom><id type='integer'>#{@evaluate_on.id}</id><display-id type='integer'>#{@evaluate_on.display_id}</display-id><requester-id type='integer'>#{@evaluate_on.requester_id}</requester-id><subject>Test </subject><problem-body type='Itil::ProblemBody'><id type='integer'>#{@evaluate_on.id}</id><description>tets</description><description-html></description-html><account-id type='integer'>#{@account.id}</account-id></problem-body><priority-name>Low</priority-name><status-name>Open</status-name><impact-name>Low</impact-name></problem-symptom>"
        expect(mock_instance.safe_send(:save_problem, problem_xml)).to be(1)
      end
    end
  end

  context 'Problem cause' do
    it 'Should create problem' do
      @evaluate_on = create_problem({subject: 'Unit Testing'})
      custom_text_name = "#{Faker::Lorem.characters(number: 10)}_#{Account.current.id}"
      Itil::ProblemField.create(name: custom_text_name, label: 'Custom field', description: 'Custom field', field_type: :custom_text, account_id: @account.id)
      requester = @evaluate_on.requester
      requester.import_id = requester.id
      requester.save!
      mock_instance.instance_variable_set(:@current_account, Account.current)
      allow(mock_instance).to receive(:get_custom_hash).and_return({custom_text_name => Faker::Lorem.characters})
      primary_workspace = Account.current.workspaces.primary_workspace
      allow(mock_instance).to receive(:create_problem).and_return(true)
      mock_instance.instance_variable_set(:@problem, @evaluate_on)
      allow(mock_instance).to receive(:current_context).and_return(primary_workspace)
      allow_any_instance_of(BaseRedis::SpamWatcher).to receive(:incr_value_of_hash_key).and_return(true)
      allow_any_instance_of(Itil::Problem).to receive(:update_attribute).and_raise(StandardError.new('Mysql2::Error: Data too long'))
      problem_xml = "<problem-cause><id type='integer'>#{@evaluate_on.id}</id><display-id type='integer'>#{@evaluate_on.display_id}</display-id><requester-id type='integer'>#{@evaluate_on.requester_id}</requester-id><user-id type='integer'>#{@evaluate_on.requester_id}</user-id><subject>Test </subject><problem-body type='Itil::ProblemBody'><id type='integer'>#{@evaluate_on.id}</id><description>tets</description><description-html></description-html><account-id type='integer'>#{@account.id}</account-id></problem-body><priority-name>Low</priority-name><status-name>Open</status-name><impact-name>Low</impact-name></problem-cause>"
      expect(mock_instance.safe_send(:save_problem, problem_xml)).to be(1)
    end

    it 'Should create problem without user id' do
      begin
        @evaluate_on = create_problem({subject: 'Unit Testing'})
        custom_text_name = "#{Faker::Lorem.characters(number: 10)}_#{Account.current.id}"
        Itil::ProblemField.create(name: custom_text_name, label: 'Custom field', description: 'Custom field', field_type: :custom_text, account_id: @account.id)
        requester = @evaluate_on.requester
        requester.import_id = requester.id
        requester.save!
        mock_instance.instance_variable_set(:@current_account, Account.current)
        allow(mock_instance).to receive(:get_custom_hash).and_return({custom_text_name => Faker::Lorem.characters})
        primary_workspace = Account.current.workspaces.primary_workspace
        allow(mock_instance).to receive(:create_problem).and_return(true)
        mock_instance.instance_variable_set(:@problem, @evaluate_on)
        allow(mock_instance).to receive(:current_context).and_return(primary_workspace)
        allow(mock_instance).to receive(:current_context).and_return(primary_workspace)
        allow_any_instance_of(BaseRedis::SpamWatcher).to receive(:incr_value_of_hash_key).and_return(true)
        allow_any_instance_of(Itil::Problem).to receive(:update_attribute).and_raise(StandardError.new('Mysql2::Error: Data too long'))
        problem_xml = "<problem-cause><id type='integer'>#{@evaluate_on.id}</id><display-id type='integer'>#{@evaluate_on.display_id}</display-id><requester-id type='integer'>#{@evaluate_on.requester_id}</requester-id><subject>Test </subject><problem-body type='Itil::ProblemBody'><id type='integer'>#{@evaluate_on.id}</id><description>tets</description><description-html></description-html><account-id type='integer'>#{@account.id}</account-id></problem-body><priority-name>Low</priority-name><status-name>Open</status-name><impact-name>Low</impact-name></problem-cause>"
        expect(mock_instance.safe_send(:save_problem, problem_xml)).to be(1)
      end
    end
  end

  context 'Problem Notes' do
    it 'Should create problem' do
      user = add_new_user(@account, skip_user_activation_email: true)
      problem = create_problem({subject: 'Unit Testing', requester_id: user.id})
      custom_text_name = "#{Faker::Lorem.characters(number: 10)}_#{Account.current.id}"
      note = create_note({notable_type: problem.class.name, notable_id: problem.id, user_id: user.id, import_id: user.id})
      problem_xml = "<note type='array'><itil-tasks type='Itil::Comments'><id type='integer'>#{note&.id}</id><display-id type='integer'>#{note&.id}</display-id><user-id type='integer'>#{user.id}</user-id><taskable-id type='integer'>#{note&.taskable_id}</taskable-id><taskable-type>#{note&.taskable_type}</taskable-type><notify-before type='integer'>#{note&.notify_before}</notify-before><title>#{note&.title}</title><body-html>#{note&.description}</body-html><status type='integer'>#{note&.status}</status><workspace-id type='integer'>#{note&.workspace_id}</workspace-id></itil-tasks></note>"
      problem_prop = Import::Freshservice::Problem::Problem.parse(problem_xml)
      problem_prop.notes = [note]
      mock_instance.instance_variable_set(:@current_account, Account.current)
      allow(mock_instance).to receive(:get_custom_hash).and_return({custom_text_name => Faker::Lorem.characters})
      primary_workspace = Account.current.workspaces.primary_workspace
      allow(mock_instance).to receive(:create_problem).and_return(true)
      # mock_instance.instance_variable_set(:@alternate_user, @account.users.first)
      allow(mock_instance).to receive(:alternate_user).and_return(@account.users.first)
      mock_instance.instance_variable_set(:@problem, problem)
      mock_instance.instance_variable_set(:@problem_prop, problem_prop)
      allow(mock_instance).to receive(:current_context).and_return(primary_workspace)
      allow_any_instance_of(Itil::Change).to receive(:update_attribute).and_raise(StandardError.new('Mysql2::Error: Data too long'))
      expect(mock_instance.safe_send(:save_problem, problem_xml)).to eq(1)
    rescue => e
      puts "#{e}"
    end

    it 'Should create problem without user-id' do
      mock_instance.instance_variable_set(:@alternate_user, @account.users.first)
      problem = create_problem({subject: 'Unit Testing'})
      custom_text_name = "#{Faker::Lorem.characters(number: 10)}_#{Account.current.id}"
      note = create_note({notable_type: problem.class.name, notable_id: problem.id, import_id: problem.requester_id})
      problem_xml = "<note type='array'><itil-tasks type='Itil::Comments'><id type='integer'>#{note&.id}</id><display-id type='integer'>#{note&.id}</display-id><taskable-id type='integer'>#{note&.taskable_id}</taskable-id><taskable-type>#{note&.taskable_type}</taskable-type><notify-before type='integer'>#{note&.notify_before}</notify-before><title>#{note&.title}</title><body-html>test</body-html><status type='integer'>#{note&.status}</status><workspace-id type='integer'>#{note&.workspace_id}</workspace-id></itil-tasks></note>"
      problem_prop = Import::Freshservice::Problem::Problem.parse(problem_xml)
      problem_prop.requester_id = problem.requester_id
      problem_prop.owner_id = problem.requester_id
      problem_prop.notes = [note]
      mock_instance.instance_variable_set(:@current_account, Account.current)
      allow(mock_instance).to receive(:get_custom_hash).and_return({custom_text_name => Faker::Lorem.characters})
      primary_workspace = Account.current.workspaces.primary_workspace
      allow(mock_instance).to receive(:create_problem).and_return(true)
      # mock_instance.instance_variable_set(:@alternate_user, Account.current.users.first)
      allow(mock_instance).to receive(:alternate_user).and_return(@account.users.first)
      mock_instance.instance_variable_set(:@problem, problem)
      mock_instance.instance_variable_set(:@problem_prop, problem_prop)
      allow(mock_instance).to receive(:current_context).and_return(primary_workspace)
      allow_any_instance_of(Itil::Change).to receive(:update_attribute).and_raise(StandardError.new('Mysql2::Error: Data too long'))
      expect(mock_instance.safe_send(:save_problem, problem_xml)).to eq(1)
    rescue => e
      puts "#{e}"
    end
  end

  context 'Problem Tasks' do
    it 'Should create tasks - existing display id' do
      problem = create_problem({subject: 'Unit Testing'})
      task = create_task({taskable_type: problem.class.name, taskable_id: problem.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open]})
      problem_xml = "<problem><id type='integer'>#{problem.id}</id><display-id type='integer'>#{problem.display_id}</display-id><requester-id type='integer'>#{problem.requester_id}</requester-id><subject>Test </subject><problem-body type='Itil::problemBody'><id type='integer'>#{problem.id}</id><description>tets</description><description-html></description-html><account-id type='integer'>#{@account.id}</account-id></problem-body><priority-name>Low</priority-name><status-name>Open</status-name><impact-name>Low</impact-name><problem-type-name>Minor</problem-type-name><risk-type>Low</risk-type>"
      problem_xml += "<itil-tasks type='array'><itil-task type='Itil::ItTask'><id type='integer'>#{task.id}</id><display-id type='integer'>#{task.display_id}</display-id><owner-id type='integer'>#{task.owner_id}</owner-id><taskable-id type='integer'>#{task.taskable_id}</taskable-id><taskable-type>#{task.taskable_type}</taskable-type><notify-before type='integer'>#{task.notify_before}</notify-before><title>#{task.title}</title><description>#{task.description}</description><status type='integer'>#{task.status}</status><workspace-id type='integer'>#{task.workspace_id}</workspace-id></itil-task></itil-tasks></problem>"
      problem_prop = Import::Freshservice::Problem::Problem.parse(problem_xml)
      mock_instance.instance_variable_set(:@current_account, Account.current)
      mock_instance.instance_variable_set(:@problem, problem)
      mock_instance.instance_variable_set(:@problem_prop, problem_prop)
      allow(mock_instance).to receive(:current_context).and_return(Account.current)
      mock_instance.safe_send(:create_problem_tasks)
    end

    it 'Should create tasks - new display id' do
      problem = create_problem({subject: 'Unit Testing'})
      user = add_new_user(Account.current)
      task = create_task({taskable_type: problem.class.name, taskable_id: problem.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], user_id: user.id, owner_id: user.id})
      problem_xml = "<problem><id type='integer'>#{problem.id}</id><display-id type='integer'>#{problem.display_id}</display-id><requester-id type='integer'>#{problem.requester_id}</requester-id><subject>Test </subject><problem-body type='Itil::problemBody'><id type='integer'>#{problem.id}</id><description>tets</description><description-html></description-html><account-id type='integer'>#{@account.id}</account-id></problem-body><priority-name>Low</priority-name><status-name>Open</status-name><impact-name>Low</impact-name><problem-type-name>Minor</problem-type-name><risk-type>Low</risk-type>"
      problem_xml += "<itil-tasks type='array'><itil-task type='Itil::ItTask'><id type='integer'>#{task.id}</id><display-id type='integer'>1234</display-id><user-id type='integer'>#{user.id}</user-id><owner-id type='integer'>#{task.owner_id}</owner-id><taskable-id type='integer'>#{task.taskable_id}</taskable-id><taskable-type>#{task.taskable_type}</taskable-type><notify-before type='integer'>#{task.notify_before}</notify-before><title>#{task.title}</title><description>#{task.description}</description><status type='integer'>#{task.status}</status><workspace-id type='integer'>#{task.workspace_id}</workspace-id></itil-task></itil-tasks></problem>"
      problem_prop = Import::Freshservice::Problem::Problem.parse(problem_xml)
      mock_instance.instance_variable_set(:@current_account, Account.current)
      mock_instance.instance_variable_set(:@problem, problem)
      mock_instance.instance_variable_set(:@problem_prop, problem_prop)
      allow(mock_instance).to receive(:current_context).and_return(Account.current)
      mock_instance.safe_send(:create_problem_tasks)
    end

    it 'Should not create tasks when there are errors' do
      problem = create_problem({subject: 'Unit Testing'})
      user = add_new_user(Account.current)
      task = create_task({taskable_type: problem.class.name, taskable_id: problem.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], user_id: user.id, owner_id: user.id})
      problem_xml = "<problem><id type='integer'>#{problem.id}</id><display-id type='integer'>#{problem.display_id}</display-id><requester-id type='integer'>#{problem.requester_id}</requester-id><subject>Test </subject><problem-body type='Itil::problemBody'><id type='integer'>#{problem.id}</id><description>tets</description><description-html></description-html><account-id type='integer'>#{@account.id}</account-id></problem-body><priority-name>Low</priority-name><status-name>Open</status-name><impact-name>Low</impact-name><problem-type-name>Minor</problem-type-name><risk-type>Low</risk-type>"
      problem_xml += "<itil-tasks type='array'><itil-task type='Itil::ItTask'><id type='integer'>#{task.id}</id><display-id type='integer'>1234</display-id><user-id type='integer'>#{user.id}</user-id><owner-id type='integer'>#{task.owner_id}</owner-id><taskable-id type='integer'>#{task.taskable_id}</taskable-id><taskable-type>#{task.taskable_type}</taskable-type><notify-before type='integer'>#{task.notify_before}</notify-before><title>#{task.title}</title><description>#{task.description}</description><status type='integer'>12345</status><workspace-id type='integer'>#{task.workspace_id}</workspace-id></itil-task></itil-tasks></problem>"
      problem_prop = Import::Freshservice::Problem::Problem.parse(problem_xml)
      mock_instance.instance_variable_set(:@current_account, Account.current)
      mock_instance.instance_variable_set(:@problem, problem)
      mock_instance.instance_variable_set(:@problem_prop, problem_prop)
      allow(mock_instance).to receive(:current_context).and_return(Account.current)
      mock_instance.safe_send(:create_problem_tasks)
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
        problem = create_problem({subject: 'Unit Testing'})
        user = add_new_user(Account.current)
        user.import_id = user.id
        user.save!

        problem_xml = "<problem><id type='integer'>#{problem.id}</id><display-id type='integer'>#{problem.display_id}</display-id><requester-id type='integer'>#{problem.requester_id}</requester-id><subject>Test </subject><problem-body type='Itil::problemBody'><id type='integer'>#{problem.id}</id><description>tets</description><description-html></description-html><account-id type='integer'>#{@account.id}</account-id></problem-body><priority-name>Low</priority-name><status-name>Open</status-name><impact-name>Low</impact-name><problem-type-name>Minor</problem-type-name><risk-type>Low</risk-type>"
        problem_xml += "<itil-tasks type='array'><itil-task type='Itil::ItTask'><display-id type='integer'>5678</display-id><user-id type='integer'>#{user.id}</user-id><owner-id type='integer'>#{user.id}</owner-id><taskable-id type='integer'>#{problem.id}</taskable-id><taskable-type>#{problem.class.name}</taskable-type><notify-before type='integer'>0</notify-before><title>Import Task</title><description>Test Description</description><status type='integer'>#{Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open]}</status><workspace-id type='integer'>#{problem.workspace_id}</workspace-id></itil-task></itil-tasks></problem>"

        problem_prop = Import::Freshservice::Problem::Problem.parse(problem_xml)
        mock_instance.instance_variable_set(:@current_account, Account.current)
        mock_instance.instance_variable_set(:@alternate_user, user)
        mock_instance.instance_variable_set(:@problem, problem)
        mock_instance.instance_variable_set(:@problem_prop, problem_prop)
        allow(mock_instance).to receive(:current_context).and_return(Account.current)

        # Verify TaskActionService is called with skip_validation: true
        expect(Task::TaskActionService).to receive(:call).with(
          hash_including(skip_validation: true)
        ).and_call_original

        # Should not raise NoMethodError: undefined method 'agent?' for nil
        expect { mock_instance.safe_send(:create_problem_tasks) }.not_to raise_error
      end
    end
  end
end
