# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Import::EmployeeOnboarding, type: :job do
  include Catalog::ItemHelper
  include EmployeeOnboardingHelper

  before_all do
    @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
    @account.onboarding_kits.destroy_all
    @current_account = @account.make_current
    if @account.employee_onboarding_form.nil?
      build_onboarding_form_v2
    else
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      create_onboarding_lookup_field
    end
    @account.employee_onboarding_form.update_active(true)

  end

  let(:args) do
    {
      date_format: '1',
      type: 'employee_onboarding',
      fields: {
        'employee_name' => '0',
        'employee_email_address' => '1',
        'department_name' => '2',
        'reporting_manager' => '3',
        'doj' => '4',
        'cf_dept' => '5',
        'cf_location' => '6'
      },
      items: {
        '10' => '7',
        '30' => '8',
        "30.cf_employee_id_#{@account.id}" => '9',
        "30.cf_employee_name_#{@account.id}" => '10',
        '38' => '11',
        '8' => '12',
        "8.cf_when_do_you_need_this_service_#{@account.id}" => '13'
      }
    }
  end

  context 'when an exception occurs in perform' do
    before_all do
      @account.employee_onboarding_form.update_active(true)
      @account.employee_onboarding_import && @account.employee_onboarding_import.destroy
    end

    it 'worker When item is present' do
      allow_any_instance_of(Account).to receive(:sandbox_account_id).and_return(false)
      worker = described_class.new
      worker.instance_variable_set(:@items, args[:items])
      response = worker.perform(args)
      expect(response).to be_nil
    end
  end

  describe '#assign_field_values' do
    let(:worker) { described_class.new }
    let(:row) { ['Alice', 'alice@example.com', 'Engineering', 'Bob', '2023-05-01', 'Dept1', 'Location1'] }

    before do
      worker.instance_variable_set(:@onboarding_params, args)
      allow(worker).to receive(:validate_fields).and_return(true)
      allow(worker).to receive(:validate_items).and_return(true)
    end

    it 'assigns an empty string when field[1] is blank' do
      blank_field_args = args.deep_dup
      blank_field_args[:fields]['department_name'] = ''
      blank_field_args[:items]['38'] = ''
      worker.instance_variable_set(:@onboarding_params, blank_field_args)
      worker.assign_field_values(row)
      params_hash = worker.instance_variable_get(:@params_hash)
      expect(params_hash).not_to be_nil
    end

    it 'assigns value from row when field[1] is not blank' do
      worker.assign_field_values(row)
      params_hash = worker.instance_variable_get(:@params_hash)
      expect(params_hash).not_to be_nil
    end
  end

  describe '#save_item exception' do
    let(:worker) { described_class.new }

    before do
      @account.reload
      worker.instance_variable_set('@current_account', @account)
    end
    it 'increments failure count in Redis when an exception occurs' do
      allow(worker).to receive(:populate_actors_info).and_raise('Mock Exception')
      expect(worker).to receive(:increment_redis_key).with(nil, :failed)
      worker.send(:save_item)
    end
  end
end
