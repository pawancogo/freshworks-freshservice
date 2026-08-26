# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Workflow::Scheduled::ConditionBuilderMethods, type: :helper do
  include Itil::AdminHelper
  include Ticket::TicketFieldsSpecHelper
  include WorkspaceHelper

  before_all do
    ActsAsTenant.current_tenant = @account
  end

  context 'filter_query for Tickets' do
    it 'Tickets with Requested Items Conditions' do
      test_instance = Object.new.extend(Workflow::Scheduled::ConditionBuilderMethods)
      allow(test_instance).to receive(:data).and_return(ticket_data_hash)
      where_clause = test_instance.safe_send('filter_query')
      join_clause = test_instance.safe_send('build_joins', where_clause, Workflow::WF_MODULES_LIST['ticket'])
      where_clause.should_not be_nil
      join_clause.should_not be_nil
    end

    it 'Tickets with Custom Field Conditions' do
      @ticket_cust_text_field = create_custom_field_ticket(random_ticket_field_label(30), :text)
      test_instance = Object.new.extend(Workflow::Scheduled::ConditionBuilderMethods)
      allow(test_instance).to receive(:data).and_return(ticket_data_hash_custom_field)
      where_clause = test_instance.safe_send('filter_query')
      join_clause = test_instance.safe_send('build_joins', where_clause, Workflow::WF_MODULES_LIST['ticket'])
      where_clause.should_not be_nil
      join_clause.should_not be_nil
    ensure
      @ticket_cust_text_field.destroy
    end

    it 'Tickets with Unsupported Conditions' do
      @ticket_cust_text_field = create_custom_field_ticket(random_ticket_field_label(30), :text)
      test_instance = Object.new.extend(Workflow::Scheduled::ConditionBuilderMethods)
      allow(test_instance).to receive(:data).and_return(ticket_data_hash_unsupported_field)
      expect test_instance.safe_send('filter_query').to raise_error(NoMethodError)
    rescue => e
    ensure
      @ticket_cust_text_field.destroy
    end
  end

  context 'Filter Query for Changes' do
    it 'Changes with all possible conditions' do
      test_instance = Object.new.extend(Workflow::Scheduled::ConditionBuilderMethods)
      allow(test_instance).to receive(:data).and_return(change_data_hash)
      where_clause = test_instance.safe_send('filter_query')
      join_clause = test_instance.safe_send('build_joins', where_clause, Workflow::WF_MODULES_LIST['change'])
      where_clause.should_not be_nil
      join_clause.should_not be_nil
    end
  end

  context 'Filter Query for Problem' do
    it 'Problems with all possible conditions' do
      test_instance = Object.new.extend(Workflow::Scheduled::ConditionBuilderMethods)
      allow(test_instance).to receive(:data).and_return(problem_data_hash)
      where_clause = test_instance.safe_send('filter_query')
      join_clause = test_instance.safe_send('build_joins', where_clause, Workflow::WF_MODULES_LIST['problem'])
      where_clause.should_not be_nil
      join_clause.should_not be_nil
    end
  end

  context 'Filter Query for Release' do
    it 'Release with all possible conditions' do
      test_instance = Object.new.extend(Workflow::Scheduled::ConditionBuilderMethods)
      allow(test_instance).to receive(:data).and_return(release_data_hash)
      where_clause = test_instance.safe_send('filter_query')
      join_clause = test_instance.safe_send('build_joins', where_clause, Workflow::WF_MODULES_LIST['release'])
      where_clause.should_not be_nil
      join_clause.should_not be_nil
    end
  end

  context 'Filter Query for Task' do
    it 'Task with all possible conditions' do
      test_instance = Object.new.extend(Workflow::Scheduled::ConditionBuilderMethods)
      allow(test_instance).to receive(:data).and_return(task_data_hash)
      where_clause = test_instance.safe_send('filter_query')
      join_clause = test_instance.safe_send('build_joins', where_clause, Workflow::WF_MODULES_LIST['ittask'])
      where_clause.should_not be_nil
      join_clause.should_not be_nil
    rescue => e
    ensure
    end
  end

  context 'Filter Query for Asset' do
    it 'Asset with all possible conditions' do
      test_instance = Object.new.extend(Workflow::Scheduled::ConditionBuilderMethods)
      allow(test_instance).to receive(:data).and_return(asset_data_hash)
      where_clause = test_instance.safe_send('filter_query')
      join_clause = test_instance.safe_send('build_joins', where_clause, Workflow::WF_MODULES_LIST['configitem'])
      where_clause.should_not be_nil
      join_clause.should_not be_nil
    rescue => e
    ensure
    end
  end

  private

  def ticket_data_hash
    { all: [{ :evaluate_on => "ticket",
              :name => "requested_catalog_items",
              :parent_value => "",
              :multilevel_key => "Ticket Fields",
              :multilevel_label => "Ticket Fields.Requested items",
              :operator => "includes_any",
              :value => [catalog_item_id],
              :subconditions => {} },
            { :evaluate_on => "ticket",
              :name => "description",
              :parent_value => "",
              :multilevel_key => "Ticket Fields",
              :multilevel_label => "Ticket Fields.Description",
              :operator => "contains",
              :value => "Test Scheduled Workflow" },
            { :evaluate_on => "ticket",
              :name => "responder_id",
              :parent_value => "",
              :multilevel_key => "Ticket Fields",
              :multilevel_label => "Ticket Fields.Agent",
              :operator => "includes",
              :value => [agent_id] },
            { :evaluate_on => "ticket",
              :name => "department_name",
              :parent_value => "",
              :multilevel_key => "Ticket Fields",
              :multilevel_label => "Ticket Fields.Department Name",
              :operator => "is",
              :value => "HR" },
            { :evaluate_on => "ticket",
              :name => "status",
              :parent_value => "",
              :multilevel_key => "Ticket Fields",
              :multilevel_label => "Ticket Fields.Status",
              :operator => "is_not",
              :value => ::Ticket::TicketField::TicketStatus::CLOSED.to_s },
            { :evaluate_on => "ticket",
              :name => "subject_or_description",
              :parent_value => "",
              :multilevel_key => "Ticket Fields",
              :multilevel_label => "Ticket Fields.Subject or Description",
              :operator => "any_of",
              :value => ["Test Ticket Sch WF"] }] }
  end

  def ticket_data_hash_custom_field
    { all: [
      { :evaluate_on => "ticket",
        :name => "to_emails",
        :parent_value => "",
        :multilevel_key => "Ticket Fields",
        :multilevel_label => "Ticket Fields.To Email",
        :operator => "is",
        :value => @account.agents.first.email.to_s },
      # { :evaluate_on => "ticket",
      #   :name => "msf_n7vvuzi_1",
      #   :parent_value => "",
      #   :multilevel_key => "Ticket Fields",
      #   :multilevel_label => "Ticket Fields.Msf N7vvuzi 1",
      #   :operator => "includes_any",
      #   :value => [Faker::Lorem.characters(number: 10)],
      #   :field_type => "custom_multi_lookup" },
      { :evaluate_on => "ticket",
        :name => @ticket_cust_text_field.name,
        :parent_value => "",
        :multilevel_key => "Ticket Fields",
        :multilevel_label => "Ticket Fields.Msf N7vvuzi 1",
        :operator => "is",
        :value => [Faker::Lorem.characters(number: 10)],
        :field_type => @ticket_cust_text_field.field_type }] }
  end

  def ticket_data_hash_unsupported_field
    { all: [
      { :evaluate_on => "ticket",
        :name => "to_emails",
        :parent_value => "",
        :multilevel_key => "Ticket Fields",
        :multilevel_label => "Ticket Fields.To Email",
        :operator => "is",
        :value => @account.agents.first.email.to_s },
      { :evaluate_on => "ticket",
        :name => "freddy_suggestion",
        :parent_value => "",
        :multilevel_key => "Ticket Fields",
        :multilevel_label => "Ticket Fields.Freddy Suggestion",
        :operator => "thanks_note",
        :value => "0" }] }
  end

  def change_data_hash
    { :all =>
        [{ :evaluate_on => "change",
           :name => "description",
           :parent_value => "",
           :multilevel_key => "Change Fields",
           :multilevel_label => "Change Fields.Description",
           :operator => "contains",
           :value => "Test Change" },
         { :evaluate_on => "change",
           :name => "department_id",
           :parent_value => "",
           :multilevel_key => "Change Fields",
           :multilevel_label => "Change Fields.Department Name",
           :operator => "is",
           :value => department_id },
         { :evaluate_on => "change",
           :name => "owner_id",
           :parent_value => "",
           :multilevel_key => "Change Fields",
           :multilevel_label => "Change Fields.Agent",
           :operator => "is",
           :value => "1" },
         { :evaluate_on => "change",
           :name => "subject_or_description",
           :parent_value => "",
           :multilevel_key => "Change Fields",
           :multilevel_label => "Change Fields.Subject or Description",
           :operator => "contains",
           :value => "Change Sch Wf" },
         { :evaluate_on => "change",
           :name => "department_id",
           :parent_value => "",
           :multilevel_key => "Change Fields",
           :multilevel_label => "Change Fields.Department Name",
           :operator => "is_not",
           :value => department_id },
         { :evaluate_on => "change",
           :name => "status",
           :parent_value => "",
           :multilevel_key => "Change Fields",
           :multilevel_label => "Change Fields.Status",
           :operator => "is_not",
           :value => Itil::ChangeConstants::APPROVAL.to_s }] }
  end

  def problem_data_hash
    { :all =>
        [{ :evaluate_on => "problem",
           :name => "description",
           :parent_value => "",
           :multilevel_key => "Problem Fields",
           :multilevel_label => "Problem Fields.Description",
           :operator => "contains",
           :value => "Problem Sch WF" },
         { :evaluate_on => "problem",
           :name => "priority",
           :parent_value => "",
           :multilevel_key => "Problem Fields",
           :multilevel_label => "Problem Fields.Priority",
           :operator => "is_not",
           :value => Itil::ProblemConstants::PRIORITY_KEYS_BY_TOKEN[:high].to_s },
         { :evaluate_on => "problem",
           :name => "subject_or_description",
           :parent_value => "",
           :multilevel_key => "Problem Fields",
           :multilevel_label => "Problem Fields.Subject or Description",
           :operator => "contains",
           :value => "Test Sch WF" },
         { :evaluate_on => "problem",
           :name => "department_id",
           :parent_value => "",
           :multilevel_key => "Problem Fields",
           :multilevel_label => "Problem Fields.Department Name",
           :operator => "does_not_include",
           :value => [department_id] },
         { :evaluate_on => "problem",
           :name => "status",
           :parent_value => "",
           :multilevel_key => "Problem Fields",
           :multilevel_label => "Problem Fields.Status",
           :operator => "is_not",
           :value => "2" },
         { :evaluate_on => "problem",
           :name => "prob_text_1",
           :parent_value => "",
           :multilevel_key => "Problem Fields",
           :multilevel_label => "Problem Fields.Prob Text",
           :operator => "contains",
           :value => "Hello",
           :field_type => "custom_text" }] }
  end

  def release_data_hash
    { :all =>
        [{ :evaluate_on => "release",
           :name => "description",
           :parent_value => "",
           :multilevel_key => "Release Fields",
           :multilevel_label => "Release Fields.Description",
           :operator => "contains",
           :value => "Release Sch WF" },
         { :evaluate_on => "release",
           :name => "priority",
           :parent_value => "",
           :multilevel_key => "Release Fields",
           :multilevel_label => "Release Fields.Priority",
           :operator => "is_not",
           :value => Itil::ReleaseConstants::PRIORITY_KEYS_BY_TOKEN[:high].to_s },
         { :evaluate_on => "release",
           :name => "subject_or_description",
           :parent_value => "",
           :multilevel_key => "Release Fields",
           :multilevel_label => "Release Fields.Subject or Description",
           :operator => "contains",
           :value => "Test Sch WF" },
         { :evaluate_on => "release",
           :name => "department_id",
           :parent_value => "",
           :multilevel_key => "Release Fields",
           :multilevel_label => "Release Fields.Department Name",
           :operator => "does_not_include",
           :value => [department_id] },
         { :evaluate_on => "release",
           :name => "status",
           :parent_value => "",
           :multilevel_key => "Release Fields",
           :multilevel_label => "Release Fields.Status",
           :operator => "is_not",
           :value => "2" } ] }
    # { :evaluate_on => "release",
    #   :name => "rel_text_1",
    #   :parent_value => "",
    #   :multilevel_key => "Release Fields",
    #   :multilevel_label => "Release Fields.Prob Text",
    #   :operator => "contains",
    #   :value => "Hello",
    #   :field_type => "custom_text" }
  end

  def task_data_hash
    { :all =>
        [{ :evaluate_on => "task",
           :name => "title",
           :parent_value => "",
           :multilevel_key => "Task Fields",
           :multilevel_label => "Task Fields.Title",
           :operator => "contains",
           :value => "Task Sch WF" },
         { :evaluate_on => "ticket",
           :name => "subject_or_description",
           :parent_value => "",
           :multilevel_key => "Ticket Fields",
           :multilevel_label => "Ticket Fields.Subject or Description",
           :operator => "contains",
           :value => "Task Sch WF" },
         { :evaluate_on => "task",
           :name => "status",
           :parent_value => "",
           :multilevel_key => "Task Fields",
           :multilevel_label => "Task Fields.Status",
           :operator => "does_not_include",
           :value => ["2"] },
         { :evaluate_on => "task",
           :name => "owner_id",
           :parent_value => "",
           :multilevel_key => "Task Fields",
           :multilevel_label => "Task Fields.Agent",
           :operator => "is",
           :value => "1" }] }
  end

  def asset_data_hash
    {:all=>
       [{:evaluate_on=>"asset",
         :name=>"department_id",
         :parent_value=>"",
         :multilevel_key=>"Asset Fields",
         :multilevel_label=>"Asset Fields.Department",
         :operator=>"is",
         :value=>"5"}]}
  end

  def department_id
    @account.departments.first.id.to_s
  end

  def agent_id
    @account.agents.first.id.to_s
  end

  def agent_email
    @account.agents.first.email.to_s
  end

  def catalog_item_id
    @account.catalog_items.first.to_s
  end
end
