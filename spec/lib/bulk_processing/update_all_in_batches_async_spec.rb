# frozen_string_literal: true
require 'spec_helper'

RSpec.describe BulkProcessing::UpdateAllInBatchesAsync do
  include Ticket::TicketsTestHelper
  include WorkspaceHelper

  context "#Class Intialization" do
    it 'Should initialize the input values input as Activerecord relation' do
      current_class = Helpdesk::Ticket.all
      update_hash = { department_id_value: nil }
      condition_hash = { department_id_value: Faker::Number.number(digits: 4).to_i }
      obj = described_class.new(current_class, update_hash, condition_hash)
      expect(obj.current_class).to(eq(current_class))
      expect(obj.updates_hash).to(eq(update_hash))
      expect(obj.conditions).to(eq(condition_hash))
      expect(obj.options).to(eq({}))
      expect(obj.records_count).to(eq(0))
      expect(obj.maximum_inline_records_count).to(eq(5000))
    end

    it 'Should initialize the input values with options input as Activerecord relation' do
      current_class = Helpdesk::TicketAdditionalData.all
      update_hash = { department_id_value: nil }
      condition_hash = { department_id_value: Faker::Number.number(digits: 4).to_i }
      options = {bulk_processing: {caller_joins: [:ticket]}, exec_method_relation: Faker::Name.name,
       exec_method_name: Faker::Name.name, args: Faker::Name.name, with_delay: true, start_id: Faker::Number.number(digits: 4).to_i}
      obj = described_class.new(current_class, update_hash, condition_hash, options)
      expect(obj.current_class.klass.name).to(eq(current_class.klass.name))
      expect(obj.updates_hash).to(eq(update_hash))
      expect(obj.conditions).to(eq(condition_hash))
      expect(obj.options).to(eq(options.except(:bulk_processing)))
      expect(obj.records_count).to(eq(0))
      expect(obj.caller_joins).to(eq(options[:bulk_processing][:caller_joins]))
      expect(obj.maximum_inline_records_count).to(eq(5000))
    end

    it 'Should initialize the input values input as collection proxy' do
      current_class = @account.tickets
      update_hash = { department_id_value: nil }
      condition_hash = { department_id_value: Faker::Number.number(digits: 4).to_i }
      obj = described_class.new(current_class, update_hash, condition_hash)
      expect(obj.current_class).to(eq(current_class))
      expect(obj.updates_hash).to(eq(update_hash))
      expect(obj.conditions).to(eq(condition_hash))
      expect(obj.options).to(eq({}))
      expect(obj.records_count).to(eq(0))
      expect(obj.maximum_inline_records_count).to(eq(5000))
    end

    it 'Should initialize the input values input as collection proxy with options' do
      current_class = @account.tickets.joins(:ticket_body)
      update_hash = { department_id_value: nil }
      condition_hash = { department_id_value: Faker::Number.number(digits: 4).to_i }
      options = {bulk_processing: {caller_joins: [:ticket_body]}, exec_method_relation: Faker::Name.name,
       exec_method_name: Faker::Name.name, args: Faker::Name.name, with_delay: true, start_id: Faker::Number.number(digits: 4).to_i}
      obj = described_class.new(current_class, update_hash, condition_hash, options)
      expect(obj.current_class.klass.name).to(eq(current_class.klass.name))
      expect(obj.updates_hash).to(eq(update_hash))
      expect(obj.conditions).to(eq(condition_hash))
      expect(obj.options).to(eq(options.except(:bulk_processing)))
      expect(obj.records_count).to(eq(0))
      expect(obj.caller_joins).to(eq(options[:bulk_processing][:caller_joins]))
      expect(obj.maximum_inline_records_count).to(eq(5000))
    end
  end

  context "#Class EXECUTION" do
    it "should update tickets with department_id as null for given department values" do
      stub_const('BulkProcessing::Util::DEFAULT_BATCH_SIZE', 5)
      stub_const('BulkProcessing::UpdateAllInBatchesAsync::MAXIMUM_INLINE_RECORDS_COUNT', 10)
      department_obj = @account.departments.first
      15.times do
        create_ticket({department_id: department_obj.id}).id
      end
      tickets = @account.tickets.where(department_id: department_obj.id ).order(:created_at).map(&:id).first(10)
      current_class = @account.tickets
      update_hash = { department_id_value: nil }
      condition_hash = { department_id_value: department_obj.id }
      options = {exec_method_name: { push_to_central_v2: nil }}
      Sidekiq::Testing.fake! do
       existing_jobs = UpdateAllBatchPerform.jobs.size
       existing_jobs_record_in_batches = BulkProcessing::UpdateRecordsInBatches.jobs.size
       obj = described_class.new(current_class, update_hash, condition_hash, options)
       obj.execute
       expect(UpdateAllBatchPerform.jobs.size).to(eq((existing_jobs + 2)))
       expect(BulkProcessing::UpdateRecordsInBatches.jobs.size).to(eq((existing_jobs_record_in_batches + 1)))
       expect(@account.tickets.where(id: tickets).map(&:department_id).compact.present?).to be_falsey
     end
    end

    it "should update tickets with department_id as null for given department values with next_batch_id is null" do
      stub_const('BulkProcessing::Util::DEFAULT_BATCH_SIZE', 5)
      stub_const('BulkProcessing::UpdateAllInBatchesAsync::MAXIMUM_INLINE_RECORDS_COUNT', 10)
      department_obj = @account.departments.first
      10.times do
        create_ticket({department_id: department_obj.id}).id
      end
      tickets = @account.tickets.where(department_id: department_obj.id ).order(:created_at).map(&:id).first(10)
      current_class = @account.tickets
      update_hash = { department_id_value: nil }
      condition_hash = { department_id_value: department_obj.id }
      options = {exec_method_name: { push_to_central_v2: nil }}
      Sidekiq::Testing.fake! do
       existing_jobs = UpdateAllBatchPerform.jobs.size
       obj = described_class.new(current_class, update_hash, condition_hash, options)
       obj.execute
       expect(UpdateAllBatchPerform.jobs.size).to(eq((existing_jobs + 2)))
       expect(@account.tickets.where(id: tickets).map(&:department_id).compact.present?).to be_falsey
     end
    end

    it "Should get exec method relation data based on recs_batch and get the record ids" do
      stub_const('BulkProcessing::Util::DEFAULT_BATCH_SIZE', 3)
      stub_const('BulkProcessing::UpdateAllInBatchesAsync::MAXIMUM_INLINE_RECORDS_COUNT', 2)
      current_class = @account.tickets
      update_hash = { department_id_value: nil }
      condition_hash = { department_id_value: nil}
      options = {exec_method_name: { push_to_central_v2: nil }}
      15.times { create_ticket }
      obj = described_class.new(current_class, update_hash, condition_hash, options)
      expect( @account.tickets.limit(5).ids).to(eq(obj.send(:populate_record_ids_based_on_exec_method_relation, @account.tickets.limit(5), @account.tickets.limit(5).ids)))
    end

    it "Should get exec method relation data based on recs_batch and get the record ids based on recs batch" do
      stub_const('BulkProcessing::Util::DEFAULT_BATCH_SIZE', 5)
      stub_const('BulkProcessing::UpdateAllInBatchesAsync::MAXIMUM_INLINE_RECORDS_COUNT', 10)
      field = create_custom_field('custom_text', 'text')
      ticket_ids = []
      15.times do ticket = create_ticket({custom_field: { "#{field.name}": Faker::Name.name}})
                  ticket_ids << ticket.id
       end
      current_class = Helpdesk::TicketTextFieldData.joins(:ticket)
      update_value = "text_blob = JSON_REMOVE(`text_blob`, '$.#{field.prefered_ff_col}')"
      condition = "JSON_EXTRACT(`text_blob`, '$.#{field.prefered_ff_col}') IS NOT NULL"
      options = {exec_method_name: { push_to_central_v2: nil }, exec_method_relation: :ticket,  exec_method_class: 'Helpdesk::Ticket', select: [:id, :ticket_id]}
      Sidekiq::Testing.fake! do
        obj = described_class.new(current_class, update_value, condition, options)
        obj.execute
        expect(@account.tickets.where(id: ticket_ids.first(10)).all? { |f| f.send("#{field.name}") == nil }).to be_truthy
      end
    end

    it "Should get exec method relation data based on recs_batch and get the record ids based on recs batch with exec_method_class blank" do
      stub_const('BulkProcessing::Util::DEFAULT_BATCH_SIZE', 5)
      stub_const('BulkProcessing::UpdateAllInBatchesAsync::MAXIMUM_INLINE_RECORDS_COUNT', 10)
      field = create_custom_field('custom_text', 'text')
      ticket_ids = []
      15.times do ticket = create_ticket({custom_field: { "#{field.name}": Faker::Name.name}})
                  ticket_ids << ticket.id
       end
      current_class = Helpdesk::TicketTextFieldData.joins(:ticket)
      update_value = "text_blob = JSON_REMOVE(`text_blob`, '$.#{field.prefered_ff_col}')"
      condition = "JSON_EXTRACT(`text_blob`, '$.#{field.prefered_ff_col}') IS NOT NULL"
      options = {exec_method_name: { push_to_central_v2: nil }, exec_method_relation: :ticket, select: [:id, :ticket_id]}
      Sidekiq::Testing.fake! do
        obj = described_class.new(current_class, update_value, condition, options)
        obj.execute
        expect(@account.tickets.where(id: ticket_ids.first(10)).all? { |f| f.send("#{field.name}") == nil }).to be_truthy
      end
    end

    it "Record ids and Next batch ID configuration based on batch size if inline records count is less than batch size" do
      stub_const('BulkProcessing::Util::DEFAULT_BATCH_SIZE', 3)
      stub_const('BulkProcessing::UpdateAllInBatchesAsync::MAXIMUM_INLINE_RECORDS_COUNT', 2)
      current_class = @account.tickets
      update_hash = { department_id_value: nil }
      condition_hash = { department_id_value: nil}
      options = {exec_method_name: { push_to_central_v2: nil }}
      obj = described_class.new(current_class, update_hash, condition_hash, options)
      15.times do
        create_ticket
      end
      limit = 3
      ticket_ids = @account.tickets.limit(limit).ids
      record_ids, next_batch_id = obj.send(:calculate_record_ids_and_batch_size, @account.tickets.limit(10))
      expect(ticket_ids[0..limit - 2]).to(eq(record_ids))
      expect(next_batch_id).to(eq(ticket_ids[limit - 1]))
    end
  end
end
