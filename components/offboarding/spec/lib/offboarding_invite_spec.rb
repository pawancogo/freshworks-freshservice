# frozen_string_literal: true

require 'spec_helper'
require 'sidekiq/testing'
require_relative '../offboarding_helper'

RSpec.describe OffboardingInvite do
  include EmployeeOnboardingHelper
  include OffboardingHelper

  before do
    @account = @account.make_current
    @user.make_current
  end

  before_all do
    ActsAsTenant.current_tenant = @account
    @user = create_dummy_customer
    @user.make_current
  end

  it 'uses default email config' do
    @test_object = Object.new.extend(OffboardingInvite)
    actors_info = { 2 => {email: 'grover.bahringer@hirthe.name', name: ''} }

    allow(@test_object).to receive(:asset_form).and_return(@account.offboarding_asset_form)

    email_notification = @account.email_notifications.where(notification_type: 1501).first

    allow_any_instance_of(Offboarding::AssetForm).to receive(:email_template).and_return(email_notification)

    form = @account.employee_offboarding_form.actor_form
    form_data = construct_form_data(form.fields)
    @offboarding_request = create_offboarding_request(form_data.to_json)

    allow(@offboarding_request).to receive(:get_actors_info).and_return(actors_info)

    expect(Offboarding::StakeholderNotifier).to(
      receive(:send_with_sidekiq).with(
        :send_invite,
        hash_including(
          from_email: @account.primary_email_config.friendly_email,
          email_config: @account.primary_email_config
        )
      )
    )

    @test_object.send_email_invite(@offboarding_request, [2])
  end

  it 'returns when actors are blank' do
    @test_object = Object.new.extend(OffboardingInvite)
    off_req = double('OffReq')
    expect(Offboarding::StakeholderNotifier).not_to receive(:send_with_sidekiq)
    @test_object.send_email_invite(off_req, [])
  end

  it 'does nothing when actors_info is blank' do
    @test_object = Object.new.extend(OffboardingInvite)
    form = @account.employee_offboarding_form.actor_form
    form_data = construct_form_data(form.fields)
    off_req = create_offboarding_request(form_data.to_json)
    allow(off_req).to receive(:account).and_return(@account)
    allow(@test_object).to receive(:preload_lookup_fields)
    allow(off_req).to receive(:placeholders_hash).and_return({})
    allow(off_req).to receive(:get_actors_info).and_return(nil)
    expect(Offboarding::StakeholderNotifier).not_to receive(:send_with_sidekiq)
    @test_object.send_email_invite(off_req, [2])
  end

  it 'uses fetch_from_email when from_email is present and sends delegatee invite when allowed' do
    @test_object = Object.new.extend(OffboardingInvite)
    allow(@test_object).to receive(:asset_form).and_return(@account.offboarding_asset_form)
    allow(@test_object).to receive(:account).and_return(@account)
    email_notification = @account.email_notifications.where(notification_type: 1501).first
    # build a fake template with options set (from_email path)
    allow(email_notification).to receive(:options).and_return({ from_email: 123, workspace_id: Workspace.primary_workspace_display_id })
    allow_any_instance_of(Offboarding::AssetForm).to receive(:email_template).and_return(email_notification)
    form = @account.employee_offboarding_form.actor_form
    form_data = construct_form_data(form.fields)
    off_req = create_offboarding_request(form_data.to_json)
    # actors info with delegatee id
    actors_info = { 2 => { email: 'actor2@example.com', name: 'RM', 'delegatee_id' => 789 }, 1 => { email: 'init@example.com' } }
    allow(off_req).to receive(:get_actors_info).and_return(actors_info)
    allow(off_req).to receive(:placeholders_hash).and_return({ 'cf_employee_name' => 'Emp' })
    allow(Rails.application.routes.url_helpers).to receive(:get_details_support_offboarding_url).and_return('stubbed-url')
    # force from_email path
    allow(@test_object).to receive(:from_email_present?).and_return(true)
    allow(@test_object).to receive(:fetch_from_email).and_return(['overridden@example.com', @account.primary_email_config])
    expect(@account).to receive(:skip_delegate_eob_eof?).and_return(false)
    expect(Offboarding::StakeholderNotifier).to receive(:send_with_sidekiq).with(:send_invite, hash_including(from_email: 'overridden@example.com', actor: 2))
    expect(Offboarding::StakeholderNotifier).to receive(:send_with_sidekiq).with(:send_delegatee_invite, kind_of(Hash), 789, actors_info)
    @test_object.send_email_invite(off_req, [2])
  end

  it 'prefixes subject for reminder events and skips delegate when not allowed' do
    @test_object = Object.new.extend(OffboardingInvite)
    allow(@test_object).to receive(:asset_form).and_return(@account.offboarding_asset_form)
    allow(@test_object).to receive(:account).and_return(@account)
    email_notification = @account.email_notifications.where(notification_type: 1501).first
    allow_any_instance_of(Offboarding::AssetForm).to receive(:initiator_email_template).and_return(email_notification)
    form = @account.employee_offboarding_form.actor_form
    form_data = construct_form_data(form.fields)
    off_req = create_offboarding_request(form_data.to_json)
    actors_info = { 2 => { email: 'actor2@example.com', name: 'RM', 'delegatee_id' => 123 }, 1 => { email: 'init@example.com' } }
    allow(off_req).to receive(:get_actors_info).and_return(actors_info)
    allow(off_req).to receive(:placeholders_hash).and_return({})
    allow(Rails.application.routes.url_helpers).to receive(:get_details_support_offboarding_url).and_return('stubbed-url')
    allow(@account).to receive(:skip_delegate_eob_eof?).and_return(true)
    expect(Offboarding::StakeholderNotifier).to receive(:send_with_sidekiq).with(:send_invite, hash_including(:subject, actor: 2))
    expect(Offboarding::StakeholderNotifier).not_to receive(:send_with_sidekiq).with(:send_delegatee_invite, any_args)
    @test_object.send_email_invite(off_req, [2], true, :reminder)
  end

  it 'skips actors with blank email' do
    @test_object = Object.new.extend(OffboardingInvite)
    form = @account.employee_offboarding_form.actor_form
    form_data = construct_form_data(form.fields)
    off_req = create_offboarding_request(form_data.to_json)
    allow(off_req).to receive(:get_actors_info).and_return({ 3 => { email: '' } })
    allow(off_req).to receive(:placeholders_hash).and_return({})
    allow(@test_object).to receive(:asset_form).and_return(@account.offboarding_asset_form)
    expect(Offboarding::StakeholderNotifier).not_to receive(:send_with_sidekiq)
    @test_object.send_email_invite(off_req, [3])
  end
end
