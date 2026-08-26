# frozen_string_literal: true

require 'integration_spec_helper'

# Integration test for the Service Catalog Items API endpoint
# Tests the GET /ws/2/catalog/items endpoint with different user roles
# to verify proper access control and response handling
::RSpec.describe 'API Ticket Merge', type: :request do
  include ::Catalog::ItemHelper
  # Test data setup
  let(:agent_user) { create(:user_agent) } # Regular agent user with limited permissions
  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') } # Admin user with full access
  let(:headers) { {} } # HTTP headers for API requests

  let(:visibility) { ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published] }

  let(:category) { create_service_category(nil, account_id: ::Account.current.id) }

  # Setup method that runs before each test
  before do
    # Set the current account context for the test
    make_account_current
  end

  # Test suite for the catalog items endpoint
  describe 'GET /ws/2/catalog/items' do
    # Test case: Agent user should receive access denied response
    it 'Fetch service catalog items - Forbidden - Agent user', testID: 'FR-XXXX' do
      # Set up authentication cookie for agent user
      headers['HTTP_COOKIE'] = generate_cookie(agent_user)
      # Make the API request
      get '/ws/2/catalog/items', headers: headers

      # Parse the JSON response
      json = JSON.parse(response.body)

      # Verify the response status and content
      expect(response).to have_http_status(:forbidden) # API returns 403 Forbidden (updated after v1_api_error_code flag cleanup)
      expect(json).to have_key('access_denied') # Includes access_denied flag
    end

    # Test case: Admin user should receive catalog items successfully
    it 'Fetch service catalog items - Admin user', testID: 'FR-XXXX' do
      # Set up authentication cookie for admin user
      headers['HTTP_COOKIE'] = generate_cookie(admin_user)
      # Make the API request
      get '/ws/2/catalog/items', headers: headers

      # Parse the JSON response
      json = JSON.parse(response.body)

      # Verify the response status and content
      expect(response).to have_http_status(:ok) # API returns 200 OK
      expect(json.count).to be >= 1 # Response contains at least one catalog item
    end
  end

  describe 'POST /catalog/items' do
    context 'Rich text field validation' do
      before do
        make_account_current
      end

      it 'should fail to create Service Item with rich text field when rte_fields feature is disabled', testID: %w(61774299 61774274) do
        disable_feature(:rte_fields)
        headers['HTTP_COOKIE'] = generate_cookie(admin_user)
        headers['Content-Type'] = 'application/x-www-form-urlencoded'
        post '/catalog/items', params: {
          catalog_item: {
            name: ::Faker::Lorem.characters(number: 30),
            description: ::Faker::Lorem.paragraph(sentence_count: 3),
            short_description: ::Faker::Lorem.sentence(word_count: 3),
            category_id: category.id,
            visibility: visibility
          },
          jsonData: [get_field({type: :custom_rich_text})].to_json
        }, headers: headers
        expect(flash['warning']).to eq(::I18n.t('catalog.category.item.invalid_field_type'))
      end

      it 'should fail to create Service Item with rich text field when support v2 is disabled', testID: '61774285' do
        enable_feature(:rte_fields)
        enable_flag(:itsm_sr_new_fields)
        Account.current.disable_support_v2
        headers['HTTP_COOKIE'] = generate_cookie(admin_user)
        headers['Content-Type'] = 'application/x-www-form-urlencoded'
        post '/catalog/items', params: {
          catalog_item: {
            name: ::Faker::Lorem.characters(number: 30),
            description: ::Faker::Lorem.paragraph(sentence_count: 3),
            short_description: ::Faker::Lorem.sentence(word_count: 3),
            category_id: category.id,
            visibility: visibility
          },
          jsonData: [get_field({type: :custom_rich_text})].to_json
        }, headers: headers
        expect(flash['warning']).to eq(::I18n.t('catalog.category.item.invalid_field_type'))\
      ensure
        make_account_current
        clear_flag(:itsm_sr_new_fields)
        disable_feature(:rte_fields)
      end

      it 'should fail to create Service Item with rich text field when itsm_sr_new_fields is disabled' do
        enable_feature(:rte_fields)
        Account.current.enable_support_v2
        clear_flag(:itsm_sr_new_fields)
        headers['HTTP_COOKIE'] = generate_cookie(admin_user)
        headers['Content-Type'] = 'application/x-www-form-urlencoded'
        post '/catalog/items', params: {
          catalog_item: {
            name: ::Faker::Lorem.characters(number: 30),
            description: ::Faker::Lorem.paragraph(sentence_count: 3),
            short_description: ::Faker::Lorem.sentence(word_count: 3),
            category_id: category.id,
            visibility: visibility
          },
          jsonData: [get_field({type: :custom_rich_text})].to_json
        }, headers: headers
        expect(flash['warning']).to eq(::I18n.t('catalog.category.item.invalid_field_type'))
      ensure
        make_account_current
        Account.current.disable_support_v2
        disable_feature(:rte_fields)
      end

      context 'when rte_fields feature is enabled' do
        before do
          make_account_current
          enable_feature(:rte_fields)
          enable_flag(:itsm_sr_new_fields)
          Account.current.enable_support_v2
        end

        after do
          make_account_current
          disable_feature(:rte_fields)
          clear_flag(:itsm_sr_new_fields)
          Account.current.disable_support_v2
        end

        it 'should successfully create Service Item with rich text field when rte_fields feature is enabled', testID: %w(61774219 61774266 61774267 61774268 61774269 61774270) do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          rt_field = get_field({type: :custom_rich_text})
          post '/catalog/items', params: {
            catalog_item: {
              name: ::Faker::Lorem.characters(number: 30),
              description: ::Faker::Lorem.paragraph(sentence_count: 3),
              short_description: ::Faker::Lorem.sentence(word_count: 3),
              category_id: category.id,
              visibility: visibility
            },
            jsonData: [rt_field].to_json
          }, headers: headers
          expect(assigns[:item].new_record?).to be_falsey
          expect(flash[:warning]).to be_blank
          make_account_current
          rich_text_field = assigns[:item].flat_fields.find { |field| field.type_as_token == 'rich_text' }
          expect(rich_text_field.label).to eq(rt_field[:label])
          expect(rich_text_field.column_name).to eq("#{::Catalog::Item::CUSTOM_DB_COLUMNS[:mediumtext][:column_name]}01")
          expect(rich_text_field.required).to eq(rt_field[:required])
          expect(rich_text_field.field_options[:visible_in_portal]).to eq('true')
          expect(rich_text_field.field_options[:displayed_to_requester]).to eq(rt_field[:field_options][:displayed_to_requester])
          expect(rich_text_field.field_options[:requester_can_edit]).to eq(rt_field[:field_options][:requester_can_edit])
          expect(rich_text_field.field_options[:displayed_to_approver]).to eq(rt_field[:field_options][:displayed_to_approver])
        end

        it 'should successfully create Service Item with rich text field(5) when rte_fields feature is enabled', testID: %w(61774272 61774273 61774271 61774281 61774298 61774271) do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          post '/catalog/items', params: {
            catalog_item: {
              name: ::Faker::Lorem.characters(number: 30),
              description: ::Faker::Lorem.paragraph(sentence_count: 3),
              short_description: ::Faker::Lorem.sentence(word_count: 3),
              category_id: category.id,
              visibility: visibility
            },
            jsonData: [
              get_field({type: :custom_rich_text, prepopulation_value: '{{requester.first_name}}'}),
              get_field({type: :custom_rich_text}),
              get_field({type: :custom_rich_text}),
              get_field({type: :custom_rich_text}),
              get_field({type: :custom_rich_text})
            ].to_json
          }, headers: headers
          make_account_current
          expect(assigns[:item].new_record?).to be_falsey
          expect(flash[:warning]).to be_blank
          rich_text_fields = assigns[:item].flat_fields.select { |field| field.type_as_token == 'rich_text' }
          expect(rich_text_fields.first.placeholder).to be_present
          expect(rich_text_fields.first.field_options['prepopulation_value']).to eq('{{requester.first_name}}')
          expect(rich_text_fields.count).to eq(::Catalog::Item::CUSTOM_DB_COLUMNS[:mediumtext][:column_limits])
          expect(assigns(:field_types_count)['custom_rich_text']).to eq(::Catalog::Item::CUSTOM_DB_COLUMNS[:mediumtext][:column_limits])
        end

        it 'should not create Service Item with rich text field(10) when rte_fields feature is enabled', testID: %w(61774245 61774283 61774286) do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          post '/catalog/items', params: {
            catalog_item: {
              name: ::Faker::Lorem.characters(number: 30),
              description: ::Faker::Lorem.paragraph(sentence_count: 3),
              short_description: ::Faker::Lorem.sentence(word_count: 3),
              category_id: category.id,
              visibility: visibility
            },
            jsonData: [
              get_field({type: :custom_rich_text}),
              get_field({type: :custom_rich_text}),
              get_field({type: :custom_rich_text}),
              get_field({type: :custom_rich_text}),
              get_field({type: :custom_rich_text}),
              get_field({type: :custom_rich_text}),
              get_field({type: :custom_rich_text}),
              get_field({type: :custom_rich_text}),
              get_field({type: :custom_rich_text}),
              get_field({type: :custom_rich_text})
            ].to_json
          }, headers: headers
          expect(assigns[:item].new_record?).to be_truthy
          expect(flash[:warning]).to include('Fields limit reached')
        end

        it 'should verify RTE field creation with empty label', testID: '61774246' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          post '/catalog/items', params: {
            catalog_item: {
              name: ::Faker::Lorem.characters(number: 30),
              description: ::Faker::Lorem.paragraph(sentence_count: 3),
              short_description: ::Faker::Lorem.sentence(word_count: 3),
              category_id: category.id,
              visibility: visibility
            },
            jsonData: [
              get_field({type: :custom_rich_text, label: ''})
            ].to_json
          }, headers: headers
          expect(response).to have_http_status(406)
        end

        it 'should verify RTE field creation with special character in label', testID: '61774248' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          custom_rich_text_field = get_field({type: :custom_rich_text, label: "#{::Faker::Lorem.characters(number: 10)}" + 'Field!@#$%^&*()_+-=[]{}|;:",./<>?`~"{}}'})
          post '/catalog/items', params: {
            catalog_item: {
              name: ::Faker::Lorem.characters(number: 30),
              description: ::Faker::Lorem.paragraph(sentence_count: 3),
              short_description: ::Faker::Lorem.sentence(word_count: 3),
              category_id: category.id,
              visibility: visibility
            },
            jsonData: [ custom_rich_text_field ].to_json
          }, headers: headers
          expect(assigns[:item].new_record?).to be_falsey
          rich_text_fields = assigns[:item].flat_fields.select { |field| field.type_as_token == 'rich_text' }
          expect(rich_text_fields.count).to eq(1)
          expect(CGI.unescapeHTML(rich_text_fields.first.label)).to eq(custom_rich_text_field[:label])
        end

        it 'should verify RTE field creation with non english character in label', testID: '61784402' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          post '/catalog/items', params: {
            catalog_item: {
              name: ::Faker::Lorem.characters(number: 30),
              description: ::Faker::Lorem.paragraph(sentence_count: 3),
              short_description: ::Faker::Lorem.sentence(word_count: 3),
              category_id: category.id,
              visibility: visibility
            },
            jsonData: [
              get_field({type: :custom_rich_text, label: 'लेबल हिंदी'}),
              get_field({type: :custom_rich_text, label: '标签中文'}),
              get_field({type: :custom_rich_text, label: 'العربية تسمية'}),
              get_field({type: :custom_rich_text, label: 'ラベル日本語'}),
              get_field({type: :custom_rich_text, label: '한국어 라벨'})
            ].to_json
          }, headers: headers
          expect(assigns[:item].new_record?).to be_falsey
          rich_text_fields = assigns[:item].flat_fields.select { |field| field.type_as_token == 'rich_text' }
          expect(rich_text_fields.count).to eq(5)
          expect(rich_text_fields.first.label).to eq('लेबल हिंदी')
          expect(rich_text_fields.second.label).to eq('标签中文')
          expect(rich_text_fields.third.label).to eq('العربية تسمية')
          expect(rich_text_fields.fourth.label).to eq('ラベル日本語')
          expect(rich_text_fields.fifth.label).to eq('한국어 라벨')
        end
      end
    end

    context 'Attachment field validation' do
      before do
        make_account_current
      end

      it 'should fail to create Service Item with attachment field when formula_attachment_fields feature is disabled', testID: '61783046' do
        disable_feature(:formula_attachment_fields)
        headers['HTTP_COOKIE'] = generate_cookie(admin_user)
        headers['Content-Type'] = 'application/x-www-form-urlencoded'
        post '/catalog/items', params: {
          catalog_item: {
            name: ::Faker::Lorem.characters(number: 30),
            description: ::Faker::Lorem.paragraph(sentence_count: 3),
            short_description: ::Faker::Lorem.sentence(word_count: 3),
            category_id: category.id,
            visibility: visibility
          },
          jsonData: [get_field({type: :custom_attachment})].to_json
        }, headers: headers
        expect(flash['warning']).to eq(::I18n.t('catalog.category.item.invalid_field_type'))
      end

      it 'should fail to create Service Item with attachment field when support v2 is disabled', testID: '61783047' do
        enable_feature(:formula_attachment_fields)
        enable_flag(:itsm_sr_new_fields)
        Account.current.disable_support_v2
        headers['HTTP_COOKIE'] = generate_cookie(admin_user)
        headers['Content-Type'] = 'application/x-www-form-urlencoded'
        post '/catalog/items', params: {
          catalog_item: {
            name: ::Faker::Lorem.characters(number: 30),
            description: ::Faker::Lorem.paragraph(sentence_count: 3),
            short_description: ::Faker::Lorem.sentence(word_count: 3),
            category_id: category.id,
            visibility: visibility
          },
          jsonData: [get_field({type: :custom_attachment})].to_json
        }, headers: headers
        expect(flash['warning']).to eq(::I18n.t('catalog.category.item.invalid_field_type'))\
      ensure
        make_account_current
        clear_flag(:itsm_sr_new_fields)
        disable_feature(:formula_attachment_fields)
      end

      it 'should fail to create Service Item with attachment field when itsm_sr_new_fields is disabled', testID: '61783048' do
        enable_feature(:formula_attachment_fields)
        Account.current.enable_support_v2
        clear_flag(:itsm_sr_new_fields)
        headers['HTTP_COOKIE'] = generate_cookie(admin_user)
        headers['Content-Type'] = 'application/x-www-form-urlencoded'
        post '/catalog/items', params: {
          catalog_item: {
            name: ::Faker::Lorem.characters(number: 30),
            description: ::Faker::Lorem.paragraph(sentence_count: 3),
            short_description: ::Faker::Lorem.sentence(word_count: 3),
            category_id: category.id,
            visibility: visibility
          },
          jsonData: [get_field({type: :custom_attachment, max_attachment_limit: 3})].to_json
        }, headers: headers
        expect(flash['warning']).to eq(::I18n.t('catalog.category.item.invalid_field_type'))
      ensure
        make_account_current
        Account.current.disable_support_v2
        disable_feature(:formula_attachment_fields)
      end

      context 'when formula_attachment_fields feature is enabled' do
        before do
          make_account_current
          enable_feature(:formula_attachment_fields)
          enable_flag(:itsm_sr_new_fields)
          Account.current.enable_support_v2
        end

        after do
          make_account_current
          disable_feature(:formula_attachment_fields)
          clear_flag(:itsm_sr_new_fields)
          Account.current.disable_support_v2
        end

        it 'should successfully create Service Item with attachment field' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          at_field = get_field({type: :custom_attachment, max_attachment_limit: 3})
          post '/catalog/items', params: {
            catalog_item: {
              name: ::Faker::Lorem.characters(number: 30),
              description: ::Faker::Lorem.paragraph(sentence_count: 3),
              short_description: ::Faker::Lorem.sentence(word_count: 3),
              category_id: category.id,
              visibility: visibility
            },
            jsonData: [at_field].to_json
          }, headers: headers
          expect(assigns[:item].new_record?).to be_falsey
          expect(flash[:warning]).to be_blank
          make_account_current
          attachment_field = assigns[:item].flat_fields.find { |field| field.type_as_token == 'attachment' }
          expect(attachment_field).to be_present
          expect(attachment_field.label).to eq(at_field[:label])
        end

        it 'should successfully create Service Item with attachment field with field settings', testID: %w(61783012 61783013 61783014 61783015) do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          at_field = get_field({type: :custom_attachment, max_attachment_limit: 3, required: true, visible_in_portal: true, displayed_to_approver: true})
          post '/catalog/items', params: {
            catalog_item: {
              name: ::Faker::Lorem.characters(number: 30),
              description: ::Faker::Lorem.paragraph(sentence_count: 3),
              short_description: ::Faker::Lorem.sentence(word_count: 3),
              category_id: category.id,
              visibility: visibility
            },
            jsonData: [at_field].to_json
          }, headers: headers
          expect(assigns[:item].new_record?).to be_falsey
          expect(flash[:warning]).to be_blank
          make_account_current
          attachment_field = assigns[:item].flat_fields.find { |field| field.type_as_token == 'attachment' }
          expect(attachment_field).to be_present
          expect(attachment_field.label).to eq(at_field[:label])
          expect(attachment_field.required).to eq(at_field[:required])
          expect(attachment_field.field_options['displayed_to_requester']).to eq(at_field[:field_options][:displayed_to_requester])
          expect(attachment_field.field_options['requester_can_edit']).to eq(at_field[:field_options][:requester_can_edit])
          expect(attachment_field.field_options['displayed_to_approver']).to eq(at_field[:field_options][:displayed_to_approver])
        end

        it 'should successfully create Service Item with attachment field(5) when formula_attachment_fields feature is enabled', testID: '61783045' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          post '/catalog/items', params: {
            catalog_item: {
              name: ::Faker::Lorem.characters(number: 30),
              description: ::Faker::Lorem.paragraph(sentence_count: 3),
              short_description: ::Faker::Lorem.sentence(word_count: 3),
              category_id: category.id,
              visibility: visibility
            },
            jsonData: [
              get_field({type: :custom_attachment, max_attachment_limit: 3}),
              get_field({type: :custom_attachment, max_attachment_limit: 3}),
              get_field({type: :custom_attachment, max_attachment_limit: 3}),
              get_field({type: :custom_attachment, max_attachment_limit: 3}),
              get_field({type: :custom_attachment, max_attachment_limit: 3}),
              get_field({type: :custom_attachment, max_attachment_limit: 3}),
              get_field({type: :custom_attachment, max_attachment_limit: 3}),
              get_field({type: :custom_attachment, max_attachment_limit: 3}),
              get_field({type: :custom_attachment, max_attachment_limit: 3}),
              get_field({type: :custom_attachment, max_attachment_limit: 3})
            ].to_json
          }, headers: headers
          make_account_current
          expect(assigns[:item].new_record?).to be_falsey
          expect(flash[:warning]).to be_blank
          attachment_fields = assigns[:item].flat_fields.select { |field| field.type_as_token == 'attachment' }
          expect(attachment_fields.count).to eq(::Catalog::Item::CUSTOM_DB_COLUMNS[:attachment_ri][:column_limits])
          expect(assigns(:field_types_count)['custom_attachment']).to eq(::Catalog::Item::CUSTOM_DB_COLUMNS[:attachment_ri][:column_limits])
        end

        it 'should not create Service Item with 11 attachment fields (limit reached)' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          post '/catalog/items', params: {
            catalog_item: {
              name: ::Faker::Lorem.characters(number: 30),
              description: ::Faker::Lorem.paragraph(sentence_count: 3),
              short_description: ::Faker::Lorem.sentence(word_count: 3),
              category_id: category.id,
              visibility: visibility
            },
            jsonData: [
              get_field({type: :custom_attachment, max_attachment_limit: 3}),
              get_field({type: :custom_attachment, max_attachment_limit: 3}),
              get_field({type: :custom_attachment, max_attachment_limit: 3}),
              get_field({type: :custom_attachment, max_attachment_limit: 3}),
              get_field({type: :custom_attachment, max_attachment_limit: 3}),
              get_field({type: :custom_attachment, max_attachment_limit: 3}),
              get_field({type: :custom_attachment, max_attachment_limit: 3}),
              get_field({type: :custom_attachment, max_attachment_limit: 3}),
              get_field({type: :custom_attachment, max_attachment_limit: 3}),
              get_field({type: :custom_attachment, max_attachment_limit: 3}),
              get_field({type: :custom_attachment, max_attachment_limit: 3})
            ].to_json
          }, headers: headers
          expect(assigns[:item].new_record?).to be_truthy
          expect(flash[:warning]).to include('Fields limit reached')
        end

        it 'should not create Service Item when 11 attachment fields are split between section and top-level (limit reached)' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'

          # Build a section with 5 attachment fields inside
          section = get_field({ type: :custom_dropdown, generate_id: :true, required: false })
          section[:field_options][:isSection] = true
          section[:field_options][:section_info] = []
          section[:fields] = []

          section_children = Array.new(5) do
            get_field({ type: :custom_attachment, generate_id: :true, max_attachment_limit: 3 })
          end
          section_children.each { |f| section[:fields] << f }

          first_choice = section[:choices].first
          field_ids = section_children.map { |f| f[:id] }
          first_choice[:dependent_ids] = { field: field_ids }
          section[:field_options][:section_info] << { sectionFields: field_ids, sectionChoices: [first_choice[:value]] }
          section[:field_options][:section_info] = section[:field_options][:section_info].to_json

          # Add 6 more top-level attachment fields
          top_level_attachments = Array.new(6) do
            get_field({ type: :custom_attachment, max_attachment_limit: 3 })
          end

          payload_fields = [section] + top_level_attachments

          post '/catalog/items', params: {
            catalog_item: {
              name: ::Faker::Lorem.characters(number: 30),
              description: ::Faker::Lorem.paragraph(sentence_count: 3),
              short_description: ::Faker::Lorem.sentence(word_count: 3),
              category_id: category.id,
              visibility: visibility
            },
            jsonData: payload_fields.to_json
          }, headers: headers

          expect(assigns[:item].new_record?).to be_truthy
          expect(flash[:warning]).to include('Fields limit reached')
        end

        it 'should verify attachment field creation with empty label', testID: '61783016' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          post '/catalog/items', params: {
            catalog_item: {
              name: ::Faker::Lorem.characters(number: 30),
              description: ::Faker::Lorem.paragraph(sentence_count: 3),
              short_description: ::Faker::Lorem.sentence(word_count: 3),
              category_id: category.id,
              visibility: visibility
            },
            jsonData: [
              get_field({type: :custom_attachment, label: '', max_attachment_limit: 3})
            ].to_json
          }, headers: headers
          expect(response).to have_http_status(406)
        end

        it 'should verify attachment field creation with allow attachment default field enabled', testID: '61783053' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          post '/catalog/items', params: {
            catalog_item: {
              name: ::Faker::Lorem.characters(number: 30),
              description: ::Faker::Lorem.paragraph(sentence_count: 3),
              short_description: ::Faker::Lorem.sentence(word_count: 3),
              category_id: category.id,
              visibility: visibility,
              attachment_visibility: 1
            },
            jsonData: [
              get_field({type: :custom_attachment, label: 'Attach files', max_attachment_limit: 3})
            ].to_json
          }, headers: headers
          expect(assigns[:item].new_record?).to be_falsey
          expect(flash[:warning]).to be_blank
          make_account_current
          attachment_field = assigns[:item].flat_fields.find { |field| field.type_as_token == 'attachment' }
          expect(attachment_field).to be_present
          expect(attachment_field.label).to eq('Attach files')
        end

        it 'should verify attachment field creation with duplicate label', testID: '61783052' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          post '/catalog/items', params: {
            catalog_item: {
              name: ::Faker::Lorem.characters(number: 30),
              description: ::Faker::Lorem.paragraph(sentence_count: 3),
              short_description: ::Faker::Lorem.sentence(word_count: 3),
              category_id: category.id,
              visibility: visibility
            },
            jsonData: [
              get_field({type: :custom_attachment, label: 'test', max_attachment_limit: 3}),
              get_field({type: :custom_attachment, label: 'test', max_attachment_limit: 3})
            ].to_json
          }, headers: headers
          expect(response).to have_http_status(406)
        end

        it 'should verify attachment field creation with special character in label', testID: '61784403' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          attachment_field = get_field({type: :custom_attachment, label: "#{::Faker::Lorem.characters(number: 10)}" + 'Field!@#$%^&*()_+-=[]{}|;:",./<>?`~"{}}', max_attachment_limit: 3})
          post '/catalog/items', params: {
            catalog_item: {
              name: ::Faker::Lorem.characters(number: 30),
              description: ::Faker::Lorem.paragraph(sentence_count: 3),
              short_description: ::Faker::Lorem.sentence(word_count: 3),
              category_id: category.id,
              visibility: visibility
            },
            jsonData: [ attachment_field ].to_json
          }, headers: headers
          expect(assigns[:item].new_record?).to be_falsey
          attachment_fields = assigns[:item].flat_fields.select { |field| field.type_as_token == 'attachment' }
          expect(attachment_fields.count).to eq(1)
          expect(CGI.unescapeHTML(attachment_fields.first.label)).to eq(attachment_field[:label])
        end

        it 'should verify attachment field creation with non english character in label' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          post '/catalog/items', params: {
            catalog_item: {
              name: ::Faker::Lorem.characters(number: 30),
              description: ::Faker::Lorem.paragraph(sentence_count: 3),
              short_description: ::Faker::Lorem.sentence(word_count: 3),
              category_id: category.id,
              visibility: visibility
            },
            jsonData: [
              get_field({type: :custom_attachment, label: 'लेबल हिंदी', max_attachment_limit: 3}),
              get_field({type: :custom_attachment, label: '标签中文', max_attachment_limit: 3}),
              get_field({type: :custom_attachment, label: 'العربية تسمية', max_attachment_limit: 3}),
              get_field({type: :custom_attachment, label: 'ラベル日本語', max_attachment_limit: 3}),
              get_field({type: :custom_attachment, label: '한국어 라벨', max_attachment_limit: 3})
            ].to_json
          }, headers: headers
          expect(assigns[:item].new_record?).to be_falsey
          attachment_fields = assigns[:item].flat_fields.select { |field| field.type_as_token == 'attachment' }
          expect(attachment_fields.count).to eq(5)
          expect(attachment_fields.first.label).to eq('लेबल हिंदी')
          expect(attachment_fields.second.label).to eq('标签中文')
          expect(attachment_fields.third.label).to eq('العربية تسمية')
          expect(attachment_fields.fourth.label).to eq('ラベル日本語')
          expect(attachment_fields.fifth.label).to eq('한국어 라벨')
        end

        it 'sanitizes allowed file types for attachment field on create', testID: %w(61783017 61783031 61783057 61783058 61784407) do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          at_field = get_field({type: :custom_attachment, max_attachment_limit: 3})
          at_field[:field_options]['allowed_file_types'] = [' PDF ', 'doc', '.XLS ', 'JPG', 'jpg', nil, ' ', '.swatkats', '.pdf'].to_json
          post '/catalog/items', params: {
            catalog_item: {
              name: ::Faker::Lorem.characters(number: 30),
              description: ::Faker::Lorem.paragraph(sentence_count: 3),
              short_description: ::Faker::Lorem.sentence(word_count: 3),
              category_id: category.id,
              visibility: visibility
            },
            jsonData: [at_field].to_json
          }, headers: headers
          expect(assigns[:item].new_record?).to be_falsey
          make_account_current
          saved_field = assigns[:item].flat_fields.find { |f| f.type_as_token == 'attachment' }
          sanitized = JSON.parse(saved_field.field_options['allowed_file_types'])
          expect(sanitized).to match_array(%w[.pdf .doc .xls .jpg .swatkats])
        end

        it 'allows empty allowed file types for attachment field on create', testID: '61785689' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          at_field = get_field({type: :custom_attachment, max_attachment_limit: 3})
          at_field[:field_options]['allowed_file_types'] = [].to_json
          post '/catalog/items', params: {
            catalog_item: {
              name: ::Faker::Lorem.characters(number: 30),
              description: ::Faker::Lorem.paragraph(sentence_count: 3),
              short_description: ::Faker::Lorem.sentence(word_count: 3),
              category_id: category.id,
              visibility: visibility
            },
            jsonData: [at_field].to_json
          }, headers: headers
          expect(assigns[:item].new_record?).to be_falsey
          make_account_current
          saved_field = assigns[:item].flat_fields.find { |f| f.type_as_token == 'attachment' }
          sanitized = JSON.parse(saved_field.field_options['allowed_file_types'])
          expect(sanitized).to match_array([])
        end

        it 'sanitizes allowed file types when malformed JSON on create', testID: %w(61784404 61784405 61784406) do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          at_field = get_field({type: :custom_attachment, max_attachment_limit: 3})
          at_field[:field_options]['allowed_file_types'] = '[.pdf,.doc'
          post '/catalog/items', params: {
            catalog_item: {
              name: ::Faker::Lorem.characters(number: 30),
              description: ::Faker::Lorem.paragraph(sentence_count: 3),
              short_description: ::Faker::Lorem.sentence(word_count: 3),
              category_id: category.id,
              visibility: visibility
            },
            jsonData: [at_field].to_json
          }, headers: headers
          expect(assigns[:item].new_record?).to be_falsey
          make_account_current
          saved_field = assigns[:item].flat_fields.find { |f| f.type_as_token == 'attachment' }
          sanitized = JSON.parse(saved_field.field_options['allowed_file_types'])
          expect(sanitized).to eq(['.[.pdf,.doc'])
        end

        it 'should create Service Item with attachment field inside a section', testID: '61783065' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'

          # Build a section dropdown with one attachment field inside
          section = get_field({ type: :custom_dropdown, generate_id: :true, required: false })
          section[:field_options][:isSection] = true
          section[:field_options][:section_info] = []
          section[:fields] = []

          at_field = get_field({ type: :custom_attachment, generate_id: :true, max_attachment_limit: '3' })
          section[:fields] << at_field

          first_choice = section[:choices].first
          field_ids = [at_field[:id]]
          first_choice[:dependent_ids] = { field: field_ids }
          section[:field_options][:section_info] << { sectionFields: field_ids, sectionChoices: [first_choice[:value]] }
          section[:field_options][:section_info] = section[:field_options][:section_info].to_json

          post '/catalog/items', params: {
            catalog_item: {
              name: ::Faker::Lorem.characters(number: 30),
              description: ::Faker::Lorem.paragraph(sentence_count: 3),
              short_description: ::Faker::Lorem.sentence(word_count: 3),
              category_id: category.id,
              visibility: visibility
            },
            jsonData: [section].to_json
          }, headers: headers

          expect(assigns[:item].new_record?).to be_falsey
          make_account_current
          att_fields = assigns[:item].flat_fields.select { |f| f.type_as_token == 'attachment' }
          expect(att_fields.count).to eq(1)
          expect(att_fields.first.required).to eq(at_field[:required])
        end

        it 'sanitizes allowed file types for attachment field inside a section on create' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'

          section = get_field({ type: :custom_dropdown, generate_id: :true, required: false })
          section[:field_options][:isSection] = true
          section[:field_options][:section_info] = []
          section[:fields] = []

          at_field = get_field({ type: :custom_attachment, generate_id: :true, max_attachment_limit: '3' })
          at_field[:field_options]['allowed_file_types'] = [' PDF ', 'doc', '.XLS ', 'JPG', 'jpg', nil, ' '].to_json
          section[:fields] << at_field

          first_choice = section[:choices].first
          field_ids = [at_field[:id]]
          first_choice[:dependent_ids] = { field: field_ids }
          section[:field_options][:section_info] << { sectionFields: field_ids, sectionChoices: [first_choice[:value]] }
          section[:field_options][:section_info] = section[:field_options][:section_info].to_json

          post '/catalog/items', params: {
            catalog_item: {
              name: ::Faker::Lorem.characters(number: 30),
              description: ::Faker::Lorem.paragraph(sentence_count: 3),
              short_description: ::Faker::Lorem.sentence(word_count: 3),
              category_id: category.id,
              visibility: visibility
            },
            jsonData: [section].to_json
          }, headers: headers

          expect(assigns[:item].new_record?).to be_falsey
          make_account_current
          saved_field = assigns[:item].flat_fields.find { |f| f.type_as_token == 'attachment' }
          sanitized = JSON.parse(saved_field.field_options['allowed_file_types'])
          expect(sanitized).to match_array(%w[.pdf .doc .xls .jpg])
        end

        it 'sanitizes allowed file types for attachment field inside a section when malformed JSON on create' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'

          section = get_field({ type: :custom_dropdown, generate_id: :true, required: false })
          section[:field_options][:isSection] = true
          section[:field_options][:section_info] = []
          section[:fields] = []

          at_field = get_field({ type: :custom_attachment, generate_id: :true, max_attachment_limit: '3' })
          at_field[:field_options]['allowed_file_types'] = '[.pdf,.doc'
          section[:fields] << at_field

          first_choice = section[:choices].first
          field_ids = [at_field[:id]]
          first_choice[:dependent_ids] = { field: field_ids }
          section[:field_options][:section_info] << { sectionFields: field_ids, sectionChoices: [first_choice[:value]] }
          section[:field_options][:section_info] = section[:field_options][:section_info].to_json

          post '/catalog/items', params: {
            catalog_item: {
              name: ::Faker::Lorem.characters(number: 30),
              description: ::Faker::Lorem.paragraph(sentence_count: 3),
              short_description: ::Faker::Lorem.sentence(word_count: 3),
              category_id: category.id,
              visibility: visibility
            },
            jsonData: [section].to_json
          }, headers: headers

          expect(assigns[:item].new_record?).to be_falsey
          make_account_current
          saved_field = assigns[:item].flat_fields.find { |f| f.type_as_token == 'attachment' }
          sanitized = JSON.parse(saved_field.field_options['allowed_file_types'])
          expect(sanitized).to eq(['.[.pdf,.doc'])
        end

        it 'accepts valid max_attachment_limit within bounds on create', testID: %w(61783032 61783033 61783034) do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          at_field = get_field({type: :custom_attachment, max_attachment_limit: '3'})
          post '/catalog/items', params: {
            catalog_item: {
              name: ::Faker::Lorem.characters(number: 30),
              description: ::Faker::Lorem.paragraph(sentence_count: 3),
              short_description: ::Faker::Lorem.sentence(word_count: 3),
              category_id: category.id,
              visibility: visibility
            },
            jsonData: [at_field].to_json
          }, headers: headers
          expect(assigns[:item].new_record?).to be_falsey
          make_account_current
          saved_field = assigns[:item].flat_fields.find { |f| f.type_as_token == 'attachment' }
          expect(saved_field.field_options['max_attachment_limit']).to eq('3')
        end

        it 'rejects max_attachment_limit above maximum on create', testID: '61784408' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          at_field = get_field({type: :custom_attachment, max_attachment_limit: (Catalog::ItemConstants::ATTACHMENT_LIMIT_MAX + 1).to_s})
          post '/catalog/items', params: {
            catalog_item: {
              name: ::Faker::Lorem.characters(number: 30),
              description: ::Faker::Lorem.paragraph(sentence_count: 3),
              short_description: ::Faker::Lorem.sentence(word_count: 3),
              category_id: category.id,
              visibility: visibility
            },
            jsonData: [at_field].to_json
          }, headers: headers
          expect(flash[:warning]).to eq(::I18n.t('catalog.category.item.invalid_max_attachment_limit'))
        end

        it 'rejects max_attachment_limit below minimum on create' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          at_field = get_field({type: :custom_attachment, max_attachment_limit: (Catalog::ItemConstants::ATTACHMENT_LIMIT_MIN - 1).to_s})
          post '/catalog/items', params: {
            catalog_item: {
              name: ::Faker::Lorem.characters(number: 30),
              description: ::Faker::Lorem.paragraph(sentence_count: 3),
              short_description: ::Faker::Lorem.sentence(word_count: 3),
              category_id: category.id,
              visibility: visibility
            },
            jsonData: [at_field].to_json
          }, headers: headers
          expect(flash[:warning]).to eq(::I18n.t('catalog.category.item.invalid_max_attachment_limit'))
        end

        it 'rejects attachment field creation when max_attachment_limit is missing', testID: '61783035' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          at_field = get_field({type: :custom_attachment})
          # intentionally do not set max_attachment_limit
          post '/catalog/items', params: {
            catalog_item: {
              name: ::Faker::Lorem.characters(number: 30),
              description: ::Faker::Lorem.paragraph(sentence_count: 3),
              short_description: ::Faker::Lorem.sentence(word_count: 3),
              category_id: category.id,
              visibility: visibility
            },
            jsonData: [at_field].to_json
          }, headers: headers
          expect(flash[:warning]).to eq(::I18n.t('catalog.category.item.invalid_max_attachment_limit'))
        end
      end
    end
  end

  describe 'PUT /catalog/items/:id' do
    context 'Rich text field validation on update' do
      let!(:existing_item) { create_service_item(category.id) }

      context 'when rte_fields feature is enabled' do
        before do
          make_account_current
          enable_feature(:rte_fields)
          enable_flag(:itsm_sr_new_fields)
          Account.current.enable_support_v2
        end

        after do
          make_account_current
          disable_feature(:rte_fields)
          clear_flag(:itsm_sr_new_fields)
          Account.current.disable_support_v2
        end

        it 'should successfully add rich text field to existing Service Item' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          rt_field = get_field({type: :custom_rich_text})
          put "/catalog/items/#{existing_item.display_id}", params: {
            catalog_item: {
              name: existing_item.name,
              description: existing_item.description,
              short_description: existing_item.short_description,
              category_id: existing_item.category_id,
              visibility: existing_item.visibility,
              version: existing_item.version
            },
            jsonData: [rt_field].to_json
          }, headers: headers
          expect(assigns[:item].errors).to be_empty
          expect(flash[:warning]).to be_blank
          updated_item = assigns[:item].reload
          rich_text_field = updated_item.flat_fields.find { |field| field.type_as_token == 'rich_text' }
          expect(rich_text_field.label).to eq(rt_field[:label])
        end

        it 'should successfully update existing Service Item by adding multiple rich text fields (up to 5)' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          rt_fields = [
            get_field({type: :custom_rich_text}),
            get_field({type: :custom_rich_text}),
            get_field({type: :custom_rich_text})
          ]
          put "/catalog/items/#{existing_item.display_id}", params: {
            catalog_item: {
              name: existing_item.name,
              category_id: existing_item.category_id,
              visibility: existing_item.visibility,
              version: existing_item.version
            },
            jsonData: rt_fields.to_json
          }, headers: headers
          updated_item = assigns[:item].reload
          rich_text_fields = updated_item.flat_fields.select { |field| field.type_as_token == 'rich_text' }
          expect(rich_text_fields.count).to eq(3)
          additional_fields = updated_item.fields + [
            get_field({type: :custom_rich_text}),
            get_field({type: :custom_rich_text})
          ]
          make_account_current
          put "/catalog/items/#{existing_item.display_id}", params: {
            catalog_item: {
              name: existing_item.name,
              category_id: existing_item.category_id,
              visibility: existing_item.visibility,
              version: updated_item.version
            },
            jsonData: additional_fields.to_json
          }, headers: headers
          final_item = assigns[:item].reload
          final_rich_text_fields = final_item.flat_fields.select { |field| field.type_as_token == 'rich_text' }
          expect(final_rich_text_fields.count).to eq(5)
          expect(flash[:warning]).to be_blank
        end

        it 'should reject update when trying to add 6th rich text field', testID: '61774282' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          existing_fields = [
            get_field({type: :custom_rich_text}),
            get_field({type: :custom_rich_text}),
            get_field({type: :custom_rich_text}),
            get_field({type: :custom_rich_text}),
            get_field({type: :custom_rich_text})
          ]
          put "/catalog/items/#{existing_item.display_id}", params: {
            catalog_item: {
              name: existing_item.name,
              category_id: existing_item.category_id,
              visibility: existing_item.visibility,
              version: existing_item.version
            },
            jsonData: existing_fields.to_json
          }, headers: headers
          all_fields = assigns[:item].fields + [get_field({type: :custom_rich_text})]
          make_account_current
          put "/catalog/items/#{existing_item.display_id}", params: {
            catalog_item: {
              name: existing_item.name,
              category_id: existing_item.category_id,
              visibility: existing_item.visibility,
              version: existing_item.reload.version
            },
            jsonData: all_fields.to_json
          }, headers: headers
          expect(flash[:warning]).to include('Fields limit reached')
        end

        it 'should successfully remove rich text fields during update', testID: '61774278' do
          rt_fields = [
            get_field({type: :custom_rich_text}),
            get_field({type: :custom_rich_text}),
            get_field({type: :custom_rich_text})
          ]
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          put "/catalog/items/#{existing_item.display_id}", params: {
            catalog_item: {
              name: existing_item.name,
              category_id: existing_item.category_id,
              visibility: existing_item.visibility,
              version: existing_item.version
            },
            jsonData: rt_fields.to_json
          }, headers: headers
          updated_fields = assigns[:item].fields.dup
          custom_label = updated_fields[0].label
          updated_fields[1].deleted = true
          updated_fields[2].deleted = true
          make_account_current
          put "/catalog/items/#{existing_item.display_id}.html", params: {
            catalog_item: {
              name: existing_item.name,
              category_id: existing_item.category_id,
              visibility: existing_item.visibility,
              version: existing_item.reload.version
            },
            jsonData: updated_fields.to_json
          }, headers: headers
          updated_item = assigns[:item].reload
          rich_text_fields = updated_item.flat_fields.select { |field| field.type_as_token == 'rich_text' && field.deleted == false }
          expect(rich_text_fields.count).to eq(1)
          expect(rich_text_fields.first.label).to eq(custom_label)
          deleted_fields = updated_item.flat_fields.select { |field| field.type_as_token == 'rich_text' && field.deleted == true }
          expect(deleted_fields.count).to eq(2)
        end

        it 'should archive/unarchive RTE field during update', testID: %w(61774277 61774275 61774276 61774220) do
          make_account_current
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          item = create_service_item_with_rte_field(existing_item.category_id)
          rte_field = item.flat_fields.find { |field| field.type_as_token == 'rich_text' }
          expect(rte_field).to be_present
          expect(rte_field.archived?).to be(false)
          # Archive the RTE field
          rte_field.field_options['archived'] = true
          item.save
          expect(item.reload.flat_fields.find { |f| f.type_as_token == 'rich_text' }.archived?).to be(true)
          update_payload = item.fields.as_json
          update_payload.first['label'] = update_payload.first['label'] + ' updated'
          update_payload.first['field_options']['archived'] = false
          put "/catalog/items/#{item.display_id}", params: {
            catalog_item: {
              version: item.version,
              category_id: item.category_id,
              outdate_translation: true
            },
            jsonData: update_payload.to_json
          }, headers: headers
          make_account_current
          item = assigns[:item]
          rt_field = item.flat_fields.find { |f| f.type_as_token == 'rich_text' }
          expect(rt_field.archived?).to be(false)
          expect(rt_field.label).to eq(update_payload.first['label'])
        end
      end

      context 'when rte_fields feature, itsm_sr_new_fields and support_v2 are disabled' do
        before do
          disable_feature(:rte_fields)
          clear_flag(:itsm_sr_new_fields)
          Account.current.disable_support_v2
        end

        it 'should reject update when trying to add rich text field to existing item' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'

          put "/catalog/items/#{existing_item.display_id}", params: {
            catalog_item: {
              name: existing_item.name,
              category_id: existing_item.category_id,
              visibility: existing_item.visibility,
              version: existing_item.version
            },
            jsonData: [get_field({type: :custom_rich_text})].to_json
          }, headers: headers
          expect(flash['warning']).to eq(::I18n.t('catalog.category.item.invalid_field_type'))
        end
      end
    end

    context 'Attachment field validation on update' do
      let!(:existing_item) { create_service_item(category.id) }

      context 'when formula_attachment_fields feature is enabled' do
        before do
          make_account_current
          enable_feature(:formula_attachment_fields)
          enable_flag(:itsm_sr_new_fields)
          Account.current.enable_support_v2
        end

        after do
          make_account_current
          disable_feature(:formula_attachment_fields)
          clear_flag(:itsm_sr_new_fields)
          Account.current.disable_support_v2
        end

        it 'should successfully add attachment field to existing Service Item' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          at_field = get_field({type: :custom_attachment, max_attachment_limit: 3})
          put "/catalog/items/#{existing_item.display_id}", params: {
            catalog_item: {
              name: existing_item.name,
              description: existing_item.description,
              short_description: existing_item.short_description,
              category_id: existing_item.category_id,
              visibility: existing_item.visibility,
              version: existing_item.version
            },
            jsonData: [at_field].to_json
          }, headers: headers
          expect(assigns[:item].errors).to be_empty
          expect(flash[:warning]).to be_blank
          updated_item = assigns[:item].reload
          attachment_field = updated_item.flat_fields.find { |field| field.type_as_token == 'attachment' }
          expect(attachment_field.label).to eq(at_field[:label])
        end

        it 'should successfully update an existing attachment field with modified properties', testID: '61783020' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          # First create an attachment field
          at_field = get_field({type: :custom_attachment, max_attachment_limit: 3})
          put "/catalog/items/#{existing_item.display_id}", params: {
            catalog_item: {
              name: existing_item.name,
              category_id: existing_item.category_id,
              visibility: existing_item.visibility,
              version: existing_item.version
            },
            jsonData: [at_field].to_json
          }, headers: headers
          # Get the created field and update it
          updated_item = assigns[:item].reload
          existing_field = updated_item.flat_fields.find { |field| field.type_as_token == 'attachment' }
          expect(existing_field).to be_present
          # Update the field properties (Account.current required for allowed_file_types_for_portal_api in as_json)
          make_account_current
          update_payload = existing_field.as_json
          update_payload['modified'] = true
          update_payload['label'] = 'Updated Attachment Field'
          update_payload['field_options']['max_attachment_limit'] = '5'
          update_payload['field_options']['allowed_file_types'] = %w(pdf doc jpg).to_json
          put "/catalog/items/#{existing_item.display_id}", params: {
            catalog_item: {
              name: existing_item.name,
              category_id: existing_item.category_id,
              visibility: existing_item.visibility,
              version: updated_item.version
            },
            jsonData: [update_payload].to_json
          }, headers: headers
          final_item = assigns[:item].reload
          updated_field = final_item.flat_fields.find { |field| field.type_as_token == 'attachment' }
          expect(updated_field.label).to eq('Updated Attachment Field')
          expect(updated_field.field_options['max_attachment_limit']).to eq('5')
          expect(JSON.parse(updated_field.field_options['allowed_file_types'])).to match_array(%w[.pdf .doc .jpg])
          expect(flash[:warning]).to be_blank
        end

        it 'should successfully update existing Service Item by adding multiple attachment fields (up to 10)', testID: '61783019' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          at_fields = [
            get_field({type: :custom_attachment, max_attachment_limit: 3}),
            get_field({type: :custom_attachment, max_attachment_limit: 3}),
            get_field({type: :custom_attachment, max_attachment_limit: 3})
          ]
          make_account_current
          put "/catalog/items/#{existing_item.display_id}", params: {
            catalog_item: {
              name: existing_item.name,
              category_id: existing_item.category_id,
              visibility: existing_item.visibility,
              version: existing_item.version
            },
            jsonData: at_fields.to_json
          }, headers: headers
          updated_item = Catalog::Item.find(existing_item.id)
          attachment_fields = updated_item.flat_fields.select { |field| field.type_as_token == 'attachment' }
          expect(attachment_fields.count).to eq(3)

          additional_fields = updated_item.fields + [
            get_field({type: :custom_attachment, max_attachment_limit: 3}),
            get_field({type: :custom_attachment, max_attachment_limit: 3}),
            get_field({type: :custom_attachment, max_attachment_limit: 3}),
            get_field({type: :custom_attachment, max_attachment_limit: 3}),
            get_field({type: :custom_attachment, max_attachment_limit: 3}),
            get_field({type: :custom_attachment, max_attachment_limit: 3}),
            get_field({type: :custom_attachment, max_attachment_limit: 3})
          ]
          make_account_current
          put "/catalog/items/#{existing_item.display_id}", params: {
            catalog_item: {
              name: existing_item.name,
              category_id: existing_item.category_id,
              visibility: existing_item.visibility,
              version: updated_item.version
            },
            jsonData: additional_fields.to_json
          }, headers: headers
          final_item = assigns[:item].reload
          final_attachment_fields = final_item.flat_fields.select { |field| field.type_as_token == 'attachment' }
          expect(final_attachment_fields.count).to eq(::Catalog::Item::CUSTOM_DB_COLUMNS[:attachment_ri][:column_limits])
          expect(flash[:warning]).to be_blank
        end

        it 'should reject update when trying to add 11th attachment field' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          existing_fields = [
            get_field({type: :custom_attachment, max_attachment_limit: 3}),
            get_field({type: :custom_attachment, max_attachment_limit: 3}),
            get_field({type: :custom_attachment, max_attachment_limit: 3}),
            get_field({type: :custom_attachment, max_attachment_limit: 3}),
            get_field({type: :custom_attachment, max_attachment_limit: 3}),
            get_field({type: :custom_attachment, max_attachment_limit: 3}),
            get_field({type: :custom_attachment, max_attachment_limit: 3}),
            get_field({type: :custom_attachment, max_attachment_limit: 3}),
            get_field({type: :custom_attachment, max_attachment_limit: 3}),
            get_field({type: :custom_attachment, max_attachment_limit: 3})
          ]
          put "/catalog/items/#{existing_item.display_id}", params: {
            catalog_item: {
              name: existing_item.name,
              category_id: existing_item.category_id,
              visibility: existing_item.visibility,
              version: existing_item.version
            },
            jsonData: existing_fields.to_json
          }, headers: headers
          all_fields = assigns[:item].fields + [get_field({type: :custom_attachment, max_attachment_limit: 3})]
          make_account_current
          put "/catalog/items/#{existing_item.display_id}", params: {
            catalog_item: {
              name: existing_item.name,
              category_id: existing_item.category_id,
              visibility: existing_item.visibility,
              version: assigns[:item].reload.version
            },
            jsonData: all_fields.to_json
          }, headers: headers
          expect(flash[:warning]).to include('Fields limit reached')
        end

        it 'should reject update when 11 attachment fields are split between section and top-level' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'

          # Seed the item with 9 top-level attachment fields
          existing_fields = Array.new(9) { get_field({ type: :custom_attachment, max_attachment_limit: 3 }) }
          put "/catalog/items/#{existing_item.display_id}", params: {
            catalog_item: {
              name: existing_item.name,
              category_id: existing_item.category_id,
              visibility: existing_item.visibility,
              version: existing_item.version
            },
            jsonData: existing_fields.to_json
          }, headers: headers

          # Build a section with 2 attachment fields inside
          section = get_field({ type: :custom_dropdown, generate_id: :true, required: false })
          section[:field_options][:isSection] = true
          section[:field_options][:section_info] = []
          section[:fields] = []
          section_children = Array.new(2) do
            get_field({ type: :custom_attachment, generate_id: :true, max_attachment_limit: 3 })
          end
          section_children.each { |f| section[:fields] << f }
          first_choice = section[:choices].first
          field_ids = section_children.map { |f| f[:id] }
          first_choice[:dependent_ids] = { field: field_ids }
          section[:field_options][:section_info] << { sectionFields: field_ids, sectionChoices: [first_choice[:value]] }
          section[:field_options][:section_info] = section[:field_options][:section_info].to_json

          # Add the section to existing fields (9 + 2 children = 11 attachment fields)
          all_fields = assigns[:item].fields + [section]
          make_account_current
          put "/catalog/items/#{existing_item.display_id}", params: {
            catalog_item: {
              name: existing_item.name,
              category_id: existing_item.category_id,
              visibility: existing_item.visibility,
              version: assigns[:item].reload.version
            },
            jsonData: all_fields.to_json
          }, headers: headers
          expect(flash[:warning]).to include('Fields limit reached')
        end

        it 'should successfully remove attachment fields during update', testID: '61783023' do
          at_fields = [
            get_field({type: :custom_attachment, max_attachment_limit: 3}),
            get_field({type: :custom_attachment, max_attachment_limit: 3}),
            get_field({type: :custom_attachment, max_attachment_limit: 3})
          ]
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          put "/catalog/items/#{existing_item.display_id}", params: {
            catalog_item: {
              name: existing_item.name,
              category_id: existing_item.category_id,
              visibility: existing_item.visibility,
              version: existing_item.version
            },
            jsonData: at_fields.to_json
          }, headers: headers
          updated_fields = assigns[:item].fields.dup
          custom_label = updated_fields[0].label
          updated_fields[1].deleted = true
          updated_fields[2].deleted = true
          make_account_current
          put "/catalog/items/#{existing_item.display_id}.html", params: {
            catalog_item: {
              name: existing_item.name,
              category_id: existing_item.category_id,
              visibility: existing_item.visibility,
              version: assigns[:item].reload.version
            },
            jsonData: updated_fields.to_json
          }, headers: headers
          updated_item = assigns[:item].reload
          attachment_fields = updated_item.flat_fields.select { |field| field.type_as_token == 'attachment' && field.deleted == false }
          expect(attachment_fields.count).to eq(1)
          expect(attachment_fields.first.label).to eq(custom_label)
          deleted_fields = updated_item.flat_fields.select { |field| field.type_as_token == 'attachment' && field.deleted == true }
          expect(deleted_fields.count).to eq(2)
        end

        it 'should archive/unarchive Attachment field during update', testID: %w(61783021 61783022) do
          make_account_current
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          item = create_service_item(category.id)
          put "/catalog/items/#{item.display_id}", params: {
            catalog_item: {
              name: item.name,
              category_id: item.category_id,
              visibility: item.visibility,
              version: item.version
            },
            jsonData: [get_field({type: :custom_attachment, max_attachment_limit: 3})].to_json
          }, headers: headers
          item = assigns[:item]
          at_field = item.flat_fields.find { |f| f.type_as_token == 'attachment' }
          expect(at_field).to be_present
          expect(at_field.archived?).to be(false)

          # Archive the attachment field
          at_field.field_options['archived'] = true
          item.save
          expect(item.reload.flat_fields.find { |f| f.type_as_token == 'attachment' }.archived?).to be(true)

          make_account_current
          update_payload = item.fields.as_json
          update_payload.first['label'] = update_payload.first['label'] + ' updated'
          update_payload.first['field_options']['archived'] = false
          put "/catalog/items/#{item.display_id}", params: {
            catalog_item: {
              version: item.version,
              category_id: item.category_id,
              outdate_translation: true
            },
            jsonData: update_payload.to_json
          }, headers: headers
          make_account_current
          item = assigns[:item]
          updated_at_field = item.flat_fields.find { |f| f.type_as_token == 'attachment' }
          expect(updated_at_field.archived?).to be(false)
          expect(updated_at_field.label).to eq(update_payload.first['label'])
        end

        it 'allows empty allowed file types for attachment field on update' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          at_field = get_field({type: :custom_attachment, max_attachment_limit: 3})
          at_field[:field_options]['allowed_file_types'] = [].to_json
          put "/catalog/items/#{existing_item.display_id}", params: {
            catalog_item: {
              name: existing_item.name,
              category_id: existing_item.category_id,
              visibility: existing_item.visibility,
              version: existing_item.version
            },
            jsonData: [at_field].to_json
          }, headers: headers
          updated_item = assigns[:item].reload
          saved_field = updated_item.flat_fields.find { |f| f.type_as_token == 'attachment' }
          sanitized = JSON.parse(saved_field.field_options['allowed_file_types'])
          expect(sanitized).to match_array([])
        end

        it 'sanitizes allowed file types for attachment field on update', testID: %w(61783059 61783061) do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          at_field = get_field({type: :custom_attachment, max_attachment_limit: 3})
          at_field[:field_options]['allowed_file_types'] = [' PDF ', 'doc', '.XLS ', '', nil].to_json
          put "/catalog/items/#{existing_item.display_id}", params: {
            catalog_item: {
              name: existing_item.name,
              category_id: existing_item.category_id,
              visibility: existing_item.visibility,
              version: existing_item.version
            },
            jsonData: [at_field].to_json
          }, headers: headers
          updated_item = assigns[:item].reload
          saved_field = updated_item.flat_fields.find { |f| f.type_as_token == 'attachment' }
          sanitized = JSON.parse(saved_field.field_options['allowed_file_types'])
          expect(sanitized).to match_array(%w[.pdf .doc .xls])
        end

        it 'accepts valid max_attachment_limit within bounds on update', testID: %w(61783062 61783063 61783064) do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          at_field = get_field({type: :custom_attachment, max_attachment_limit: '5'})
          put "/catalog/items/#{existing_item.display_id}", params: {
            catalog_item: {
              name: existing_item.name,
              category_id: existing_item.category_id,
              visibility: existing_item.visibility,
              version: existing_item.version
            },
            jsonData: [at_field].to_json
          }, headers: headers
          updated_item = assigns[:item].reload
          saved_field = updated_item.flat_fields.find { |f| f.type_as_token == 'attachment' }
          expect(saved_field.field_options['max_attachment_limit']).to eq('5')
        end

        it 'should add attachment field inside a section on update' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'

          section = get_field({ type: :custom_dropdown, generate_id: :true, required: false })
          section[:field_options][:isSection] = true
          section[:field_options][:section_info] = []
          section[:fields] = []

          at_field = get_field({ type: :custom_attachment, generate_id: :true, max_attachment_limit: '3' })
          section[:fields] << at_field

          first_choice = section[:choices].first
          field_ids = [at_field[:id]]
          first_choice[:dependent_ids] = { field: field_ids }
          section[:field_options][:section_info] << { sectionFields: field_ids, sectionChoices: [first_choice[:value]] }
          section[:field_options][:section_info] = section[:field_options][:section_info].to_json

          put "/catalog/items/#{existing_item.display_id}", params: {
            catalog_item: {
              name: existing_item.name,
              category_id: existing_item.category_id,
              visibility: existing_item.visibility,
              version: existing_item.version
            },
            jsonData: [section].to_json
          }, headers: headers

          updated_item = assigns[:item].reload
          att_fields = updated_item.flat_fields.select { |f| f.type_as_token == 'attachment' }
          expect(att_fields.count).to eq(1)
        end

        it 'sanitizes allowed file types for attachment field inside a section on update', testID: '61783060' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'

          section = get_field({ type: :custom_dropdown, generate_id: :true, required: false })
          section[:field_options][:isSection] = true
          section[:field_options][:section_info] = []
          section[:fields] = []

          at_field = get_field({ type: :custom_attachment, generate_id: :true, max_attachment_limit: '3' })
          at_field[:field_options]['allowed_file_types'] = [' PDF ', 'doc', '.XLS ', '', nil, '.swatkats', '.pdf'].to_json
          section[:fields] << at_field

          first_choice = section[:choices].first
          field_ids = [at_field[:id]]
          first_choice[:dependent_ids] = { field: field_ids }
          section[:field_options][:section_info] << { sectionFields: field_ids, sectionChoices: [first_choice[:value]] }
          section[:field_options][:section_info] = section[:field_options][:section_info].to_json

          put "/catalog/items/#{existing_item.display_id}", params: {
            catalog_item: {
              name: existing_item.name,
              category_id: existing_item.category_id,
              visibility: existing_item.visibility,
              version: existing_item.version
            },
            jsonData: [section].to_json
          }, headers: headers

          updated_item = assigns[:item].reload
          saved_field = updated_item.flat_fields.find { |f| f.type_as_token == 'attachment' }
          sanitized = JSON.parse(saved_field.field_options['allowed_file_types'])
          expect(sanitized).to match_array(%w[.pdf .doc .xls .swatkats])
        end

        it 'sanitizes allowed file types for attachment field inside a section when malformed JSON on update' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'

          section = get_field({ type: :custom_dropdown, generate_id: :true, required: false })
          section[:field_options][:isSection] = true
          section[:field_options][:section_info] = []
          section[:fields] = []

          at_field = get_field({ type: :custom_attachment, generate_id: :true, max_attachment_limit: '3' })
          at_field[:field_options]['allowed_file_types'] = '[.pdf,.doc'
          section[:fields] << at_field

          first_choice = section[:choices].first
          field_ids = [at_field[:id]]
          first_choice[:dependent_ids] = { field: field_ids }
          section[:field_options][:section_info] << { sectionFields: field_ids, sectionChoices: [first_choice[:value]] }
          section[:field_options][:section_info] = section[:field_options][:section_info].to_json

          put "/catalog/items/#{existing_item.display_id}", params: {
            catalog_item: {
              name: existing_item.name,
              category_id: existing_item.category_id,
              visibility: existing_item.visibility,
              version: existing_item.version
            },
            jsonData: [section].to_json
          }, headers: headers

          updated_item = assigns[:item].reload
          saved_field = updated_item.flat_fields.find { |f| f.type_as_token == 'attachment' }
          sanitized = JSON.parse(saved_field.field_options['allowed_file_types'])
          expect(sanitized).to eq(['.[.pdf,.doc'])
        end

        it 'rejects max_attachment_limit above maximum on update', testID: '61784408' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          at_field = get_field({type: :custom_attachment, max_attachment_limit: (Catalog::ItemConstants::ATTACHMENT_LIMIT_MAX + 1).to_s})
          put "/catalog/items/#{existing_item.display_id}", params: {
            catalog_item: {
              name: existing_item.name,
              category_id: existing_item.category_id,
              visibility: existing_item.visibility,
              version: existing_item.version
            },
            jsonData: [at_field].to_json
          }, headers: headers
          expect(flash[:warning]).to eq(::I18n.t('catalog.category.item.invalid_max_attachment_limit'))
        end

        it 'rejects max_attachment_limit below minimum on update' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          at_field = get_field({type: :custom_attachment, max_attachment_limit: (Catalog::ItemConstants::ATTACHMENT_LIMIT_MIN - 1).to_s})
          put "/catalog/items/#{existing_item.display_id}", params: {
            catalog_item: {
              name: existing_item.name,
              category_id: existing_item.category_id,
              visibility: existing_item.visibility,
              version: existing_item.version
            },
            jsonData: [at_field].to_json
          }, headers: headers
          expect(flash[:warning]).to eq(::I18n.t('catalog.category.item.invalid_max_attachment_limit'))
        end

        it 'rejects attachment field update when max_attachment_limit is missing' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          at_field = get_field({type: :custom_attachment})
          # intentionally do not set max_attachment_limit
          put "/catalog/items/#{existing_item.display_id}", params: {
            catalog_item: {
              name: existing_item.name,
              category_id: existing_item.category_id,
              visibility: existing_item.visibility,
              version: existing_item.version
            },
            jsonData: [at_field].to_json
          }, headers: headers
          expect(flash[:warning]).to eq(::I18n.t('catalog.category.item.invalid_max_attachment_limit'))
        end
      end

      context 'when formula_attachment_fields feature, itsm_sr_new_fields and support_v2 are disabled' do
        before do
          disable_feature(:formula_attachment_fields)
          clear_flag(:itsm_sr_new_fields)
          Account.current.disable_support_v2
        end

        it 'should reject update when trying to add attachment field to existing item' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'

          put "/catalog/items/#{existing_item.display_id}", params: {
            catalog_item: {
              name: existing_item.name,
              category_id: existing_item.category_id,
              visibility: existing_item.visibility,
              version: existing_item.version
            },
            jsonData: [get_field({type: :custom_attachment, max_attachment_limit: 3})].to_json
          }, headers: headers
          expect(flash['warning']).to eq(::I18n.t('catalog.category.item.invalid_field_type'))
        end
      end
    end
  end
end
