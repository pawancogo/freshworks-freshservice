# frozen_string_literal: true
require 'spec_helper'
RSpec.describe Import::Services::Release do
  include Itil::AdminHelper

  before(:each) do
    account = Account.current
    @user = User.first.make_current
    responder = FactoryBot.build(:user, account: account, email: Faker::Internet.email, active: true)
    responder.save
    @custom_field = create_custom_field('release', {field_type: 'custom_text', workspace_id: 1 })
    time = Time.now.in_time_zone
    @release_association_attr = {user_id: @user.id, description: Faker::Lorem.paragraph}
    @params = {
      release_params: {requester_id: @user.id, subject: Faker::Lorem.sentence, status: 5, priority: 1, import_id: 1, responder_id: responder.id,
                       created_at: (time - 5.days).to_s, planned_start_date: (time - 3.days).to_s, planned_end_date: (time + 2.days).to_s,
                       work_start_date: (time - 2.days).to_s, work_end_date: (time + 3.days).to_s,
                       release_body_attributes: {description_html: @release_association_attr[:description]},
                       release_state_attr: {assigned_at: (time - 4.days).to_s},
                       build_plan_attributes: @release_association_attr,
                       test_plan_attributes: @release_association_attr,
      },
      custom_fields_params: {@custom_field.name => Faker::Lorem.word}
    }
    Workspace.current.clear_problem_fields_from_cache
  end

  it 'should create release, with all basic fields' do
    allow(Itil::ReleaseField).to receive_message_chain(:where, :workspace_fields, :visible).and_return([@custom_field])
    allow(Itil::ReleaseField).to receive_message_chain(:where, :public_send, :visible, :includes).and_return([@custom_field])
    import_release = Import::Services::Release.new(@params)
    result = import_release.create_release

    expect(result).to be_an(Itil::Release)
    assert_equal(@params[:release_params][:subject], result.subject)
    assert_equal(@params[:release_params][:status], result.status)
    assert_equal(@params[:release_params][:requester_id], result.requester_id)
    assert_equal(result.release_state.assigned_at.to_s, @params[:release_params][:release_state_attr][:assigned_at].to_s)
    assert_equal(result.release_state.release_id, result.id)
    assert_equal(result.additional_data[@custom_field.column_name], @params[:custom_fields_params][@custom_field.name])
    %w(build_plan test_plan).each do |attr|
      assert_equal(result.send(attr).release_id, result.id)
      assert_equal(result.send(attr).user_id, @user.id)
      assert_equal(result.send(attr).description, @release_association_attr[:description])
    end
  end

  it 'should truncate data to 255 chars, if Mysql2::Error: Data too long exception raised' do
    @params[:custom_fields_params][@custom_field.name] = Faker::Lorem.paragraph_by_chars(number: 256)

    allow(Itil::ReleaseField).to receive_message_chain(:where, :workspace_fields, :visible).and_return([@custom_field])
    allow(Itil::ReleaseField).to receive_message_chain(:where, :public_send, :visible, :includes).and_return([@custom_field])
    import_release = Import::Services::Release.new(@params)
    result = import_release.create_release

    expect(result).to be_an(Itil::Release)
    assert_equal(@params[:release_params][:subject], result.subject)
    assert_equal(@params[:release_params][:status], result.status)
    assert_equal(@params[:release_params][:requester_id], result.requester_id)
    assert_equal(result.release_state.assigned_at.to_s, @params[:release_params][:release_state_attr][:assigned_at].to_s)
    assert_equal(result.release_state.release_id, result.id)
    assert_equal(result.additional_data[@custom_field.column_name].size, 255)
    %w(build_plan test_plan).each do |attr|
      assert_equal(result.send(attr).release_id, result.id)
      assert_equal(result.send(attr).user_id, @user.id)
      assert_equal(result.send(attr).description, @release_association_attr[:description])
    end
  end

  it 'Should not affect Release creation and other associations creation, when custom field saving raises exception' do
    allow_any_instance_of(Itil::Release).to receive(:update_attribute).and_raise(ActiveRecord::RecordNotSaved, "Record not saved")
    allow(Itil::ReleaseField).to receive_message_chain(:where, :workspace_fields, :visible).and_return([@custom_field])
    import_release = Import::Services::Release.new(@params)
    result = import_release.create_release

    expect(result).to be_an(Itil::Release)
    assert_equal(@params[:release_params][:subject], result.subject)
    assert_equal(@params[:release_params][:status], result.status)
    assert_equal(@params[:release_params][:requester_id], result.requester_id)
    assert_equal(result.release_state.assigned_at.to_s, @params[:release_params][:release_state_attr][:assigned_at].to_s)
    assert_equal(result.release_state.release_id, result.id)
    assert_equal(result.additional_data[@custom_field.column_name], nil)
    %w(build_plan test_plan).each do |attr|
      assert_equal(result.send(attr).release_id, result.id)
      assert_equal(result.send(attr).user_id, @user.id)
      assert_equal(result.send(attr).description, @release_association_attr[:description])
    end
  end

  it 'Should not affect Release creation, when any association failed to create' do
    allow_any_instance_of(Itil::BuildPlan).to receive(:save).and_raise(ActiveRecord::RecordNotSaved, "Record not saved")
    allow(Itil::ReleaseField).to receive_message_chain(:where, :workspace_fields, :visible).and_return([@custom_field])
    allow(Itil::ReleaseField).to receive_message_chain(:where, :public_send, :visible, :includes).and_return([@custom_field])
    import_release = Import::Services::Release.new(@params)
    result = import_release.create_release

    expect(result).to be_an(Itil::Release)
    assert_equal(@params[:release_params][:subject], result.subject)
    assert_equal(@params[:release_params][:status], result.status)
    assert_equal(@params[:release_params][:requester_id], result.requester_id)
    assert_equal(result.release_state.assigned_at.to_s, @params[:release_params][:release_state_attr][:assigned_at].to_s)
    assert_equal(result.release_state.release_id, result.id)
    assert_equal(result.additional_data[@custom_field.column_name], @params[:custom_fields_params][@custom_field.name])
    expect(result.build_plan.id).to be_nil
  end

  it 'Should use :import_id as :display_id, if not exist' do
    @params[:release_params][:import_id] = 25
    import_release = Import::Services::Release.new(@params)
    result = import_release.create_release
    assert_equal(result.display_id, @params[:release_params][:import_id])
  end

  it 'should return false, if release save failed' do
    allow_any_instance_of(Itil::Release).to receive(:save_itil_module!).and_raise(ActiveRecord::RecordNotSaved, "Record not saved")
    import_release = Import::Services::Release.new(@params)
    result = import_release.create_release
    expect(result).to be_nil
  end
end
