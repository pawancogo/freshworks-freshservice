# frozen_string_literal: true
require_relative '../../spec_helper'

module Pom
  RSpec.describe PurchaseOrderFieldsController, type: :controller, v2_controller: true do
    routes { Pom::Engine.routes }
    PO_DEFAULT_FIELD_LABELS = ['Order name', 'Order number', 'Vendor', 'Currency', 'Department', 'Expected Delivery Date', 'Shipping Billing Address']
    context 'when form_options are defined for PO form' do
      before do
        setup
        @account.purchase_order_form&.destroy!
        @account.reload
        @account.remove_features(['purchase_order'])
        @account.add_features(['purchase_order'])
        @account.reload
      end

      def request_params
        { version: '_', format: :json }
      end
      it('seeding script') do
        name_exists = false
        po_number_exists = false
        vendor_exists = false
        currency_exists = false
        department_exists = false
        expected_delivery_date_exists = false
        shipping_billing_address_exists = false
        terms_and_conditions_exists = false
        get(:index, controller_params)
        assert_response(200)
        responce_data = JSON.parse(@response.body)
        responce_data['purchase_order_fields'].each do |field|
          name_exists = true if (field['name'] == 'name') and ((field['default'] == true) and (field['custom'] == false))
          po_number_exists = true if (field['name'] == 'po_number') and ((field['default'] == true) and (field['custom'] == false))
          vendor_exists = true if (field['name'] == 'vendor_id') and ((field['default'] == true) and (field['custom'] == false))
          currency_exists = true if (field['name'] == 'currency_code') and ((field['default'] == true) and (field['custom'] == false))
          expected_delivery_date_exists = true if (field['name'] == 'expected_delivery_date') and ((field['default'] == true) and (field['custom'] == false))
          shipping_billing_address_exists = true if (field['name'] == 'shipping_address') and ((field['default'] == true) and (field['custom'] == false))
          terms_and_conditions_exists = true if (field['name'] == 'terms_and_conditions') and ((field['default'] == false) and (field['custom'] == true))
          department_exists = true if (field['name'] == 'department_id') and ((field['default'] == true) and (field['custom'] == false))
        end
        expect(name_exists).to(eq(true))
        expect(po_number_exists).to(eq(true))
        expect(vendor_exists).to(eq(true))
        expect(currency_exists).to(eq(true))
        expect(expected_delivery_date_exists).to(eq(true))
        expect(shipping_billing_address_exists).to(eq(true))
        expect(terms_and_conditions_exists).to(eq(true))
        expect(department_exists).to(eq(true))
      end
      it('get custom fields') do
        get(:index, controller_params)
        assert_response(200)
      end
      it('get api for msp mode') do
        allow_any_instance_of(Account).to(receive(:msp_enabled?).and_return(true))
        company_exists = false
        get(:index, controller_params)
        assert_response(200)
        responce_data = JSON.parse(@response.body)
        responce_data['purchase_order_fields'].each do |field|
          company_exists = true if (field['name'] == 'department_id') and ((field['label'] == 'Company') and ((field['default'] == true) and (field['custom'] == false)))
        end
        expect(company_exists).to(eq(true))

      end
      it('put custom fields with pdf export option') do
        params = get_a_custom_field
        params[:form_options] = {}
        post(:update, construct_params(params))
        assert_response(200)
      end
      it('put custom fields without pdf export option') do
        params = get_a_custom_field
        params[:form_options] = {}
        temp_lable = params[:purchase_order_fields][0][:label]
        assert_flag = false
        post(:update, construct_params(params))
        assert_response(200)
        json_data = JSON.parse(@response.body)
        json_data['purchase_order_fields'].each do |field|
          if field['label'] == temp_lable then
            expect('true').to(eq(field['field_options']['pdf']))
            assert_flag = true
          end
        end
        expect(true).to(eq(assert_flag))
      end
      it('put custom fields with pdf export option false') do
        params = get_a_custom_field
        params[:form_options] = {}
        params[:purchase_order_fields][0][:field_options] = { pdf: 'false' }
        temp_lable = params[:purchase_order_fields][0][:label]
        assert_flag = false
        post(:update, construct_params(params))
        assert_response(200)
        json_data = JSON.parse(@response.body)
        json_data['purchase_order_fields'].each do |field|
          if field['label'] == temp_lable then
            expect('false').to(eq(field['field_options']['pdf']))
            assert_flag = true
          end
        end
        expect(true).to(eq(assert_flag))
      end
      it('is deleted false for all mandetory fields') do
        assert_flag = false
        get(:index, controller_params)
        assert_response(200)
        json_data = JSON.parse(@response.body)
        json_data['purchase_order_fields'].each do |field|
          expect(false).to(eq(field['deleted'])) if (field['custom'] == false) and PO_DEFAULT_FIELD_LABELS.include?(field['label'])
        end
        expect(false).to(eq(assert_flag))
      end
      it('deleted field') do
        assert_flag = false
        params = get_a_custom_field
        params[:form_options] = {}
        params[:purchase_order_fields][0][:deleted] = true
        temp_lable = params[:purchase_order_fields][0][:label]
        assert_flag = false
        post(:update, construct_params(params))
        assert_response(200)
        original_wrapper = controller.class._wrapper_options
        controller.class.wrap_parameters false
        get(:index, controller_params)
        assert_response(200)
        controller.class._wrapper_options = original_wrapper
        json_data = JSON.parse(@response.body)
        json_data['purchase_order_fields'].each do |field|
          assert_flag = true if field['label'] == temp_lable
        end
        expect(false).to(eq(assert_flag))
      end
      it('delete on default fields') do
        get(:index, controller_params)
        assert_response(200)
        responce_data = JSON.parse(@response.body)
        responce_data['purchase_order_fields'].each do |field|
          if (field['name'] == 'name') and PO_DEFAULT_FIELD_LABELS.include?(field['label']) then
            field['deleted'] = true
            field['action'] = 'delete'
          end
          field.delete('name')
        end
      end
      it('empty put') do
        params = get_a_custom_field
        params[:form_options] = {}
        params[:purchase_order_fields][0][:deleted] = true
        post(:update, construct_params(params))
        assert_response(200)
      end
      it('non allowed attribute') do
        params = get_a_custom_field
        params[:purchase_order_fields][0][:some_random_attribute] = :random_value_for_this_random_attribute
        post(:update, construct_params(params))
        assert_response(400)
      end
      it('uniqueness of label by passing duplicate label') do
        params = get_a_custom_field
        params[:purchase_order_fields][0][:label] = 'Name'
        post(:update, construct_params(params))
        assert_response(400)
      end
      it('uniqueness of label non case sensitive') do
        params = get_a_custom_field
        params[:form_options] = {}
        params[:purchase_order_fields][0][:label] = 'New Custom Field'
        post(:update, construct_params(params))
        assert_response(200)
        params[:purchase_order_fields][0][:label] = 'New custom field'
        post(:update, construct_params(params))
        assert_response(400)
      end
      it('validity of name attribute') do
        params = get_a_custom_field
        params[:purchase_order_fields][0][:name] = "Ravi's test field"
        post(:update, construct_params(params))
        assert_response(400)
      end
      it('max limit reached for numbers') do
        30.times do
          params = get_a_custom_field
          params[:form_options] = {}
          params[:purchase_order_fields][0][:type] = 1004
          params[:purchase_order_fields][0][:dom_type] = 'number'
          post(:update, construct_params(params))
          assert_response(200)
        end
        params = get_a_custom_field
        params[:purchase_order_fields][0][:type] = 1004
        params[:purchase_order_fields][0][:dom_type] = 'number'
        post(:update, construct_params(params))
        assert_response(400)
      end
      it('max limit reached for paragraph') do
        9.times do
          params = get_a_custom_field
          params[:form_options] = {}
          params[:purchase_order_fields][0][:type] = 1008
          params[:purchase_order_fields][0][:dom_type] = 'paragraph'
          params[:purchase_order_fields][0][:column_type_blob] = true
          post(:update, construct_params(params))
          assert_response(200)
        end
        params = get_a_custom_field
        params[:purchase_order_fields][0][:type] = 1008
        params[:purchase_order_fields][0][:dom_type] = 'paragraph'
        params[:purchase_order_fields][0][:column_type_blob] = true
        post(:update, construct_params(params))
        assert_response(400)
      end
      it('max limit reached for text') do
        50.times do
          params = get_a_custom_field
          params[:form_options] = {}
          params[:purchase_order_fields][0][:type] = 1001
          params[:purchase_order_fields][0][:dom_type] = 'text'
          params[:purchase_order_fields][0][:column_type_blob] = true
          post(:update, construct_params(params))
          assert_response(200)
        end
        params = get_a_custom_field
        params[:purchase_order_fields][0][:type] = 1001
        params[:purchase_order_fields][0][:dom_type] = 'text'
        params[:purchase_order_fields][0][:column_type_blob] = true
        post(:update, construct_params(params))
        assert_response(400)
      end
      it('approval visibility in pdf') do
        params = get_a_custom_field
        show_approval_in_pdf = Pom::Constant::PO_FORM_OPTIONS_NAME_BY_KEY[:show_approval_in_pdf]
        params[:form_options] = { "#{show_approval_in_pdf}".to_sym => Pom::Constant::PO_FORM_OPTIONS_VALUES_BY_NAME[show_approval_in_pdf][0] }
        post(:update, construct_params(params))
        assert_response(200)
        expect(Pom::Constant::PO_FORM_OPTIONS_VALUES_BY_NAME[show_approval_in_pdf][0]).to(eq(Account.current.purchase_order_form.form_options[show_approval_in_pdf.to_sym]))
      end
      it('update approval visibility in pdf') do
        params = get_a_custom_field
        show_approval_in_pdf = Pom::Constant::PO_FORM_OPTIONS_NAME_BY_KEY[:show_approval_in_pdf]
        Account.current.purchase_order_form.form_options[show_approval_in_pdf.to_sym] = Pom::Constant::PO_FORM_OPTIONS_VALUES_BY_NAME[show_approval_in_pdf][0]
        Account.current.purchase_order_form.save!
        params[:form_options] = { "#{show_approval_in_pdf}".to_sym => Pom::Constant::PO_FORM_OPTIONS_VALUES_BY_NAME[show_approval_in_pdf][1] }
        post(:update, construct_params(params))
        assert_response(200)
        expect(Pom::Constant::PO_FORM_OPTIONS_VALUES_BY_NAME[show_approval_in_pdf][1]).to(eq(Account.current.purchase_order_form.form_options[show_approval_in_pdf.to_sym]))
      end
      it('disable approval visibility in pdf') do
        params = get_a_custom_field
        show_approval_in_pdf = Pom::Constant::PO_FORM_OPTIONS_NAME_BY_KEY[:show_approval_in_pdf]
        Account.current.purchase_order_form.form_options[show_approval_in_pdf.to_sym] = Pom::Constant::PO_FORM_OPTIONS_VALUES_BY_NAME[show_approval_in_pdf][0]
        Account.current.purchase_order_form.save!
        params[:form_options] = { "#{show_approval_in_pdf}".to_sym => '' }
        post(:update, construct_params(params))
        assert_response(200)
        expect('').to(eq(Account.current.purchase_order_form.form_options[show_approval_in_pdf.to_sym]))
      end
    end

    context 'when form_options are not defined for PO form' do
      before do
        allow(Pom::PurchaseOrderForm).to receive(:const_defined?).with(:FORM_OPTIONS).and_return(false)
        setup
        @account.purchase_order_form&.destroy!
        @account.reload
        @account.remove_features(['purchase_order'])
        @account.add_features(['purchase_order'])
        @account.reload
      end

      it('approval visibility in pdf') do
        params = get_a_custom_field
        show_approval_in_pdf = Pom::Constant::PO_FORM_OPTIONS_NAME_BY_KEY[:show_approval_in_pdf]
        params[:form_options] = { "#{show_approval_in_pdf}".to_sym => Pom::Constant::PO_FORM_OPTIONS_VALUES_BY_NAME[show_approval_in_pdf][0] }
        post(:update, construct_params(params))
        assert_response(200)
        expect(Pom::Constant::PO_FORM_OPTIONS_VALUES_BY_NAME[show_approval_in_pdf][0]).to(eq(Account.current.purchase_order_form.form_options[show_approval_in_pdf.to_sym]))
      end
    end

    def get_a_custom_field
      { purchase_order_fields: ([{ default: false, position: 1, deleted: false, required: false, label: Faker::Name.name, placeholder: 'Enter value for your custom field for unit test:', type: 1010, choices: ([]), fields: ([]), field_options: ({}), dom_type: 'decimal', custom: true }])}
    end
  end
end
