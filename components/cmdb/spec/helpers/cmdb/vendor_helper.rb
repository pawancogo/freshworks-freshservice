# frozen_string_literal: true
module Cmdb
  module VendorHelper
    def create_itil_vendor(product_id = nil, options = {})
      test_vendor = FactoryBot.build(:itil_vendor,
      name: options[:name] || Faker::Lorem.characters(number: 30),
      description: Faker::Lorem.words(number: 10).join(' '),
      contact_name: @agent.name,
      email: @agent.email,
      phone: @agent.phone,
      mobile: @agent.mobile,
      account_id: @account.id,
      address_attributes: { zip: '12345' })
      test_vendor.save!
      if product_id
        product_vendor = { product_id: product_id,
                  account_id: @account.id,
                  price: 1000,
                  warranty: 60,
                  quantity: 5 }
        test_vendor.product_vendors.create(product_vendor)
      end
      test_vendor.reload
    end

    def itil_vendor_create_params(name, id = nil)
      itil_create_params = {itil_vendor: {
        name: name,
        description: Faker::Lorem.words(number: 10).join(' '),
        address_attributes: { first_name: Faker::Lorem.words(number: 1).join, last_name: Faker::Lorem.words(number: 1).join, address1: '', city: '', state: '', country: '', zip: ''}
      }}
      itil_create_params[:id] = id unless id.nil?
      itil_create_params
    end

    def add_custom_fields
      delete_custom_fields_vendor
      custom_field_types.each do |type|
        create_custom_field_vendor(type.to_sym)
      end
    end

    def custom_field_types
      %w(custom_text custom_paragraph custom_big_number custom_date custom_decimal custom_checkbox custom_dropdown)
    end

    def create_custom_field_vendor(type)
      vendor_form = Account.current.vendor_form
      defaults = default_attributes(type, vendor_form.id)
      defaults.reverse_merge!(type_specific_attributes(type))
      vff = Itil::VendorFormField.new(defaults)
      vendor_form.fields.push(vff)
      vendor_form.save!
    end

    def default_attributes(type, vendor_form_id)
      {
          id: SecureRandom.hex(18),
          label: type.to_s.humanize,
          name: "cf_#{type}",
          placeholder: '',
          account_id: Account.current.id,
          form_id: vendor_form_id,
          default: false,
          required: false
      }
    end

    def type_specific_attributes(type)
      column_mapping = { custom_text: 'cf_str01', custom_paragraph: 'cf_text01', custom_big_number: 'cf_bigint01', custom_date: 'cf_date01', custom_decimal: 'cf_decimal01', custom_checkbox: 'cf_boolean01', custom_dropdown: 'cf_number01' }
      options = {
        type: Itil::VendorFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[type],
        column_name: column_mapping[type],
      }
      return options unless type == :custom_dropdown
      options.merge!(choices: dropdown_choices)
    end

    def dropdown_choices
      [
        {
          value: 'First Choice',
          id: '1',
          dependent_ids: {},
          position: 1
        }
      ]
    end

    def delete_custom_fields_vendor
      vendor_form = Account.current.vendor_form
      while vendor_form.fields.last.name.starts_with?'cf'
        vendor_form.fields.pop
      end
      vendor_form.save!
     end
  end
end
