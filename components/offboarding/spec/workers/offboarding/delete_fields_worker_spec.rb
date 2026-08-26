# frozen_string_literal: true
require_relative '../../spec_helper'
require_relative '../../offboarding_helper'
require 'spec_helper'

describe Offboarding::DeleteFieldsWorker do
  include OffboardingHelper

  setup :activate_authlogic

  before do
    login_admin
    @account.make_current
  end

  subject(:worker) { described_class.new }

  describe '#perform' do
    context 'when an exception is raised' do
      it 'logs the error and notifies NewRelic' do
        fields = [{ name: 'cf_employee_email', id: '7ba080a9-86c4-439f-92dc-76eed8571119', fields: [{ deleted: true, fields: [], id: '7ba080a9-86c4-439f-92dc-76eed8571119', }] }]
        params = { name: 'HR Manager', actor_id: 2, fields: fields }
        allow(Account).to receive(:current).and_raise(StandardError)
        expect(NewRelic::Agent).to receive(:notice_error).with(instance_of(StandardError))
        expect(Rails.logger).to receive(:error).with(/Error while updating fields in form template while deleting offboarding fields/)
        worker.perform(deleted_fields: params)
      end
    end
  end

  describe '# deleted_fields are present' do
    context 'when deleted_fields are present' do
      it 'updates the template fields' do
        fields = [{ name: 'cf_employee_email', deleted: true, id: '7ba080a9-86c4-439f-92dc-76eed8571119', fields: [{ deleted: false, fields: [], id: '7ba080a9-86c4-439f-92dc-76eed8571119', }] }]
        params = { name: 'HR Manager', actor_id: 2, fields: fields }
        deleted_fields = fields.map { |field| "#{params[:actor_id]}.#{field[:id]}" }
        template = create_offboarding_template({name: 'Child Template'})
        template.template_data[:field_data] = deleted_fields
        template.template_data[:software_data] = deleted_fields
        template.template_data[:asset_data] = deleted_fields
        template.save!
        allow(Account).to receive(:current).and_return(account)
        allow(Account).to receive(:offboarding_templates).and_return([template])

        worker.perform(deleted_fields: deleted_fields)

        template.reload
        expect(template.template_data[:field_data]).to be_empty
        expect(template.template_data[:software_data]).to be_empty
        expect(template.template_data[:asset_data]).to be_empty
      end
    end

    context 'when deleted_fields are not present' do
      it 'does not update the template fields' do
        fields = [{ name: 'cf_employee_email', deleted: false, id: '7ba080a9-86c4-439f-92dc-76eed8571119', fields: [{ deleted: false, fields: [], id: '7ba080a9-86c4-439f-92dc-76eed8571119', }] }]
        params = { name: 'HR Manager', actor_id: 2, fields: fields }
        deleted_fields = fields.map { |field| "#{params[:actor_id]}.#{field[:id]}" }
        template = create_offboarding_template({name: 'Child Template'})
        template.template_data[:field_data] = deleted_fields
        template.template_data[:software_data] = deleted_fields
        template.template_data[:asset_data] = deleted_fields
        template.save!
        allow(Account).to receive(:current).and_return(account)
        allow(Account).to receive(:offboarding_templates).and_return([template])

        worker.perform(deleted_fields: [])

        template.reload
        expect(template.template_data[:field_data]).not_to be_empty
        expect(template.template_data[:software_data]).not_to be_empty
        expect(template.template_data[:asset_data]).not_to be_empty
      end
    end
  end
end
