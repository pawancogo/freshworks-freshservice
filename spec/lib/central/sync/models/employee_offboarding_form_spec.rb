# frozen_string_literal: true
require 'spec_helper'
require_relative '../../../../../components/offboarding/spec/offboarding_helper'

RSpec.describe Central::Sync::Models::EmployeeOffboardingForm do
  include JsonPattern
  include OffboardingHelper

  before do
    @account = @account.make_current
    enable_offboarding_feature_and_flags
    @initiator_id = Offboarding::Constants::INITIATOR
    @initiator_form_name = "actor_#{@initiator_id}"

    build_form
    build_asset_form
    build_software_form

    delete_all_actors_with_forms
    create_v2_fields_and_actors
    create_offboarding_lookup_field

    @account.employee_offboarding_form.update_active(true)
  end

  it 'should push data to central and sync status should be completed using account_id' do
    job_id = '112a-321b'
    Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'employee_offboarding_form'}).persist
    params = {job_id: job_id, model: 'employee_offboarding_form', meta: 'testing_meta', pipeline: 'central'}
    described_class.new(params).sync
    sync_status = Central::SyncStatus.fetch(job_id)
    expect(sync_status&.status).to eq('COMPLETED')
  end

  it 'should account sync status to error if sync failed' do
    job_id = '112a-321bc'
    Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'employee_offboarding_form'}).persist
    params = {job_id: job_id, model: 'employee_offboarding_form', meta: 'testing_meta', pipeline: 'central'}
    allow_any_instance_of(Offboarding::InitiatorFormField).to receive(:collect_properties_v2).and_raise(StandardError)
    described_class.new(params).sync
    sync_status = Central::SyncStatus.fetch(job_id)
    expect(sync_status&.status).to eq('ERROR')
  end

  it 'sets status to nil before processing records' do
    job_id = '114a-321bc'
    params = {job_id: job_id, model: 'employee_offboarding_form', meta: 'testing_meta', pipeline: 'central'}
    described_class.new(params).sync
    sync_status = Central::SyncStatus.fetch(job_id)
    expect(sync_status&.status).to be_nil
  end
end
