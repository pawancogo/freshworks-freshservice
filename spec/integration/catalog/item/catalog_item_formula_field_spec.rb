# frozen_string_literal: true

# Integration test for the Service Catalog Items API endpoint - Formula Fields
# This spec file contains all formula field related tests extracted from catalog_item_spec.rb
::RSpec.describe 'API Ticket Merge - Formula Fields', type: :request do
  include ::Catalog::ItemHelper

  # Test data setup
  let(:agent_user) { create(:user_agent) }
  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) { {} }
  let(:visibility) { ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published] }
  let(:category) { create_service_category(nil, account_id: ::Account.current.id) }

  before do
    make_account_current
  end

  # ============================================================================
  # POST /catalog/items - Formula Field Validation
  # ============================================================================
  describe 'POST /catalog/items' do
    context 'Formula field validation' do
      it 'should fail to create Service Item with formula field when formula_attachment_fields feature is disabled', testID: '61779782' do
        allow_any_instance_of(::Account).to receive(:features_included?).with(anything).and_call_original
        allow_any_instance_of(::Account).to receive(:features_included?).with(:formula_attachment_fields).and_return(false)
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
          jsonData: [get_field({ type: :custom_text, formula: true })].to_json
        }, headers: headers
        expect(flash[:warning]).to include('We are unable to save your change(s) as field type is invalid.')
      end

      it 'should fail to create Service Item with formula field when itsm_sr_new_fields flag is disabled', testID: '61779782-FLAG' do
        allow_any_instance_of(::Account).to receive(:features_included?).with(anything).and_call_original
        allow_any_instance_of(::Account).to receive(:features_included?).with(:formula_attachment_fields).and_return(true)
        allow_any_instance_of(::Account).to receive(:itsm_sr_new_fields?).and_return(false)
        allow_any_instance_of(::Account).to receive(:support_v2?).and_return(true)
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
          jsonData: [get_field({ type: :custom_text, formula: true })].to_json
        }, headers: headers
        expect(flash[:warning]).to include('We are unable to save your change(s) as field type is invalid.')
      end

      it 'should fail to create Service Item with formula field when support_v2 is disabled', testID: '61779782-V2' do
        allow_any_instance_of(::Account).to receive(:features_included?).with(anything).and_call_original
        allow_any_instance_of(::Account).to receive(:features_included?).with(:formula_attachment_fields).and_return(true)
        allow_any_instance_of(::Account).to receive(:itsm_sr_new_fields?).and_return(true)
        allow_any_instance_of(::Account).to receive(:support_v2?).and_return(false)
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
          jsonData: [get_field({ type: :custom_text, formula: true })].to_json
        }, headers: headers
        expect(flash[:warning]).to include('We are unable to save your change(s) as field type is invalid.')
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

        it 'should successfully create Service Item with formula field when feature is enabled', testID: '61779843, 61779844, 61779783, 61779810' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          formula_field = get_field({
                                      type: :custom_text,
                                      formula: true,
                                      expression: "concat('Hello ', '{{name}}')"
                                    })
          post '/catalog/items', params: {
            catalog_item: {
              name: ::Faker::Lorem.characters(number: 30),
              description: ::Faker::Lorem.paragraph(sentence_count: 3),
              short_description: ::Faker::Lorem.sentence(word_count: 3),
              category_id: category.id,
              visibility: visibility
            },
            jsonData: [formula_field].to_json
          }, headers: headers
          expect(assigns[:item].new_record?).to be_falsey
          expect(flash[:warning]).to be_blank
          make_account_current
          created_formula_field = assigns[:item].flat_fields.find(&:formula_field?)
          expect(created_formula_field.label).to eq(formula_field[:label])
          expect(created_formula_field.column_name).to start_with('formula_str_ri_')
          expect(created_formula_field.required).to eq(formula_field[:required])
          expect(created_formula_field.field_options[:visible_in_portal]).to eq('true')
          expect(created_formula_field.field_options[:formula]).to eq('true')
          expect(created_formula_field.field_options[:expr]).to eq("concat('Hello ', {{name}})")
        end

        it 'should successfully create Service Item with multiple formula fields (up to 5)', testID: '61779793, 61779798' do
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
              get_field({ type: :custom_text, formula: true, expression: "concat('Field1 ', 'Value')" }),
              get_field({ type: :custom_text, formula: true, expression: "concat('Field2 ', 'Value')" }),
              get_field({ type: :custom_text, formula: true, expression: "concat('Field3 ', 'Value')" }),
              get_field({ type: :custom_text, formula: true, expression: "concat('Field4 ', 'Value')" }),
              get_field({ type: :custom_text, formula: true, expression: "concat('Field5 ', 'Value')" })
            ].to_json
          }, headers: headers
          # Creating 5 formula fields should succeed (at the limit)
          expect(assigns[:item].new_record?).to be_falsey
          expect(flash[:warning]).to be_blank
          make_account_current
          formula_fields = assigns[:item].flat_fields.select(&:formula_field?)
          expect(formula_fields.count).to eq(5)

          # Verify we have 5 different column names
          column_names = formula_fields.map(&:column_name)
          expect(column_names.uniq.count).to eq(5)
        end

        it 'should not create Service Item with 6 formula fields (exceeds limit)', testID: '61779853, 61779798' do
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
              get_field({ type: :custom_text, formula: true }),
              get_field({ type: :custom_text, formula: true }),
              get_field({ type: :custom_text, formula: true }),
              get_field({ type: :custom_text, formula: true }),
              get_field({ type: :custom_text, formula: true }),
              get_field({ type: :custom_text, formula: true })
            ].to_json
          }, headers: headers
          expect(flash[:warning]).to include('Fields limit reached')
        end

        it 'should fail to create Service Item with formula field having unsupported type', testID: '61779845, 61779838' do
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
            jsonData: [get_field({ type: :custom_dropdown, formula: true })].to_json
          }, headers: headers
          expect(flash[:warning]).to include('We are unable to save your change(s) as field type is invalid.')
        end

        it 'should fail to create Service Item with formula field having invalid operand type', testID: '61779801' do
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
            jsonData: [get_field({
                                   type: :custom_text,
                                   formula: true,
                                   expression: "concat('Hello ', '{{invalid}}')"
                                 })].to_json
          }, headers: headers
          expect(flash[:warning]).to include('will not work until you fix them')
        end

        it 'should fail to create Service Item with formula field having invalid item field', testID: '61779801' do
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
            jsonData: [get_field({
                                   type: :custom_text,
                                   formula: true,
                                   expression: "concat('Hello ', '{{invalid_field}}')"
                                 })].to_json
          }, headers: headers
          expect(flash[:warning]).to include('will not work until you fix them')
        end

        it 'should fail to create Service Item with formula field having invalid item field', testID: '61779801' do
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
            jsonData: [get_field({
                                   type: :custom_text,
                                   formula: true,
                                   expression: "concat('Hello ', '{{bla_bla}}')"
                                 })].to_json
          }, headers: headers
          expect(flash[:warning]).to include('will not work until you fix them')
        end

        it 'should fail to create Service Item with formula field having invalid custom field', testID: '61779801' do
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
            jsonData: [get_field({
                                   type: :custom_text,
                                   formula: true,
                                   expression: "concat('Hello ', '{{cf_bla_bla}}')"
                                 })].to_json
          }, headers: headers
          expect(flash[:warning]).to include('will not work until you fix them')
        end

        it 'should verify formula field creation with empty expression', testID: '61779848, 61779799' do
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
            jsonData: [get_field({ type: :custom_text, formula: true, expression: '' })].to_json
          }, headers: headers
          expect(flash[:warning]).to include('Expression is required')
        end

        it 'should fail to create Service Item with mandatory formula field', testID: '61779800' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          formula_field = get_field({ type: :custom_text, formula: true })
          # Set required at top level to test the validation
          formula_field[:required] = true
          post '/catalog/items', params: {
            catalog_item: {
              name: ::Faker::Lorem.characters(number: 30),
              description: ::Faker::Lorem.paragraph(sentence_count: 3),
              short_description: ::Faker::Lorem.sentence(word_count: 3),
              category_id: category.id,
              visibility: visibility
            },
            jsonData: [formula_field].to_json
          }, headers: headers
          expect(flash[:warning]).to include('cannot be mandatory')
        end

        it 'should fail to create Service Item with duplicate formula field names', testID: '61779854' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          duplicate_label = 'Duplicate Formula Field'
          formula_field1 = get_field({
                                       type: :custom_text,
                                       formula: true,
                                       label: duplicate_label,
                                       expression: "concat('Hello', ' World')"
                                     })
          formula_field2 = get_field({
                                       type: :custom_decimal,
                                       formula: true,
                                       label: duplicate_label,
                                       expression: '123.45'
                                     })

          post '/catalog/items', params: {
            catalog_item: {
              name: ::Faker::Lorem.characters(number: 30),
              description: ::Faker::Lorem.paragraph(sentence_count: 3),
              short_description: ::Faker::Lorem.sentence(word_count: 3),
              category_id: category.id,
              visibility: visibility
            },
            jsonData: [formula_field1, formula_field2].to_json
          }, headers: headers
          expect(flash[:warning]).to include('duplicate')
        end

        it 'should successfully create Service Item with decimal formula field when feature is enabled', testID: '61779843, 61779844' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          formula_field = get_field({
                                      type: :custom_decimal,
                                      formula: true,
                                      expression: '123.45'
                                    })
          post '/catalog/items', params: {
            catalog_item: {
              name: ::Faker::Lorem.characters(number: 30),
              description: ::Faker::Lorem.paragraph(sentence_count: 3),
              short_description: ::Faker::Lorem.sentence(word_count: 3),
              category_id: category.id,
              visibility: visibility
            },
            jsonData: [formula_field].to_json
          }, headers: headers
          expect(assigns[:item].new_record?).to be_falsey
          expect(flash[:warning]).to be_blank
          make_account_current
          created_formula_field = assigns[:item].flat_fields.find(&:formula_field?)
          expect(created_formula_field.label).to eq(formula_field[:label])
          expect(created_formula_field.column_name).to start_with('formula_dec_ri_')
          expect(created_formula_field.required).to eq(formula_field[:required])
          expect(created_formula_field.field_options[:visible_in_portal]).to eq('true')
          expect(created_formula_field.field_options[:formula]).to eq('true')
          expect(created_formula_field.field_options[:expr]).to eq(formula_field[:field_options][:expr])
        end

        it 'should successfully create Service Item with boolean formula field when feature is enabled', testID: '61779843, 61779844' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          formula_field = get_field({
                                      type: :custom_checkbox,
                                      formula: true,
                                      expression: 'true'
                                    })
          post '/catalog/items', params: {
            catalog_item: {
              name: ::Faker::Lorem.characters(number: 30),
              description: ::Faker::Lorem.paragraph(sentence_count: 3),
              short_description: ::Faker::Lorem.sentence(word_count: 3),
              category_id: category.id,
              visibility: visibility
            },
            jsonData: [formula_field].to_json
          }, headers: headers
          expect(assigns[:item].new_record?).to be_falsey
          expect(flash[:warning]).to be_blank
          make_account_current
          created_formula_field = assigns[:item].flat_fields.find(&:formula_field?)
          expect(created_formula_field.label).to eq(formula_field[:label])
          expect(created_formula_field.column_name).to start_with('formula_bool_ri_')
          expect(created_formula_field.required).to eq(formula_field[:required])
          expect(created_formula_field.field_options[:visible_in_portal]).to eq('true')
          expect(created_formula_field.field_options[:formula]).to eq('true')
          expect(created_formula_field.field_options[:expr]).to eq(formula_field[:field_options][:expr])
        end

        it 'should successfully create Service Item with date formula field when feature is enabled' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          formula_field = get_field({
                                      type: :custom_date_time,
                                      date_only: 'true',
                                      formula: true,
                                      expression: "'2024-09-10'"
                                    })
          post '/catalog/items', params: {
            catalog_item: {
              name: ::Faker::Lorem.characters(number: 30),
              description: ::Faker::Lorem.paragraph(sentence_count: 3),
              short_description: ::Faker::Lorem.sentence(word_count: 3),
              category_id: category.id,
              visibility: visibility
            },
            jsonData: [formula_field].to_json
          }, headers: headers
          expect(assigns[:item].new_record?).to be_falsey
          expect(flash[:warning]).to be_blank
          make_account_current
          created_formula_field = assigns[:item].flat_fields.find(&:formula_field?)
          expect(created_formula_field.label).to eq(formula_field[:label])
          expect(created_formula_field.column_name).to start_with('formula_date_ri_')
          expect(created_formula_field.required).to eq(formula_field[:required])
          expect(created_formula_field.field_options[:visible_in_portal]).to eq('true')
          expect(created_formula_field.field_options[:formula]).to eq('true')
          expect(created_formula_field.field_options[:expr]).to eq(formula_field[:field_options][:expr])
        end

        it 'should successfully create Service Item with date_time formula field when feature is enabled', testID: '61779843, 61779844' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          formula_field = get_field({
                                      type: :custom_date_time,
                                      formula: true,
                                      expression: "'2024-09-10'"
                                    })
          post '/catalog/items', params: {
            catalog_item: {
              name: ::Faker::Lorem.characters(number: 30),
              description: ::Faker::Lorem.paragraph(sentence_count: 3),
              short_description: ::Faker::Lorem.sentence(word_count: 3),
              category_id: category.id,
              visibility: visibility
            },
            jsonData: [formula_field].to_json
          }, headers: headers
          expect(assigns[:item].new_record?).to be_falsey
          expect(flash[:warning]).to be_blank
          make_account_current
          created_formula_field = assigns[:item].flat_fields.find(&:formula_field?)
          expect(created_formula_field.label).to eq(formula_field[:label])
          expect(created_formula_field.column_name).to start_with('formula_date_time_ri_')
          expect(created_formula_field.required).to eq(formula_field[:required])
          expect(created_formula_field.field_options[:visible_in_portal]).to eq('true')
          expect(created_formula_field.field_options[:formula]).to eq('true')
          expect(created_formula_field.field_options[:expr]).to eq(formula_field[:field_options][:expr])
        end

        it 'should successfully create Service Item with number formula field when feature is enabled', testID: '61779843,61779844' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          formula_field = get_field({
                                      type: :custom_big_number,
                                      formula: true,
                                      expression: '123'
                                    })
          post '/catalog/items', params: {
            catalog_item: {
              name: ::Faker::Lorem.characters(number: 30),
              description: ::Faker::Lorem.paragraph(sentence_count: 3),
              short_description: ::Faker::Lorem.sentence(word_count: 3),
              category_id: category.id,
              visibility: visibility
            },
            jsonData: [formula_field].to_json
          }, headers: headers
          expect(assigns[:item].new_record?).to be_falsey
          expect(flash[:warning]).to be_blank
          make_account_current
          created_formula_field = assigns[:item].flat_fields.find(&:formula_field?)
          expect(created_formula_field.label).to eq(formula_field[:label])
          expect(created_formula_field.column_name).to start_with('formula_num_ri_')
          expect(created_formula_field.required).to eq(formula_field[:required])
          expect(created_formula_field.field_options[:visible_in_portal]).to eq('true')
          expect(created_formula_field.field_options[:formula]).to eq('true')
          expect(created_formula_field.field_options[:expr]).to eq(formula_field[:field_options][:expr])
        end
      end

      context 'Expression validation error scenarios' do
        # NOTE: These tests use mocking to simulate various expression evaluation failures
        # They test scenarios where ExpressionEvaluationService returns { success: false, errors: [...] }

        it 'should handle expression evaluation rate limiting', testID: 'EXPR-RATE-LIMIT' do
          # Ensure features are enabled
          make_account_current
          enable_feature(:formula_attachment_fields)
          enable_flag(:itsm_sr_new_fields)
          Account.current.enable_support_v2

          # Override the context-level mock to simulate rate limiting
          allow_any_instance_of(ExpressionEvaluationService).to receive(:call).and_return({
                                                                                            success: false,
                                                                                            errors: [{ field: 'expr', message: 'Rate limiting in evalserv', code: 'rate_limit' }]
                                                                                          })

          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          formula_field = get_field({
                                      type: :custom_text,
                                      formula: true,
                                      expression: "concat('Hello ', '{{name}}')",
                                      help_text: 'This is a formula field that will hit rate limit'
                                    })

          post '/catalog/items', params: {
            catalog_item: {
              name: 'Test Service Item - Rate Limited',
              description: 'Test item for rate limiting',
              short_description: 'Test item',
              category_id: category.id,
              visibility: visibility
            },
            jsonData: [formula_field].to_json
          }, headers: headers

          expect(flash[:warning]).to include('Formula field: Expression evaluation rate limited')
        end

        it 'should handle invalid expression syntax', testID: 'EXPR-INVALID' do
          # Ensure features are enabled
          make_account_current
          enable_feature(:formula_attachment_fields)
          enable_flag(:itsm_sr_new_fields)
          Account.current.enable_support_v2

          # Override the context-level mock to simulate invalid expression (real evalserv error structure)
          allow_any_instance_of(ExpressionEvaluationService).to receive(:call).and_return({
                                                                                            success: false,
                                                                                            errors: [{ 'error' => 'Invalid expression syntax: unexpected token' }]
                                                                                          })

          formula_field = get_field({
                                      type: :custom_text,
                                      formula: true,
                                      expression: "concat('Hello ', '{{name}}')",
                                      help_text: 'This is a formula field with invalid syntax'
                                    })

          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          post '/catalog/items', params: {
            catalog_item: {
              name: 'Test Service Item - Invalid Expression',
              description: 'Test item for invalid expression',
              short_description: 'Test item',
              category_id: category.id,
              visibility: visibility
            },
            jsonData: [formula_field].to_json
          }, headers: headers

          expect(flash[:warning]).to include('One or more fields having incorrect formula expression, form cannot be saved until fixed')
        end

        it 'should handle expression evaluation timeout', testID: 'EXPR-TIMEOUT' do
          # Ensure features are enabled
          make_account_current
          enable_feature(:formula_attachment_fields)
          enable_flag(:itsm_sr_new_fields)
          Account.current.enable_support_v2

          # Override the context-level mock to simulate timeout (uses internal_error code)
          allow_any_instance_of(ExpressionEvaluationService).to receive(:call).and_return({
                                                                                            success: false,
                                                                                            errors: [{ field: 'expr', message: 'Internal server error', code: 'internal_error' }]
                                                                                          })

          formula_field = get_field({
                                      type: :custom_decimal,
                                      formula: true,
                                      expression: '123.23',
                                      help_text: 'This is a formula field that will timeout'
                                    })

          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          post '/catalog/items', params: {
            catalog_item: {
              name: 'Test Service Item - Timeout',
              description: 'Test item for timeout',
              short_description: 'Test item',
              category_id: category.id,
              visibility: visibility
            },
            jsonData: [formula_field].to_json
          }, headers: headers

          expect(flash[:warning]).to include('Formula field: Expression evaluation failed')
        end

        it 'should handle expression with wrong return type', testID: 'EXPR-WRONG-TYPE' do
          # Ensure features are enabled
          make_account_current
          enable_feature(:formula_attachment_fields)
          enable_flag(:itsm_sr_new_fields)
          Account.current.enable_support_v2

          # Override the context-level mock to simulate return type mismatch (real evalserv error structure)
          allow_any_instance_of(ExpressionEvaluationService).to receive(:call).and_return({
                                                                                            success: false,
                                                                                            errors: [{ 'error' => 'Expression returns boolean but expected text' }]
                                                                                          })

          formula_field = get_field({
                                      type: :custom_text,
                                      formula: true,
                                      expression: 'something', # Valid operands but wrong return type per mock
                                      help_text: 'This formula returns wrong type'
                                    })

          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          post '/catalog/items', params: {
            catalog_item: {
              name: 'Test Service Item - Wrong Type',
              description: 'Test item for wrong return type',
              short_description: 'Test item',
              category_id: category.id,
              visibility: visibility
            },
            jsonData: [formula_field].to_json
          }, headers: headers

          expect(flash[:warning]).to include('One or more fields having incorrect formula expression, form cannot be saved until fixed')
        end
      end
    end
  end

  # ============================================================================
  # PUT /catalog/items/:id - Formula Field Validation on Update
  # ============================================================================
  describe 'PUT /catalog/items/:id' do
    context 'Formula field validation on update' do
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

        it 'should successfully add formula field to existing Service Item', testID: '61779860' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          formula_field = get_field({ type: :custom_text, formula: true })
          put "/catalog/items/#{existing_item.display_id}", params: {
            catalog_item: {
              name: existing_item.name,
              description: existing_item.description,
              short_description: existing_item.short_description,
              category_id: existing_item.category_id,
              visibility: existing_item.visibility,
              version: existing_item.version
            },
            jsonData: [formula_field].to_json
          }, headers: headers
          expect(assigns[:item].errors).to be_empty
          expect(flash[:warning]).to be_blank
          updated_item = assigns[:item].reload
          formula_field_created = updated_item.flat_fields.find(&:formula_field?)
          expect(formula_field_created).to be_present
          expect(formula_field_created.column_name).to start_with('formula_str_ri_')
        end

        it 'should successfully update formula field expression', testID: '61779861, 61779794, 61779810' do
          # Create an item with a formula field first
          item_with_formula = create_service_item_with_formula_field(category.id)

          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'

          # Update the formula field expression
          update_payload = item_with_formula.fields.as_json
          formula_field_payload = update_payload.find { |f| f['field_options']['formula'] == 'true' }
          formula_field_payload['field_options']['expr'] = "concat('Updated: ', '{{name}}')"
          formula_field_payload['action'] = 'update'

          put "/catalog/items/#{item_with_formula.display_id}", params: {
            catalog_item: {
              name: item_with_formula.name,
              description: item_with_formula.description,
              short_description: item_with_formula.short_description,
              version: item_with_formula.version,
              category_id: item_with_formula.category_id,
              visibility: item_with_formula.visibility,
              outdate_translation: true
            },
            jsonData: update_payload.to_json
          }, headers: headers
          expect(assigns[:item].errors).to be_empty
          expect(flash[:warning]).to be_blank
          updated_item = assigns[:item].reload
          updated_formula_field = updated_item.flat_fields.find(&:formula_field?)
          expect(updated_formula_field.field_options['expr']).to eq("concat('Updated: ', {{name}})")
        end

        it 'should fail to update formula field type (immutability)', testID: '61779862, 61779804, 61779831, 61779851' do
          # Create an item with a text formula field first using helper
          item_with_formula = create_service_item_with_formula_field(category.id)

          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'

          # Try to change type from custom_text to custom_decimal (should fail)
          update_payload = item_with_formula.fields.as_json
          formula_field_payload = update_payload.find { |f| f['field_options']['formula'] == 'true' }
          formula_field_payload['type'] = 1010 # custom_decimal type
          formula_field_payload['action'] = 'update'

          put "/catalog/items/#{item_with_formula.display_id}", params: {
            catalog_item: {
              name: item_with_formula.name,
              description: item_with_formula.description,
              short_description: item_with_formula.short_description,
              version: item_with_formula.version,
              category_id: item_with_formula.category_id,
              visibility: item_with_formula.visibility,
              outdate_translation: true
            },
            jsonData: update_payload.to_json
          }, headers: headers
          expect(flash['warning']).to include('cannot be changed')
        end

        it 'should fail to archive custom field referenced in formula expression', testID: '61779863, 61779858, 61779829' do
          # Create an item with both a custom field and a formula field that references it
          item_with_referenced_formula = create_service_item_with_referenced_formula_field(category.id)

          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'

          # Try to archive the referenced custom field (should fail)
          archive_payload = item_with_referenced_formula.fields.as_json
          custom_field_payload = archive_payload.find { |f| f['field_options']['formula'] != 'true' }
          custom_field_payload['field_options']['archived'] = 'true'
          custom_field_payload['action'] = 'update'

          put "/catalog/items/#{item_with_referenced_formula.display_id}", params: {
            catalog_item: {
              version: item_with_referenced_formula.version,
              category_id: item_with_referenced_formula.category_id,
              outdate_translation: true
            },
            jsonData: archive_payload.to_json
          }, headers: headers
          expect(flash['warning']).to include("Referenced Field field can't be deleted/archived since it's used in 1 or more formula fields. Review them and try again.")
        end

        it 'should fail to delete custom field referenced in formula expression', testID: '61779863-DELETE' do
          # Create an item with both a custom field and a formula field that references it
          item_with_referenced_formula = create_service_item_with_referenced_formula_field(category.id)

          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'

          # Try to delete the referenced custom field (should fail)
          delete_payload = item_with_referenced_formula.fields.as_json
          custom_field_payload = delete_payload.find { |f| f['field_options']['formula'] != 'true' }
          custom_field_payload['deleted'] = true
          custom_field_payload['action'] = 'update'

          put "/catalog/items/#{item_with_referenced_formula.display_id}", params: {
            catalog_item: {
              version: item_with_referenced_formula.version,
              category_id: item_with_referenced_formula.category_id,
              outdate_translation: true
            },
            jsonData: delete_payload.to_json
          }, headers: headers
          expect(flash['warning']).to include("Referenced Field field can't be deleted/archived since it's used in 1 or more formula fields. Review them and try again.")
        end

        it 'should respect formula field limit when adding to existing item', testID: '61779853, 61779798' do
          # Create an item with 5 formula fields (at the limit) using direct creation
          item_with_5_formulas = create_service_item(category.id)
          formula_fields = Array.new(5) { get_field({ type: :custom_text, formula: true }) }
          item_with_5_formulas.fields = formula_fields
          item_with_5_formulas.save!

          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'

          # Try to add a 6th formula field (should fail)
          new_formula_field = get_field({ type: :custom_text, formula: true })
          existing_payload = item_with_5_formulas.fields.as_json
          update_payload = existing_payload + [new_formula_field]

          put "/catalog/items/#{item_with_5_formulas.display_id}", params: {
            catalog_item: {
              name: item_with_5_formulas.name,
              description: item_with_5_formulas.description,
              short_description: item_with_5_formulas.short_description,
              version: item_with_5_formulas.version,
              category_id: item_with_5_formulas.category_id,
              visibility: item_with_5_formulas.visibility,
              outdate_translation: true
            },
            jsonData: update_payload.to_json
          }, headers: headers
          expect(flash['warning']).to include('Fields limit reached')
        end
      end

      context 'when formula_attachment_fields feature is disabled' do
        before do
          make_account_current
          disable_feature(:formula_attachment_fields)
          clear_flag(:itsm_sr_new_fields)
          Account.current.disable_support_v2
        end

        it 'should reject update when trying to add formula field to existing item', testID: '61779782' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          formula_field = get_field({ type: :custom_text, formula: true })
          put "/catalog/items/#{existing_item.display_id}", params: {
            catalog_item: {
              name: existing_item.name,
              category_id: existing_item.category_id,
              visibility: existing_item.visibility,
              version: existing_item.version
            },
            jsonData: [formula_field].to_json
          }, headers: headers
          expect(flash['warning']).to include('We are unable to save your change(s) as field type is invalid.')
        end
      end
    end
    context 'Formula field archiving and unarchiving' do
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

        it 'should successfully archive and unarchive formula field', testID: '61779864, 61779857, 61779795, 61779830' do
          # Create item with formula field using helper
          item_with_formula = create_service_item_with_formula_field(category.id, { label_value: 'Archivable Formula Field' })

          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'

          # Archive the formula field
          archive_payload = item_with_formula.fields.as_json
          formula_field_payload = archive_payload.find { |f| f['field_options']['formula'] == 'true' }
          formula_field_payload['field_options']['archived'] = true
          formula_field_payload['action'] = 'update'

          put "/catalog/items/#{item_with_formula.display_id}", params: {
            catalog_item: {
              name: item_with_formula.name,
              description: item_with_formula.description,
              short_description: item_with_formula.short_description,
              version: item_with_formula.version,
              category_id: item_with_formula.category_id,
              visibility: item_with_formula.visibility,
              outdate_translation: true
            },
            jsonData: archive_payload.to_json
          }, headers: headers
          expect(flash[:warning]).to be_blank

          # Verify field is archived
          updated_item = Catalog::Item.find(item_with_formula.id)
          archived_formula_field = updated_item.flat_fields.find(&:formula_field?)
          expect(archived_formula_field.archived?).to be_truthy

          # Unarchive the formula field
          unarchive_payload = updated_item.fields.as_json
          formula_field_payload = unarchive_payload.find { |f| f['field_options']['formula'] == 'true' }
          formula_field_payload['field_options']['archived'] = false
          formula_field_payload['action'] = 'update'

          put "/catalog/items/#{updated_item.display_id}", params: {
            catalog_item: {
              name: updated_item.name,
              description: updated_item.description,
              short_description: updated_item.short_description,
              version: updated_item.version,
              category_id: updated_item.category_id,
              visibility: updated_item.visibility,
              outdate_translation: true
            },
            jsonData: unarchive_payload.to_json
          }, headers: headers
          expect(flash[:warning]).to be_blank

          # Verify field is unarchived
          final_item = Catalog::Item.find(updated_item.id)
          unarchived_formula_field = final_item.flat_fields.find(&:formula_field?)
          expect(unarchived_formula_field.archived?).to be_falsey
        end
      end
    end
  end

  # ============================================================================
  # GET /catalog/items/:id - Formula Field Retrieval and Settings
  # ============================================================================
  describe 'GET /catalog/items/:id' do
    context 'GET /catalog/items/:id - Formula field retrieval and settings' do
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

        it 'should retrieve formula field with all settings and special characters', testID: '61779865, 61779847, 61779849, 61779850, 61779784, 61779852' do
          # Create formula field with special characters and display settings
          item_with_special_formula = create_service_item(category.id)
          formula_field = get_field({
                                      type: :custom_text,
                                      formula: true,
                                      label: 'Fórmula Fièld 测试 🧮 ñáéíóú', # Non-English and special characters
                                      help_text: 'Fórmula help tëxt with spëcial chars', # Move to top level
                                      visible_in_portal: 'true', # Move to top level (affects displayed_to_requester due to helper bug)
                                      displayed_to_requester: true, # Use boolean true instead of string
                                      displayed_to_approver: false, # Use boolean false instead of string
                                      expression: "concat('Hello ', '{{name}}')"
                                    })
          item_with_special_formula.fields = [formula_field]
          item_with_special_formula.save!

          headers['HTTP_COOKIE'] = generate_cookie(admin_user)

          # Retrieve the item and verify formula field
          get "/ws/2/catalog/items/#{item_with_special_formula.display_id}", headers: headers
          expect(response.status).to eq(200)

          response_data = JSON.parse(response.body)
          retrieved_item_data = response_data['catalog_item']
          expect(retrieved_item_data).to be_present

          # Find the formula field in the response
          formula_field_data = retrieved_item_data['custom_fields']&.find { |f| f['field_options'] && f['field_options']['formula'] == 'true' }
          expect(formula_field_data).to be_present

          # Verify field properties
          expect(formula_field_data['label']).to eq('Fórmula Fièld 测试 🧮 ñáéíóú')
          expect(formula_field_data['field_options']['formula']).to eq('true')
          expect(formula_field_data['field_options']['expr']).to eq("concat('Hello ', {{name}})")
          expect(formula_field_data['field_options']['help_text']).to eq('Fórmula help tëxt with spëcial chars')

          # Verify display settings (these are moved to top level by as_json)
          expect(formula_field_data['visible_in_portal']).to eq(true)
          expect(formula_field_data['field_options']['displayed_to_requester']).to eq('true')
          expect(formula_field_data['field_options']['displayed_to_approver']).to eq('false')

          # Verify field type (column_name is excluded from API response)
          expect(formula_field_data['field_type']).to eq('custom_text')
        end

        it 'should retrieve multiple formula fields with different output types and settings', testID: '61779865, 61779785, 61779786' do
          # Create multiple formula fields with different types and settings
          item_with_multiple_formulas = create_service_item(category.id)
          formula_fields = [
            get_field({
                        type: :custom_text,
                        formula: true,
                        label: 'String Formula',
                        displayed_to_requester: true,
                        displayed_to_approver: true,
                        expression: "concat('Text: ', '{{name}}')"
                      }),
            get_field({
                        type: :custom_decimal,
                        formula: true,
                        label: 'Decimal Formula',
                        visible_in_portal: false, # This affects displayed_to_requester due to helper bug
                        displayed_to_requester: false,
                        displayed_to_approver: true,
                        expression: '123.45'
                      }),
            get_field({
                        type: :custom_checkbox,
                        formula: true,
                        label: 'Boolean Formula',
                        displayed_to_requester: true,
                        displayed_to_approver: false,
                        expression: 'true'
                      })
          ]
          item_with_multiple_formulas.fields = formula_fields
          item_with_multiple_formulas.save!

          headers['HTTP_COOKIE'] = generate_cookie(admin_user)

          # Retrieve and verify all formula fields
          get "/ws/2/catalog/items/#{item_with_multiple_formulas.display_id}", headers: headers
          expect(response.status).to eq(200)

          response_data = JSON.parse(response.body)
          retrieved_item_data = response_data['catalog_item']
          expect(retrieved_item_data).to be_present

          # Find all formula fields in the response
          formula_fields_data = retrieved_item_data['custom_fields'].select { |f| f['field_options'] && f['field_options']['formula'] == 'true' }
          expect(formula_fields_data.count).to eq(3)

          # Verify each field type (column_name is excluded from API response)
          string_field = formula_fields_data.find { |f| f['label'] == 'String Formula' }
          decimal_field = formula_fields_data.find { |f| f['label'] == 'Decimal Formula' }
          boolean_field = formula_fields_data.find { |f| f['label'] == 'Boolean Formula' }

          expect(string_field['field_type']).to eq('custom_text')
          expect(decimal_field['field_type']).to eq('custom_decimal')
          expect(boolean_field['field_type']).to eq('custom_checkbox')

          # Verify display settings are preserved
          expect(string_field['field_options']['displayed_to_requester']).to eq('true')
          expect(string_field['field_options']['displayed_to_approver']).to eq('true')

          expect(decimal_field['field_options']['displayed_to_requester']).to eq('false')
          expect(decimal_field['field_options']['displayed_to_approver']).to eq('true')

          expect(boolean_field['field_options']['displayed_to_requester']).to eq('true')
          expect(boolean_field['field_options']['displayed_to_approver']).to eq('false')
        end
      end
    end
  end

  # ============================================================================
  # DELETE /catalog/items/:id - Formula Field Deletion
  # ============================================================================
  describe 'DELETE /catalog/items/:id' do
    context 'DELETE /catalog/items/:id - Formula field deletion' do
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

        it 'should successfully remove formula fields from service item', testID: '61779866, 61779846, 61779796' do
          # Create an item with formula fields
          item_with_formulas = create_service_item(category.id)
          formula_field1 = get_field({ type: :custom_text, formula: true, label: 'Formula Text Field', expression: "concat('Hello ', '{{name}}')" })
          formula_field2 = get_field({ type: :custom_decimal, formula: true, label: 'Formula Decimal Field', expression: '123.2323' })
          item_with_formulas.fields = [formula_field1, formula_field2]
          item_with_formulas.save!

          # Verify formula fields were created
          formula_fields = item_with_formulas.flat_fields.select(&:formula_field?)
          expect(formula_fields.count).to eq(2)

          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'

          # Remove all fields by marking them as deleted (following UI pattern)
          existing_fields = item_with_formulas.fields.dup
          existing_fields.each do |field|
            field.deleted = true
          end

          put "/catalog/items/#{item_with_formulas.display_id}.html", params: {
            catalog_item: {
              name: item_with_formulas.name,
              description: item_with_formulas.description,
              short_description: item_with_formulas.short_description,
              category_id: item_with_formulas.category_id,
              visibility: item_with_formulas.visibility,
              version: item_with_formulas.reload.version,
              outdate_translation: false
            },
            jsonData: existing_fields.to_json
          }, headers: headers

          # Reload and verify all fields are marked as deleted
          item_with_formulas.reload
          remaining_fields = item_with_formulas.flat_fields.select { |f| f.formula_field? && !f.deleted }
          expect(remaining_fields.count).to eq(0)

          deleted_fields = item_with_formulas.flat_fields.select { |f| f.formula_field? && f.deleted }
          expect(deleted_fields.count).to eq(2)
        end

        it 'should prevent XSS attacks in formula field expressions and labels', testID: '61779855' do
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)
          headers['Content-Type'] = 'application/x-www-form-urlencoded'
          headers['Accept'] = 'text/html'

          # Test XSS payloads in formula expressions and labels
          xss_expression = "concat('<script>xss</script>', 'test')"
          xss_label = 'Formula Field<script>xss</script>'
          xss_help_text = "Help text<img src=x onerror=alert('XSS')>"

          malicious_field = get_field({
                                        type: :custom_text,
                                        formula: true,
                                        label: xss_label,
                                        expression: xss_expression,
                                        help_text: xss_help_text
                                      })

          # Create item through controller (triggers sanitization)
          post '/catalog/items', params: {
            catalog_item: {
              name: ::Faker::Lorem.characters(number: 30),
              description: ::Faker::Lorem.paragraph(sentence_count: 3),
              short_description: ::Faker::Lorem.sentence(word_count: 3),
              category_id: category.id,
              visibility: visibility
            },
            jsonData: [malicious_field].to_json
          }, headers: headers
          # XSS prevention by sanitization - content was cleaned
          expect(response.status).to eq(302) # Successful creation
          puts 'XSS Test: Content was SANITIZED'

          created_item = Catalog::Item.last

          # Verify the malicious content was sanitized
          formula_field = created_item.flat_fields.find(&:formula_field?)
          expect(formula_field).to be_present

          # Check that script tags in label and help_text are removed/sanitized
          # These are rendered as HTML in the UI, so tags must be stripped
          expect(formula_field.label).not_to include('<script>')
          expect(formula_field.label).not_to include('alert(')
          expect(formula_field.field_options['help_text']).not_to include('<img')
          expect(formula_field.field_options['help_text']).not_to include('onerror=')

          # For expressions: Following workflow pattern, < > are preserved for comparison operators
          # String literals containing <script> are stored as-is (they're data, not code)
          # XSS protection happens when the computed OUTPUT is rendered in HTML (output escaping)
          # This allows valid formulas like: if(item.cost < 100, 'cheap', 'expensive')
          expect(formula_field.field_options['expr']).to include('concat')
          expect(formula_field.field_options['expr']).to include('test')
          expect(formula_field.label).to include('Formula Field')
          expect(formula_field.field_options['help_text']).to include('Help text')

          # Test retrieval via API to ensure sanitized data is returned
          get "/catalog/items/#{created_item.display_id}.json", headers: headers
          expect(response).to have_http_status(:ok)
          response_data = JSON.parse(response.body)
          formula_field_data = response_data['catalog_item']['custom_fields'].find { |f| f['field_options']['formula'] == 'true' }

          # Verify API response sanitization
          # Label and help_text have HTML tags removed (rendered as HTML)
          expect(formula_field_data['label']).not_to include('<script>')
          expect(formula_field_data['field_options']['help_text']).not_to include('<img')

          # Expression preserves < > for comparison operators (following workflow pattern)
          # Contains the concat function and test string
          expect(formula_field_data['field_options']['expr']).to include('concat')
          expect(formula_field_data['field_options']['expr']).to include('test')
        end
      end
    end
  end
end
