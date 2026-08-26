# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../spec_helper'
require_relative '../../../document_generator_helper'

RSpec.describe DocumentGenerator::Services::FormBuilderService, type: :service do
  include ::DocumentGeneratorHelper

  before_all do
    @account = Account.current
    @workspace = Workspace.current || Workspace.primary_workspace
  end

  describe '#call' do
    before(:each) do
      allow_any_instance_of(DocumentTemplate).to receive(:collect_attachment_changes).and_return({})
    end

    context 'when creating fields' do
      before_all do
        @template = Account.current.document_templates.new(
          name: "FormBuilder Create Test #{rand(1000)}",
          workspace_id: (Workspace.current || Workspace.primary_workspace).display_id,
          state: :active
        )
        @template.define_singleton_method(:collect_attachment_changes) { {} }
        @template.save!
      end

      before(:each) do
        # Clear form before each test to avoid conflicts
        @template.reload
        @template.form&.destroy
        @template.reload
      end

      after(:all) do
        @template.destroy if @template&.persisted?
      end

      it 'creates a text field' do
        form_params = {
          fields: [{ label: 'Customer Name', type: 'text', required: true }]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        field = result.value.fields.find { |f| f.label == 'Customer Name' }
        expect(field).to be_present
        expect(field.name).to eq('cf_customer_name')
        expect(field.field_options['api_name']).to eq('customer_name')
        expect(field.type).to eq(1)
        expect(field.column_name).to eq('cf_str01')
        expect(field.required).to be true
      end

      it 'creates a dropdown field with choices' do
        form_params = {
          fields: [{
            label: 'Status',
            type: 'dropdown',
            required: false,
            choices: [
              { position: 1, value: 'Active' },
              { position: 2, value: 'Inactive' },
              { position: 3, value: 'Pending' }
            ]
          }]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        field = result.value.fields.find { |f| f.label == 'Status' }
        expect(field).to be_present
        expect(field.name).to eq('cf_status')
        expect(field.field_options['api_name']).to eq('status')
        expect(field.type).to eq(2)
        expect(field.column_name).to eq('cf_dropdown01')
        expect(field.choices.length).to eq(3)
        expect(field.choices.map(&:value)).to contain_exactly('Active', 'Inactive', 'Pending')
      end

      it 'creates a checkbox field' do
        form_params = {
          fields: [{ label: 'Is Active', type: 'checkbox', required: false }]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        field = result.value.fields.find { |f| f.label == 'Is Active' }
        expect(field).to be_present
        expect(field.name).to eq('cf_is_active')
        expect(field.field_options['api_name']).to eq('is_active')
        expect(field.type).to eq(5)
        expect(field.column_name).to eq('cf_boolean01')
      end

      it 'creates a paragraph field' do
        form_params = {
          fields: [{ label: 'Description', type: 'paragraph', required: false }]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        field = result.value.fields.find { |f| f.label == 'Description' }
        expect(field).to be_present
        expect(field.name).to eq('cf_description')
        expect(field.field_options['api_name']).to eq('description')
        expect(field.type).to eq(6)
        expect(field.column_name).to eq('cf_text01')
      end

      it 'creates a date_time field' do
        form_params = {
          fields: [{ label: 'Due Date', type: 'date_time', required: true }]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        field = result.value.fields.find { |f| f.label == 'Due Date' }
        expect(field).to be_present
        expect(field.name).to eq('cf_due_date')
        expect(field.field_options['api_name']).to eq('due_date')
        expect(field.type).to eq(7)
        expect(field.column_name).to eq('cf_date01')
        expect(field.required).to be true
      end

      it 'creates a number field' do
        form_params = {
          fields: [{ label: 'Quantity', type: 'number', required: false }]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        field = result.value.fields.find { |f| f.label == 'Quantity' }
        expect(field).to be_present
        expect(field.name).to eq('cf_quantity')
        expect(field.field_options['api_name']).to eq('quantity')
        expect(field.type).to eq(8)
        expect(field.column_name).to eq('cf_int01')
      end

      it 'creates a decimal field' do
        form_params = {
          fields: [{ label: 'Price', type: 'decimal', required: false }]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        field = result.value.fields.find { |f| f.label == 'Price' }
        expect(field).to be_present
        expect(field.name).to eq('cf_price')
        expect(field.field_options['api_name']).to eq('price')
        expect(field.type).to eq(13)
        expect(field.column_name).to eq('cf_decimal01')
      end

      it 'creates a multi_select_dropdown field' do
        form_params = {
          fields: [{ label: 'Tags', type: 'multi_select_dropdown', required: false }]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        field = result.value.fields.find { |f| f.label == 'Tags' }
        expect(field).to be_present
        expect(field.name).to eq('cf_tags')
        expect(field.field_options['api_name']).to eq('tags')
        expect(field.type).to eq(18)
        expect(field.column_name).to eq('cf_msf01')
      end

      it 'creates a lookup field with field_options' do
        form_params = {
          fields: [{
            label: 'Related Asset',
            type: 'lookup',
            required: false,
            field_options: { data_source: '1', display_attribute: 'name' }
          }]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        field = result.value.fields.find { |f| f.label == 'Related Asset' }
        expect(field).to be_present
        expect(field.name).to eq('cf_related_asset')
        expect(field.field_options['api_name']).to eq('related_asset')
        expect(field.type).to eq(20)
        expect(field.column_name).to eq('cf_lookup01')
        expect(field.field_options['data_source']).to eq('1')
        expect(field.field_options['display_attribute']).to eq('name')
        expect(field.field_options['link']).to eq('/lookup_choices')
      end

      it 'creates all field types at once with dropdown choices' do
        form_params = {
          fields: [
            { label: 'Full Name', type: 'text', required: true },
            {
              label: 'Payment Method',
              type: 'dropdown',
              required: false,
              choices: [
                { position: 1, value: 'Cash' },
                { position: 2, value: 'Credit Card' },
                { position: 3, value: 'Bank Transfer' }
              ]
            },
            { label: 'Confirmed', type: 'checkbox', required: false },
            { label: 'Notes', type: 'paragraph', required: false },
            { label: 'Appointment Date', type: 'date_time', required: true },
            { label: 'Item Count', type: 'number', required: false },
            { label: 'Total Amount', type: 'decimal', required: true },
            { label: 'Categories', type: 'multi_select_dropdown', required: false },
            {
              label: 'Related Contact',
              type: 'lookup',
              required: false,
              field_options: { data_source: '2', display_attribute: 'email' }
            }
          ]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        form = result.value
        expect(form.fields.length).to eq(9)

        # Verify text field
        text_field = form.fields.find { |f| f.label == 'Full Name' }
        expect(text_field.type).to eq(1)
        expect(text_field.column_name).to eq('cf_str01')
        expect(text_field.field_options['api_name']).to eq('full_name')
        expect(text_field.required).to be true

        # Verify dropdown field with choices
        dropdown_field = form.fields.find { |f| f.label == 'Payment Method' }
        expect(dropdown_field.type).to eq(2)
        expect(dropdown_field.column_name).to eq('cf_dropdown01')
        expect(dropdown_field.field_options['api_name']).to eq('payment_method')
        expect(dropdown_field.choices.length).to eq(3)
        expect(dropdown_field.choices.map(&:value)).to contain_exactly('Cash', 'Credit Card', 'Bank Transfer')

        # Verify checkbox field
        checkbox_field = form.fields.find { |f| f.label == 'Confirmed' }
        expect(checkbox_field.type).to eq(5)
        expect(checkbox_field.column_name).to eq('cf_boolean01')
        expect(checkbox_field.field_options['api_name']).to eq('confirmed')

        # Verify paragraph field
        paragraph_field = form.fields.find { |f| f.label == 'Notes' }
        expect(paragraph_field.type).to eq(6)
        expect(paragraph_field.column_name).to eq('cf_text01')
        expect(paragraph_field.field_options['api_name']).to eq('notes')

        # Verify date_time field
        datetime_field = form.fields.find { |f| f.label == 'Appointment Date' }
        expect(datetime_field.type).to eq(7)
        expect(datetime_field.column_name).to eq('cf_date01')
        expect(datetime_field.field_options['api_name']).to eq('appointment_date')
        expect(datetime_field.required).to be true

        # Verify number field
        number_field = form.fields.find { |f| f.label == 'Item Count' }
        expect(number_field.type).to eq(8)
        expect(number_field.column_name).to eq('cf_int01')
        expect(number_field.field_options['api_name']).to eq('item_count')

        # Verify decimal field
        decimal_field = form.fields.find { |f| f.label == 'Total Amount' }
        expect(decimal_field.type).to eq(13)
        expect(decimal_field.column_name).to eq('cf_decimal01')
        expect(decimal_field.field_options['api_name']).to eq('total_amount')
        expect(decimal_field.required).to be true

        # Verify multi_select_dropdown field
        msf_field = form.fields.find { |f| f.label == 'Categories' }
        expect(msf_field.type).to eq(18)
        expect(msf_field.column_name).to eq('cf_msf01')
        expect(msf_field.field_options['api_name']).to eq('categories')

        # Verify lookup field
        lookup_field = form.fields.find { |f| f.label == 'Related Contact' }
        expect(lookup_field.type).to eq(20)
        expect(lookup_field.column_name).to eq('cf_lookup01')
        expect(lookup_field.field_options['api_name']).to eq('related_contact')
        expect(lookup_field.field_options['data_source']).to eq('2')
      end
    end

    context 'when managing dropdown choices' do
      before_all do
        @template = Account.current.document_templates.new(
          name: "FormBuilder Choices Test #{rand(1000)}",
          workspace_id: (Workspace.current || Workspace.primary_workspace).display_id,
          state: :active
        )
        @template.define_singleton_method(:collect_attachment_changes) { {} }
        @template.save!
      end

      before(:each) do
        @template.reload
        @template.form&.destroy
        @template.reload
      end

      after(:all) do
        @template.destroy if @template&.persisted?
      end

      it 'creates dropdown with multiple choices' do
        form_params = {
          fields: [{
            label: 'Priority',
            type: 'dropdown',
            required: false,
            choices: [
              { position: 1, value: 'Low' },
              { position: 2, value: 'Medium' },
              { position: 3, value: 'High' },
              { position: 4, value: 'Critical' }
            ]
          }]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        field = result.value.fields.first
        expect(field.choices.length).to eq(4)
        expect(field.choices.map(&:value)).to eq(%w[Low Medium High Critical])
        expect(field.choices.map(&:position)).to eq([1, 2, 3, 4])
      end

      it 'creates multiple dropdowns with different choices' do
        form_params = {
          fields: [
            {
              label: 'Priority',
              type: 'dropdown',
              required: true,
              choices: [
                { position: 1, value: 'Low' },
                { position: 2, value: 'High' }
              ]
            },
            {
              label: 'Status',
              type: 'dropdown',
              required: false,
              choices: [
                { position: 1, value: 'Active' },
                { position: 2, value: 'Inactive' },
                { position: 3, value: 'Pending' }
              ]
            }
          ]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        expect(result.value.fields.length).to eq(2)

        priority_field = result.value.fields.find { |f| f.label == 'Priority' }
        status_field = result.value.fields.find { |f| f.label == 'Status' }

        expect(priority_field.choices.length).to eq(2)
        expect(priority_field.choices.map(&:value)).to eq(%w[Low High])

        expect(status_field.choices.length).to eq(3)
        expect(status_field.choices.map(&:value)).to eq(%w[Active Inactive Pending])
      end

      it 'preserves choice ids when field is kept unchanged' do
        # Create dropdown
        form_params = {
          fields: [{
            label: 'Type',
            type: 'dropdown',
            required: false,
            choices: [
              { position: 1, value: 'Type A' },
              { position: 2, value: 'Type B' }
            ]
          }]
        }

        result = described_class.call(template: @template, form_params: form_params)
        expect(result.success?).to be true
        field = result.value.fields.first
        original_choice_ids = field.choices.map(&:id)

        # Update only required, keep same field
        form_params2 = {
          fields: [{ id: field.id, required: true }]
        }

        result2 = described_class.call(template: @template, form_params: form_params2)

        expect(result2.success?).to be true
        updated_field = result2.value.fields.first
        expect(updated_field.required).to be true
        expect(updated_field.choices.map(&:id)).to eq(original_choice_ids)
        expect(updated_field.choices.map(&:value)).to eq(['Type A', 'Type B'])
      end

      it 'deletes a single choice from dropdown using deleted_choice_ids' do
        # Create dropdown with choices
        form_params = {
          fields: [{
            label: 'Payment Method',
            type: 'dropdown',
            required: false,
            choices: [
              { position: 1, value: 'Cash' },
              { position: 2, value: 'Credit Card' },
              { position: 3, value: 'Bank Transfer' }
            ]
          }]
        }

        result = described_class.call(template: @template, form_params: form_params)
        expect(result.success?).to be true
        field = result.value.fields.first
        expect(field.choices.length).to eq(3)

        # Delete the Credit Card choice
        credit_card_choice = field.choices.find { |c| c.value == 'Credit Card' }

        form_params2 = {
          fields: [{
            id: field.id,
            deleted_choice_ids: [credit_card_choice.id]
          }]
        }

        result2 = described_class.call(template: @template, form_params: form_params2)

        expect(result2.success?).to be true
        updated_field = result2.value.fields.first
        expect(updated_field.choices.length).to eq(2)
        expect(updated_field.choices.map(&:value)).to contain_exactly('Cash', 'Bank Transfer')
      end

      it 'deletes multiple choices from dropdown' do
        # Create dropdown with choices
        form_params = {
          fields: [{
            label: 'Status',
            type: 'dropdown',
            required: false,
            choices: [
              { position: 1, value: 'Open' },
              { position: 2, value: 'In Progress' },
              { position: 3, value: 'Pending' },
              { position: 4, value: 'Closed' }
            ]
          }]
        }

        result = described_class.call(template: @template, form_params: form_params)
        expect(result.success?).to be true
        field = result.value.fields.first

        # Delete In Progress and Pending choices
        in_progress = field.choices.find { |c| c.value == 'In Progress' }
        pending = field.choices.find { |c| c.value == 'Pending' }

        form_params2 = {
          fields: [{
            id: field.id,
            deleted_choice_ids: [in_progress.id, pending.id]
          }]
        }

        result2 = described_class.call(template: @template, form_params: form_params2)

        expect(result2.success?).to be true
        updated_field = result2.value.fields.first
        expect(updated_field.choices.length).to eq(2)
        expect(updated_field.choices.map(&:value)).to contain_exactly('Open', 'Closed')
      end

      it 'adds new choices to existing dropdown' do
        # Create dropdown with initial choices
        form_params = {
          fields: [{
            label: 'Priority',
            type: 'dropdown',
            required: false,
            choices: [
              { position: 1, value: 'Low' },
              { position: 2, value: 'High' }
            ]
          }]
        }

        result = described_class.call(template: @template, form_params: form_params)
        expect(result.success?).to be true
        field = result.value.fields.first

        # Add Medium and Critical choices (no id = new choice)
        form_params2 = {
          fields: [{
            id: field.id,
            choices: [
              { position: 2, value: 'Medium' },
              { position: 4, value: 'Critical' }
            ]
          }]
        }

        result2 = described_class.call(template: @template, form_params: form_params2)

        expect(result2.success?).to be true
        updated_field = result2.value.fields.first
        expect(updated_field.choices.length).to eq(4)
        expect(updated_field.choices.map(&:value)).to contain_exactly('Low', 'Medium', 'High', 'Critical')
      end

      it 'updates existing choice values' do
        # Create dropdown
        form_params = {
          fields: [{
            label: 'Color',
            type: 'dropdown',
            required: false,
            choices: [
              { position: 1, value: 'Red' },
              { position: 2, value: 'Blue' }
            ]
          }]
        }

        result = described_class.call(template: @template, form_params: form_params)
        expect(result.success?).to be true
        field = result.value.fields.first
        red_choice = field.choices.find { |c| c.value == 'Red' }
        blue_choice = field.choices.find { |c| c.value == 'Blue' }

        # Update choice values (include id to update)
        form_params2 = {
          fields: [{
            id: field.id,
            choices: [
              { id: red_choice.id, value: 'Crimson' },
              { id: blue_choice.id, value: 'Navy' }
            ]
          }]
        }

        result2 = described_class.call(template: @template, form_params: form_params2)

        expect(result2.success?).to be true
        updated_field = result2.value.fields.first
        expect(updated_field.choices.length).to eq(2)
        expect(updated_field.choices.map(&:value)).to contain_exactly('Crimson', 'Navy')
        # IDs should remain the same
        expect(updated_field.choices.map(&:id)).to contain_exactly(red_choice.id, blue_choice.id)
      end

      it 'combines add, update and delete choices in single call' do
        # Create dropdown with initial choices
        form_params = {
          fields: [{
            label: 'Category',
            type: 'dropdown',
            required: false,
            choices: [
              { position: 1, value: 'Electronics' },
              { position: 2, value: 'Clothing' },
              { position: 3, value: 'Food' }
            ]
          }]
        }

        result = described_class.call(template: @template, form_params: form_params)
        expect(result.success?).to be true
        field = result.value.fields.first
        electronics = field.choices.find { |c| c.value == 'Electronics' }
        clothing = field.choices.find { |c| c.value == 'Clothing' }
        food = field.choices.find { |c| c.value == 'Food' }

        form_params2 = {
          fields: [{
            id: field.id,
            choices: [
              { id: electronics.id, value: 'Tech' },  # Update
              { id: food.id, value: 'Food' },         # Keep unchanged
              { position: 4, value: 'Books' }         # Add new
            ],
            deleted_choice_ids: [clothing.id]         # Delete
          }]
        }

        result2 = described_class.call(template: @template, form_params: form_params2)

        expect(result2.success?).to be true
        updated_field = result2.value.fields.first
        expect(updated_field.choices.length).to eq(3)
        expect(updated_field.choices.map(&:value)).to contain_exactly('Tech', 'Food', 'Books')

        # Verify IDs preserved for updated fields
        expect(updated_field.choices.find { |c| c.value == 'Tech' }.id).to eq(electronics.id)
        expect(updated_field.choices.find { |c| c.value == 'Food' }.id).to eq(food.id)
        expect(updated_field.choices.find { |c| c.value == 'Clothing' }).to be_nil
      end

      it 'handles choice deletion alongside field required update' do
        # Create dropdown
        form_params = {
          fields: [{
            label: 'Size',
            type: 'dropdown',
            required: false,
            choices: [
              { position: 1, value: 'Small' },
              { position: 2, value: 'Medium' },
              { position: 3, value: 'Large' }
            ]
          }]
        }

        result = described_class.call(template: @template, form_params: form_params)
        expect(result.success?).to be true
        field = result.value.fields.first
        expect(field.required).to be false

        medium = field.choices.find { |c| c.value == 'Medium' }

        form_params2 = {
          fields: [{
            id: field.id,
            required: true,
            deleted_choice_ids: [medium.id]
          }]
        }

        result2 = described_class.call(template: @template, form_params: form_params2)

        expect(result2.success?).to be true
        updated_field = result2.value.fields.first
        expect(updated_field.required).to be true
        expect(updated_field.choices.length).to eq(2)
        expect(updated_field.choices.map(&:value)).to contain_exactly('Small', 'Large')
      end
    end

    context 'when updating fields' do
      before_all do
        @template = Account.current.document_templates.new(
          name: "FormBuilder Update Test #{rand(1000)}",
          workspace_id: (Workspace.current || Workspace.primary_workspace).display_id,
          state: :active
        )
        @template.define_singleton_method(:collect_attachment_changes) { {} }
        @template.save!
      end

      before(:each) do
        # Clear and recreate form with fields before each test
        @template.reload
        @template.form&.destroy
        @template.reload

        # Create initial fields
        form = @template.build_form(name: 'Test Form', account_id: Account.current.id)
        form.fields = [
          { label: 'Name', name: 'cf_name', type: 1, required: false, column_type_blob: true, default: false },
          { label: 'Email', name: 'cf_email', type: 1, required: false, column_type_blob: true, default: false },
          { label: 'Phone', name: 'cf_phone', type: 1, required: true, column_type_blob: true, default: false }
        ]
        form.save!
        @template.reload
      end

      after(:all) do
        @template.destroy if @template&.persisted?
      end

      it 'updates required attribute of a single field' do
        field_to_update = @template.form.fields.find { |f| f.label == 'Name' }

        form_params = {
          fields: [{ id: field_to_update.id, required: true }]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        updated_field = result.value.fields.find { |f| f.id == field_to_update.id }
        expect(updated_field.required).to be true
      end

      it 'updates required attribute of multiple fields' do
        name_field = @template.form.fields.find { |f| f.label == 'Name' }
        email_field = @template.form.fields.find { |f| f.label == 'Email' }
        phone_field = @template.form.fields.find { |f| f.label == 'Phone' }

        form_params = {
          fields: [
            { id: name_field.id, required: true },
            { id: email_field.id, required: true },
            { id: phone_field.id, required: false }
          ]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        form = result.value

        expect(form.fields.find { |f| f.id == name_field.id }.required).to be true
        expect(form.fields.find { |f| f.id == email_field.id }.required).to be true
        expect(form.fields.find { |f| f.id == phone_field.id }.required).to be false
      end

      it 'ignores update for non-existent field id' do
        form_params = {
          fields: [{ id: 999999, required: true }]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        # Fields remain unchanged
        expect(@template.form.fields.length).to eq(3)
      end
    end

    context 'when managing field positions' do
      before_all do
        @template = Account.current.document_templates.new(
          name: "FormBuilder Position Test #{rand(1000)}",
          workspace_id: (Workspace.current || Workspace.primary_workspace).display_id,
          state: :active
        )
        @template.define_singleton_method(:collect_attachment_changes) { {} }
        @template.save!
      end

      before(:each) do
        @template.reload
        @template.form&.destroy
        @template.reload
      end

      after(:all) do
        @template.destroy if @template&.persisted?
      end

      it 'creates fields with position values' do
        form_params = {
          fields: [
            { label: 'First Field', type: 'text', required: false, position: 1 },
            { label: 'Second Field', type: 'text', required: false, position: 2 },
            { label: 'Third Field', type: 'text', required: false, position: 3 }
          ]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        fields = result.value.fields

        expect(fields.find { |f| f.label == 'First Field' }.position).to eq(1)
        expect(fields.find { |f| f.label == 'Second Field' }.position).to eq(2)
        expect(fields.find { |f| f.label == 'Third Field' }.position).to eq(3)
      end

      it 'updates position of existing fields' do
        # Create initial fields with positions
        form = @template.build_form(name: 'Test Form', account_id: Account.current.id)
        form.fields = [
          { label: 'Field A', name: 'cf_field_a', type: 1, required: false, column_type_blob: true, default: false, position: 1 },
          { label: 'Field B', name: 'cf_field_b', type: 1, required: false, column_type_blob: true, default: false, position: 2 },
          { label: 'Field C', name: 'cf_field_c', type: 1, required: false, column_type_blob: true, default: false, position: 3 }
        ]
        form.save!
        @template.reload

        field_a = @template.form.fields.find { |f| f.label == 'Field A' }
        field_b = @template.form.fields.find { |f| f.label == 'Field B' }
        field_c = @template.form.fields.find { |f| f.label == 'Field C' }

        # Reorder: C -> 1, A -> 2, B -> 3
        form_params = {
          fields: [
            { id: field_c.id, position: 1 },
            { id: field_a.id, position: 2 },
            { id: field_b.id, position: 3 }
          ]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        fields = result.value.fields

        expect(fields.find { |f| f.id == field_a.id }.position).to eq(2)
        expect(fields.find { |f| f.id == field_b.id }.position).to eq(3)
        expect(fields.find { |f| f.id == field_c.id }.position).to eq(1)
      end

      it 'updates position along with other attributes' do
        form = @template.build_form(name: 'Test Form', account_id: Account.current.id)
        form.fields = [
          { label: 'Test Field', name: 'cf_test_field', type: 1, required: false, column_type_blob: true, default: false, position: 5 }
        ]
        form.save!
        @template.reload

        field = @template.form.fields.first

        form_params = {
          fields: [
            { id: field.id, required: true, position: 10 }
          ]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        updated_field = result.value.fields.first
        expect(updated_field.required).to be true
        expect(updated_field.position).to eq(10)
      end

      it 'deletes first field and adds new field with same label at same position' do
        # Create 4 fields with positions
        form = @template.build_form(name: 'Test Form', account_id: Account.current.id)
        form.fields = [
          { label: 'Customer Name', name: 'cf_customer_name', type: 1, required: true, column_type_blob: true, default: false, position: 1 },
          { label: 'Email', name: 'cf_email', type: 1, required: false, column_type_blob: true, default: false, position: 2 },
          { label: 'Phone', name: 'cf_phone', type: 1, required: false, column_type_blob: true, default: false, position: 3 },
          { label: 'Address', name: 'cf_address', type: 6, required: false, column_type_blob: true, default: false, position: 4 }
        ]
        form.save!
        @template.reload

        fields = @template.form.fields
        first_field = fields.find { |f| f.label == 'Customer Name' }
        email_field = fields.find { |f| f.label == 'Email' }
        phone_field = fields.find { |f| f.label == 'Phone' }
        address_field = fields.find { |f| f.label == 'Address' }

        # Delete first field and add new field with same label but different type at position 1
        form_params = {
          fields: [
            { id: email_field.id, position: 2 },
            { id: phone_field.id, position: 3 },
            { id: address_field.id, position: 4 },
            { label: 'Customer Name', type: 'dropdown', required: true, position: 1, choices: [{ position: 1, value: 'John' }, { position: 2, value: 'Jane' }] }  # New field with same label but different type
          ],
          deleted_field_ids: [first_field.id]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        updated_fields = result.value.fields
        expect(updated_fields.length).to eq(4)

        # Verify the deleted field is gone
        expect(updated_fields.find { |f| f.id == first_field.id }).to be_nil

        # Verify new field exists with same label but different id and type
        new_customer_field = updated_fields.find { |f| f.label == 'Customer Name' }
        expect(new_customer_field).to be_present
        expect(new_customer_field.id).not_to eq(first_field.id)
        expect(new_customer_field.position).to eq(1)
        expect(new_customer_field.required).to be true
        expect(new_customer_field.type).to eq(2)  # dropdown type
        expect(new_customer_field.choices.length).to eq(2)
        expect(new_customer_field.choices.map(&:value)).to contain_exactly('John', 'Jane')

        # Verify other fields retained their positions
        expect(updated_fields.find { |f| f.id == email_field.id }.position).to eq(2)
        expect(updated_fields.find { |f| f.id == phone_field.id }.position).to eq(3)
        expect(updated_fields.find { |f| f.id == address_field.id }.position).to eq(4)

        # Verify field name is reused since the original was deleted
        # (deletion frees up the name slot for reuse)
        expect(new_customer_field.name).to eq('cf_customer_name')
      end
    end

    context 'when updating lookup field options' do
      before_all do
        @template = Account.current.document_templates.new(
          name: "FormBuilder Lookup Update Test #{rand(1000)}",
          workspace_id: (Workspace.current || Workspace.primary_workspace).display_id,
          state: :active
        )
        @template.define_singleton_method(:collect_attachment_changes) { {} }
        @template.save!
      end

      before(:each) do
        # Clear and recreate form with lookup field before each test
        @template.reload
        @template.form&.destroy
        @template.reload

        # Create initial lookup field
        form = @template.build_form(name: 'Test Form', account_id: Account.current.id)
        form.fields = [
          {
            label: 'Related Asset',
            name: 'cf_related_asset',
            type: 20,  # lookup
            required: false,
            column_type_blob: true,
            default: false,
            field_options: {
              'data_source' => '1',
              'display_attribute' => 'name',
              'link' => '/lookup_choices'
            }
          }
        ]
        form.save!
        @template.reload
      end

      after(:all) do
        @template.destroy if @template&.persisted?
      end

      it 'updates data_source for lookup field' do
        field = @template.form.fields.first
        expect(field.field_options['data_source']).to eq('1')

        form_params = {
          fields: [{
            id: field.id,
            field_options: { data_source: '2', display_attribute: 'name' }
          }]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        updated_field = result.value.fields.first
        expect(updated_field.field_options['data_source']).to eq('2')
        expect(updated_field.field_options['display_attribute']).to eq(nil)
        expect(updated_field.field_options['link']).to eq('/lookup_choices')
      end

      it 'updates display_attribute for lookup field' do
        field = @template.form.fields.first
        expect(field.field_options['display_attribute']).to eq('name')

        form_params = {
          fields: [{
            id: field.id,
            field_options: { data_source: '1', display_attribute: 'email' }
          }]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        updated_field = result.value.fields.first
        expect(updated_field.field_options['data_source']).to eq('1')
        expect(updated_field.field_options['display_attribute']).to eq(nil)
      end

      it 'udates both data_source and display_attribute together for user' do
        field = @template.form.fields.first

        form_params = {
          fields: [{
            id: field.id,
            field_options: { data_source: ::LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users], display_attribute: 'full_name' }
          }]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        updated_field = result.value.fields.first
        expect(updated_field.field_options['data_source']).to eq(::LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users].to_s)
        expect(updated_field.field_options['display_attribute']).to eq('full_name')
        expect(updated_field.field_options['link']).to eq('/lookup_choices')
      end

      it 'updates field_options along with required attribute' do
        field = @template.form.fields.first
        expect(field.required).to be false

        form_params = {
          fields: [{
            id: field.id,
            required: true,
            field_options: { data_source: '5', display_attribute: 'title' }
          }]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        updated_field = result.value.fields.first
        expect(updated_field.required).to be true
        expect(updated_field.field_options['data_source']).to eq('5')
        expect(updated_field.field_options['display_attribute']).to eq('title')
      end

      it 'ignores field_options update for non-lookup fields' do
        # Add a text field first
        @template.reload
        @template.form&.destroy
        @template.reload

        form = @template.build_form(name: 'Test Form', account_id: Account.current.id)
        form.fields = [
          { label: 'Name', name: 'cf_name', type: 1, required: false, column_type_blob: true, default: false }
        ]
        form.save!
        @template.reload

        field = @template.form.fields.first
        original_field_options = field.field_options

        form_params = {
          fields: [{
            id: field.id,
            field_options: { data_source: '1', display_attribute: 'name' }
          }]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        # field_options should remain unchanged for non-lookup fields
        updated_field = result.value.fields.first
        expect(updated_field.field_options).to eq(original_field_options)
      end

      it 'updates multiple lookup fields in single call' do
        # Create form with multiple lookup fields
        @template.reload
        @template.form&.destroy
        @template.reload

        form = @template.build_form(name: 'Test Form', account_id: Account.current.id)
        form.fields = [
          {
            label: 'Asset Lookup',
            name: 'cf_asset_lookup',
            type: 20,
            required: false,
            column_type_blob: true,
            default: false,
            field_options: { 'data_source' => '1', 'display_attribute' => 'name', 'link' => '/lookup_choices' }
          },
          {
            label: 'Contact Lookup',
            name: 'cf_contact_lookup',
            type: 20,
            required: false,
            column_type_blob: true,
            default: false,
            field_options: { 'data_source' => '2', 'display_attribute' => 'email', 'link' => '/lookup_choices' }
          }
        ]
        form.save!
        @template.reload

        asset_field = @template.form.fields.find { |f| f.label == 'Asset Lookup' }
        contact_field = @template.form.fields.find { |f| f.label == 'Contact Lookup' }

        form_params = {
          fields: [
            { id: asset_field.id, field_options: { data_source: '10', display_attribute: 'serial_number' } },
            { id: contact_field.id, field_options: { data_source: '20', display_attribute: 'phone' } }
          ]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        form = result.value

        updated_asset = form.fields.find { |f| f.label == 'Asset Lookup' }
        expect(updated_asset.field_options['data_source']).to eq('10')
        expect(updated_asset.field_options['display_attribute']).to eq(nil)

        updated_contact = form.fields.find { |f| f.label == 'Contact Lookup' }
        expect(updated_contact.field_options['data_source']).to eq('20')
        expect(updated_contact.field_options['display_attribute']).to eq(nil)
      end

      it 'keeps display_attribute for all_users data source' do
        all_users_id = ::LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users]

        # Create lookup field with display_attribute
        @template.reload
        @template.form&.destroy
        @template.reload

        form = @template.build_form(name: 'Test Form', account_id: Account.current.id)
        form.fields = [
          {
            label: 'User Lookup',
            name: 'cf_user_lookup',
            type: 20,
            required: false,
            column_type_blob: true,
            default: false,
            field_options: {
              'data_source' => all_users_id.to_s,
              'display_attribute' => 'email',
              'link' => '/lookup_choices'
            }
          }
        ]
        form.save!
        @template.reload

        field = @template.form.fields.first

        # Update to all_users - display_attribute should be kept
        form_params = {
          fields: [{
            id: field.id,
            field_options: { data_source: all_users_id.to_s, display_attribute: 'email' }
          }]
        }

        result = described_class.call(template: @template, form_params: form_params)
        expect(result.success?).to be true
        updated_field = result.value.fields.first
        expect(updated_field.field_options['data_source']).to eq(all_users_id.to_s)
        expect(updated_field.field_options['display_attribute']).to eq('email')
      end

      it 'updates display_attribute alone for all_users lookup field' do
        all_users_id = ::LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users]

        @template.reload
        @template.form&.destroy
        @template.reload

        form = @template.build_form(name: 'Test Form', account_id: Account.current.id)
        form.fields = [
          {
            label: 'User Lookup',
            name: 'cf_user_lookup',
            type: 20,
            required: false,
            column_type_blob: true,
            default: false,
            field_options: {
              'data_source' => all_users_id.to_s,
              'display_attribute' => 'name',
              'link' => '/lookup_choices'
            }
          }
        ]
        form.save!
        @template.reload

        field = @template.form.fields.first
        expect(field.field_options['display_attribute']).to eq('name')

        # Update only display_attribute, keeping data_source as all_users
        form_params = {
          fields: [{
            id: field.id,
            field_options: { data_source: all_users_id.to_s, display_attribute: 'email' }
          }]
        }

        result = described_class.call(template: @template, form_params: form_params)
        expect(result.success?).to be true
        updated_field = result.value.fields.first
        expect(updated_field.field_options['data_source']).to eq(all_users_id.to_s)
        expect(updated_field.field_options['display_attribute']).to eq('email')
        expect(updated_field.field_options['link']).to eq('/lookup_choices')
      end

      it 'nullifies display_attribute when changing data_source from all_users to another source' do
        all_users_id = ::LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users]
        locations_id = ::LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:locations]

        @template.reload
        @template.form&.destroy
        @template.reload

        form = @template.build_form(name: 'Test Form', account_id: Account.current.id)
        form.fields = [
          {
            label: 'User Lookup',
            name: 'cf_user_lookup',
            type: 20,
            required: false,
            column_type_blob: true,
            default: false,
            field_options: {
              'data_source' => all_users_id.to_s,
              'display_attribute' => 'name',
              'link' => '/lookup_choices'
            }
          }
        ]
        form.save!
        @template.reload

        field = @template.form.fields.first
        expect(field.field_options['data_source']).to eq(all_users_id.to_s)
        expect(field.field_options['display_attribute']).to eq('name')

        # Change data_source to locations
        form_params = {
          fields: [{
            id: field.id,
            field_options: { data_source: locations_id.to_s, display_attribute: 'name' }
          }]
        }

        result = described_class.call(template: @template, form_params: form_params)
        expect(result.success?).to be true
        updated_field = result.value.fields.first
        expect(updated_field.field_options['data_source']).to eq(locations_id.to_s)
        expect(updated_field.field_options).not_to have_key('display_attribute')
        expect(updated_field.field_options['link']).to eq('/lookup_choices')
      end

      it 'deletes display_attribute for locations data source' do
        locations_id = ::LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:locations]
        all_users_id = ::LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users]

        # Create lookup field with display_attribute
        @template.reload
        @template.form&.destroy
        @template.reload

        form = @template.build_form(name: 'Test Form', account_id: Account.current.id)
        form.fields = [
          {
            label: 'Location Lookup',
            name: 'cf_location_lookup',
            type: 20,
            required: false,
            column_type_blob: true,
            default: false,
            field_options: {
              'data_source' => all_users_id.to_s,
              'display_attribute' => 'name',
              'link' => '/lookup_choices'
            }
          }
        ]
        form.save!
        @template.reload

        field = @template.form.fields.first

        # Update to locations - display_attribute should be deleted
        form_params = {
          fields: [{
            id: field.id,
            field_options: { data_source: locations_id.to_s, display_attribute: 'name' }
          }]
        }

        result = described_class.call(template: @template, form_params: form_params)
        expect(result.success?).to be true
        updated_field = result.value.fields.first
        expect(updated_field.field_options['data_source']).to eq(locations_id.to_s)
        expect(updated_field.field_options).not_to have_key('display_attribute')
      end
    end

    context 'when deleting fields' do
      before_all do
        @template = Account.current.document_templates.new(
          name: "FormBuilder Delete Test #{rand(1000)}",
          workspace_id: (Workspace.current || Workspace.primary_workspace).display_id,
          state: :active
        )
        @template.define_singleton_method(:collect_attachment_changes) { {} }
        @template.save!
      end

      before(:each) do
        # Clear and recreate form with fields before each test
        @template.reload
        @template.form&.destroy
        @template.reload

        # Create initial fields
        form = @template.build_form(name: 'Test Form', account_id: Account.current.id)
        form.fields = [
          { label: 'Field One', name: 'cf_field_one', type: 1, required: false, column_type_blob: true, default: false },
          { label: 'Field Two', name: 'cf_field_two', type: 1, required: false, column_type_blob: true, default: false },
          { label: 'Field Three', name: 'cf_field_three', type: 1, required: false, column_type_blob: true, default: false }
        ]
        form.save!
        @template.reload
      end

      after(:all) do
        @template.destroy if @template&.persisted?
      end

      it 'deletes a single field' do
        field_to_delete = @template.form.fields.find { |f| f.label == 'Field One' }
        remaining_fields = @template.form.fields.reject { |f| f.id == field_to_delete.id }

        form_params = {
          fields: remaining_fields.map { |f| { id: f.id, required: f.required } },
          deleted_field_ids: [field_to_delete.id]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        expect(result.value.fields.length).to eq(2)
        expect(result.value.fields.map(&:label)).to contain_exactly('Field Two', 'Field Three')
      end

      it 'deletes multiple fields' do
        field_one = @template.form.fields.find { |f| f.label == 'Field One' }
        field_two = @template.form.fields.find { |f| f.label == 'Field Two' }
        field_three = @template.form.fields.find { |f| f.label == 'Field Three' }

        form_params = {
          fields: [{ id: field_three.id, required: field_three.required }],
          deleted_field_ids: [field_one.id, field_two.id]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        expect(result.value.fields.length).to eq(1)
        expect(result.value.fields.first.label).to eq('Field Three')
      end

      it 'deletes all fields' do
        all_field_ids = @template.form.fields.map(&:id)

        # Need to pass at least one field (even with id) to avoid early return in service
        # Pass deleted_field_ids to delete all fields
        form_params = {
          fields: [{ id: all_field_ids.first, required: false }],
          deleted_field_ids: all_field_ids
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        expect(result.value.fields.length).to eq(0)
      end

      it 'handles deletion with simultaneous field creation' do
        field_to_delete = @template.form.fields.find { |f| f.label == 'Field One' }
        remaining_fields = @template.form.fields.reject { |f| f.id == field_to_delete.id }

        form_params = {
          fields: [
            *remaining_fields.map { |f| { id: f.id, required: f.required } },
            { label: 'New Field', type: 'text', required: true }
          ],
          deleted_field_ids: [field_to_delete.id]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        expect(result.value.fields.length).to eq(3)
        expect(result.value.fields.map(&:label)).to contain_exactly('Field Two', 'Field Three', 'New Field')
      end
    end

    context 'when combining create, update and delete operations' do
      before_all do
        @template = Account.current.document_templates.new(
          name: "FormBuilder Combined Test #{rand(1000)}",
          workspace_id: (Workspace.current || Workspace.primary_workspace).display_id,
          state: :active
        )
        @template.define_singleton_method(:collect_attachment_changes) { {} }
        @template.save!
      end

      before(:each) do
        # Clear and recreate form with fields before each test
        @template.reload
        @template.form&.destroy
        @template.reload

        # Create initial fields
        form = @template.build_form(name: 'Test Form', account_id: Account.current.id)
        form.fields = [
          { label: 'Keep Field', name: 'cf_keep_field', type: 1, required: false, column_type_blob: true, default: false },
          { label: 'Update Field', name: 'cf_update_field', type: 1, required: false, column_type_blob: true, default: false },
          { label: 'Delete Field', name: 'cf_delete_field', type: 1, required: false, column_type_blob: true, default: false }
        ]
        form.save!
        @template.reload
      end

      after(:all) do
        @template.destroy if @template&.persisted?
      end

      it 'updates existing fields while creating new ones and deleting others' do
        delete_field = @template.form.fields.find { |f| f.label == 'Delete Field' }
        keep_field = @template.form.fields.find { |f| f.label == 'Keep Field' }
        update_field = @template.form.fields.find { |f| f.label == 'Update Field' }

        form_params = {
          fields: [
            { id: keep_field.id, required: keep_field.required },
            { id: update_field.id, required: true },  # Update required to true
            { label: 'Brand New Field', type: 'decimal', required: true }
          ],
          deleted_field_ids: [delete_field.id]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        form = result.value
        expect(form.fields.length).to eq(3)

        # Verify update worked
        updated = form.fields.find { |f| f.id == update_field.id }
        expect(updated.required).to be true

        # Verify new field created
        new_field = form.fields.find { |f| f.label == 'Brand New Field' }
        expect(new_field).to be_present
        expect(new_field.type).to eq(13)  # decimal

        # Verify final field set
        expect(form.fields.map(&:label)).to contain_exactly('Keep Field', 'Update Field', 'Brand New Field')
      end

      it 'handles multiple deletions with multiple creations' do
        fields = @template.form.fields
        keep_field = fields.find { |f| f.label == 'Keep Field' }
        update_field = fields.find { |f| f.label == 'Update Field' }
        delete_field = fields.find { |f| f.label == 'Delete Field' }

        form_params = {
          fields: [
            { id: keep_field.id, required: keep_field.required },
            { label: 'New Field One', type: 'text', required: false },
            { label: 'New Field Two', type: 'checkbox', required: false },
            {
              label: 'New Dropdown',
              type: 'dropdown',
              required: true,
              choices: [
                { position: 1, value: 'Option A' },
                { position: 2, value: 'Option B' }
              ]
            }
          ],
          deleted_field_ids: [update_field.id, delete_field.id]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        form = result.value
        expect(form.fields.length).to eq(4)
        expect(form.fields.map(&:label)).to contain_exactly(
          'Keep Field', 'New Field One', 'New Field Two', 'New Dropdown'
        )

        # Verify dropdown has choices
        dropdown = form.fields.find { |f| f.label == 'New Dropdown' }
        expect(dropdown.choices.length).to eq(2)
        expect(dropdown.choices.map(&:value)).to contain_exactly('Option A', 'Option B')
      end

      it 'performs create, update, and delete all in one call' do
        fields = @template.form.fields
        keep_field = fields.find { |f| f.label == 'Keep Field' }
        update_field = fields.find { |f| f.label == 'Update Field' }
        delete_field = fields.find { |f| f.label == 'Delete Field' }

        form_params = {
          fields: [
            # Keep existing field unchanged
            { id: keep_field.id, required: false },
            # Update existing field
            { id: update_field.id, required: true },
            # Create new field
            { label: 'Created Field', type: 'text', required: true }
          ],
          # Delete one field
          deleted_field_ids: [delete_field.id]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        form = result.value
        expect(form.fields.length).to eq(3)

        # Verify kept field unchanged
        kept = form.fields.find { |f| f.id == keep_field.id }
        expect(kept.label).to eq('Keep Field')
        expect(kept.required).to be false

        # Verify updated field
        updated = form.fields.find { |f| f.id == update_field.id }
        expect(updated.label).to eq('Update Field')
        expect(updated.required).to be true

        # Verify created field
        created = form.fields.find { |f| f.label == 'Created Field' }
        expect(created).to be_present
        expect(created.required).to be true

        # Verify deleted field is gone
        expect(form.fields.find { |f| f.id == delete_field.id }).to be_nil
      end

      it 'creates multiple field types while updating multiple fields and deleting one' do
        fields = @template.form.fields
        keep_field = fields.find { |f| f.label == 'Keep Field' }
        update_field = fields.find { |f| f.label == 'Update Field' }
        delete_field = fields.find { |f| f.label == 'Delete Field' }

        form_params = {
          fields: [
            # Update both existing fields
            { id: keep_field.id, required: true },
            { id: update_field.id, required: true },
            # Create various field types
            { label: 'New Text', type: 'text', required: false },
            { label: 'New Number', type: 'number', required: true },
            { label: 'New Date', type: 'date_time', required: false },
            { label: 'New Checkbox', type: 'checkbox', required: false },
            {
              label: 'New Dropdown',
              type: 'dropdown',
              required: true,
              choices: [
                { position: 1, value: 'Yes' },
                { position: 2, value: 'No' },
                { position: 3, value: 'Maybe' }
              ]
            }
          ],
          deleted_field_ids: [delete_field.id]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        form = result.value
        expect(form.fields.length).to eq(7)

        # Verify updates
        expect(form.fields.find { |f| f.id == keep_field.id }.required).to be true
        expect(form.fields.find { |f| f.id == update_field.id }.required).to be true

        # Verify new fields
        expect(form.fields.find { |f| f.label == 'New Text' }.type).to eq(1)
        expect(form.fields.find { |f| f.label == 'New Number' }.type).to eq(8)
        expect(form.fields.find { |f| f.label == 'New Date' }.type).to eq(7)
        expect(form.fields.find { |f| f.label == 'New Checkbox' }.type).to eq(5)

        dropdown = form.fields.find { |f| f.label == 'New Dropdown' }
        expect(dropdown.type).to eq(2)
        expect(dropdown.choices.length).to eq(3)

        # Verify final field set
        expect(form.fields.map(&:label)).to contain_exactly(
          'Keep Field', 'Update Field', 'New Text', 'New Number', 'New Date', 'New Checkbox', 'New Dropdown'
        )
      end

      it 'handles complex scenario with lookup field creation and multiple operations' do
        fields = @template.form.fields
        keep_field = fields.find { |f| f.label == 'Keep Field' }
        update_field = fields.find { |f| f.label == 'Update Field' }
        delete_field = fields.find { |f| f.label == 'Delete Field' }

        form_params = {
          fields: [
            { id: keep_field.id, required: false },
            { id: update_field.id, required: true },
            { label: 'Customer Name', type: 'text', required: true },
            { label: 'Order Amount', type: 'decimal', required: true },
            { label: 'Order Date', type: 'date_time', required: true },
            { label: 'Notes', type: 'paragraph', required: false },
            {
              label: 'Related Asset',
              type: 'lookup',
              required: false,
              field_options: { data_source: '1', display_attribute: 'name' }
            },
            {
              label: 'Priority',
              type: 'dropdown',
              required: true,
              choices: [
                { position: 1, value: 'Low' },
                { position: 2, value: 'Medium' },
                { position: 3, value: 'High' },
                { position: 4, value: 'Critical' }
              ]
            }
          ],
          deleted_field_ids: [delete_field.id]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        form = result.value
        expect(form.fields.length).to eq(8)

        # Verify lookup field
        lookup = form.fields.find { |f| f.label == 'Related Asset' }
        expect(lookup.type).to eq(20)
        expect(lookup.field_options['data_source']).to eq('1')
        expect(lookup.field_options['display_attribute']).to eq('name')
        expect(lookup.field_options['link']).to eq('/lookup_choices')

        # Verify dropdown with 4 choices
        priority = form.fields.find { |f| f.label == 'Priority' }
        expect(priority.choices.length).to eq(4)
        expect(priority.choices.map(&:value)).to contain_exactly('Low', 'Medium', 'High', 'Critical')

        # Verify other fields
        expect(form.fields.find { |f| f.label == 'Customer Name' }.type).to eq(1)
        expect(form.fields.find { |f| f.label == 'Order Amount' }.type).to eq(13)
        expect(form.fields.find { |f| f.label == 'Order Date' }.type).to eq(7)
        expect(form.fields.find { |f| f.label == 'Notes' }.type).to eq(6)
      end

      it 'replaces all existing fields with new ones' do
        fields = @template.form.fields
        all_field_ids = fields.map(&:id)

        form_params = {
          fields: [
            # Pass one existing field to avoid early return, but delete it
            { id: all_field_ids.first, required: false },
            # Create entirely new set of fields
            { label: 'Brand New Text', type: 'text', required: true },
            { label: 'Brand New Number', type: 'number', required: false },
            { label: 'Brand New Paragraph', type: 'paragraph', required: false }
          ],
          deleted_field_ids: all_field_ids
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        form = result.value
        expect(form.fields.length).to eq(3)
        expect(form.fields.map(&:label)).to contain_exactly(
          'Brand New Text', 'Brand New Number', 'Brand New Paragraph'
        )
        # None of the original fields should exist
        expect(form.fields.map(&:id) & all_field_ids).to be_empty
      end

      it 'updates all existing fields while adding new ones' do
        fields = @template.form.fields
        keep_field = fields.find { |f| f.label == 'Keep Field' }
        update_field = fields.find { |f| f.label == 'Update Field' }
        delete_field = fields.find { |f| f.label == 'Delete Field' }

        form_params = {
          fields: [
            # Update all three existing fields to required: true
            { id: keep_field.id, required: true },
            { id: update_field.id, required: true },
            { id: delete_field.id, required: true },
            # Add new fields
            { label: 'Additional Text', type: 'text', required: false },
            { label: 'Additional Checkbox', type: 'checkbox', required: true }
          ]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        form = result.value
        expect(form.fields.length).to eq(5)

        # All original fields should be required now
        expect(form.fields.find { |f| f.id == keep_field.id }.required).to be true
        expect(form.fields.find { |f| f.id == update_field.id }.required).to be true
        expect(form.fields.find { |f| f.id == delete_field.id }.required).to be true

        # New fields exist
        expect(form.fields.find { |f| f.label == 'Additional Text' }).to be_present
        expect(form.fields.find { |f| f.label == 'Additional Checkbox' }).to be_present
      end

      it 'generates unique field names when creating fields with same label as existing and deleted fields' do
        # Start with fields that have the same base label
        @template.reload
        @template.form&.destroy
        @template.reload

        form = @template.build_form(name: 'Test Form', account_id: Account.current.id)
        form.fields = [
          { label: 'Customer', name: 'cf_customer', type: 1, required: false, column_type_blob: true, default: false },
          { label: 'Customer', name: 'cf_customer_1', type: 1, required: false, column_type_blob: true, default: false },
          { label: 'Customer', name: 'cf_customer_2', type: 1, required: true, column_type_blob: true, default: false }
        ]
        form.save!
        @template.reload

        existing_fields = @template.form.fields
        customer_field = existing_fields.find { |f| f.name == 'cf_customer' }
        customer_1_field = existing_fields.find { |f| f.name == 'cf_customer_1' }
        customer_2_field = existing_fields.find { |f| f.name == 'cf_customer_2' }

        form_params = {
          fields: [
            # Keep first field
            { id: customer_field.id, required: false },
            # Update second field
            { id: customer_1_field.id, required: true },
            # Create new fields with same label "Customer"
            { label: 'Customer', type: 'number', required: false },
            { label: 'Customer', type: 'checkbox', required: true }
          ],
          # Delete third field (cf_customer_2)
          deleted_field_ids: [customer_2_field.id]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        form = result.value
        expect(form.fields.length).to eq(4)

        # All field names should be unique and follow expected pattern
        field_names = form.fields.map(&:name)
        expect(field_names).to contain_exactly(
          'cf_customer',
          'cf_customer_1',
          'cf_customer_2',
          'cf_customer_3'
        )

        # Original fields should keep their names
        expect(form.fields.find { |f| f.id == customer_field.id }.name).to eq('cf_customer')
        expect(form.fields.find { |f| f.id == customer_1_field.id }.name).to eq('cf_customer_1')

        # New fields should get unique names
        # Delete happens first, so cf_customer_2 slot becomes available
        # Then create happens - new fields get cf_customer_2 and cf_customer_3
        new_number_field = form.fields.find { |f| f.type == 8 }
        new_checkbox_field = form.fields.find { |f| f.type == 5 }

        expect(new_number_field).to be_present
        expect(new_checkbox_field).to be_present
        expect(new_number_field.name).to eq('cf_customer_2')
        expect(new_checkbox_field.name).to eq('cf_customer_3')

        # Verify column_names are correct for their types
        expect(new_number_field.column_name).to eq('cf_int01')
        expect(new_checkbox_field.column_name).to eq('cf_boolean01')

        # Verify deleted field is gone
        expect(form.fields.find { |f| f.id == customer_2_field.id }).to be_nil
      end

      it 'handles comprehensive scenario: create/update/delete fields with unique names, lookup options, and choice management' do
        # Setup: Create form with dropdown (with choices), lookup, and text fields
        @template.reload
        @template.form&.destroy
        @template.reload

        form = @template.build_form(name: 'Test Form', account_id: Account.current.id)
        form.fields = [
          # Text field to delete
          { label: 'To Delete', name: 'cf_to_delete', type: 1, required: false, column_type_blob: true, default: false },
          # Dropdown with choices (will update/delete choices)
          {
            label: 'Status',
            name: 'cf_status',
            type: 2,
            required: false,
            column_type_blob: true,
            default: false,
            choices: [
              { position: 1, value: 'Open' },
              { position: 2, value: 'In Progress' },
              { position: 3, value: 'Closed' },
              { position: 4, value: 'Cancelled' }
            ]
          },
          # Lookup field (will update field_options)
          {
            label: 'Related Asset',
            name: 'cf_related_asset',
            type: 20,
            required: false,
            column_type_blob: true,
            default: false,
            field_options: {
              'data_source' => '1',
              'display_attribute' => 'name',
              'link' => '/lookup_choices'
            }
          },
          # Text field with duplicate label (to test unique naming)
          { label: 'Notes', name: 'cf_notes', type: 1, required: false, column_type_blob: true, default: false }
        ]
        form.save!
        @template.reload

        existing_fields = @template.form.fields
        delete_field = existing_fields.find { |f| f.label == 'To Delete' }
        status_field = existing_fields.find { |f| f.label == 'Status' }
        lookup_field = existing_fields.find { |f| f.label == 'Related Asset' }
        notes_field = existing_fields.find { |f| f.label == 'Notes' }

        # Get choice IDs for the dropdown
        open_choice = status_field.choices.find { |c| c.value == 'Open' }
        in_progress_choice = status_field.choices.find { |c| c.value == 'In Progress' }
        closed_choice = status_field.choices.find { |c| c.value == 'Closed' }
        cancelled_choice = status_field.choices.find { |c| c.value == 'Cancelled' }

        form_params = {
          fields: [
            # UPDATE: Status dropdown - add new choice, update existing choice, delete two choices
            {
              id: status_field.id,
              required: true,
              choices: [
                { id: open_choice.id, position: 1, value: 'Open' },              # Keep unchanged
                { id: closed_choice.id, position: 2, value: 'Resolved' },        # Update value
                { position: 3, value: 'Pending' },                               # Add new choice
                { position: 4, value: 'On Hold' }                                # Add new choice
              ],
              deleted_choice_ids: [in_progress_choice.id, cancelled_choice.id]   # Delete two choices
            },
            # UPDATE: Lookup field - update field_options and required
            {
              id: lookup_field.id,
              required: true,
              field_options: { data_source: '5', display_attribute: 'serial_number' }
            },
            # UPDATE: Notes field - just update required
            { id: notes_field.id, required: true },
            # CREATE: New dropdown with duplicate label "Status" (tests unique naming)
            {
              label: 'Status',
              type: 'dropdown',
              required: false,
              choices: [
                { position: 1, value: 'Active' },
                { position: 2, value: 'Inactive' }
              ]
            },
            # CREATE: New text field
            { label: 'Description', type: 'paragraph', required: false },
            # CREATE: New lookup field
            {
              label: 'Related Contact',
              type: 'lookup',
              required: false,
              field_options: { data_source: '10', display_attribute: 'email' }
            },
            # CREATE: Multi-select dropdown with choices
            {
              label: 'Tags',
              type: 'multi_select_dropdown',
              required: false,
              choices: [
                { position: 1, value: 'Important' },
                { position: 2, value: 'Urgent' },
                { position: 3, value: 'Review' }
              ]
            },
            # CREATE: Another field with duplicate label "Notes" (tests unique naming)
            { label: 'Notes', type: 'text', required: false }
          ],
          # DELETE: Delete the "To Delete" field
          deleted_field_ids: [delete_field.id]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        form = result.value

        # Should have 8 fields (4 existing - 1 deleted + 5 new = 8)
        expect(form.fields.length).to eq(8)

        # ===== VERIFY DELETIONS =====
        expect(form.fields.find { |f| f.id == delete_field.id }).to be_nil

        # ===== VERIFY UPDATES =====

        # Status dropdown: required updated, choices modified
        updated_status = form.fields.find { |f| f.id == status_field.id }
        expect(updated_status.required).to be true
        expect(updated_status.choices.length).to eq(4)
        expect(updated_status.choices.map(&:value)).to contain_exactly('Open', 'Resolved', 'Pending', 'On Hold')
        # Verify "Closed" was renamed to "Resolved"
        expect(updated_status.choices.find { |c| c.id == closed_choice.id }.value).to eq('Resolved')

        # Lookup field: required and field_options updated
        updated_lookup = form.fields.find { |f| f.id == lookup_field.id }
        expect(updated_lookup.required).to be true
        expect(updated_lookup.field_options['data_source']).to eq('5')
        expect(updated_lookup.field_options['display_attribute']).to eq('serial_number')
        expect(updated_lookup.field_options['link']).to eq('/lookup_choices')

        # Notes field: required updated
        updated_notes = form.fields.find { |f| f.id == notes_field.id }
        expect(updated_notes.required).to be true

        # ===== VERIFY CREATIONS =====

        # New Status dropdown with unique name (cf_status_1)
        new_status = form.fields.find { |f| f.label == 'Status' && f.id != status_field.id }
        expect(new_status).to be_present
        expect(new_status.name).to eq('cf_status_1')
        expect(new_status.type).to eq(2)
        expect(new_status.choices.length).to eq(2)
        expect(new_status.choices.map(&:value)).to contain_exactly('Active', 'Inactive')

        # New paragraph field
        description_field = form.fields.find { |f| f.label == 'Description' }
        expect(description_field).to be_present
        expect(description_field.type).to eq(6)
        expect(description_field.column_name).to eq('cf_text01')

        # New lookup field
        contact_lookup = form.fields.find { |f| f.label == 'Related Contact' }
        expect(contact_lookup).to be_present
        expect(contact_lookup.type).to eq(20)
        expect(contact_lookup.field_options['data_source']).to eq('10')
        expect(contact_lookup.field_options['display_attribute']).to eq('email')

        # Multi-select dropdown with choices
        tags_field = form.fields.find { |f| f.label == 'Tags' }
        expect(tags_field).to be_present
        expect(tags_field.type).to eq(18)
        expect(tags_field.choices.length).to eq(3)
        expect(tags_field.choices.map(&:value)).to contain_exactly('Important', 'Urgent', 'Review')

        # New Notes field with unique name (cf_notes_1)
        new_notes = form.fields.find { |f| f.label == 'Notes' && f.id != notes_field.id }
        expect(new_notes).to be_present
        expect(new_notes.name).to eq('cf_notes_1')
        expect(new_notes.type).to eq(1)

        # ===== VERIFY UNIQUE FIELD NAMES =====
        field_names = form.fields.map(&:name)
        expect(field_names.uniq.length).to eq(field_names.length)  # All names unique
        expect(field_names).to include('cf_status', 'cf_status_1')  # Both Status fields have unique names
        expect(field_names).to include('cf_notes', 'cf_notes_1')    # Both Notes fields have unique names
      end
    end

    context 'edge cases' do
      before_all do
        @template = Account.current.document_templates.new(
          name: "FormBuilder Edge Cases #{rand(1000)}",
          workspace_id: (Workspace.current || Workspace.primary_workspace).display_id,
          state: :active
        )
        @template.define_singleton_method(:collect_attachment_changes) { {} }
        @template.save!
      end

      before(:each) do
        @template.reload
        @template.form&.destroy
        @template.reload
      end

      after(:all) do
        @template.destroy if @template&.persisted?
      end

      it 'returns success with nil when form_params is nil' do
        result = described_class.call(template: @template, form_params: nil)

        expect(result.success?).to be true
        expect(result.value).to be_nil
      end

      it 'returns success with nil when form_params is empty hash' do
        result = described_class.call(template: @template, form_params: {})

        expect(result.success?).to be true
        expect(result.value).to be_nil
      end

      it 'returns success with nil when fields array is empty' do
        result = described_class.call(template: @template, form_params: { fields: [] })

        expect(result.success?).to be true
        expect(result.value).to be_nil
      end

      it 'handles field labels with special characters' do
        form_params = {
          fields: [
            { label: 'Field with spaces & special!', type: 'text', required: false },
            { label: 'Field-with-dashes_and_underscores', type: 'text', required: false },
            { label: 'Field (with) [brackets]', type: 'text', required: false }
          ]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        expect(result.value.fields.length).to eq(3)
        expect(result.value.fields.map(&:label)).to contain_exactly(
          'Field with spaces & special!',
          'Field-with-dashes_and_underscores',
          'Field (with) [brackets]'
        )
      end

      it 'handles field labels with unicode characters' do
        form_params = {
          fields: [
            { label: 'Nom du client', type: 'text', required: false },
            { label: '顧客名', type: 'text', required: false },
            { label: 'Kundennäme', type: 'text', required: false }
          ]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        expect(result.value.fields.length).to eq(3)

        # api_name preserves unicode, field.name is ASCII-only
        french_field = result.value.fields.find { |f| f.label == 'Nom du client' }
        expect(french_field.field_options['api_name']).to eq('nom_du_client')
        expect(french_field.name).to eq('cf_nom_du_client')

        japanese_field = result.value.fields.find { |f| f.label == '顧客名' }
        expect(japanese_field.field_options['api_name']).to eq('顧客名')
        expect(japanese_field.name).to eq('cf_field')  # ASCII fallback for non-ASCII label

        german_field = result.value.fields.find { |f| f.label == 'Kundennäme' }
        expect(german_field.field_options['api_name']).to eq('kundennäme')
        expect(german_field.name).to eq('cf_field_1')  # ASCII fallback, incremented
      end

      it 'handles deleting non-existent field IDs gracefully' do
        # Create a form with one field first
        form = @template.build_form(name: 'Test Form', account_id: Account.current.id)
        form.fields = [
          { label: 'Existing Field', name: 'cf_existing', type: 1, required: false, column_type_blob: true, default: false }
        ]
        form.save!
        @template.reload

        existing_field = @template.form.fields.first

        form_params = {
          fields: [{ id: existing_field.id, required: existing_field.required }],
          deleted_field_ids: %w[non-existent-id-123 another-fake-id]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        expect(result.value.fields.length).to eq(1)
        expect(result.value.fields.first.label).to eq('Existing Field')
      end

      it 'creates field with required as false when not specified' do
        form_params = {
          fields: [
            { label: 'No Required Specified', type: 'text' }
          ]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        field = result.value.fields.first
        expect(field.label).to eq('No Required Specified')
        expect(field.required).to be_falsey
      end

      it 'handles dropdown with empty choices array' do
        form_params = {
          fields: [
            { label: 'Empty Dropdown', type: 'dropdown', required: false, choices: [] }
          ]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        field = result.value.fields.first
        expect(field.label).to eq('Empty Dropdown')
        expect(field.type).to eq(2)
      end

      it 'handles lookup field without field_options' do
        form_params = {
          fields: [
            { label: 'Lookup Without Options', type: 'lookup', required: false }
          ]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        field = result.value.fields.first
        expect(field.label).to eq('Lookup Without Options')
        expect(field.type).to eq(20)
      end

      it 'generates unique field names for duplicate labels with correct naming pattern' do
        form_params = {
          fields: [
            { label: 'Duplicate Label', type: 'text', required: false },
            { label: 'Duplicate Label', type: 'number', required: false },
            { label: 'Duplicate Label', type: 'checkbox', required: false }
          ]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        expect(result.value.fields.length).to eq(3)
        field_names = result.value.fields.map(&:name)
        expect(field_names.uniq.length).to eq(3)  # All names should be unique

        # Verify the naming pattern: cf_duplicate_label, cf_duplicate_label_1, cf_duplicate_label_2
        expect(field_names).to contain_exactly(
          'cf_duplicate_label',
          'cf_duplicate_label_1',
          'cf_duplicate_label_2'
        )

        # Verify api_names are also unique
        api_names = result.value.fields.map { |f| f.field_options['api_name'] }
        expect(api_names).to contain_exactly(
          'duplicate_label',
          'duplicate_label_1',
          'duplicate_label_2'
        )

        # Verify column_names are assigned based on field type, not label
        text_field = result.value.fields.find { |f| f.type == 1 }
        number_field = result.value.fields.find { |f| f.type == 8 }
        checkbox_field = result.value.fields.find { |f| f.type == 5 }

        expect(text_field.column_name).to eq('cf_str01')
        expect(number_field.column_name).to eq('cf_int01')
        expect(checkbox_field.column_name).to eq('cf_boolean01')
      end

      it 'generates unique field names when adding to existing form with same labels' do
        # First, create a form with existing fields
        form = @template.build_form(name: 'Test Form', account_id: Account.current.id)
        form.fields = [
          { label: 'Customer', name: 'cf_customer', type: 1, required: false, column_type_blob: true, default: false }
        ]
        form.save!
        @template.reload

        # Now add new fields with the same label
        form_params = {
          fields: [
            { id: @template.form.fields.first.id, required: false },  # Keep existing field
            { label: 'Customer', type: 'text', required: false },     # Same label as existing
            { label: 'Customer', type: 'number', required: false }    # Another with same label
          ]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        expect(result.value.fields.length).to eq(3)
        field_names = result.value.fields.map(&:name)

        # All names should be unique
        expect(field_names.uniq.length).to eq(3)

        # Verify naming pattern continues from existing
        expect(field_names).to contain_exactly(
          'cf_customer',
          'cf_customer_1',
          'cf_customer_2'
        )
      end

      it 'handles form_params with string keys' do
        form_params = {
          'fields' => [
            { 'label' => 'String Keys Field', 'type' => 'text', 'required' => true }
          ]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        field = result.value.fields.first
        expect(field.label).to eq('String Keys Field')
        expect(field.required).to be true
      end

      it 'handles very long field label' do
        long_label = 'A' * 200

        form_params = {
          fields: [
            { label: long_label, type: 'text', required: false }
          ]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        expect(result.value.fields.first.label).to eq(long_label)
      end

      it 'handles dropdown with single choice' do
        form_params = {
          fields: [
            {
              label: 'Single Choice Dropdown',
              type: 'dropdown',
              required: false,
              choices: [{ position: 1, value: 'Only Option' }]
            }
          ]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        field = result.value.fields.first
        expect(field.choices.length).to eq(1)
        expect(field.choices.first.value).to eq('Only Option')
      end

      it 'handles dropdown with many choices' do
        choices = (1..20).map { |i| { position: i, value: "Option #{i}" } }

        form_params = {
          fields: [
            { label: 'Many Choices Dropdown', type: 'dropdown', required: false, choices: choices }
          ]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        field = result.value.fields.first
        expect(field.choices.length).to eq(20)
      end

      it 'handles creating all field types with minimal params and correct column_names' do
        form_params = {
          fields: [
            { label: 'Text', type: 'text' },
            { label: 'Dropdown', type: 'dropdown' },
            { label: 'Checkbox', type: 'checkbox' },
            { label: 'Paragraph', type: 'paragraph' },
            { label: 'DateTime', type: 'date_time' },
            { label: 'Number', type: 'number' },
            { label: 'Decimal', type: 'decimal' },
            { label: 'MultiSelect', type: 'multi_select_dropdown' },
            { label: 'Lookup', type: 'lookup' }
          ]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        fields = result.value.fields
        expect(fields.length).to eq(9)

        # Verify each field type has correct column_name
        expect(fields.find { |f| f.label == 'Text' }.column_name).to eq('cf_str01')
        expect(fields.find { |f| f.label == 'Dropdown' }.column_name).to eq('cf_dropdown01')
        expect(fields.find { |f| f.label == 'Checkbox' }.column_name).to eq('cf_boolean01')
        expect(fields.find { |f| f.label == 'Paragraph' }.column_name).to eq('cf_text01')
        expect(fields.find { |f| f.label == 'DateTime' }.column_name).to eq('cf_date01')
        expect(fields.find { |f| f.label == 'Number' }.column_name).to eq('cf_int01')
        expect(fields.find { |f| f.label == 'Decimal' }.column_name).to eq('cf_decimal01')
        expect(fields.find { |f| f.label == 'MultiSelect' }.column_name).to eq('cf_msf01')
        expect(fields.find { |f| f.label == 'Lookup' }.column_name).to eq('cf_lookup01')
      end

      it 'increments column_names for multiple fields of the same type' do
        form_params = {
          fields: [
            { label: 'First Text', type: 'text', required: false },
            { label: 'Second Text', type: 'text', required: false },
            { label: 'Third Text', type: 'text', required: false },
            { label: 'First Dropdown', type: 'dropdown', required: false },
            { label: 'Second Dropdown', type: 'dropdown', required: false }
          ]
        }

        result = described_class.call(template: @template, form_params: form_params)

        expect(result.success?).to be true
        fields = result.value.fields
        expect(fields.length).to eq(5)

        # Verify text fields have incrementing column_names
        expect(fields.find { |f| f.label == 'First Text' }.column_name).to eq('cf_str01')
        expect(fields.find { |f| f.label == 'Second Text' }.column_name).to eq('cf_str02')
        expect(fields.find { |f| f.label == 'Third Text' }.column_name).to eq('cf_str03')

        # Verify dropdown fields have incrementing column_names
        expect(fields.find { |f| f.label == 'First Dropdown' }.column_name).to eq('cf_dropdown01')
        expect(fields.find { |f| f.label == 'Second Dropdown' }.column_name).to eq('cf_dropdown02')
      end
    end
  end
end
