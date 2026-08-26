# frozen_string_literal: true

require 'spec_helper'

describe DataPopulator::ProblemPopulator do
  include WorkspacesHelper
  include GroupHelper

  let(:worker) { described_class.new }

  context 'when environment is production' do
    it 'skips process when environment is production' do
      allow(Rails.env).to receive(:production?).and_return true
      Sidekiq::Testing.inline! do
        args = { accounts: @account.id.to_s, populator_id: 1234, count: 100, data_model_name: 'problem', func_name: 'itil_problem', additional_info: {} }
        SidekiqWorker.enqueue(Kernel.const_get("DataPopulator::#{args[:data_model_name].capitalize}Populator"), args)
        expect_any_instance_of(FactoryBot).not_to receive(:create_list)
      end
    end
  end

  context 'when environment is not production' do
    it 'populates problem data' do
      allow(Rails.env).to receive(:production?).and_return false
      expect { worker.perform({ accounts: @account.id, data_model_name: 'problem', func_name: 'itil_problem', count: 1, batch_count: 100, additional_info: {} }) }
        .to change { Itil::Problem.count }.by(100)
    end
  end

  context 'when additional_info is provided in args' do
    it 'populates data with additional_info' do
      allow(Rails.env).to receive(:production?).and_return false
      group = create_group(@account, workspace_id: primary_workspace.display_id)
      @agent.agent_groups.create(group_id: group.id, observer: false, workspace_id: primary_workspace.display_id)
      args = request_params
      worker.perform(args)
      recently_create_problem = Account.current.problems.last
      expect(recently_create_problem.group_id).to eql(args[:additional_info][:group_id])
      expect(recently_create_problem.priority).to eql(args[:additional_info][:priority])
      expect(recently_create_problem.impact).to eql(args[:additional_info][:impact])
    end
  end

  context 'when department_id is provided in additional_info' do
    it 'populates data with additional_info' do
      department_id = Account.current.departments.sample.id
      args = request_params.merge(additional_info: { department_id: department_id.to_s })
      worker.perform(args)
      expect(Account.current.problems.last.department_id).to eql(department_id)
    end
  end

  context 'when department_id is not provided in additional info' do
    it 'populates data with random department_id' do
      args = request_params
      worker.perform(args)
      expect(Account.current.problems.last.department_id).not_to eql(nil)
    end
  end

  context 'when department_id is provided as random in additional info' do
    it 'populates data with random department_id' do
      args = request_params.merge(additional_info: { department_id: 'random' })
      worker.perform(args)
      expect(Account.current.problems.last.department_id).not_to eql(nil)
    end
  end

  describe '#problem_with_all_req_custom_fields' do
    context 'when custom_text and custom_paragraph field is mandatory' do
      it 'populates custom_text and custom_paragraph fields' do
        custom_text_field = FactoryBot::create(:problem_custom_text_field)
        custom_paragraph_field = FactoryBot::create(:problem_custom_paragraph_field)
        clear_cache
        worker.perform(request_params.merge(func_name: 'problem_with_all_req_custom_fields'))
        problem_cust_field = Account.current.problems.last.custom_field
        expect(problem_cust_field.send("#{custom_text_field.column_name}")).not_to be_nil
        expect(problem_cust_field.send("#{custom_paragraph_field.column_name}")).not_to be_nil
      end

      context 'when custom_text and custom_paragraph field values are provided in additional info section' do
        it 'populates custom_text and custom_paragraph fields from additional info' do
          custom_text_field = FactoryBot::create(:problem_custom_text_field)
          custom_paragraph_field = FactoryBot::create(:problem_custom_paragraph_field)
          clear_cache
          additional_info = {
            custom_field_attributes: {
              custom_text_field.name => 'Custom Text',
              custom_paragraph_field.name => 'Custom Paragraph'
            }
          }
          worker.perform(request_params.merge(func_name: 'problem_with_all_req_custom_fields', additional_info: additional_info))
          problem_cust_field = Account.current.problems.last.custom_field
          expect(problem_cust_field.send("#{custom_text_field.column_name}")).to eql('Custom Text')
          expect(problem_cust_field.send("#{custom_paragraph_field.column_name}")).to eql('Custom Paragraph')
        end
      end
    end

    context 'when custom_text and custom_paragraph field is not mandatory' do
      it 'skips custom_text and custom_paragraph fields' do
        custom_text_field = FactoryBot::create(:problem_custom_text_field, required: false)
        custom_paragraph_field = FactoryBot::create(:problem_custom_paragraph_field, required: false)
        clear_cache
        worker.perform(request_params.merge(func_name: 'problem_with_all_req_custom_fields'))
        problem_cust_field = Account.current.problems.last.custom_field
        expect(problem_cust_field.send("#{custom_text_field.column_name}")).to be_nil
        expect(problem_cust_field.send("#{custom_paragraph_field.column_name}")).to be_nil
      end
    end

    context 'when custom_checkbox, custom_number, custom_date, custom_decimal are mandatory fields' do
      it 'populates custom_checkbox, custom_number, custom_date, custom_decimal fields' do
        custom_checkbox_field = FactoryBot::create(:problem_custom_checkbox_field)
        custom_number_field = FactoryBot::create(:problem_custom_number_field)
        custom_date_field = FactoryBot::create(:problem_custom_date_field)
        custom_decimal_field = FactoryBot::create(:problem_custom_decimal_field)
        clear_cache
        worker.perform(request_params.merge(func_name: 'problem_with_all_req_custom_fields'))
        problem_cust_field = Account.current.problems.last.custom_field
        expect(problem_cust_field.send("#{custom_checkbox_field.column_name}")).not_to be_nil
        expect(problem_cust_field.send("#{custom_number_field.column_name}")).not_to be_nil
        expect(problem_cust_field.send("#{custom_date_field.column_name}")).not_to be_nil
        expect(problem_cust_field.send("#{custom_decimal_field.column_name}")).not_to be_nil
      end

      context 'when custom_checkbox, custom_number, custom_date, custom_decimal field values are provided in additional info section' do
        it 'populates custom_checkbox, custom_number, custom_date, custom_decimal fields from additional info' do
          custom_checkbox_field = FactoryBot::create(:problem_custom_checkbox_field)
          custom_number_field = FactoryBot::create(:problem_custom_number_field)
          custom_date_field = FactoryBot::create(:problem_custom_date_field)
          custom_decimal_field = FactoryBot::create(:problem_custom_decimal_field)
          clear_cache
          additional_info = {
            custom_field_attributes: {
              custom_checkbox_field.name => true,
              custom_number_field.name => 10,
              custom_date_field.name => Time.zone.now,
              custom_decimal_field.name => 10.0
            }
          }
          worker.perform(request_params.merge(func_name: 'problem_with_all_req_custom_fields', additional_info: additional_info))
          problem_cust_field = Account.current.problems.last.custom_field
          expect(problem_cust_field.send("#{custom_checkbox_field.column_name}")).to be(true)
          expect(problem_cust_field.send("#{custom_number_field.column_name}")).to be(10)
          expect(problem_cust_field.send("#{custom_date_field.column_name}")).not_to be_nil
          expect(problem_cust_field.send("#{custom_decimal_field.column_name}")).to eq(10.0)
        end
      end
    end

    context 'when custom_dropdown and nested_field are mandatory fields' do
      it 'populates custom_dropdown, nested_field fields' do
        custom_dropdown_field = FactoryBot::create(:problem_custom_dropdown_field)
        custom_nested_field = FactoryBot::create(:problem_nested_field)
        clear_cache
        worker.perform(request_params.merge(func_name: 'problem_with_all_req_custom_fields'))
        problem_cust_field = Account.current.problems.last.custom_field
        expect(problem_cust_field.send("#{custom_dropdown_field.column_name}")).not_to be_nil
        expect(problem_cust_field.send("#{custom_nested_field.column_name}")).not_to be_nil

        Itil::NestedField.where(custom_form_field_id: custom_nested_field.id).each do |nested_field|
          expect(problem_cust_field.send("#{nested_field.column_name}")).not_to be_nil
        end
      end

      context 'when custom_dropdown and nested_field field values are provided in additional info section' do
        it 'populates custom_dropdown, nested_field fields from additional info' do
          custom_dropdown_field = FactoryBot::create(:problem_custom_dropdown_field)
          custom_nested_field = FactoryBot::create(:problem_nested_field)
          clear_cache
          l1 = Itil::ProblemField.find(custom_nested_field.id).nested_choices_hash.sample
          l2 = l1[:nested_options].sample
          l3 = l2.dig(:nested_options).sample
          dropdown_value = Itil::ProblemField.find(custom_dropdown_field.id).choices.sample[0]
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
          worker.perform(request_params.merge(func_name: 'problem_with_all_req_custom_fields', additional_info: additional_info))
          problem_cust_field = Account.current.problems.last.custom_field
          expect(problem_cust_field.send("#{custom_dropdown_field.column_name}")).to eql(dropdown_value)
          expect(problem_cust_field.send("#{custom_nested_field.column_name}")).to eql(nested_choice_l1_value)
          expect(problem_cust_field.send("#{custom_nested_field.nested_fields[0].column_name}")).to eql(nested_choice_l2_value)
          expect(problem_cust_field.send("#{custom_nested_field.nested_fields[1].column_name}")).to eql(nested_choice_l3_value)
        end
      end
    end
  end

  describe '#problem_with_all_custom_fields' do
    it 'populates all custom fields regardless of whether they are mandatory or not' do
      custom_text_field = FactoryBot::create(:problem_custom_text_field, {required: false})
      custom_paragraph_field = FactoryBot::create(:problem_custom_paragraph_field, {required: false})
      custom_checkbox_field = FactoryBot::create(:problem_custom_checkbox_field, {required: false})
      custom_number_field = FactoryBot::create(:problem_custom_number_field)
      custom_date_field = FactoryBot::create(:problem_custom_date_field)
      custom_decimal_field = FactoryBot::create(:problem_custom_decimal_field)
      custom_dropdown_field = FactoryBot::create(:problem_custom_dropdown_field)
      custom_nested_field = FactoryBot::create(:problem_nested_field)
      clear_cache
      worker.perform(request_params.merge(func_name: 'problem_with_all_custom_fields'))
      problem_cust_field = Account.current.problems.last.custom_field
      expect(problem_cust_field.send("#{custom_text_field.column_name}")).not_to be_nil
      expect(problem_cust_field.send("#{custom_paragraph_field.column_name}")).not_to be_nil
      expect(problem_cust_field.send("#{custom_checkbox_field.column_name}")).not_to be_nil
      expect(problem_cust_field.send("#{custom_number_field.column_name}")).not_to be_nil
      expect(problem_cust_field.send("#{custom_date_field.column_name}")).not_to be_nil
      expect(problem_cust_field.send("#{custom_decimal_field.column_name}")).not_to be_nil
      expect(problem_cust_field.send("#{custom_dropdown_field.column_name}")).not_to be_nil
      expect(problem_cust_field.send("#{custom_nested_field.column_name}")).not_to be_nil

      Itil::NestedField.where(custom_form_field_id: custom_nested_field.id).each do |nested_field|
        expect(problem_cust_field.send("#{nested_field.column_name}")).not_to be_nil
      end
    end
  end

  def request_params
    {
      populator_id: 1234,
      count: 1,
      data_model_name: 'problem',
      func_name: 'itil_problem',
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
    Account.current.clear_problem_fields_from_cache
    Workspace.current.clear_problem_fields_from_cache
    Cache::Memcache::Workspace.clear_field_caches(account_id: @account.id, entity: 'Itil::ProblemField', workspace_id: Workspace.current.display_id)
  end
end
