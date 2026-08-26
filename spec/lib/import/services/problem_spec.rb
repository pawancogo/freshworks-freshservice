# frozen_string_literal: true
require 'spec_helper'
RSpec.describe Import::Services::Problem do
  include Itil::AdminHelper

  before(:each) do
    account = Account.current
    @user = User.first.make_current
    responder = FactoryBot.build(:user, account: account, email: Faker::Internet.email, active: true)
    responder.save
    @custom_field = create_custom_field('problem', {field_type: 'custom_text', workspace_id: 1 })
    time = Time.now.in_time_zone
    @problem_association_attr = {user_id: @user.id, description: Faker::Lorem.paragraph}
    @params = {
      problem_params: {requester_id: @user.id, subject: Faker::Lorem.sentence, status: 3, priority: 1, import_id: 1, group_id: nil, responder_id: responder.id,
                       created_at: (time - 1.day).to_s, due_by: (time + 1.day).to_s, problem_body_attributes: {description_html: @problem_association_attr[:description]},
                       workspace_id: account.workspaces.last.id, skip_closure_rules: true,
                       problem_state_attr: {assigned_at: (time - 5.hours).to_s, closed_at: (time - 2.hours).to_s},
                       problem_cause_attributes: @problem_association_attr,
                       problem_impact_attributes: @problem_association_attr,
                       problem_symptom_attributes: @problem_association_attr
      },
      custom_fields_params: {@custom_field.name => Faker::Lorem.word}
    }
    Workspace.current.clear_problem_fields_from_cache
  end

  it 'should create problem, with all basic fields' do
    allow(Itil::ProblemField).to receive_message_chain(:where, :workspace_fields, :visible).and_return([@custom_field])
    allow(Itil::ProblemField).to receive_message_chain(:where, :public_send, :visible, :includes).and_return([@custom_field])
    import_problem = Import::Services::Problem.new(@params)
    result = import_problem.create_problem

    expect(result).to be_an(Itil::Problem)
    assert_equal(@params[:problem_params][:subject], result.subject)
    assert_equal(@params[:problem_params][:status], result.status)
    assert_equal(@params[:problem_params][:due_by].to_s, result.due_by.to_s)
    assert_equal(@params[:problem_params][:requester_id], result.requester_id)
    assert_equal(result.problem_state.closed_at.to_s, @params[:problem_params][:problem_state_attr][:closed_at].to_s)
    assert_equal(result.problem_state.assigned_at.to_s, @params[:problem_params][:problem_state_attr][:assigned_at].to_s)
    assert_equal(result.problem_state.problem_id, result.id)
    assert_equal(result.additional_data[@custom_field.column_name], @params[:custom_fields_params][@custom_field.name])
    %w(problem_cause problem_impact problem_symptom).each do |attr|
      assert_equal(result.send(attr).problem_id, result.id)
      assert_equal(result.send(attr).user_id, @user.id)
      assert_equal(result.send(attr).description, @problem_association_attr[:description])
    end
  end

  it 'should truncate data to 255 chars, if Mysql2::Error: Data too long exception raised' do
    @params[:custom_fields_params][@custom_field.name] = Faker::Lorem.paragraph_by_chars(number: 256)

    allow(Itil::ProblemField).to receive_message_chain(:where, :workspace_fields, :visible).and_return([@custom_field])
    allow(Itil::ProblemField).to receive_message_chain(:where, :public_send, :visible, :includes).and_return([@custom_field])
    import_problem = Import::Services::Problem.new(@params)
    result = import_problem.create_problem

    expect(result).to be_an(Itil::Problem)
    assert_equal(@params[:problem_params][:subject], result.subject)
    assert_equal(@params[:problem_params][:status], result.status)
    assert_equal(@params[:problem_params][:due_by].to_s, result.due_by.to_s)
    assert_equal(@params[:problem_params][:requester_id], result.requester_id)
    assert_equal(result.problem_state.closed_at.to_s, @params[:problem_params][:problem_state_attr][:closed_at].to_s)
    assert_equal(result.problem_state.assigned_at.to_s, @params[:problem_params][:problem_state_attr][:assigned_at].to_s)
    assert_equal(result.problem_state.problem_id, result.id)
    assert_equal(result.additional_data[@custom_field.column_name].size, 255)
    %w(problem_cause problem_impact problem_symptom).each do |attr|
      assert_equal(result.send(attr).problem_id, result.id)
      assert_equal(result.send(attr).user_id, @user.id)
      assert_equal(result.send(attr).description, @problem_association_attr[:description])
    end
  end

  it 'Should not affect Problem creation and other associations creation, when custom field saving raises exception' do
    allow(Itil::ProblemField).to receive_message_chain(:where, :workspace_fields, :visible).and_return([@custom_field])
    allow_any_instance_of(Itil::Problem).to receive(:update_attribute).and_raise(ActiveRecord::RecordNotSaved, "Record not saved")
    import_problem = Import::Services::Problem.new(@params)
    result = import_problem.create_problem

    expect(result).to be_an(Itil::Problem)
    assert_equal(@params[:problem_params][:subject], result.subject)
    assert_equal(@params[:problem_params][:status], result.status)
    assert_equal(@params[:problem_params][:due_by].to_s, result.due_by.to_s)
    assert_equal(@params[:problem_params][:requester_id], result.requester_id)
    assert_equal(result.problem_state.closed_at.to_s, @params[:problem_params][:problem_state_attr][:closed_at].to_s)
    assert_equal(result.problem_state.assigned_at.to_s, @params[:problem_params][:problem_state_attr][:assigned_at].to_s)
    assert_equal(result.problem_state.problem_id, result.id)
    assert_equal(result.additional_data[@custom_field.column_name], nil)
    %w(problem_cause problem_impact problem_symptom).each do |attr|
      assert_equal(result.send(attr).problem_id, result.id)
      assert_equal(result.send(attr).user_id, @user.id)
      assert_equal(result.send(attr).description, @problem_association_attr[:description])
    end
  end

  it 'Should not affect Problem creation, when any association failed to create' do
    allow(Itil::ProblemField).to receive_message_chain(:where, :workspace_fields, :visible).and_return([@custom_field])
    allow(Itil::ProblemField).to receive_message_chain(:where, :public_send, :visible, :includes).and_return([@custom_field])
    allow_any_instance_of(Itil::ProblemCause).to receive(:save).and_raise(ActiveRecord::RecordNotSaved, "Record not saved")
    import_problem = Import::Services::Problem.new(@params)
    result = import_problem.create_problem

    expect(result).to be_an(Itil::Problem)
    assert_equal(@params[:problem_params][:subject], result.subject)
    assert_equal(@params[:problem_params][:status], result.status)
    assert_equal(@params[:problem_params][:due_by].to_s, result.due_by.to_s)
    assert_equal(@params[:problem_params][:requester_id], result.requester_id)
    assert_equal(result.problem_state.closed_at.to_s, @params[:problem_params][:problem_state_attr][:closed_at].to_s)
    assert_equal(result.problem_state.assigned_at.to_s, @params[:problem_params][:problem_state_attr][:assigned_at].to_s)
    assert_equal(result.problem_state.problem_id, result.id)
    assert_equal(result.additional_data[@custom_field.column_name], @params[:custom_fields_params][@custom_field.name])
    expect(result.problem_cause.id).to be_nil
  end

  it 'Should use :import_id as :display_id, if not exist' do
    @params[:problem_params][:import_id] = 25
    import_problem = Import::Services::Problem.new(@params)
    result = import_problem.create_problem
    assert_equal(result.display_id, @params[:problem_params][:import_id])
  end

  it 'should return false, if problem save failed' do
    allow_any_instance_of(Itil::Problem).to receive(:save_itil_module!).and_raise(ActiveRecord::RecordNotSaved, "Record not saved")
    import_problem = Import::Services::Problem.new(@params)
    result = import_problem.create_problem
    expect(result).to be_nil
  end
end
