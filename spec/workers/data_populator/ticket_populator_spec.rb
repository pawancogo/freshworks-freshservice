# frozen_string_literal: true

require 'spec_helper'

describe DataPopulator::TicketPopulator do
  let(:worker) { described_class.new }

  it 'should not process when environment is production' do
    allow(Rails.env).to receive(:production?).and_return true
    prev_count = Sidekiq::Queues.jobs_by_worker['DataPopulator::TicketPopulator'].count
    Sidekiq::Testing.inline! do
      SidekiqWorker.enqueue(DataPopulator::InitiatePopulator, request_params)
      new_count = Sidekiq::Queues.jobs_by_worker['DataPopulator::TicketPopulator'].count
      expect(new_count).to be_eql(prev_count)
    end
  end

  context 'when env is not production' do
    before do
      allow(Rails.env).to receive(:production?).and_return false
    end

    it 'should enqueue model worker based on count' do
      Sidekiq::Testing.inline! do
        prev_count = Account.current.tickets.count
        SidekiqWorker.enqueue(DataPopulator::InitiatePopulator, request_params.merge(count: 10, additional_info: { requester_id: 'random', responder_id: 'random' }))
        DataPopulator::InitiatePopulator.drain
        recently_created_ticket = Account.current.tickets.last
        expect(Account.current.tickets.count).to be_eql(prev_count + 10)
        expect(recently_created_ticket.responder_id).not_to eql(nil)
      end
    end

    it 'should populate data for multiple workspaces if workspace_id is set as random' do
      Sidekiq::Testing.inline! do
        prev_count = Account.current.tickets.count
        SidekiqWorker.enqueue(DataPopulator::InitiatePopulator, request_params.merge(count: 10, additional_info: { requester_id: 'random', responder_id: 'random', workspace_id: 'random' }))
        DataPopulator::InitiatePopulator.drain
        recently_created_ticket = Account.current.tickets.last
        expect(Account.current.tickets.count).to be_eql(prev_count + 10)
        expect(recently_created_ticket.workspace_id).not_to eql(nil)
      end
    end

    it 'should populate data without enqueuing SurveyMatchWorker' do
      Sidekiq::Testing.inline! do
        allow_any_instance_of(Account).to receive(:csat_survey_serv?).and_return(true)
        allow(SidekiqWorker).to receive(:enqueue).and_call_original
        prev_count = Account.current.tickets.count
        SidekiqWorker.enqueue(DataPopulator::InitiatePopulator, request_params.merge(count: 3, additional_info: { requester_id: 'random', responder_id: 'random', workspace_id: 'random' }))
        DataPopulator::InitiatePopulator.drain
        recently_created_ticket = Account.current.tickets.last
        expect(Account.current.tickets.count).to be_eql(prev_count + 3)
        expect(recently_created_ticket.workspace_id).not_to eql(nil)
        expect(SidekiqWorker).not_to receive(:enqueue).with(Csat::SurveyMatchWorker, anything)
      end
    end

    it 'should populate data for multiple workspaces if workspace_id is set as 1 and 2' do
      Sidekiq::Testing.inline! do
        prev_count = Account.current.tickets.count
        SidekiqWorker.enqueue(DataPopulator::InitiatePopulator, request_params.merge(count: 10, additional_info: { requester_id: 'random', responder_id: 'random', workspace_id: '1,2' }))
        DataPopulator::InitiatePopulator.drain
        recently_created_ticket = Account.current.tickets.last
        expect(Account.current.tickets.count).to be_eql(prev_count + 10)
        expect(recently_created_ticket.workspace_id).to be_in([1, 2])
      end
    end

    context 'when helpdesk_note associations is provided in request params' do
      it 'populates associations for each ticket created' do
        expect { worker.perform(request_params.merge(batch_count: 4, additional_info: { associations: [{ name: 'helpdesk_note', count: 1 }] })) }.to change { Helpdesk::Note.count }
      end
    end

    context 'when requester_id is provided in additional info' do
      it 'populates data with provided requester_id' do
        requester_id = Account.current.all_contacts.sample.id
        args = request_params.merge(additional_info: { requester_id: requester_id.to_s })
        worker.perform(args)
        expect(Account.current.tickets.last.requester_id).to eql(requester_id)
      end
    end

    context 'when responder_id is provided in additional info' do
      it 'populates data with provided responder_id' do
        responder_id = Account.current.technicians.sample.id
        args = request_params.merge(additional_info: { responder_id: responder_id.to_s })
        worker.perform(args)
        expect(Account.current.tickets.last.responder_id).to eql(responder_id)
      end
    end

    describe '#department_id' do
      context 'when department_id is provided in additional_info' do
        it 'populates data with additional_info' do
          department_id = Account.current.departments.sample.id
          args = request_params.merge(additional_info: { department_id: department_id.to_s })
          worker.perform(args)
          expect(Account.current.tickets.last.department_id_value).to eql(department_id)
        end
      end

      context 'when department_id is not provided in additional info' do
        it 'populates data with random department_id' do
          worker.perform(request_params)
          expect(Account.current.tickets.last.department_id_value).not_to eql(nil)
        end
      end

      context 'when department_id is provided as random in additional info' do
        it 'populates data with random department_id' do
          worker.perform(request_params.merge(additional_info: { department_id: 'random' }))
          expect(Account.current.tickets.last.department_id_value).not_to eql(nil)
        end
      end
    end

    describe '#ticket_with_all_req_custom_fields' do
      context 'when custom_text and custom_paragraph field is mandatory' do
        it 'populates text_blob and custom_paragraph in helpdesk_ticket_text_field data' do
          FactoryBot.create(:custom_text_field)
          custom_paragraph_field = FactoryBot.create(:custom_paragraph_field)
          clear_cache
          worker.perform(request_params.merge(func_name: 'ticket_with_all_req_custom_fields'))
          ticket = Account.current.tickets.last
          expect(Helpdesk::TicketTextFieldData.find_by(ticket_id: ticket.id).text_blob).not_to be_empty
          expect(Helpdesk::TicketTextFieldData.find_by(ticket_id: ticket.id).send("#{custom_paragraph_field.prefered_ff_col}")).not_to be_empty
        end

        context 'when custom_text and custom_paragraph field values are provided in additional info' do
          it 'populates values from additional info' do
            custom_text_field = FactoryBot.create(:custom_text_field)
            custom_paragraph_field = FactoryBot.create(:custom_paragraph_field)
            clear_cache
            worker.perform(request_params.merge(func_name: 'ticket_with_all_req_custom_fields', additional_info: { custom_field: { custom_text_field.name => 'test', custom_paragraph_field.name => 'test para' } }))
            ticket = Account.current.tickets.last
            expect(Helpdesk::TicketTextFieldData.find_by(ticket_id: ticket.id).text_blob).to eql({ custom_text_field.prefered_ff_col => 'test' })
            expect(Helpdesk::TicketTextFieldData.find_by(ticket_id: ticket.id).send("#{custom_paragraph_field.prefered_ff_col}")).to eql('test para')
          end
        end

        context 'when func_name is ticket_with_all_req_custom_fields' do
          it 'populates associations for each ticket created' do
            expect { worker.perform(request_params.merge(func_name: 'ticket_with_all_req_custom_fields', batch_count: 5, additional_info: { associations: [{ name: 'helpdesk_note', count: 1 }] })) }.to change { Helpdesk::Note.count }
          end
        end
      end

      context 'when custom_text and custom_paragraph field is not mandatory' do
        it 'skips populating text_blob in helpdesk_ticket_text_field data' do
          FactoryBot.create(:custom_text_field, required: false)
          custom_paragraph_field = FactoryBot.create(:custom_paragraph_field, required: false)
          clear_cache
          worker.perform(request_params.merge(func_name: 'ticket_with_all_req_custom_fields'))
          ticket = Account.current.tickets.last
          expect(Helpdesk::TicketTextFieldData.find_by(ticket_id: ticket.id).text_blob).to be_empty
          expect(Helpdesk::TicketTextFieldData.find_by(ticket_id: ticket.id).send("#{custom_paragraph_field.prefered_ff_col}")).to be_nil
        end
      end

      context 'when custom_number, custom_decimal, custom_checkbox, custom_date and custom_dropdown fields are mandatory' do
        it 'populates custom_number, custom_decimal and custom_checkbox field values in flexifields table' do
          custom_number_field = FactoryBot.create(:custom_number_field)
          custom_decimal_field = FactoryBot.create(:custom_decimal_field)
          custom_checkbox_field = FactoryBot.create(:custom_checkbox_field)
          custom_dropdown_field = FactoryBot.create(:custom_dropdown_field)
          custom_date_field = FactoryBot.create(:custom_date_field)
          clear_cache
          worker.perform(request_params.merge(func_name: 'ticket_with_all_req_custom_fields'))
          ticket = Account.current.tickets.last

          flexifield = Flexifield.find_by(flexifield_set_id: ticket.id)
          dropdown_flexifield_def_entry = Account.current.flexifield_def_entries.find(custom_dropdown_field.id)
          expect(flexifield.send("#{custom_number_field.flexifield_name}")).not_to be_nil
          expect(flexifield.send("#{custom_decimal_field.flexifield_name}")).not_to be_nil
          expect(flexifield.send("#{custom_checkbox_field.flexifield_name}")).not_to be_nil
          expect(flexifield.send("#{dropdown_flexifield_def_entry.flexifield_name}")).not_to be_nil
          expect(flexifield.send("#{custom_date_field.flexifield_name}")).not_to be_nil
        end

        context 'when custom_number, custom_decimal, custom_checkbox, custom_dropdown, custom_date fields values are provided in additional info' do
          it 'populates values from additional info' do
            custom_number_field = FactoryBot.create(:custom_number_field)
            custom_decimal_field = FactoryBot.create(:custom_decimal_field)
            custom_checkbox_field = FactoryBot.create(:custom_checkbox_field)
            custom_dropdown_field = FactoryBot.create(:custom_dropdown_field)
            custom_date_field = FactoryBot.create(:custom_date_field)
            clear_cache
            picklist_value = Helpdesk::PicklistValue.where(pickable_id: custom_dropdown_field.ticket_field.id).sample
            time = '2024-08-03 12:48:46 +0530'
            args = request_params.merge(func_name: 'ticket_with_all_req_custom_fields',
                                        additional_info: {
                                          custom_field: { custom_number_field.flexifield_alias => 10,
                                                          custom_decimal_field.flexifield_alias => 10.0,
                                                          custom_checkbox_field.flexifield_alias => true,
                                                          custom_dropdown_field.flexifield_alias => picklist_value.value,
                                                          custom_date_field.flexifield_alias => time
                                          } })
            worker.perform(args)
            ticket = Account.current.tickets.last

            flexifield = Flexifield.find_by(flexifield_set_id: ticket.id)
            dropdown_flexifield_def_entry = Account.current.flexifield_def_entries.find(custom_dropdown_field.id)
            expect(flexifield.send("#{custom_number_field.flexifield_name}")).to be(10)
            expect(flexifield.send("#{custom_decimal_field.flexifield_name}")).to eq(10.0)
            expect(flexifield.send("#{custom_checkbox_field.flexifield_name}")).to be(true)
            expect(flexifield.send("#{dropdown_flexifield_def_entry.flexifield_name}")).to eql(picklist_value.value)
            expect(flexifield.send("#{custom_date_field.flexifield_name}")).not_to be_nil
          end
        end
      end

      context 'when custom_number, custom_decimal, custom_checkbox, custom_dropdown, custom_date fields are not mandatory' do
        it 'skips populating custom_number, custom_decimal, custom_checkbox, custom_dropdown, custom_date field values in flexifields table' do
          custom_number_field = FactoryBot.create(:custom_number_field)
          custom_decimal_field = FactoryBot.create(:custom_decimal_field)
          custom_checkbox_field = FactoryBot.create(:custom_checkbox_field)
          custom_dropdown_field = FactoryBot.create(:custom_dropdown_field)
          custom_date_field = FactoryBot.create(:custom_date_field)

          custom_number_field.ticket_field.update(required: false)
          custom_decimal_field.ticket_field.update(required: false)
          custom_checkbox_field.ticket_field.update(required: false)
          custom_dropdown_field.ticket_field.update(required: false)
          custom_date_field.ticket_field.update(required: false)

          clear_cache
          worker.perform(request_params.merge(func_name: 'ticket_with_all_req_custom_fields'))
          ticket = Account.current.tickets.last

          flexifield = Flexifield.find_by(flexifield_set_id: ticket.id)
          expect(flexifield.send("#{custom_number_field.flexifield_name}")).to be_nil
          expect(flexifield.send("#{custom_decimal_field.flexifield_name}")).to be_nil
          expect(flexifield.send("#{custom_checkbox_field.flexifield_name}")).to be_nil
          expect(flexifield.send("#{custom_dropdown_field.flexifield_name}")).to be_nil
          expect(flexifield.send("#{custom_date_field.flexifield_name}")).to be_nil
        end
      end

      context 'when custom_multi_select_dropdown_field is mandatory' do
        it 'populates custom_multi_select_dropdown field values in helpdesk_ticket_ms_values' do
          FactoryBot.create(:custom_multi_select_dropdown_field)
          clear_cache
          worker.perform(request_params.merge(func_name: 'ticket_with_all_req_custom_fields'))
          ticket = Account.current.tickets.last
          expect(Helpdesk::TicketMsValue.find_by(ticket_id: ticket.id).multi_dropdown_data).not_to be_empty
        end
      end

      context 'when custom_multi_select_dropdown_field values are provided in additional info' do
        it 'populates values from additional info' do
          custom_multi_select_dropdown_field = FactoryBot.create(:custom_multi_select_dropdown_field)
          clear_cache
          worker.perform(request_params.merge(func_name: 'ticket_with_all_req_custom_fields', additional_info: { custom_field: { custom_multi_select_dropdown_field.name => [1, 2, 3, 4] } }))
          ticket = Account.current.tickets.last
          expect(Helpdesk::TicketMsValue.find_by(ticket_id: ticket.id).multi_dropdown_data).to eql({ custom_multi_select_dropdown_field.prefered_ff_col => [1, 2, 3, 4] })
        end
      end

      context 'when nested_field is mandatory' do
        it 'populates nested field values in flexifields table' do
          nested_field = FactoryBot.create(:nested_field)
          clear_cache
          worker.perform(request_params.merge(func_name: 'ticket_with_all_req_custom_fields'))
          ticket = Account.current.tickets.last
          flexifield = Flexifield.find_by(flexifield_set_id: ticket.id)
          expect(flexifield.send("#{nested_field.flexifield_name}")).not_to be_nil
          Helpdesk::NestedTicketField.where(ticket_field_id: nested_field.ticket_field.id).each do |nested_ticket_field|
            nested_level_field = FlexifieldDefEntry.find(nested_ticket_field.flexifield_def_entry_id)
            expect(flexifield.send("#{nested_level_field.flexifield_name}")).not_to be_nil
          end
        end

        context 'when nested_field values are provided in additional info' do
          it 'populates values from additional info' do
            nested_field = FactoryBot.create(:nested_field)
            clear_cache
            ticket_field = nested_field.ticket_field
            flexifield_def_entry_level1 = Account.current.flexifield_def_entries.find(nested_field.id)
            level_1_choice = Helpdesk::PicklistValue.where(pickable_id: ticket_field.id).sample
            level_1_value = level_1_choice.value

            nested_ticket_level_2_field = Helpdesk::NestedTicketField.find_by(ticket_field_id: ticket_field.id, level: 2)
            level_2_flexifield_def_entry = FlexifieldDefEntry.find(nested_ticket_level_2_field.flexifield_def_entry_id)
            level_2_choice = Helpdesk::PicklistValue.where(pickable_id: level_1_choice.id).sample
            level_2_value = level_2_choice.value

            nested_ticket_level_3_field = Helpdesk::NestedTicketField.find_by(ticket_field_id: ticket_field.id, level: 3)
            level_3_flexifield_def_entry = FlexifieldDefEntry.find(nested_ticket_level_3_field.flexifield_def_entry_id)
            level_3_value = Helpdesk::PicklistValue.where(pickable_id: level_2_choice.id).sample.value

            args = request_params.merge(func_name: 'ticket_with_all_req_custom_fields',
                                        additional_info: { custom_field:
                                                             {
                                                               flexifield_def_entry_level1.flexifield_alias => level_1_value,
                                                               level_2_flexifield_def_entry.flexifield_alias => level_2_value,
                                                               level_3_flexifield_def_entry.flexifield_alias => level_3_value
                                                             } })
            worker.perform(args)
            ticket = Account.current.tickets.last
            flexifield = Flexifield.find_by(flexifield_set_id: ticket.id)

            expect(flexifield.send("#{flexifield_def_entry_level1.flexifield_name}")).to eql(level_1_value)
            expect(flexifield.send("#{level_2_flexifield_def_entry.flexifield_name}")).to eql(level_2_value)
            expect(flexifield.send("#{level_3_flexifield_def_entry.flexifield_name}")).to eql(level_3_value)
          end
        end
      end
    end

    describe '#ticket_with_all_custom_fields' do
      context 'when custom_text and custom_paragraph field are not mandatory' do
        it 'populates text_blob and custom_paragraph in helpdesk_ticket_text_field data' do
          FactoryBot.create(:custom_text_field, required: false)
          custom_paragraph_field = FactoryBot.create(:custom_paragraph_field, required: false)
          clear_cache
          worker.perform(request_params.merge(func_name: 'ticket_with_all_custom_fields'))
          ticket = Account.current.tickets.last
          expect(Helpdesk::TicketTextFieldData.find_by(ticket_id: ticket.id).text_blob).not_to be_empty
          expect(Helpdesk::TicketTextFieldData.find_by(ticket_id: ticket.id).send("#{custom_paragraph_field.prefered_ff_col}")).not_to be_empty
        end
      end

      context 'when custom_number, custom_decimal, custom_checkbox, custom_date and custom_dropdown ticket fields are available' do
        it 'populates custom_number, custom_decimal and custom_checkbox field values in flexifields table' do
          custom_number_field = FactoryBot.create(:custom_number_field)
          custom_decimal_field = FactoryBot.create(:custom_decimal_field)
          custom_checkbox_field = FactoryBot.create(:custom_checkbox_field)
          custom_dropdown_field = FactoryBot.create(:custom_dropdown_field)
          custom_date_field = FactoryBot.create(:custom_date_field)

          custom_number_field.ticket_field.update(required: true)
          custom_decimal_field.ticket_field.update(required: false)
          custom_checkbox_field.ticket_field.update(required: false)
          custom_dropdown_field.ticket_field.update(required: false)

          clear_cache
          worker.perform(request_params.merge(func_name: 'ticket_with_all_custom_fields'))
          ticket = Account.current.tickets.last
          flexifield = Flexifield.find_by(flexifield_set_id: ticket.id)
          dropdown_flexifield_def_entry = Account.current.flexifield_def_entries.find(custom_dropdown_field.id)
          expect(flexifield.send("#{custom_number_field.flexifield_name}")).not_to be_nil
          expect(flexifield.send("#{custom_decimal_field.flexifield_name}")).not_to be_nil
          expect(flexifield.send("#{custom_checkbox_field.flexifield_name}")).not_to be_nil
          expect(flexifield.send("#{dropdown_flexifield_def_entry.flexifield_name}")).not_to be_nil
          expect(flexifield.send("#{custom_date_field.flexifield_name}")).not_to be_nil
        end
      end
    end

    describe '#set_current_workspace' do
      let(:globalws) { double('Workspace', display_id: 1) }
      let(:primaryws) { double('Workspace', display_id: 2) }
      let(:workspaces) { { 1 => globalws, 2 => primaryws } }
      let(:account) { double('Account', workspaces_from_cache_by_display_ids: workspaces) }

      before do
        allow(Account).to receive(:current).and_return(account)
        allow(primaryws).to receive(:make_current)
      end

      subject(:base_populator) { DataPopulator::BasePopulator.new }

      context 'when Workspace.current is present' do
        let(:current_workspace) { double('IT', display_id: 2) }

        it 'returns the current workspace id' do
          allow(Workspace).to receive(:current).and_return(current_workspace)
          allow(workspaces).to receive(:except).with(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).and_return(workspaces.except(1))
          result = base_populator.send(:set_current_workspace, nil)
          expect(result).to eq(2)
        end
      end

      context 'when workspace_id is nil' do
        it 'selects a random workspace except global workspace' do
          allow(Workspace).to receive(:current).and_return(nil)
          allow(workspaces).to receive(:except).with(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).and_return(workspaces.except(1))
          result = base_populator.send(:set_current_workspace, nil)
          expect(result).to eq(2)
          expect(primaryws).to have_received(:make_current)
        end
      end

      context 'when workspace_id is "random"' do
        it 'selects a random workspace except global workspace' do
          allow(Workspace).to receive(:current).and_return(nil)
          allow(workspaces).to receive(:except).with(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).and_return(workspaces.except(1))
          result = base_populator.send(:set_current_workspace, 'random')
          expect(result).to eq(2)
          expect(primaryws).to have_received(:make_current)
        end
      end

      context 'when workspace_id is provided' do
        it 'sets the workspace with the given id' do
          allow(Workspace).to receive(:current).and_return(nil)
          result = base_populator.send(:set_current_workspace, '2')
          expect(result).to eq(2)
          expect(primaryws).to have_received(:make_current)
        end
      end
    end
  end

  def request_params
    {
      populator_id: 1234,
      count: 1,
      data_model_name: 'ticket',
      func_name: 'ticket',
      accounts: @account.id.to_s,
      batch_count: 1,
      additional_info: {}
    }
  end

  def clear_cache
    Account.current.clear_ticket_fields_from_cache
    Helpdesk::TicketField.new.clear_cache
    Account.current.clear_ticket_multi_select_fields_from_cache
  end
end
