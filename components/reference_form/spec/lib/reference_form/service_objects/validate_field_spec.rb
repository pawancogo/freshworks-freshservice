# frozen_string_literal: true
require_relative '../../../spec_helper'
RSpec.describe ReferenceForm::ServiceObjects::ValidateField, type: :integration do
  include Itil::OthersRedis

  context '#field_limit_reached' do
    it 'should return true when field limit is reached' do
      form = Workspace.current.service_catalog_reference_form
      fake_field = double('Field', deleted: false)
      allow_any_instance_of(ServiceCatalog::ReferenceForm).to receive(:fields).and_return(Array.new(100, fake_field))
      result = ReferenceForm::ServiceObjects::ValidateField.field_limit_reached?(form)
      expect(result).to be_truthy
    end

    it 'should return false when field limit is not reached' do
      form = Workspace.current.service_catalog_reference_form
      fake_field = double('Field', deleted: false)
      allow_any_instance_of(ServiceCatalog::ReferenceForm).to receive(:fields).and_return(Array.new(99, fake_field))
      result = ReferenceForm::ServiceObjects::ValidateField.field_limit_reached?(form)
      expect(result).to be_falsey
    end

    context 'when the account mode is MSP', account_mode: :msp do
      let(:global_workspace) { @account.global_workspace_from_cache }
      let(:fake_field) { double('Field', deleted: false) }

      before(:each) do
        fake_field
        @form = global_workspace.build_service_catalog_reference_form(name: "wrkspace_#{global_workspace.display_id}_service_catalog_reference_form", active: true)
        @form.save!
        set_others_redis_key(Redis::RedisKeys.key(:service_catalog_shared_fields_limit_msp, current_account.id), ::ServiceCatalog::SharedFieldsConstants::MSP_MAX_ALLOWED_FIELDS, false)
      end

      context 'when field limit is reached with default Redis value' do
        before(:each) do
          allow_any_instance_of(ServiceCatalog::ReferenceForm).to receive(:fields).and_return(Array.new(100, fake_field))
        end

        it 'should return true' do
          result = ReferenceForm::ServiceObjects::ValidateField.field_limit_reached?(@form)
          expect(result).to be_truthy
        end
      end

      context 'when field limit is not reached' do
        before(:each) do
          allow_any_instance_of(ServiceCatalog::ReferenceForm).to receive(:fields).and_return(Array.new(499, fake_field))
        end

        it 'should return false' do
          allow_any_instance_of(ServiceCatalog::ReferenceForm).to receive(:fields).and_return(Array.new(499, fake_field))
          result = ReferenceForm::ServiceObjects::ValidateField.field_limit_reached?(@form)
          expect(result).to be_falsey
        end
      end
    end
  end

  context '#label_uniqueness' do
    it 'should return true when label is unique' do
      form = Workspace.current.service_catalog_reference_form
      label = Faker::Lorem.sentence(word_count: 2)
      form.create_field(label: label, type: 1010)
      result = ReferenceForm::ServiceObjects::ValidateField.label_uniqueness?(form, Faker::Lorem.sentence(word_count: 2))
      expect(result).to be_truthy
    end

    it 'should return false when label is not unique' do
      form = Workspace.current.service_catalog_reference_form
      label = Faker::Lorem.sentence(word_count: 2)
      form.create_field(label: label, type: 1010)
      result = ReferenceForm::ServiceObjects::ValidateField.label_uniqueness?(form, label)
      expect(result).to be_falsey
    end
  end
end
