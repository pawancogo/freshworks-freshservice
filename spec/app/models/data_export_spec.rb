# frozen_string_literal: true
require 'spec_helper'
RSpec.describe DataExport do
   let(:ticket_export_option_service_class) { class_double('TicketExportOptionServiceClass').as_stubbed_const }
   let(:ticket_export_option_service_instance) { instance_double('TicketExportOptionServiceClass') } # Mocking the instance of the class

   before do
     allow(ticket_export_option_service_class).to receive(:audit_enabled?).and_return(true)
   end
   describe 'workspace_id' do
     context 'flag on conditon' do
       it 'returns options workspace_id if options is present' do
         account = Account.first

         allow(Account)
          .to receive(:current)
               .and_return(account)

         data_export = DataExport.new(options: { 'workspace_id' => 5 })
         expect(data_export.workspace_id).to eq(5)
       end

       it 'returns primary workspace id if options is not present' do
         account = Account.first

         allow(Account)
          .to receive(:current)
               .and_return(account)

         data_export = DataExport.new
         expect(data_export.workspace_id).to eq(1)
       end
     end
   end

   describe 'export options service' do
     context 'flag on conditon' do
       it 'export options service with options present' do
         account = Account.first

         allow(Account)
          .to receive(:current)
               .and_return(account)

         options = {'columns' => []}

         data_export = DataExport.new(source: 2, options: options)
         allow(Export::Options::ExportOptionsServiceRegistry).to receive(:fetch_service).with(2).and_return(ticket_export_option_service_class)
         allow(ticket_export_option_service_class)
          .to receive(:new)
               .with(options)
               .and_return(ticket_export_option_service_instance)
         expect(data_export.export_options_service).to eq(ticket_export_option_service_instance)
       end

       it 'export options service with no options present' do
         account = Account.first

         allow(Account)
          .to receive(:current)
               .and_return(account)

         data_export = DataExport.new(source: 2)
         allow(Export::Options::ExportOptionsServiceRegistry).to receive(:fetch_service).with(2).and_return(ticket_export_option_service_class)
         allow(ticket_export_option_service_class)
          .to receive(:new)
               .with(nil)
               .and_return(ticket_export_option_service_instance)
         expect(data_export.export_options_service).to eq(ticket_export_option_service_instance)
       end

       it 'should return same export options service on multiple calls' do
        account = Account.first

        allow(Account)
         .to receive(:current)
              .and_return(account)

        options = {'columns' => []}

        data_export = DataExport.new(source: 2, options: options)
        allow(Export::Options::ExportOptionsServiceRegistry).to receive(:fetch_service).with(2).and_return(ticket_export_option_service_class)
        allow(ticket_export_option_service_class)
         .to receive(:new)
              .with(options)
              .and_return(ticket_export_option_service_instance)
        options_service = data_export.export_options_service
        expect(data_export.export_options_service).to be(options_service)
      end
     end
   end

   describe 'collect_model_changes' do
     it 'should return collect_model_changes' do
       allow(Export::Options::ExportOptionsServiceRegistry).to receive(:fetch_service).with(2).and_return(ticket_export_option_service_class)
       allow(ticket_export_option_service_class).to receive(:new).and_return(ticket_export_option_service_instance)
       allow(ticket_export_option_service_instance).to receive(:collect_central_options_changes).and_return({ central_option: 'New Option' })

       central_changes_from_super = { name: 'New Name', options: 'some_options' }
       instance = described_class.new(source: 2)
       allow_any_instance_of(::UtilityConcerns::CentralService)
        .to receive(:collect_model_changes)
             .and_wrap_original do |_m, *_args|
         # Set @central_changes without calling the original method
         instance.instance_variable_set(:@central_changes, central_changes_from_super)
       end
       instance.instance_variable_set(:@central_changes, central_changes_from_super)
       instance.collect_model_changes
       expect(instance.instance_variable_get(:@central_changes)).to eq({ name: 'New Name', central_option: 'New Option' })
       expect(instance.instance_variable_get(:@central_changes)).not_to have_key(:options)
     end
   end

   describe 'should return event info' do
     it 'should return event info' do
       instance = described_class.new
       instance.client_ip = '127.0.0.1'
       allow_any_instance_of(::UtilityConcerns::CentralService)
        .to receive(:event_info_for_central_v2)
             .and_return({ message_uuid: 'abc-123' })
       expected_event_info = {
        message_uuid: 'abc-123',
        ip_address: '127.0.0.1'
       }
       expect(instance.event_info_for_central_v2).to eq(expected_event_info)
     end

     it 'should return event info if client_ip is not set' do
       instance = described_class.new
       allow_any_instance_of(::UtilityConcerns::CentralService)
        .to receive(:event_info_for_central_v2)
             .and_return({ message_uuid: 'abc-123' })
       expected_event_info = {
        message_uuid: 'abc-123',
       }
       expect(instance.event_info_for_central_v2).to eq(expected_event_info)
     end
   end

 end
