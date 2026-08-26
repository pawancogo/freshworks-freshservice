# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Central::Sync::Models::ApplicationForm do
  describe '#sync' do
    before do
      @account.cmdb_application_form.destroy
      @account.build_cmdb_application_form(fields: [{label: 'mm_dropdown', visible: true, id: nil, choices: [{value: 'First Choice', id: '1', position: 2}], action: 'create', type: 1003, position: 9, name: 'mm_dropdown'}])
    end

    it 'should account sync status to error if sync failed' do
      job_id = '123a-321e'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'application_form'}).persist
      params = {job_id: job_id, model: 'application_form', meta: 'testing_meta', pipeline: 'central'}
      allow_any_instance_of(Cmdb::ApplicationFormField).to receive(:collect_properties_v2).and_raise(StandardError)
      allow_any_instance_of(Cmdb::ApplicationFormFieldChoice).to receive(:collect_properties_v2).and_raise(StandardError)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('ERROR')
    end
  end
end
