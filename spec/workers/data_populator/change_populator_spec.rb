# frozen_string_literal: true

require 'spec_helper'

describe DataPopulator::ChangePopulator do
  include GroupHelper
  include WorkspacesHelper

  let(:worker) { described_class.new }

  context 'when environment is production' do
    it 'skips process when environment is production' do
      allow(Rails.env).to receive(:production?).and_return true
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(Kernel.const_get("DataPopulator::#{request_params[:data_model_name].capitalize}Populator"), request_params)
        expect_any_instance_of(FactoryBot).not_to receive(:create_list)
      end
    end
  end

  context 'when environment is not production' do
    it 'populates change data' do
      allow(Rails.env).to receive(:production?).and_return false
      expect { worker.perform(request_params.merge(batch_count: 100)) }
        .to change { Itil::Change.count }.by(100)
    end
  end

  context 'when additional_info is provided in args' do
    it 'populates data with additional_info' do
      allow(Rails.env).to receive(:production?).and_return false
      group = create_group(@account, workspace_id: Workspace.primary_workspace.display_id)
      @agent.agent_groups.create(group_id: group.id, observer: false, workspace_id: Workspace.primary_workspace.display_id)
      args = request_params.merge(additional_info: { group_id: group.id, priority: 2, impact: 2 })
      worker.perform(args)
      recently_create_change = Account.current.itil_changes.last
      expect(recently_create_change.group_id).to eql(args[:additional_info][:group_id])
      expect(recently_create_change.priority).to eql(args[:additional_info][:priority])
      expect(recently_create_change.impact).to eql(args[:additional_info][:impact])
    end
  end

  context 'when department_id is provided in additional_info' do
    it 'populates data with additional_info' do
      department_id = Account.current.departments.sample.id
      args = request_params.merge(additional_info: { department_id: department_id.to_s })
      worker.perform(args)
      expect(Account.current.itil_changes.last.department_id).to eql(department_id)
    end
  end

  context 'when department_id is not provided in additional info' do
    it 'populates data with random department_id' do
      worker.perform(request_params.merge(batch_count: 1))
      expect(Account.current.itil_changes.last.department_id).not_to eql(nil)
    end
  end

  context 'when department_id is provided as random in additional info' do
    it 'populates data with random department_id' do
      args = request_params.merge(additional_info: { department_id: 'random' })
      worker.perform(args)
      expect(Account.current.itil_changes.last.department_id).not_to eql(nil)
    end
  end

  context 'when workspace_id is provided as random in additional info' do
    it 'populates data with random workspace_id' do
      args = request_params.merge(additional_info: { workspace_id: 'random' })
      worker.perform(args)
      expect(Account.current.itil_changes.last.workspace_id).not_to eql(nil)
    end
  end

  context 'when workspace_id is not provided in additional info' do
    it 'populates data with random workspace_id' do
      create_workspace(primary: false, name: Faker::Lorem.characters(number: 10), template_type: :it)
      create_workspace(primary: false, name: Faker::Lorem.characters(number: 10), template_type: :it)
      Account.current.clear_workspaces_from_cache
      Workspace.reset_current
      worker.perform(request_params)
      expect(Account.current.itil_changes.last.workspace_id).not_to eql(nil)
    end
  end

  context 'when workspace_id is provided in additional info' do
    it 'populates data with workspace_id' do
      test_workspace = create_workspace(primary: false, name: 'Sales', template_type: :it)
      Account.current.clear_workspaces_from_cache
      Workspace.reset_current
      args = request_params.merge(additional_info: { workspace_id: test_workspace.display_id.to_s })
      worker.perform(args)
      expect(Account.current.itil_changes.last.workspace_id).to eql(test_workspace.display_id)
    end
  end

  context 'when multiple workspace_ids are provided in additional info' do
    before do
      # find_workspace must sample a comma-separated id once; sampling inside find{} can miss both IDs and
      # raise validate_workspace's "Business workspace" error (BasePopulator).
      allow_any_instance_of(DataPopulator::BasePopulator).to receive(:find_workspace) do |_instance, workspace_ids|
        workspaces = Account.current.workspaces_from_db.select { |ws| ws.template_type == Workspace::TEMPLATE_TYPE[:it] }
        if workspace_ids.present?
          chosen_id = workspace_ids.to_s.split(',').map(&:strip).map(&:to_i).sample
          workspaces.find { |ws| ws.display_id == chosen_id }
        else
          workspaces.sample
        end
      end
    end

    it 'populates data with one of the provided workspace_id' do
      test_workspace = create_workspace(primary: false, name: Faker::Lorem.characters(number: 10), template_type: :it)
      test_workspace2 = create_workspace(primary: false, name: Faker::Lorem.characters(number: 10), template_type: :it)
      Account.current.clear_workspaces_from_cache
      Workspace.reset_current
      args = request_params.merge(additional_info: { workspace_id: "#{test_workspace.display_id},#{test_workspace2.display_id}" })
      worker.perform(args)
      expect(Account.current.itil_changes.last.workspace_id).to be_in([test_workspace.display_id, test_workspace2.display_id])
    end
  end

  context 'when business workspace id provided in additional info' do
    it 'raises standard error' do
      test_workspace = create_workspace(primary: false, name: Faker::Lorem.characters(number: 10), template_type: :legal)
      Workspace.reset_current
      args = request_params.merge(additional_info: { workspace_id: test_workspace.display_id.to_s })
      expect { worker.perform(args) }.to raise_error(StandardError, "Business workspace id provided in request: #{test_workspace.display_id}")
    end

    it 'enqueues job failed event' do
      begin
        test_workspace = create_workspace(primary: false, name: Faker::Lorem.characters(number: 10), template_type: :legal)
        Workspace.reset_current
        args = request_params.merge(additional_info: { workspace_id: test_workspace.display_id.to_s })
        expect(DataPopulator::JobStatusSyncService).to receive(:new).with(hash_including(status: 'failed', error: "Skipping data populator as Business workspace id provided in request workspace id #{test_workspace.display_id}")).and_call_original
        worker.perform(args)
      rescue StandardError => e
        expect(e.message).to eql("Business workspace id provided in request: #{test_workspace.display_id}")
      end
    end
  end

  describe '#change_with_all_req_custom_fields' do
    context 'when custom_text and custom_paragraph field is mandatory' do
      it 'populates custom_text and custom_paragraph fields' do
        custom_text_field = FactoryBot::create(:change_custom_text_field)
        custom_paragraph_field = FactoryBot::create(:change_custom_paragraph_field)
        clear_cache
        worker.perform(request_params.merge(func_name: 'change_with_all_req_custom_fields'))
        change_cust_field = Account.current.itil_changes.last.custom_field
        expect(change_cust_field.send("#{custom_text_field.column_name}")).not_to be_nil
        expect(change_cust_field.send("#{custom_paragraph_field.column_name}")).not_to be_nil
      end

      context 'when custom_text and custom_paragraph field values are provided in additional info section' do
        it 'populates custom_text and custom_paragraph fields from additional info' do
          custom_text_field = FactoryBot::create(:change_custom_text_field)
          custom_paragraph_field = FactoryBot::create(:change_custom_paragraph_field)
          clear_cache
          additional_info = {
            custom_field_attributes: {
              custom_text_field.name => 'Custom Text',
              custom_paragraph_field.name => 'Custom Paragraph'
            }
          }
          worker.perform(request_params.merge(func_name: 'change_with_all_req_custom_fields', additional_info: additional_info))
          change_cust_field = Account.current.itil_changes.last.custom_field
          expect(change_cust_field.send("#{custom_text_field.column_name}")).to eql('Custom Text')
          expect(change_cust_field.send("#{custom_paragraph_field.column_name}")).to eql('Custom Paragraph')
        end
      end
    end

    context 'when custom_text and custom_paragraph field is not mandatory' do
      it 'skips custom_text and custom_paragraph fields' do
        custom_text_field = FactoryBot::create(:change_custom_text_field, required: false)
        custom_paragraph_field = FactoryBot::create(:change_custom_paragraph_field, required: false)
        clear_cache
        worker.perform(request_params.merge(func_name: 'change_with_all_req_custom_fields'))
        change_cust_field = Account.current.itil_changes.last.custom_field
        expect(change_cust_field.send("#{custom_text_field.column_name}")).to be_nil
        expect(change_cust_field.send("#{custom_paragraph_field.column_name}")).to be_nil
      end
    end

    context 'when custom_checkbox, custom_number, custom_date, custom_decimal are mandatory fields' do
      it 'populates custom_checkbox, custom_number, custom_date, custom_decimal fields' do
        custom_checkbox_field = FactoryBot::create(:change_custom_checkbox_field)
        custom_number_field = FactoryBot::create(:change_custom_number_field)
        custom_date_field = FactoryBot::create(:change_custom_date_field)
        custom_decimal_field = FactoryBot::create(:change_custom_decimal_field)
        clear_cache
        worker.perform(request_params.merge(func_name: 'change_with_all_req_custom_fields'))
        change_cust_field = Account.current.itil_changes.last.custom_field
        expect(change_cust_field.send("#{custom_checkbox_field.column_name}")).not_to be_nil
        expect(change_cust_field.send("#{custom_number_field.column_name}")).not_to be_nil
        expect(change_cust_field.send("#{custom_date_field.column_name}")).not_to be_nil
        expect(change_cust_field.send("#{custom_decimal_field.column_name}")).not_to be_nil
      end

      context 'when custom_checkbox, custom_number, custom_date, custom_decimal field values are provided in additional info section' do
        it 'populates custom_checkbox, custom_number, custom_date, custom_decimal fields from additional info' do
          custom_checkbox_field = FactoryBot::create(:change_custom_checkbox_field)
          custom_number_field = FactoryBot::create(:change_custom_number_field)
          custom_date_field = FactoryBot::create(:change_custom_date_field)
          custom_decimal_field = FactoryBot::create(:change_custom_decimal_field)
          clear_cache
          additional_info = {
            custom_field_attributes: {
              custom_checkbox_field.name => true,
              custom_number_field.name => 10,
              custom_date_field.name => Time.zone.now,
              custom_decimal_field.name => 10.0
            }
          }
          worker.perform(request_params.merge(func_name: 'change_with_all_req_custom_fields', additional_info: additional_info))
          change_cust_field = Account.current.itil_changes.last.custom_field
          expect(change_cust_field.send("#{custom_checkbox_field.column_name}")).to be(true)
          expect(change_cust_field.send("#{custom_number_field.column_name}")).to be(10)
          expect(change_cust_field.send("#{custom_date_field.column_name}")).not_to be_nil
          expect(change_cust_field.send("#{custom_decimal_field.column_name}")).to eq(10.0)
        end
      end
    end

    context 'when custom_dropdown and nested_field are mandatory fields' do
      it 'populates custom_dropdown, nested_field fields' do
        custom_dropdown_field = FactoryBot::create(:change_custom_dropdown_field)
        custom_nested_field = FactoryBot::create(:change_nested_field)
        clear_cache
        worker.perform(request_params.merge(func_name: 'change_with_all_req_custom_fields'))
        change_cust_field = Account.current.itil_changes.last.custom_field
        expect(change_cust_field.send("#{custom_dropdown_field.column_name}")).not_to be_nil
        expect(change_cust_field.send("#{custom_nested_field.column_name}")).not_to be_nil

        Itil::NestedField.where(custom_form_field_id: custom_nested_field.id).each do |nested_field|
          expect(change_cust_field.send("#{nested_field.column_name}")).not_to be_nil
        end
      end

      context 'when custom_dropdown and nested_field field values are provided in additional info section' do
        it 'populates custom_dropdown, nested_field fields from additional info' do
          custom_dropdown_field = FactoryBot::create(:change_custom_dropdown_field)
          custom_nested_field = FactoryBot::create(:change_nested_field)
          clear_cache
          l1 = Itil::ChangeField.find(custom_nested_field.id).nested_choices_hash.sample
          l2 = l1[:nested_options].sample
          l3 = l2.dig(:nested_options).sample
          dropdown_value = Itil::ChangeField.find(custom_dropdown_field.id).choices.sample[0]
          nested_choice_l1_value = l1[:value]
          nested_choice_l2_value = l2[:value]
          nested_choice_l3_value = l3[:value]
          additional_info = {
            custom_field_attributes: {
              custom_dropdown_field.name => dropdown_value,
              custom_nested_field.name => nested_choice_l1_value,
              custom_nested_field.nested_fields[0].name => nested_choice_l2_value,
              custom_nested_field.nested_fields[1].name => nested_choice_l3_value
            }
          }
          worker.perform(request_params.merge(func_name: 'change_with_all_req_custom_fields', additional_info: additional_info))
          change_cust_field = Account.current.itil_changes.last.custom_field
          expect(change_cust_field.send("#{custom_dropdown_field.column_name}")).to eql(dropdown_value)
          expect(change_cust_field.send("#{custom_nested_field.column_name}")).to eql(nested_choice_l1_value)
          expect(change_cust_field.send("#{custom_nested_field.nested_fields[0].column_name}")).to eql(nested_choice_l2_value)
          expect(change_cust_field.send("#{custom_nested_field.nested_fields[1].column_name}")).to eql(nested_choice_l3_value)
        end
      end
    end

    context 'when change_custom_multi_select_dropdown_field is mandatory' do
      it 'populates custom_multi_select_dropdown field' do
        FactoryBot::create(:change_custom_multi_select_dropdown_field)
        clear_cache
        worker.perform(request_params.merge(func_name: 'change_with_all_req_custom_fields'))
        multi_select_value = Account.current.itil_changes.last.multi_select_values
        expect(multi_select_value.multi_dropdown_data).not_to be_nil
      end
    end

    context 'when change_custom_multi_select_dropdown_field choices are provided in additional info section' do
      it 'populates custom_multi_select_dropdown field from additional info' do
        custom_multi_select_dropdown_field = FactoryBot::create(:change_custom_multi_select_dropdown_field)
        clear_cache
        sample_picklist_values = Itil::PicklistValue.where(pickable_id: custom_multi_select_dropdown_field.id)[1..4]
        picklist_display_ids = sample_picklist_values.map { |choice| choice['id'] }
        additional_info = {
          custom_field_attributes: {
            custom_multi_select_dropdown_field.name => picklist_display_ids
          }
        }
        worker.perform(request_params.merge(func_name: 'change_with_all_req_custom_fields', additional_info: additional_info))
        multi_select_value = Account.current.itil_changes.last.multi_select_values
        expect(multi_select_value.multi_dropdown_data).to eql({ custom_multi_select_dropdown_field.column_name => picklist_display_ids })
      end
    end
  end

  describe '#change_with_all_custom_fields' do
    it 'populates all custom fields regardless of whether they are mandatory or not' do
      custom_text_field = FactoryBot::create(:change_custom_text_field, { required: false })
      custom_paragraph_field = FactoryBot::create(:change_custom_paragraph_field, { required: false })
      custom_checkbox_field = FactoryBot::create(:change_custom_checkbox_field, { required: false })
      custom_number_field = FactoryBot::create(:change_custom_number_field)
      custom_date_field = FactoryBot::create(:change_custom_date_field)
      custom_decimal_field = FactoryBot::create(:change_custom_decimal_field)
      custom_dropdown_field = FactoryBot::create(:change_custom_dropdown_field)
      custom_nested_field = FactoryBot::create(:change_nested_field)
      clear_cache
      worker.perform(request_params.merge(func_name: 'change_with_all_custom_fields'))
      change_cust_field = Account.current.itil_changes.last.custom_field
      expect(change_cust_field.send("#{custom_text_field.column_name}")).not_to be_nil
      expect(change_cust_field.send("#{custom_paragraph_field.column_name}")).not_to be_nil
      expect(change_cust_field.send("#{custom_checkbox_field.column_name}")).not_to be_nil
      expect(change_cust_field.send("#{custom_number_field.column_name}")).not_to be_nil
      expect(change_cust_field.send("#{custom_date_field.column_name}")).not_to be_nil
      expect(change_cust_field.send("#{custom_decimal_field.column_name}")).not_to be_nil
      expect(change_cust_field.send("#{custom_dropdown_field.column_name}")).not_to be_nil
      expect(change_cust_field.send("#{custom_nested_field.column_name}")).not_to be_nil

      Itil::NestedField.where(custom_form_field_id: custom_nested_field.id).each do |nested_field|
        expect(change_cust_field.send("#{nested_field.column_name}")).not_to be_nil
      end
    end
  end

  def request_params
    {
      populator_id: 1234,
      count: 1,
      data_model_name: 'change',
      func_name: 'itil_change',
      accounts: @account.id,
      batch_count: 1,
      additional_info: {
        impact: 2,
        priority: 2,
        group_id: Account.current.groups.sample.id
      }
    }
  end

  def clear_cache
    Account.current.clear_change_fields_from_cache
    Workspace.current.clear_change_fields_from_cache
    Account.current.clear_change_multi_select_fields_from_cache
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Itil::ChangeField', workspace_id: Workspace.current.display_id)
  end
end
