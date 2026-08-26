# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Central::Sync::Models::EmployeeOnboardingForm do
  include JsonPattern
  include OnboardingFormsHelper
  include ::Admin::EmployeeOnboardingHelper
  include ::EmployeeOnboardingHelper
  include Support::EmployeeOnboardingHelper
  include EmployeeOnboardingHelper
  include ResyncHelper
  include TicketHelper
  include LookupFieldsHelper
  include JsonPattern
  include Itil::RequesterGroupHelper
  include Catalog::ItemHelper
  include GroupHelper


  def wrap_cname(params)
    { actor: params }
  end
  
  setup :activate_authlogic

  describe '#sync' do
    before(:each) do
      @account = @account.make_current
      @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
      build_form if @account.employee_onboarding_form.nil?
      OnboardingRequest.where(account_id: @account.id).destroy_all
      @onb_form = @account.employee_onboarding_form
      @time = Time.zone.now
      create_actors
      @onb_form.create_field(get_field_template_eob(label: 'HR', type: :custom_section, field_class: 'employee_onboarding_form', name: 'actor_1'))
      @onb_form.reload
    end

    it 'should push data to central and sync status should be completed using account_id' do
      job_id = '111a-321b'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'employee_onboarding_form'}).persist
      params = {job_id: job_id, model: 'employee_onboarding_form', meta: 'testing_meta', pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should account sync status to error if sync failed' do
      job_id = '112a-321bc'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'employee_onboarding_form'}).persist
      params = {job_id: job_id, model: 'employee_onboarding_form', meta: 'testing_meta', pipeline: 'central'}
      allow_any_instance_of(EmployeeOnboardingFormField).to receive(:collect_properties_v2).and_raise(StandardError)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('ERROR')
    end

    it 'sets status to nil before processing records' do
      job_id = '114a-321bc'
      params = {job_id: job_id, model: 'employee_onboarding_form', meta: 'testing_meta', pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to be_nil
    end
  end
end