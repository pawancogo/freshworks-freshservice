# frozen_string_literal: true
require_relative '../../../integration_spec_helper'
require Rails.root.join('components/service_catalog/spec/helpers/shared_fields_helper')

RSpec.describe 'API Service Catalog Custom Field Validation Rules', type: :request do
  include ::Catalog::ItemHelper

  before(:each) do
    @account = make_account_current
  end

  let(:agent_user) { create(:user_agent) }
  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:visibility) { ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published] }
  let(:category) { create_service_category(nil, account_id: ::Account.current.id) }
  let(:headers) { {} }

  before do
    headers['HTTP_COOKIE'] = generate_cookie(admin_user)
    headers['Content-Type'] = 'application/x-www-form-urlencoded'
    headers['Accept'] = 'text/html'
  end

  describe 'PUT /catalog/items/:id - Field deletion when validation constraints are present' do
    before(:each) do
      enable_flag(:service_catalog_custom_validation)
    end

    after(:each) do
      make_account_current
      clear_flag(:service_catalog_custom_validation)
    end

    context 'when attempting to delete/archive a field used in validation constraint' do
      let(:service_item) do
        item = create_service_item(category.id, visibility: visibility)
        item.fields = [
          get_field({ type: :custom_text, label: 'Field 1', name: 'cf_text_1_1' }),
          get_field({ type: :custom_text, label: 'Field 2', name: 'cf_text_2_1' })
        ]
        item.save!
        item.reload
      end

      it 'should prevent deletion when field is referenced in validation constraint', testID: '61798656' do
        field1 = service_item.fields.find { |f| f.name == 'cf_text_1_1' }
        field2 = service_item.fields.find { |f| f.name == 'cf_text_2_1' }

        field1.field_options.merge!(
          validation_constraint: '{{cf_text_1}} != "" && {{cf_text_2}} < 100',
          validation_error_message: 'Field is invalid',
          validation_type: 'custom'
        )
        field2.deleted = true

        put "/catalog/items/#{service_item.display_id}", params: {
          catalog_item: {
            name: service_item.name,
            category_id: service_item.category_id,
            version: service_item.version
          },
          jsonData: [field1, field2].to_json
        }, headers: headers

        expected_message = I18n.t('catalog.category.item.validation_constraint_references_fields',
                                  deleted_field_name: 'Field 2',
                                  referenced_fields: 'Field 1',
                                  count: 1)
        expect(response).to have_http_status(:ok)
        expect(flash['warning']).to eq(expected_message)
      end

      it 'should prevent archiving when field is referenced in validation constraint', testID: '61798656' do
        field1 = service_item.fields.find { |f| f.name == 'cf_text_1_1' }
        field2 = service_item.fields.find { |f| f.name == 'cf_text_2_1' }

        field1.field_options.merge!(
          validation_constraint: '{{cf_text_1}} != "" && {{cf_text_2}} < 100',
          validation_error_message: 'Field is invalid',
          validation_type: 'custom'
        )
        field2.field_options[:archived] = 'true'

        put "/catalog/items/#{service_item.display_id}", params: {
          catalog_item: {
            name: service_item.name,
            category_id: service_item.category_id,
            version: service_item.version
          },
          jsonData: [field1, field2].to_json
        }, headers: headers

        expected_message = I18n.t('catalog.category.item.validation_constraint_references_fields',
                                  deleted_field_name: 'Field 2',
                                  referenced_fields: 'Field 1',
                                  count: 1)

        expect(response).to have_http_status(:ok)
        expect(flash['warning']).to eq(expected_message)
      end
    end

    context 'when attempting to delete/archive a field referenced by multiple fields' do
      let(:service_item) do
        item = create_service_item(category.id, visibility: visibility)
        item.fields = [
          get_field({ type: :custom_text, label: 'Field 1', name: 'cf_text_1_1' }),
          get_field({ type: :custom_text, label: 'Field 2', name: 'cf_text_2_1' }),
          get_field({ type: :custom_text, label: 'Field 3', name: 'cf_text_3_1' }),
          get_field({ type: :custom_text, label: 'Field 4', name: 'cf_text_4_1' }),
          get_field({ type: :custom_text, label: 'Field 5', name: 'cf_text_5_1' })
        ]
        item.save!
        item.reload
      end

      it 'should format two referenced fields correctly', testID: '61798629' do
        field1 = service_item.fields.find { |f| f.name == 'cf_text_1_1' }
        field2 = service_item.fields.find { |f| f.name == 'cf_text_2_1' }
        field3 = service_item.fields.find { |f| f.name == 'cf_text_3_1' }

        field1.field_options.merge!(
          validation_constraint: '{{cf_text_1}} != "" && {{cf_text_2}} < 100',
          validation_error_message: 'Field is invalid',
          validation_type: 'custom'
        )

        field3.field_options.merge!(
          validation_constraint: '{{cf_text_3}} != "" && {{cf_text_2}} < 100',
          validation_error_message: 'Field is invalid',
          validation_type: 'custom'
        )

        field2.deleted = true

        put "/catalog/items/#{service_item.display_id}", params: {
          catalog_item: {
            name: service_item.name,
            category_id: service_item.category_id,
            version: service_item.version
          },
          jsonData: [field1, field2, field3].to_json
        }, headers: headers

        expected_message = I18n.t('catalog.category.item.validation_constraint_references_fields',
                                  deleted_field_name: 'Field 2',
                                  referenced_fields: 'Field 1 and Field 3',
                                  count: 2)

        expect(response).to have_http_status(:ok)
        expect(flash['warning']).to eq(expected_message)
      end

      it 'should format three referenced fields correctly', testID: '61798629' do
        field1 = service_item.fields.find { |f| f.name == 'cf_text_1_1' }
        field2 = service_item.fields.find { |f| f.name == 'cf_text_2_1' }
        field3 = service_item.fields.find { |f| f.name == 'cf_text_3_1' }
        field4 = service_item.fields.find { |f| f.name == 'cf_text_4_1' }

        field1.field_options.merge!(
          validation_constraint: '{{cf_text_1}} != "" && {{cf_text_2}} < 100',
          validation_error_message: 'Field is invalid',
          validation_type: 'custom'
        )

        field3.field_options.merge!(
          validation_constraint: '{{cf_text_3}} != "" && {{cf_text_2}} < 100',
          validation_error_message: 'Field is invalid',
          validation_type: 'custom'
        )

        field4.field_options.merge!(
          validation_constraint: '{{cf_text_4}} != "" && {{cf_text_2}} < 100',
          validation_error_message: 'Field is invalid',
          validation_type: 'custom'
        )
        field2.deleted = true

        put "/catalog/items/#{service_item.display_id}", params: {
          catalog_item: {
            name: service_item.name,
            category_id: service_item.category_id,
            version: service_item.version
          },
          jsonData: [field1, field2, field3, field4].to_json
        }, headers: headers

        expected_message = I18n.t('catalog.category.item.validation_constraint_references_fields',
                                  deleted_field_name: 'Field 2',
                                  referenced_fields: 'Field 1, Field 3 and Field 4',
                                  count: 3)

        expect(response).to have_http_status(:ok)
        expect(flash['warning']).to eq(expected_message)
      end

      it 'should show warning for each field one at a time when archiving multiple referenced fields', testID: '61798656' do
        field1 = service_item.fields.find { |f| f.name == 'cf_text_1_1' }
        field2 = service_item.fields.find { |f| f.name == 'cf_text_2_1' }
        field3 = service_item.fields.find { |f| f.name == 'cf_text_3_1' }
        field4 = service_item.fields.find { |f| f.name == 'cf_text_4_1' }

        # Field 1 references Field 3 in validation constraint
        field1.field_options.merge!(
          validation_constraint: '{{cf_text_1}} != "" && {{cf_text_3}} < 100',
          validation_error_message: 'Field is invalid',
          validation_type: 'custom'
        )
        # Field 2 references Field 4 in validation constraint
        field2.field_options.merge!(
          validation_constraint: '{{cf_text_2}} != "" && {{cf_text_4}} > 0',
          validation_error_message: 'Field is invalid',
          validation_type: 'custom'
        )

        # Attempt to archive both Field 3 and Field 4
        field3.field_options[:archived] = 'true'
        field4.field_options[:archived] = 'true'

        # First PUT call - should show warning for Field 3 (highlighted one field at a time)
        put "/catalog/items/#{service_item.display_id}", params: {
          catalog_item: {
            name: service_item.name,
            category_id: service_item.category_id,
            version: service_item.version
          },
          jsonData: [field1, field2, field3, field4].to_json
        }, headers: headers

        expected_message_field3 = I18n.t('catalog.category.item.validation_constraint_references_fields',
                                         deleted_field_name: 'Field 3',
                                         referenced_fields: 'Field 1',
                                         count: 1)

        expect(response).to have_http_status(:ok)
        expect(flash['warning']).to eq(expected_message_field3)

        # Resolve validation for Field 3 by removing the constraint from Field 1
        field1.field_options.except!(:validation_constraint, :validation_type, :validation_error_message)

        # Second PUT call - now should show warning for Field 4
        put "/catalog/items/#{service_item.display_id}", params: {
          catalog_item: {
            name: service_item.name,
            category_id: service_item.category_id,
            version: service_item.version
          },
          jsonData: [field1, field2, field3, field4].to_json
        }, headers: headers

        expected_message_field4 = I18n.t('catalog.category.item.validation_constraint_references_fields',
                                         deleted_field_name: 'Field 4',
                                         referenced_fields: 'Field 2',
                                         count: 1)

        expect(response).to have_http_status(:ok)
        expect(flash['warning']).to eq(expected_message_field4)
      end
    end

    context 'when deleting/archiving field that has validation constraint but is not referenced by others' do
      let(:service_item) do
        item = create_service_item(category.id, visibility: visibility)
        item.fields = [
          get_field({ type: :custom_text, label: 'Field 1', name: 'cf_text_1_1' }),
          get_field({ type: :custom_text, label: 'Field 2', name: 'cf_text_2_1' })
        ]
        item.save!
        item.reload
      end

      it 'should allow deletion/archiving of field that has its own validation constraint', testID: '61798596' do
        field1 = service_item.fields.find { |f| f.name == 'cf_text_1_1' }
        field2 = service_item.fields.find { |f| f.name == 'cf_text_2_1' }

        field1.field_options.merge!(
          validation_constraint: '{{cf_text_1}} != "" && {{cf_text_2}} < 100',
          validation_error_message: 'Field is invalid',
          validation_type: 'custom'
        )
        field1.deleted = true

        put "/catalog/items/#{service_item.display_id}", params: {
          catalog_item: {
            name: service_item.name,
            category_id: service_item.category_id,
            version: service_item.version
          },
          jsonData: [field1, field2].to_json
        }, headers: headers

        expect(response).to have_http_status(302)
        expect(flash['warning']).to be_nil
      end
    end
  end

  describe 'POST /catalog/items - Creating catalog item with custom validation for supported field types' do
    it 'should successfully create catalog item with all supported field types having custom validation enabled', testID: '61798577,61798578,61798579,61798580,61798581,61798582,61798584,61798576,61798602,61798601,61798605' do
      # Create fields with custom validation already enabled
      decimal_field = get_field({ type: :custom_decimal, label: 'Decimal Field', name: "cf_decimal_#{@account.id}" })
      decimal_field[:field_options][:validation_constraint] = '{{cf_decimal}} > 0 && {{cf_decimal}} < 1000'
      decimal_field[:field_options][:validation_error_message] = 'Decimal value must be between 0 and 1000'
      decimal_field[:field_options][:validation_type] = 'custom'

      date_field = get_field({ type: :custom_date_time, label: 'Date Field', name: "cf_date_#{@account.id}" })
      date_field[:field_options][:validation_constraint] = '{{cf_date}} != null'
      date_field[:field_options][:validation_error_message] = 'Date field is required'
      date_field[:field_options][:validation_type] = 'custom'

      url_field = get_field({ type: :custom_url, label: 'URL Field', name: "cf_url_#{@account.id}" })
      url_field[:field_options][:validation_constraint] = '{{current_field}} != "https://www.google.com"'
      url_field[:field_options][:validation_error_message] = 'URL field cannot be empty'
      url_field[:field_options][:validation_type] = 'custom'

      checkbox_field = get_field({ type: :custom_checkbox, label: 'Checkbox Field', name: "cf_checkbox_#{@account.id}" })
      checkbox_field[:field_options][:validation_constraint] = '{{cf_checkbox}} == true'
      checkbox_field[:field_options][:validation_error_message] = 'Checkbox must be checked'
      checkbox_field[:field_options][:validation_type] = 'custom'

      text_field = get_field({ type: :custom_text, label: 'Single Line Text Field', name: "cf_text_#{@account.id}" })
      text_field[:field_options][:validation_constraint] = 'concat({{cf_text}}, {{cf_url}}) == "Hello World"'
      text_field[:field_options][:validation_error_message] = 'Text must be "Hello World" with URL'
      text_field[:field_options][:validation_type] = 'custom'

      number_field = get_field({ type: :custom_big_number, label: 'Number Field', name: "cf_number_#{@account.id}" })
      number_field[:field_options][:validation_constraint] = '{{cf_number}} >= 1 && {{cf_number}} <= 100'
      number_field[:field_options][:validation_error_message] = 'Number must be between 1 and 100'
      number_field[:field_options][:validation_type] = 'custom'

      # Store item name to find it after creation
      item_name = Faker::Lorem.characters(number: 30)

      # Create the catalog item with validation constraints
      post '/catalog/items', params: {
        catalog_item: {
          name: item_name,
          description: Faker::Lorem.paragraph(sentence_count: 3),
          short_description: Faker::Lorem.sentence(word_count: 3),
          category_id: category.id,
          visibility: visibility
        },
        jsonData: [decimal_field, date_field, url_field, checkbox_field, text_field, number_field].to_json
      }, headers: headers

      expect(response).to have_http_status(:redirect)
      expect(flash['warning']).to be_nil

      # Verify validation constraints are persisted on the created item
      # In integration specs, we query the database directly instead of using assigns
      created_item = Catalog::Item.find_by(name: item_name)
      expect(created_item).not_to be_nil
      decimal_field_created = created_item.fields.find { |f| f.name == "cf_decimal_field_#{@account.id}" }
      date_field_created = created_item.fields.find { |f| f.name == "cf_date_field_#{@account.id}" }
      url_field_created = created_item.fields.find { |f| f.name == "cf_url_field_#{@account.id}" }
      checkbox_field_created = created_item.fields.find { |f| f.name == "cf_checkbox_field_#{@account.id}" }
      text_field_created = created_item.fields.find { |f| f.name == "cf_single_line_text_field_#{@account.id}" }
      number_field_created = created_item.fields.find { |f| f.name == "cf_number_field_#{@account.id}" }

      expect(decimal_field_created.field_options[:validation_constraint]).to eq('{{cf_decimal}} > 0 && {{cf_decimal}} < 1000')
      expect(decimal_field_created.field_options[:validation_error_message]).to eq('Decimal value must be between 0 and 1000')
      expect(decimal_field_created.field_options[:validation_type]).to eq('custom')

      expect(date_field_created.field_options[:validation_constraint]).to eq('{{cf_date}} != null')
      expect(date_field_created.field_options[:validation_error_message]).to eq('Date field is required')
      expect(date_field_created.field_options[:validation_type]).to eq('custom')

      expect(url_field_created.field_options[:validation_constraint]).to eq('{{cf_url_field}} != "https://www.google.com"')
      expect(url_field_created.field_options[:validation_error_message]).to eq('URL field cannot be empty')
      expect(url_field_created.field_options[:validation_type]).to eq('custom')

      expect(checkbox_field_created.field_options[:validation_constraint]).to eq('{{cf_checkbox}} == true')
      expect(checkbox_field_created.field_options[:validation_error_message]).to eq('Checkbox must be checked')
      expect(checkbox_field_created.field_options[:validation_type]).to eq('custom')

      expect(text_field_created.field_options[:validation_constraint]).to eq('concat({{cf_text}}, {{cf_url}}) == "Hello World"')
      expect(text_field_created.field_options[:validation_error_message]).to eq('Text must be "Hello World" with URL')
      expect(text_field_created.field_options[:validation_type]).to eq('custom')

      expect(number_field_created.field_options[:validation_constraint]).to eq('{{cf_number}} >= 1 && {{cf_number}} <= 100')
      expect(number_field_created.field_options[:validation_error_message]).to eq('Number must be between 1 and 100')
      expect(number_field_created.field_options[:validation_type]).to eq('custom')
    end

    it 'should successfully create catalog item with regex validation for all supported field types', testID: '61798527,61798529,61798530,61798531,61798532,61798528,61798557' do
      # Create fields with regex validation
      # For regex validation, validation_constraint should contain only the regex pattern
      # The transform_validation_constraint method will convert it to regexMatch(toString({{field_name}}), 'pattern')

      text_field = get_field({ type: :custom_text, label: 'Text Field', name: "cf_text_#{@account.id}" })
      text_field[:field_options][:validation_constraint] = '^[A-Za-z]+$'
      text_field[:field_options][:validation_error_message] = 'Text must contain only letters'
      text_field[:field_options][:validation_type] = 'regex'

      number_field = get_field({ type: :custom_big_number, label: 'Number Field', name: "cf_number_#{@account.id}" })
      number_field[:field_options][:validation_constraint] = '^[0-9]+$'
      number_field[:field_options][:validation_error_message] = 'Number must contain only digits'
      number_field[:field_options][:validation_type] = 'regex'

      date_field = get_field({ type: :custom_date_time, label: 'Date Field', name: "cf_date_#{@account.id}" })
      date_field[:field_options][:validation_constraint] = '^\\d{4}-\\d{2}-\\d{2}$'
      date_field[:field_options][:validation_error_message] = 'Date must be in YYYY-MM-DD format'
      date_field[:field_options][:validation_type] = 'regex'

      decimal_field = get_field({ type: :custom_decimal, label: 'Decimal Field', name: "cf_decimal_#{@account.id}" })
      decimal_field[:field_options][:validation_constraint] = '^\\d+\\.\\d{2}$'
      decimal_field[:field_options][:validation_error_message] = 'Decimal must be in format X.XX'
      decimal_field[:field_options][:validation_type] = 'regex'

      url_field = get_field({ type: :custom_url, label: 'URL Field', name: "cf_url_#{@account.id}" })
      url_field[:field_options][:validation_constraint] = '^https?://'
      url_field[:field_options][:validation_error_message] = 'URL must start with http:// or https://'
      url_field[:field_options][:validation_type] = 'regex'

      checkbox_field = get_field({ type: :custom_checkbox, label: 'Checkbox Field', name: "cf_checkbox_#{@account.id}" })
      checkbox_field[:field_options][:validation_constraint] = '^(true|false)$'
      checkbox_field[:field_options][:validation_error_message] = 'Checkbox must be true or false'
      checkbox_field[:field_options][:validation_type] = 'regex'

      date_time_field = get_field({ type: :custom_date_time, label: 'Date Time Field', name: "cf_date_time_#{@account.id}" })
      date_time_field[:field_options][:validation_constraint] = '^\\d{4}-\\d{2}-\\d{2} \\d{2}:\\d{2}:\\d{2}$'
      date_time_field[:field_options][:validation_error_message] = 'Date time must be in YYYY-MM-DD HH:MM:SS format'
      date_time_field[:field_options][:validation_type] = 'regex'

      big_number_field = get_field({ type: :custom_big_number, label: 'Big Number Field', name: "cf_big_number_#{@account.id}" })
      big_number_field[:field_options][:validation_constraint] = '^\\d+$'
      big_number_field[:field_options][:validation_error_message] = 'Big number must contain only digits'
      big_number_field[:field_options][:validation_type] = 'regex'

      # Store item name to find it after creation
      item_name = Faker::Lorem.characters(number: 30)

      # Create the catalog item with regex validation constraints
      post '/catalog/items', params: {
        catalog_item: {
          name: item_name,
          description: Faker::Lorem.paragraph(sentence_count: 3),
          short_description: Faker::Lorem.sentence(word_count: 3),
          category_id: category.id,
          visibility: visibility
        },
        jsonData: [text_field, number_field, date_field, decimal_field, url_field, checkbox_field, date_time_field, big_number_field].to_json
      }, headers: headers

      expect(response).to have_http_status(:redirect)
      expect(flash['warning']).to be_nil

      # Verify regex validation constraints are persisted and transformed correctly
      created_item = Catalog::Item.find_by(name: item_name)
      expect(created_item).not_to be_nil

      # Find created fields by their names (account_id suffix may be added)
      text_field_created = created_item.fields.find { |f| f.name == "cf_text_field_#{@account.id}" }
      number_field_created = created_item.fields.find { |f| f.name == "cf_number_field_#{@account.id}" }
      date_field_created = created_item.fields.find { |f| f.name == "cf_date_field_#{@account.id}" }
      decimal_field_created = created_item.fields.find { |f| f.name == "cf_decimal_field_#{@account.id}" }
      url_field_created = created_item.fields.find { |f| f.name == "cf_url_field_#{@account.id}" }
      checkbox_field_created = created_item.fields.find { |f| f.name == "cf_checkbox_field_#{@account.id}" }
      date_time_field_created = created_item.fields.find { |f| f.name == "cf_date_time_field_#{@account.id}" }
      big_number_field_created = created_item.fields.find { |f| f.name == "cf_big_number_field_#{@account.id}" }

      # Extract field names without account_id suffix for regexMatch pattern (same logic as transform_validation_constraint)
      suffix = "_#{@account.id}"
      text_field_name = text_field_created.name.end_with?(suffix) ? text_field_created.name.chomp(suffix) : text_field_created.name
      number_field_name = number_field_created.name.end_with?(suffix) ? number_field_created.name.chomp(suffix) : number_field_created.name
      date_field_name = date_field_created.name.end_with?(suffix) ? date_field_created.name.chomp(suffix) : date_field_created.name
      decimal_field_name = decimal_field_created.name.end_with?(suffix) ? decimal_field_created.name.chomp(suffix) : decimal_field_created.name
      url_field_name = url_field_created.name.end_with?(suffix) ? url_field_created.name.chomp(suffix) : url_field_created.name
      checkbox_field_name = checkbox_field_created.name.end_with?(suffix) ? checkbox_field_created.name.chomp(suffix) : checkbox_field_created.name
      date_time_field_name = date_time_field_created.name.end_with?(suffix) ? date_time_field_created.name.chomp(suffix) : date_time_field_created.name
      big_number_field_name = big_number_field_created.name.end_with?(suffix) ? big_number_field_created.name.chomp(suffix) : big_number_field_created.name

      # Verify regex validation constraints are transformed to regexMatch(toString({{field_name}}), ...) format
      expect(text_field_created.field_options[:validation_constraint]).to eq("regexMatch(toString({{#{text_field_name}}}), '^[A-Za-z]+$')")
      expect(text_field_created.field_options[:validation_error_message]).to eq('Text must contain only letters')
      expect(text_field_created.field_options[:validation_type]).to eq('regex')

      expect(number_field_created.field_options[:validation_constraint]).to eq("regexMatch(toString({{#{number_field_name}}}), '^[0-9]+$')")
      expect(number_field_created.field_options[:validation_error_message]).to eq('Number must contain only digits')
      expect(number_field_created.field_options[:validation_type]).to eq('regex')

      expect(date_field_created.field_options[:validation_constraint]).to eq("regexMatch(toString({{#{date_field_name}}}), '^\\d{4}-\\d{2}-\\d{2}$')")
      expect(date_field_created.field_options[:validation_error_message]).to eq('Date must be in YYYY-MM-DD format')
      expect(date_field_created.field_options[:validation_type]).to eq('regex')

      expect(decimal_field_created.field_options[:validation_constraint]).to eq("regexMatch(toString({{#{decimal_field_name}}}), '^\\d+\\.\\d{2}$')")
      expect(decimal_field_created.field_options[:validation_error_message]).to eq('Decimal must be in format X.XX')
      expect(decimal_field_created.field_options[:validation_type]).to eq('regex')

      expect(url_field_created.field_options[:validation_constraint]).to eq("regexMatch(toString({{#{url_field_name}}}), '^https?://')")
      expect(url_field_created.field_options[:validation_error_message]).to eq('URL must start with http:// or https://')
      expect(url_field_created.field_options[:validation_type]).to eq('regex')

      expect(checkbox_field_created.field_options[:validation_constraint]).to eq("regexMatch(toString({{#{checkbox_field_name}}}), '^(true|false)$')")
      expect(checkbox_field_created.field_options[:validation_error_message]).to eq('Checkbox must be true or false')
      expect(checkbox_field_created.field_options[:validation_type]).to eq('regex')

      expect(date_time_field_created.field_options[:validation_constraint]).to eq("regexMatch(toString({{#{date_time_field_name}}}), '^\\d{4}-\\d{2}-\\d{2} \\d{2}:\\d{2}:\\d{2}$')")
      expect(date_time_field_created.field_options[:validation_error_message]).to eq('Date time must be in YYYY-MM-DD HH:MM:SS format')
      expect(date_time_field_created.field_options[:validation_type]).to eq('regex')

      expect(big_number_field_created.field_options[:validation_constraint]).to eq("regexMatch(toString({{#{big_number_field_name}}}), '^\\d+$')")
      expect(big_number_field_created.field_options[:validation_error_message]).to eq('Big number must contain only digits')
      expect(big_number_field_created.field_options[:validation_type]).to eq('regex')
    end
  end

  describe 'POST /catalog/items - Validation error message is required' do
    before(:each) { enable_flag(:service_catalog_custom_validation) }

    after(:each) do
      make_account_current
      clear_flag(:service_catalog_custom_validation)
    end

    context 'when validation_error_message is missing or blank' do
      it 'should return error when validation_error_message is not provided', testID: '61798535' do
        text_field = get_field({ type: :custom_text, label: 'Text Field', name: "cf_text_#{@account.id}" })
        text_field[:field_options][:validation_constraint] = '{{cf_text}} != ""'
        text_field[:field_options][:validation_type] = 'custom'
        # validation_error_message is intentionally not set

        item_name = Faker::Lorem.characters(number: 30)

        post '/catalog/items', params: {
          catalog_item: {
            name: item_name,
            description: Faker::Lorem.paragraph(sentence_count: 3),
            short_description: Faker::Lorem.sentence(word_count: 3),
            category_id: category.id,
            visibility: visibility
          },
          jsonData: [text_field].to_json
        }, headers: headers
        expected_message = I18n.t('catalog.category.item.validation_error_message_required',
                                  field_label: 'Text Field')
        expect(flash['warning']).to eq(expected_message)
      end

      it 'should return error when validation_error_message is blank', testID: '61798535,61798575' do
        text_field = get_field({ type: :custom_text, label: 'Text Field', name: "cf_text_#{@account.id}" })
        text_field[:field_options][:validation_constraint] = '{{cf_text}} != ""'
        text_field[:field_options][:validation_error_message] = ''
        text_field[:field_options][:validation_type] = 'custom'

        item_name = Faker::Lorem.characters(number: 30)

        post '/catalog/items', params: {
          catalog_item: {
            name: item_name,
            description: Faker::Lorem.paragraph(sentence_count: 3),
            short_description: Faker::Lorem.sentence(word_count: 3),
            category_id: category.id,
            visibility: visibility
          },
          jsonData: [text_field].to_json
        }, headers: headers

        expected_message = I18n.t('catalog.category.item.validation_error_message_required',
                                  field_label: 'Text Field')
        expect(flash['warning']).to eq(expected_message)
      end
    end

    context 'when validation_error_message contains special characters' do
      it 'should accept special characters in validation_error_message', testID: '61798536' do
        special_char_message = 'Invalid input! Please use a valid format: @#$%^&*()'

        text_field = get_field({ type: :custom_text, label: 'Text Field', name: "cf_text_#{@account.id}" })
        text_field[:field_options][:validation_constraint] = '{{cf_text}} != ""'
        text_field[:field_options][:validation_error_message] = special_char_message
        text_field[:field_options][:validation_type] = 'custom'

        item_name = Faker::Lorem.characters(number: 30)

        post '/catalog/items', params: {
          catalog_item: {
            name: item_name,
            description: Faker::Lorem.paragraph(sentence_count: 3),
            short_description: Faker::Lorem.sentence(word_count: 3),
            category_id: category.id,
            visibility: visibility
          },
          jsonData: [text_field].to_json
        }, headers: headers

        expect(response).to have_http_status(:redirect)
        expect(flash['warning']).to be_nil

        # Verify the special character message is persisted correctly
        created_item = Catalog::Item.find_by(name: item_name)
        expect(created_item).not_to be_nil

        text_field_created = created_item.fields.find { |f| f.name.start_with?('cf_text_field') }
        expect(text_field_created.field_options[:validation_error_message]).to eq(special_char_message)
      end
    end

    context 'when validation_error_message exceeds character limit' do
      it 'should return error when validation_error_message exceeds 255 characters', testID: '61798537' do
        # Create a message with 256 characters (exceeds the 255 limit)
        long_message = 'A' * 256

        text_field = get_field({ type: :custom_text, label: 'Text Field', name: "cf_text_#{@account.id}" })
        text_field[:field_options][:validation_constraint] = '{{cf_text}} != ""'
        text_field[:field_options][:validation_error_message] = long_message
        text_field[:field_options][:validation_type] = 'custom'

        item_name = Faker::Lorem.characters(number: 30)

        post '/catalog/items', params: {
          catalog_item: {
            name: item_name,
            description: Faker::Lorem.paragraph(sentence_count: 3),
            short_description: Faker::Lorem.sentence(word_count: 3),
            category_id: category.id,
            visibility: visibility
          },
          jsonData: [text_field].to_json
        }, headers: headers

        expected_message = I18n.t('catalog.category.item.validation_error_message_length_exceeded',
                                  field_label: 'Text Field')
        expect(flash['warning']).to eq(expected_message)
      end
    end
  end

  describe 'PUT /catalog/items/:id - Removing validation from a field' do
    context 'when admin removes regex validation from a field' do
      it 'should successfully remove regex validation by clearing validation keys', testID: '61798559' do
        # Create catalog item with a field that has regex validation
        item = create_service_item(category.id, visibility: visibility)
        text_field = get_field({ type: :custom_text, label: 'Text Field', name: "cf_text_#{@account.id}" })
        text_field[:field_options][:validation_constraint] = '^[A-Za-z]+$'
        text_field[:field_options][:validation_error_message] = 'Text must contain only letters'
        text_field[:field_options][:validation_type] = 'regex'
        item.fields = [text_field]
        item.save!
        item.reload

        # Verify validation is set initially
        saved_field = item.fields.find { |f| f.name.start_with?('cf_text_') }
        expect(saved_field.field_options[:validation_type]).to eq('regex')

        # Remove validation by clearing the three validation keys
        saved_field.field_options.delete(:validation_constraint)
        saved_field.field_options.delete(:validation_error_message)
        saved_field.field_options.delete(:validation_type)

        put "/catalog/items/#{item.display_id}", params: {
          catalog_item: {
            name: item.name,
            category_id: item.category_id,
            version: item.version
          },
          jsonData: [saved_field].to_json
        }, headers: headers

        expect(response).to have_http_status(:redirect)
        expect(flash['warning']).to be_nil

        # Verify validation is removed from the field
        item.reload
        updated_field = item.fields.find { |f| f.name.start_with?('cf_text_') }
        expect(updated_field.field_options[:validation_constraint]).to be_nil
        expect(updated_field.field_options[:validation_error_message]).to be_nil
        expect(updated_field.field_options[:validation_type]).to be_nil
      end
    end

    context 'when admin updates regex pattern for an existing validation' do
      it 'should successfully update regex pattern on existing field validation', testID: '61798560,61798561' do
        # Create catalog item with a field that has regex validation
        item = create_service_item(category.id, visibility: visibility)
        text_field = get_field({ type: :custom_text, label: 'Text Field', name: "cf_text_#{@account.id}" })
        text_field[:field_options][:validation_constraint] = '^[A-Za-z]+$'
        text_field[:field_options][:validation_error_message] = 'Text must contain only letters'
        text_field[:field_options][:validation_type] = 'regex'
        item.fields = [text_field]
        item.save!
        item.reload

        # Verify initial regex pattern
        saved_field = item.fields.find { |f| f.name.start_with?('cf_text_') }
        expect(saved_field.field_options[:validation_constraint]).to include('[A-Za-z]')

        # Update the regex pattern to a new pattern
        new_regex_pattern = '^[0-9]+$'
        saved_field.field_options[:validation_constraint] = new_regex_pattern
        saved_field.field_options[:validation_error_message] = 'Text must contain only numbers'

        put "/catalog/items/#{item.display_id}", params: {
          catalog_item: {
            name: item.name,
            category_id: item.category_id,
            version: item.version
          },
          jsonData: [saved_field].to_json
        }, headers: headers

        expect(response).to have_http_status(:redirect)
        expect(flash['warning']).to be_nil

        # Verify the regex pattern is updated
        item.reload
        updated_field = item.fields.find { |f| f.name.start_with?('cf_text_') }
        # The pattern should be transformed to regexMatch format
        expect(updated_field.field_options[:validation_constraint]).to include('[0-9]')
        expect(updated_field.field_options[:validation_error_message]).to eq('Text must contain only numbers')
        expect(updated_field.field_options[:validation_type]).to eq('regex')
      end
    end
  end

  describe 'PUT /catalog/items/:id - Shared field placeholder validation and invalid validation rules' do
    include SharedFieldsHelper

    before(:each) do
      @account = make_account_current
    end

    before do
      enable_feature(:rte_fields)
      enable_feature(:formula_attachment_fields)
      enable_flag(:itsm_sr_new_fields)
      enable_flag(:service_catalog_custom_validation)
      Account.current.enable_support_v2
      Account.current.workspaces.first.make_current
      if Workspace.current.service_catalog_reference_form.blank?
        Workspace.current.build_service_catalog_reference_form(name: 'Service Catalog Reference Form', active: true)
        Workspace.current.service_catalog_reference_form.save!
      end
    end

    after do
      make_account_current do |_account|
        ws = Account.current.workspaces.first.make_current
        form = ws.service_catalog_reference_form
        form&.fields&.dup&.each { |f| form.delete_field(f.id) } if form
      end
      make_account_current
      disable_feature(:rte_fields)
      disable_feature(:formula_attachment_fields)
      clear_flag(:itsm_sr_new_fields)
      clear_flag(:service_catalog_custom_validation)
      Account.current.disable_support_v2
    end

    def create_shared_field(ref_form, workspace_id: nil, field_options: {})
      workspace_id = workspace_id
      payload = {
        'field_type' => 'custom_text',
        'label' => Faker::Name.name,
        'field_options' => {
          'visible_in_portal' => true,
          'visible_in_agent_portal' => true,
          'displayed_to_requester' => true,
          'requester_can_edit' => true,
          'validation_constraint' => '^[A-Za-z0-9]+$',
          'validation_type' => 'regex',
          'validation_error_message' => 'Invalid format',
        },
        'position' => 1
      }
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields",
           params: { 'shared_field' => payload }.to_json,
           headers: headers.merge('Content-Type' => 'application/json', 'Accept' => 'application/json')
      expect(response).to have_http_status(:created)
      field_id = JSON.parse(response.body).dig('shared_field', 'id')
      ref_form.find_field_by(:id, field_id)
    end

    def link_shared_field_via_api(workspace_id, shared_field_id, service_item_id)
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{shared_field_id}/link",
           params: { shared_field: { form_ids: [service_item_id] } }.to_json,
           headers: headers.merge('Content-Type' => 'application/json', 'Accept' => 'application/json')
      expect(response).to have_http_status(:accepted)
    end

    def create_catalog_item_via_api(category_id:, visibility:, workspace_id: nil, multiple_validators: false)
      item_name = Faker::Lorem.characters(number: 30)
      fields = default_validator_fields(multiple_validators)
      catalog_item_params = {
        name: item_name,
        description: Faker::Lorem.paragraph(sentence_count: 3),
        short_description: Faker::Lorem.sentence(word_count: 3),
        category_id: category_id,
        visibility: visibility
      }
      catalog_item_params[:workspace_id] = workspace_id if workspace_id.present?
      post '/catalog/items', params: {
        catalog_item: catalog_item_params,
        jsonData: fields.to_json
      }, headers: headers
      expect(response).to have_http_status(:redirect)
      Catalog::Item.find_by(name: item_name).tap(&:reload)
    end

    # Create catalog item via API, then shared field via API and link via API.
    # rubocop:disable MCop/CopDisableFinder
    def setup_catalog_item_with_linked_shared_field(multiple_validators: false)
      ref_form = Workspace.current.service_catalog_reference_form
      workspace_id = Account.current.workspaces.first.display_id

      item = create_catalog_item_via_api(
        category_id: category.id,
        visibility: visibility,
        workspace_id: workspace_id,
        multiple_validators: multiple_validators
      )
      shared_field = create_shared_field(ref_form, workspace_id: workspace_id)
      Sidekiq::Testing.inline! { link_shared_field_via_api(workspace_id, shared_field.id, item.id) }
      item.reload
      shared_placeholder = shared_field.name.to_s.chomp("_#{@account.id}")
      result = { item: item, shared_field: shared_field, shared_placeholder: shared_placeholder }
      result[:fields_payload] = build_multiple_validators_payload(item, shared_placeholder) if multiple_validators
      result
    end
    # rubocop:enable MCop/CopDisableFinder

    def default_validator_fields(multiple_validators)
      if multiple_validators
        [
          get_field({ type: :custom_text, label: 'Field 1', name: "cf_f1_#{@account.id}" }),
          get_field({ type: :custom_text, label: 'Field 2', name: "cf_f2_#{@account.id}" })
        ]
      else
        [get_field({ type: :custom_text, label: 'Validator Field', name: "cf_validator_#{@account.id}" })]
      end
    end

    def build_multiple_validators_payload(item, shared_placeholder)
      fields = item.fields.to_a
      fields.take(2).each do |f|
        f.field_options = (f.field_options || {}).merge(
          'validation_constraint' => "{{#{shared_placeholder}}} != ''",
          'validation_error_message' => 'Required',
          'validation_type' => 'custom'
        )
      end
      fields.map { |f| f.as_json(root: false).stringify_keys }
    end

    def put_catalog_item_with_validation(item, fields_payload)
      put "/catalog/items/#{item.display_id}", params: {
        catalog_item: { name: item.name, category_id: item.category_id, version: item.version },
        jsonData: fields_payload.to_json
      }, headers: headers
    end

    def delete_shared_field(shared_field)
      workspace_id = Workspace.current.display_id
      headers_with_cookie = headers.merge('HTTP_COOKIE' => generate_cookie(admin_user))
      delete "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{shared_field.id}", headers: headers_with_cookie
    end

    def archive_shared_field(item, shared_field)
      make_account_current
      derived = item.fields.find { |f| f.derived && f.reference.present? && f.reference['field_id'].to_s == shared_field.id.to_s }
      return unless derived

      opts = (derived.field_options || {}).merge('archived' => 'true')
      item.update_field(derived.id, { field_options: opts })
    end

    def build_fields_payload_with_validation(item, shared_placeholder, constraint: nil)
      item.reload
      fields = item.fields.to_a
      validator = fields.first
      validator_placeholder = validator.name.to_s.chomp("_#{@account.id}")
      expr = constraint || "{{#{validator_placeholder}}} != '' && {{#{shared_placeholder}}} != ''"
      validator.field_options = (validator.field_options || {}).merge('validation_constraint' => expr, 'validation_error_message' => 'Required', 'validation_type' => 'custom')
      fields.map { |f| f.as_json(root: false).stringify_keys }
    end

    context 'Shared Field Deletion/Archival when validation constraint is present' do
      it 'when shared field is archived/unarchived it should show warning in the catalog item', testID: '61809681, 61809682' do
        data = setup_catalog_item_with_linked_shared_field
        item = data[:item]
        shared_placeholder = data[:shared_placeholder]
        shared_field = data[:shared_field]

        fields_payload = build_fields_payload_with_validation(item, shared_placeholder)
        put_catalog_item_with_validation(item, fields_payload)
        expect(response).to have_http_status(:redirect)
        item.reload # version was incremented by the save; reload so next PUT sends current version

        archive_shared_field(item, shared_field)

        put_catalog_item_with_validation(item, fields_payload)
        expect(response).to have_http_status(:ok)
        expect(flash['warning']).to be_present
        expect(flash['warning']).to match(/invalid placeholders|Fix the rule/i)

        make_account_current
        derived = item.fields.find { |f| f.derived && f.reference.present? && f.reference['field_id'].to_s == shared_field.id.to_s }
        if derived
          opts = (derived.field_options || {}).merge('archived' => 'false')
          item.update_field(derived.id, { field_options: opts })
        end

        put_catalog_item_with_validation(item, fields_payload)
        expect(response).to have_http_status(:redirect)
        expect(flash['warning']).to be_nil
      end

      it 'allows deletion of the catalog item field that uses the deleted shared field as placeholder', testID: '61808824' do
        data = setup_catalog_item_with_linked_shared_field
        item = data[:item]
        shared_placeholder = data[:shared_placeholder]
        shared_field = data[:shared_field]

        # Save validation constraint that references the shared field placeholder on the validator field
        fields_payload = build_fields_payload_with_validation(item, shared_placeholder)
        put_catalog_item_with_validation(item, fields_payload)
        expect(response).to have_http_status(:redirect)
        item.reload

        delete_shared_field(shared_field)
        # Delete the field that uses the shared field as placeholder (first field = validator with the constraint)
        fields_payload.first['deleted'] = true
        put_catalog_item_with_validation(item, fields_payload)
        expect(response).to have_http_status(:redirect)
        expect(flash['warning']).to be_nil
      end

      it 'allows deletion of the catalog item field that uses the archived shared field as placeholder', testID: '61808825' do
        data = setup_catalog_item_with_linked_shared_field
        item = data[:item]
        shared_placeholder = data[:shared_placeholder]
        shared_field = data[:shared_field]

        # Save validation constraint that references the shared field placeholder on the validator field
        fields_payload = build_fields_payload_with_validation(item, shared_placeholder)
        put_catalog_item_with_validation(item, fields_payload)
        expect(response).to have_http_status(:redirect)
        item.reload

        archive_shared_field(item, shared_field)
        # Delete the field that uses the shared field as placeholder (first field = validator with the constraint)
        fields_payload.first['deleted'] = true
        put_catalog_item_with_validation(item, fields_payload)
        expect(response).to have_http_status(:redirect)
        expect(flash['warning']).to be_nil
      end
    end

    context 'when saving form with invalid validation rule (invalid or missing placeholder)' do
      let(:service_item) do
        item = create_service_item(category.id, visibility: visibility)
        item.fields = [
          get_field({ type: :custom_text, label: 'Field A', name: 'cf_text_a_1' }),
          get_field({ type: :custom_text, label: 'Field B', name: 'cf_text_b_1' })
        ]
        item.save!
        item.reload
      end

      it 'verify error message when trying to save a form with an invalid validation rule (deleted shared field as placeholder)', testID: 'TC-61798751' do
        data = setup_catalog_item_with_linked_shared_field
        item = data[:item]
        shared_placeholder = data[:shared_placeholder]
        shared_field = data[:shared_field]

        delete_shared_field(shared_field)
        invalid_placeholder = 'cf_deleted_shared_placeholder'
        fields_payload = build_fields_payload_with_validation(item, shared_placeholder, constraint: "{{#{invalid_placeholder}}} != ''")
        put_catalog_item_with_validation(item, fields_payload)
        expect(response).to have_http_status(:ok)
        expect(flash['warning']).to be_present
        expect(flash['warning']).to match(/invalid placeholders|Fix the rule/i)
      end

      it 'verify error toast when admin tries to save form without fixing the issue caused by archived shared field', testID: 'TC-61798741' do
        data = setup_catalog_item_with_linked_shared_field
        item = data[:item]
        shared_placeholder = data[:shared_placeholder]
        shared_field = data[:shared_field]
        archive_shared_field(item, shared_field)

        item.reload
        fields_payload_with_invalid = build_fields_payload_with_validation(item, shared_placeholder)
        put_catalog_item_with_validation(item, fields_payload_with_invalid)
        expect(response).to have_http_status(:ok)
        expect(flash['warning']).to be_present
        expect(flash['warning']).to match(/invalid placeholders|Fix the rule/i)
      end
    end

    context 'when admin fixes validation rule after shared field deletion or archival' do
      it 'verify admin can fix the issue by updating the validation rule after shared field deletion', testID: 'TC-61798749' do
        data = setup_catalog_item_with_linked_shared_field
        item = data[:item]
        shared_placeholder = data[:shared_placeholder]
        shared_field = data[:shared_field]

        fields_payload = build_fields_payload_with_validation(item, shared_placeholder)
        put_catalog_item_with_validation(item, fields_payload)
        expect(response).to have_http_status(:redirect)
        expect(flash['warning']).to be_nil

        delete_shared_field(shared_field)

        # Use a constraint with a placeholder that is not on the item so ExpressionPlaceholderValidationService returns errors
        invalid_placeholder = 'cf_deleted_shared_placeholder'
        fields_payload_with_invalid = build_fields_payload_with_validation(item, shared_placeholder, constraint: "{{#{invalid_placeholder}}} != ''")
        put_catalog_item_with_validation(item, fields_payload_with_invalid)
        expect(response).to have_http_status(:ok)
        expect(flash['warning']).to be_present
        expect(flash['warning']).to match(/invalid placeholders|Fix the rule/i)

        item.reload
        fields = item.fields.to_a
        validator = fields.first
        validator_name = validator.name.to_s.chomp("_#{@account.id}")
        validator.field_options = (validator.field_options || {}).merge(
          'validation_constraint' => "{{#{validator_name}}} != ''",
          'validation_error_message' => 'Required',
          'validation_type' => 'custom'
        )
        fixed_payload = fields.map { |f| f.as_json(root: false).stringify_keys }
        put_catalog_item_with_validation(item, fixed_payload)
        expect(response).to have_http_status(:redirect)
        expect(flash['warning']).to be_nil
      end
    end

    context 'placeholder field validation when shared field is deleted or archived' do
      it 'verify placeholder field validation when shared field is deleted', testID: 'TC-61798747' do
        data = setup_catalog_item_with_linked_shared_field
        item = data[:item]
        shared_placeholder = data[:shared_placeholder]
        shared_field = data[:shared_field]

        delete_shared_field(shared_field)

        # Use a constraint with a placeholder that is not on the item so ExpressionPlaceholderValidationService returns errors
        invalid_placeholder = 'cf_deleted_shared_placeholder'
        fields_payload = build_fields_payload_with_validation(item, shared_placeholder, constraint: "{{#{invalid_placeholder}}} != ''")
        put_catalog_item_with_validation(item, fields_payload)
        expect(response).to have_http_status(:ok)
        expect(flash['warning']).to be_present
        expect(flash['warning']).to match(/invalid placeholders|Fix the rule/i)
      end

      it 'verify placeholder field validation when shared field is archived', testID: 'TC-61798748' do
        data = setup_catalog_item_with_linked_shared_field
        item = data[:item]
        shared_placeholder = data[:shared_placeholder]
        shared_field = data[:shared_field]

        archive_shared_field(item, shared_field)
        # Use a constraint with a placeholder that is not on the item so ExpressionPlaceholderValidationService returns errors
        invalid_placeholder = 'cf_deleted_shared_placeholder'
        fields_payload = build_fields_payload_with_validation(item, shared_placeholder, constraint: "{{#{invalid_placeholder}}} != ''")
        put_catalog_item_with_validation(item, fields_payload)
        expect(response).to have_http_status(:ok)
        expect(flash['warning']).to be_present
        expect(flash['warning']).to match(/invalid placeholders|Fix the rule/i)
      end
    end

    context 'when shared field is used in multiple validation rules' do
      it 'verify admin can delete a shared field used in multiple validation rules', testID: 'TC-61798772' do
        data = setup_catalog_item_with_linked_shared_field(multiple_validators: true)
        item = data[:item]
        shared_field = data[:shared_field]
        fields_payload = data[:fields_payload]

        put_catalog_item_with_validation(item, fields_payload)
        expect(response).to have_http_status(:ok)

        delete_shared_field(shared_field)

        # Use a constraint with a placeholder that is not on the item so ExpressionPlaceholderValidationService returns errors
        invalid_placeholder = 'cf_deleted_shared_placeholder'
        fields_payload_with_invalid = build_fields_payload_with_validation(item, data[:shared_placeholder], constraint: "{{#{invalid_placeholder}}} != ''")
        put_catalog_item_with_validation(item, fields_payload_with_invalid)
        expect(response).to have_http_status(:ok)
        expect(flash['warning']).to be_present
        expect(flash['warning']).to match(/invalid placeholders|Fix the rule/i)
      end
    end

    context 'when service_catalog_custom_validation is disabled after shared field removal' do
      it 'allows catalog item update with flag off after shared field is deleted; errors return when flag is on again', testID: 'TC-61798780' do
        data = setup_catalog_item_with_linked_shared_field
        item = data[:item]
        shared_field = data[:shared_field]
        shared_placeholder = data[:shared_placeholder]

        put_catalog_item_with_validation(item, build_fields_payload_with_validation(item, shared_placeholder))
        expect(response).to have_http_status(:redirect)
        expect(flash['warning']).to be_nil

        delete_shared_field(shared_field)

        make_account_current
        clear_flag(:service_catalog_custom_validation)
        item.reload
        put_catalog_item_with_validation(item, build_fields_payload_with_validation(item, shared_placeholder))
        expect(response).to have_http_status(:redirect)
        expect(flash['warning']).to be_nil

        make_account_current
        enable_flag(:service_catalog_custom_validation)
        item.reload
        # Constraint references the shared field placeholder that no longer exists on the item after delete
        fields_payload_invalid = build_fields_payload_with_validation(
          item,
          shared_placeholder,
          constraint: "{{#{shared_placeholder}}} != ''"
        )
        put_catalog_item_with_validation(item, fields_payload_invalid)
        expect(response).to have_http_status(:ok)
        expect(flash['warning']).to be_present
        expect(flash['warning']).to match(/invalid placeholders|Fix the rule/i)
      end
    end
  end

  describe 'Create catalog with validation constraints and place-request via API' do

    before do
      make_account_current
      enable_flag(:service_catalog_custom_validation)
    end

    after do
      make_account_current
      clear_flag(:service_catalog_custom_validation)
    end

    context 'when catalog has text field and section (dropdown with Text 2) both with validation' do
      it 'creates item via create catalog API then GET api/_/catalog/service-items/:id succeeds' do
        # Text field with validation constraint
        text_field = get_field({ type: :custom_text, label: 'Text 1', generate_id: true })
        text_field[:field_options][:validation_constraint] = '{{cf_text_1}} != ""'
        text_field[:field_options][:validation_type] = 'custom'
        text_field[:field_options][:validation_error_message] = 'Text 1 is required'

        # Section dropdown with one choice and one section field "Text 2" with validation
        section_text = get_field({ type: :custom_text, label: 'Text 2', generate_id: true })
        section_text[:field_options][:validation_constraint] = '{{cf_text_2}} != ""'
        section_text[:field_options][:validation_type] = 'custom'
        section_text[:field_options][:validation_error_message] = 'Text 2 is required'

        section_choices = field_choices(1)
        section_choices.first[:id] = generate_form_id
        section_dropdown = get_field({ type: :custom_dropdown, generate_id: true, choices: section_choices })
        section_dropdown[:field_options][:isSection] = true
        section_dropdown[:fields] = [section_text]
        section_dropdown[:field_options][:section_info] = [{
          sectionFields: [section_text[:id]],
          sectionChoices: [section_choices.first[:value]]
        }].to_json
        section_dropdown[:choices].first[:dependent_ids] = { field: [section_text[:id]] }

        item_name = Faker::Lorem.characters(number: 30)
        post '/catalog/items', params: {
          catalog_item: {
            name: item_name,
            description: Faker::Lorem.paragraph(sentence_count: 3),
            short_description: Faker::Lorem.sentence(word_count: 3),
            category_id: category.id,
            visibility: visibility
          },
          jsonData: [text_field, section_dropdown].to_json
        }, headers: headers

        expect(response).to have_http_status(:redirect)
        expect(flash['warning']).to be_nil

        created_item = Catalog::Item.find_by(name: item_name)
        expect(created_item).to be_present

        make_account_current
        api_headers = {
          'CONTENT_TYPE' => 'application/json',
          'ACCEPT' => 'application/json',
          'Authorization' => generate_authorization_header(agent_user)
        }

        get "/api/_/catalog/service-items/#{created_item.display_id}",
            headers: api_headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json['service_item']).to be_present
        expect(json['service_item']['display_id']).to eq(created_item.display_id)

        # Section dropdown has nested fields; section field "Text 2" must have validation_expr from add_validation_details
        custom_fields = json.dig('service_item', 'custom_fields') || []
        section_field = custom_fields.find { |f| f['fields'].present? }
        section_text2 = section_field['fields'].find { |f| f['label'] == 'Text 2' }
        expect(section_text2.dig('field_options', 'validation_expr')).to be_present
        expect(section_text2.dig('field_options', 'validation_expr', 'placeholders')).to be_present
      end
    end
  end

  describe 'PUT /catalog/items/:id - Central publish on validation updates' do
    def field_put_payload(field, field_options_override = {}, modified: true)
      fo = field.field_options.stringify_keys.merge(field_options_override.stringify_keys)
      {
        'id' => field.id.to_s,
        'name' => field.name,
        'type' => field.type,
        'label' => field.label,
        'placeholder' => field.placeholder.to_s,
        'required' => field.required,
        'field_options' => fo,
        'modified' => modified
      }
    end

    # After-save Central callback calls collect_model_changes_v2; assert updated payload mentions this field's label.
    def expect_central_model_changes(field)
      expect_any_instance_of(Catalog::Item).to receive(:collect_model_changes_v2).at_least(:once).and_wrap_original do |m, *args, &blk|
        changes = m.call(*args, &blk)
        updated = changes.dig('custom_fields', 'updated')
        expect(Array(updated)).to include(a_hash_including(label: [field.label]))
        changes
      end
    end

    it 'enqueues central publish when only validation_constraint changes', testID: '61814392, 61814394' do
      item = create_service_item(category.id, visibility: visibility)
      tf = get_field({ type: :custom_text, label: 'Central constraint', name: "cf_central_c_#{@account.id}" })
      tf[:field_options][:validation_type] = 'custom'
      tf[:field_options][:validation_error_message] = 'First message'
      tf[:field_options][:validation_constraint] = '{{current_field}} != ""'
      item.fields = [tf]
      item.save!
      item.reload
      field = item.fields.find { |f| f.label == 'Central constraint' }
      expect_central_model_changes(field)

      field_name = field.name.delete_suffix("_#{Account.current.id}")
      put "/catalog/items/#{item.display_id}", params: {
        catalog_item: { name: item.name, category_id: item.category_id, version: item.version },
        jsonData: [field_put_payload(field, {
                                    'validation_type' => 'custom',
                                    'validation_error_message' => 'First message',
                                    'validation_constraint' => "{{#{field_name}}} < 100"})].to_json
      }, headers: headers

      expect(response).to have_http_status(:redirect)
    end

    it 'enqueues central publish when only validation_error_message changes', testID: '61814395' do
      item = create_service_item(category.id, visibility: visibility)
      tf = get_field({ type: :custom_text, label: 'Central message', name: "cf_central_m_#{@account.id}" })
      tf[:field_options][:validation_type] = 'custom'
      tf[:field_options][:validation_error_message] = 'First message'
      tf[:field_options][:validation_constraint] = '{{current_field}} != ""'
      item.fields = [tf]
      item.save!
      item.reload
      field = item.fields.find { |f| f.label == 'Central message' }
      vc = field.field_options[:validation_constraint].to_s
      expect_central_model_changes(field)

      put "/catalog/items/#{item.display_id}", params: {
        catalog_item: { name: item.name, category_id: item.category_id, version: item.version },
        jsonData: [field_put_payload(field, {
                                    'validation_constraint' => vc,
                                    'validation_error_message' => 'Second message'})].to_json
      }, headers: headers

      expect(response).to have_http_status(:redirect)
    end

    it 'enqueues central publish when validation_type changes custom → regex (with constraint and error message)', testID: '61814445, 61814399' do
      item = create_service_item(category.id, visibility: visibility)
      tf = get_field({ type: :custom_text, label: 'Central type', name: "cf_central_t_#{@account.id}" })
      tf[:field_options][:validation_type] = 'custom'
      tf[:field_options][:validation_constraint] = '{{current_field}} != ""'
      tf[:field_options][:validation_error_message] = 'Custom expression failed'
      item.fields = [tf]
      item.save!
      item.reload
      field = item.fields.find { |f| f.label == 'Central type' }
      expect_central_model_changes(field)

      put "/catalog/items/#{item.display_id}", params: {
        catalog_item: { name: item.name, category_id: item.category_id, version: item.version },
        jsonData: [field_put_payload(field, {
                                    'validation_type' => 'regex',
                                    'validation_constraint' => '^[0-9]+$',
                                    'validation_error_message' => 'Digits only'})].to_json
      }, headers: headers
      expect(response).to have_http_status(:redirect)
    end

    it 'accepts PUT with same validation when modified is false', testID: '61814444' do
      item = create_service_item(category.id, visibility: visibility)
      tf = get_field({ type: :custom_text, label: 'No audit on same validation', name: "cf_no_audit_same_#{@account.id}" })
      tf[:field_options][:validation_type] = 'custom'
      tf[:field_options][:validation_error_message] = 'Same message'
      tf[:field_options][:validation_constraint] = '{{current_field}} != ""'
      item.fields = [tf]
      item.save!
      item.reload
      field = item.fields.find { |f| f.label == 'No audit on same validation' }
      vc = field.field_options[:validation_constraint].to_s
      msg = field.field_options[:validation_error_message].to_s

      put "/catalog/items/#{item.display_id}", params: {
        catalog_item: { name: item.name, category_id: item.category_id, version: item.version },
        jsonData: [field_put_payload(
          field,
          {
            'validation_type' => 'custom',
            'validation_constraint' => vc,
            'validation_error_message' => msg
          },
          modified: false
        )].to_json
      }, headers: headers

      expect(response).to have_http_status(:redirect)
    end

    it 'enqueues central publish when validations is disabled', testID: '61814393' do
      item = create_service_item(category.id, visibility: visibility)
      tf = get_field({ type: :custom_text, label: 'Central type', name: "cf_central_disable_#{@account.id}" })
      tf[:field_options][:validation_type] = 'custom'
      tf[:field_options][:validation_constraint] = '{{current_field}} != ""'
      tf[:field_options][:validation_error_message] = 'Custom expression failed'
      item.fields = [tf]
      item.save!
      item.reload
      field = item.fields.find { |f| f.label == 'Central type' }
      expect_central_model_changes(field)

      put "/catalog/items/#{item.display_id}", params: {
        catalog_item: { name: item.name, category_id: item.category_id, version: item.version },
        jsonData: [field_put_payload(field, {
                                    'validation_type' => nil,
                                    'validation_constraint' => nil,
                                    'validation_error_message' => nil})].to_json
      }, headers: headers
      expect(response).to have_http_status(:redirect)
    end
  end
end
