# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Workspace::DataMigration do
  include DataMigrationConstants
  include DataMigrationHelper
  include Export::Util

  before_all do
    @account.reload
    @user = @agent.reload
  end
  # TODO: ESM cleanup
  before(:each) do
    @user.make_current
    allow_any_instance_of(Account).to(receive(:global_workspace_from_cache).and_return(@global_ws))
  end

  let(:mismatch_csv_headers) { ["Update Type", "Primary Workspace Entity", "Name in Primary Workspace", "Name in Target Workspace"] }

  let(:described_class2) { Workspace::TicketDataMigration }
  let(:csv) { CSV.generate { |csv| csv << mismatch_csv_headers } }

  describe '#move_mismatch_data' do
    context 'when the method is invoked' do
      it 'should return the csv response if the valid data is passed' do
        val = { ticket_fields_diff: [{old_name: 'Location', new_name: 'Region'}, {old_name: 'City', new_name: 'Town'}],
                service_item_diff: [{category_name: 'Desktop', old_name: 'dell', new_name: 'hp', field_diff: [{old_name: 'Location2', new_name: 'Region2'}, {old_name: 'city2', new_name: 'town2' }]}] }
        allow_any_instance_of(described_class).to receive(:validate_response).and_return(val)
        csv_data = CSVBridge.generate { |csv| csv << mismatch_csv_headers; described_class2.new.send(:move_mismatch_data, csv) }
        expect(csv_data).to include("Ticket Field Label,Ticket Field,Location,Region")
        expect(csv_data).to include(""",Ticket Field,City,Town")
        expect(csv_data).to include("Service Item Name,dell (Category = Desktop),dell,hp")
        expect(csv_data).to include("Service Item Field Label,dell (Category = Desktop),Location2,Region2")
        expect(csv_data).to include(""",dell (Category = Desktop),city2,town2")
      end

      it 'should return true if the empty data is passed' do
        allow(DataMigrationHelper).to receive(:validate_ticket_fields).and_return({ticket_fields_diff: []})
        allow(DataMigrationHelper).to receive(:validate_sr_fields).and_return({service_item_diff: []})
        res = described_class2.new.send(:move_mismatch_data, csv)
        expect(res).to be_truthy
      end

      it 'should log error message, when encountering an error' do
        allow(DataMigrationHelper).to receive(:validate_ticket_fields).and_raise(StandardError, 'Something went wrong')
        allow(DataMigrationHelper).to receive(:validate_sr_fields).and_raise(StandardError, 'Something went wrong')
        expect(Rails.logger).to receive(:error).with(/Error occurred during data movement:/)
        res = described_class2.new.send(:move_mismatch_data, csv)
        expect(res).to be_falsey
      end
    end
  end

  describe '#ticket_field_label' do
    context 'when the method is called with ticket fields diff data' do
      it 'should return the csv contains expected mismatch ticket fields response' do
        res = {ticket_fields_diff: [{old_name: 'Location', new_name: 'Region'}, {old_name: 'City', new_name: 'Town'}]}.to_json
        data = JSON.parse(res)
        csv_data = CSVBridge.generate { |csv| csv << mismatch_csv_headers; described_class2.new.send(:ticket_field_labels, data['ticket_fields_diff'], csv, "Ticket Field Label") }
        expect(csv_data).to include("Ticket Field Label")
        expect(csv_data).to include("Location,Region")
        expect(csv_data).to include("City,Town")
      end
    end

    context 'when the method is called with ticket fields diff old_name and new_name is empty' do
      it 'should return the plain csv which is empty' do
        res = {ticket_fields_diff: [{}]}.to_json
        data = JSON.parse(res)
        csv_data = CSVBridge.generate { |csv| csv << mismatch_csv_headers; described_class2.new.send(:ticket_field_labels, data['ticket_fields_diff'], csv, "Ticket Field Label") }
        expect(csv_data).not_to include("Ticket Field Label")
        expect(csv_data).not_to include("Location,Region")
        expect(csv_data).not_to include("City,Town")
      end
    end

    context 'when the method is called with ticket fields diff as empty' do
      it 'should return the plain csv which is empty' do
        res = {ticket_fields_diff: []}.to_json
        data = JSON.parse(res)
        csv_data = CSVBridge.generate { |csv| csv << mismatch_csv_headers; described_class2.new.send(:ticket_field_labels, data['ticket_fields_diff'], csv, "Ticket Field Label") }
        expect(csv_data).not_to include("Ticket Field Label")
        expect(csv_data).not_to include("Location,Region")
        expect(csv_data).not_to include("City,Town")
      end
    end
  end

  describe '#service_item_name' do
    context 'when the method is called' do
      it 'should return the csv contains expected mismatch service items response' do
        res = {service_item_diff: [{category_name: 'Desktop', old_name: 'dell', new_name: 'hp'}, {category_name: 'Laptop', old_name: 'mac', new_name: 'apple'}]}.to_json
        data = JSON.parse(res)
        csv_data = CSVBridge.generate { |csv| csv << mismatch_csv_headers; described_class2.new.send(:service_item_names, data['service_item_diff'], csv, "Service Item Name") }
        expect(csv_data).to include("Service Item Name")
        expect(csv_data).to include("Desktop")
        expect(csv_data).to include("dell,hp")
        expect(csv_data).to include("Laptop")
        expect(csv_data).to include("mac,apple")
      end
    end

    context 'when the method is called' do
      it 'should return the csv contains expected mismatch service items response' do
        res = {service_item_diff: [{}, {}]}.to_json
        data = JSON.parse(res)
        csv_data = CSVBridge.generate { |csv| csv << mismatch_csv_headers; described_class2.new.send(:service_item_names, data['service_item_diff'], csv, "Service Item Name") }
        expect(csv_data).not_to include("Service Item Name")
        expect(csv_data).not_to include("Desktop")
        expect(csv_data).not_to include("dell,hp")
        expect(csv_data).not_to include("Laptop")
        expect(csv_data).not_to include("mac,apple")
      end
    end

    context 'when the method is called with service item diff as empty' do
      it 'should return the plain csv which is empty' do
        res = {service_item_diff: []}.to_json
        data = JSON.parse(res)
        csv_data = CSVBridge.generate { |csv| csv << mismatch_csv_headers; described_class2.new.send(:service_item_names, data['service_item_diff'], csv, "Service Item Name") }
        expect(csv_data).not_to include("Service Item Name")
        expect(csv_data).not_to include("Desktop")
        expect(csv_data).not_to include("dell,hp")
        expect(csv_data).not_to include("Laptop")
        expect(csv_data).not_to include("mac,apple")
      end
    end
  end

  describe '#service_item_field_label' do
    context 'when the method is called' do
      it 'should return the csv contains expected mismatch service items fields labels response' do
        res = {service_item_diff: [{category_name: 'Desktop', old_name: 'dell', new_name: 'hp', field_diff: [{old_name: 'pin code', new_name: 'address'}, {old_name: 'mail', new_name: 'gmail'}]}]}.to_json
        data = JSON.parse(res)
        csv_data = CSVBridge.generate { |csv| csv << mismatch_csv_headers; described_class2.new.send(:service_item_field_labels, data['service_item_diff'], csv, "Service Item Field Label") }
        expect(csv_data).to include("Service Item Field Label")
        expect(csv_data).to include("Desktop")
        expect(csv_data).to include("pin code,address")
        expect(csv_data).to include("mail,gmail")
      end
    end

    context 'when the method is called with service fields diff as empty' do
      it 'should return the csv contains expected mismatch service items response' do
        res = {service_item_diff: [{category_name: 'Desktop', old_name: 'dell', new_name: 'hp'}]}.to_json
        data = JSON.parse(res)
        csv_data = CSVBridge.generate { |csv| csv << mismatch_csv_headers; described_class2.new.send(:service_item_field_labels, data['service_item_diff'], csv, "Service Item Field Label") }
        expect(csv_data).not_to include("pin code,address")
        expect(csv_data).not_to include("mail,gmail")
      end
    end

    context 'when the method is called' do
      it 'should return the csv contains expected mismatch service items fields empty response' do
        res = {service_item_diff: [{category_name: 'Desktop', old_name: 'dell', new_name: 'hp', field_diff: [{}, {}]}]}.to_json
        data = JSON.parse(res)
        csv_data = CSVBridge.generate { |csv| csv << mismatch_csv_headers; described_class2.new.send(:service_item_field_labels, data['service_item_diff'], csv, "Service Item Field Label") }
        expect(csv_data).not_to include("pin code,address")
        expect(csv_data).not_to include("mail,gmail")
      end
    end

    context 'when the method is called with service item diff as empty' do
      it 'should return the csv contains expected mismatch service items fields response' do
        res = {service_item_diff: []}.to_json
        data = JSON.parse(res)
        csv_data = CSVBridge.generate { |csv| csv << mismatch_csv_headers; described_class2.new.send(:service_item_field_labels, data['service_item_diff'], csv, "Service Item Field Label") }
        expect(csv_data).not_to include("Service Item Field Label")
        expect(csv_data).not_to include("Desktop")
        expect(csv_data).not_to include("pin code,address")
        expect(csv_data).not_to include("mail,gmail")
      end
    end
  end

  describe '#migrate' do
    context 'when migrate is called' do
      it 'gets the additional csv strings data' do
        res = described_class.new.send(:additional_csv_strings)
        expect(res).to eq([])
      end

      it 'return the additional csv strings response' do
        val = { ticket_fields_diff: [{old_name: 'Location', new_name: 'Region'}, {old_name: 'City', new_name: 'Town'}],
                service_item_diff: [{category_name: 'Desktop', old_name: 'dell', new_name: 'hp', field_diff: [{old_name: 'Location2', new_name: 'Region2'}, {old_name: 'city2', new_name: 'town2' }]}] }
        allow_any_instance_of(described_class).to receive(:validate_response).and_return(val)
        res = described_class2.new.send(:additional_csv_strings)
        expect(res[0]).to eq(["Update Type,Primary Workspace Entity,Name in Primary Workspace,Name in Target Workspace\nTicket Field Label,Ticket Field,Location,Region\n\"\",Ticket Field,City,Town\nService Item Name,dell (Category = Desktop),dell,hp\nService Item Field Label,dell (Category = Desktop),Location2,Region2\n\"\",dell (Category = Desktop),city2,town2\n", "mismatch_fields"])
        expect(res[0]).to include("mismatch_fields")
      end

      it 'return the additional csv strings response as empty array, when no mismatch data present' do
        val = { ticket_fields_diff: [], service_item_diff: [] }
        allow_any_instance_of(described_class).to receive(:validate_response).and_return(val)
        res = described_class2.new.send(:additional_csv_strings)
        expect(res).to eq([])
      end
    end
  end
end
