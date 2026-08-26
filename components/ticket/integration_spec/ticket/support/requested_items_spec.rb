# frozen_string_literal: true
RSpec.describe 'API Requested Items Support', type: :request do
  include ::Catalog::ItemHelper
  include AttachmentHelper
  include WorkspaceTestHelper

  def with_item_mandatory_field_validation_enabled
    make_account_current
    BaseRedis.sadd(Redis::RedisKeys::ITEM_MANDATORY_FIELD_VALIDATION_ENABLED, Account.current.id)
    # `Catalog::Item#business_rules` can return nil when business rules are disabled for the account,
    # but the mandatory-field validator expects an AR relation (responds to `where`).
    allow_any_instance_of(Catalog::Item).to receive(:business_rules).and_return(BusinessRule.none)
    yield
  ensure
    make_account_current
    BaseRedis.srem(Redis::RedisKeys::ITEM_MANDATORY_FIELD_VALIDATION_ENABLED, Account.current.id)
  end

  before_all do
    @account = make_account_current
  end

  let(:user) { create(:user) }
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(user)
    }
  end

  let(:category) { create_service_category }

  describe 'POST /support/v2/catalog/items/:catalog_item_id/service_request' do
    context '# rich text field' do
      before do
        enable_feature(:rte_fields)
        enable_flag(:itsm_sr_new_fields)
        Account.current.enable_support_v2
        allow(AssetHelper).to receive(:cdn_url).and_return('image.png')
        BaseRedis.set_key(Redis::RedisKeys::ITEM_TYPE_FIELD_VALIDATION_ENABLED, true)
      end

      after do
        make_account_current
        disable_feature(:rte_fields)
        clear_flag(:itsm_sr_new_fields)
        Account.current.disable_support_v2
        BaseRedis.remove_key(Redis::RedisKeys::ITEM_TYPE_FIELD_VALIDATION_ENABLED)
      end

      let(:requested_item_with_rte_field) { create_service_item_with_rte_field(category.id) }

      it 'Verify RTE fields Place request - Success with rich text field' do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        rte_field = requested_item_with_rte_field.flat_fields.first
        test_content = '<p>Test Rich Text Field</p>'
        post "/support/v2/catalog/items/#{requested_item_with_rte_field.display_id}/service_request",
            params: {
              requester_email: user.email,
              requested_for: user.email,
              requested_item_values: {
                requested_item_with_rte_field.display_id => {
                  item_id: requested_item_with_rte_field.id,
                  selected: true,
                  requested_item_value_attributes: {
                    "#{rte_field.name}": test_content
                  }
                }
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:created)
        json = parsed_response
        service_request_id = json['id']
        expect(service_request_id).to be_present
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: service_request_id)
        expect(ticket).to be_present
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item).to be_present
        expect(requested_item.requested_item_additional_value_ext.send(rte_field.column_name)).to eq(test_content)
      end

      it 'returns unprocessable_entity when requester cannot edit the RTE field' do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        item = create_service_item_with_rte_field(category.id)
        rte_field = item.flat_fields.first

        item.custom_fields.first.field_options['requester_can_edit'] = 'false'
        item.save!

        post "/support/v2/catalog/items/#{item.display_id}/service_request",
            params: {
              requester_email: user.email,
              requested_for: user.email,
              requested_item_values: {
                item.display_id => {
                  item_id: item.id,
                  selected: true,
                  requested_item_value_attributes: {
                    "#{rte_field.name}": '<p>Attempt to set non-editable RTE</p>'
                  }
                }
              }
            }.to_json,
            headers: headers

        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['error']).to be_present
      end

      it 'Verify RTE fields handle special characters', testID: '61774501' do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        rte_field = requested_item_with_rte_field.flat_fields.first
        test_content = '<p>Special chars: !@#$%^&*()_+-=[]{}|;:\'",.<>/?`~</p>'
        post "/support/v2/catalog/items/#{requested_item_with_rte_field.display_id}/service_request",
            params: {
              requester_email: user.email,
              requested_for: user.email,
              requested_item_values: {
                requested_item_with_rte_field.display_id => {
                  item_id: requested_item_with_rte_field.id,
                  selected: true,
                  requested_item_value_attributes: {
                    "#{rte_field.name}": test_content
                  }
                }
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:created)
        json = parsed_response
        service_request_id = json['id']
        expect(service_request_id).to be_present
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: service_request_id)
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item.requested_item_additional_value_ext.send(rte_field.column_name)).to eq(::Helpdesk::HtmlSanitizer.clean(test_content))
      end

      it 'Verify RTE fields handle emojis', testID: '61774502' do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        rte_field = requested_item_with_rte_field.flat_fields.first
        test_content = '<p>Emojis: 😀 😃 😄 😁 😆 😅 😂 🤣 😊 😇</p>'
        post "/support/v2/catalog/items/#{requested_item_with_rte_field.display_id}/service_request",
            params: {
              requester_email: user.email,
              requested_for: user.email,
              requested_item_values: {
                requested_item_with_rte_field.display_id => {
                  item_id: requested_item_with_rte_field.id,
                  selected: true,
                  requested_item_value_attributes: {
                    "#{rte_field.name}": test_content
                  }
                }
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:created)
        json = parsed_response
        service_request_id = json['id']
        expect(service_request_id).to be_present
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: service_request_id)
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item).to be_present
        expect(requested_item.requested_item_additional_value_ext.send(rte_field.column_name)).to eq(test_content)
      end

      it 'Verify that HTML sanitization occurs server-side to prevent XSS', testID: '61774477' do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        rte_field = requested_item_with_rte_field.flat_fields.first
        test_content = '<p>Valid HTML</p><script>alert("XSS")</script><style>body { color: red; }</style>'
        post "/support/v2/catalog/items/#{requested_item_with_rte_field.display_id}/service_request",
            params: {
              requester_email: user.email,
              requested_for: user.email,
              requested_item_values: {
                requested_item_with_rte_field.display_id => {
                  item_id: requested_item_with_rte_field.id,
                  selected: true,
                  requested_item_value_attributes: {
                    "#{rte_field.name}": test_content
                  }
                }
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:created)
        json = parsed_response
        service_request_id = json['id']
        expect(service_request_id).to be_present
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: service_request_id)
        requested_item = ticket.requested_catalog_items.first
        saved_content = requested_item.requested_item_additional_value_ext.send(rte_field.column_name)
        expect(saved_content).to be_present
        expect(saved_content).not_to include('<script>')
        expect(saved_content).not_to include('<style>')
        expect(saved_content).to include('<p>Valid HTML</p>')
      end

      it 'Verify validation error for empty mandatory RTE field' do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        mandatory_rte_item = create_service_item(category.id)
        mandatory_rte_item.fields = [
          get_field({ type: :custom_rich_text, label: 'Mandatory RTE Field', required: true })
        ]
        mandatory_rte_item.save!
        # Mandatory custom-field validation is gated behind this redis flag in support v2 create flow.
        with_item_mandatory_field_validation_enabled do
          post "/support/v2/catalog/items/#{mandatory_rte_item.display_id}/service_request",
              params: {
                requester_email: user.email,
                requested_for: user.email,
                requested_item_values: {
                  mandatory_rte_item.display_id => {
                    item_id: mandatory_rte_item.id,
                    selected: true
                  }
                }
              }.to_json,
              headers: headers
          expect(response).to have_http_status(:unprocessable_entity)
          json = parsed_response
          expect(json['error']).to be_present
          expect(json['error']['mandatory']).to be_present
        end
      end

      it 'Verify that an RTE field with only an embedded image and no text is accepted as not empty', testID: '61774472' do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        mandatory_rte_item = create_service_item(category.id)
        mandatory_rte_item.fields = [
          get_field({ type: :custom_rich_text, label: 'Mandatory RTE Field', required: true })
        ]
        mandatory_rte_item.save!
        mandatory_rte_item.reload

        rte_field = mandatory_rte_item.flat_fields.first
        image_only_html = '<p><img src="image.png" /></p>'

        with_item_mandatory_field_validation_enabled do
          post "/support/v2/catalog/items/#{mandatory_rte_item.display_id}/service_request",
              params: {
                requester_email: user.email,
                requested_for: user.email,
                requested_item_values: {
                  mandatory_rte_item.display_id => {
                    item_id: mandatory_rte_item.id,
                    selected: true,
                    requested_item_value_attributes: {
                      "#{rte_field.name}": image_only_html
                    }
                  }
                }
              }.to_json,
              headers: headers

          expect(response).to have_http_status(:created)
        end
      end

      it 'Verify validation error for RTE content exceeding character limit' do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        rte_field = requested_item_with_rte_field.flat_fields.first
        test_content = 'a' * (ApiConstants::MAX_RTE_LENGTH_TEXT + 1)
        post "/support/v2/catalog/items/#{requested_item_with_rte_field.display_id}/service_request",
            params: {
              requester_email: user.email,
              requested_for: user.email,
              requested_item_values: {
                requested_item_with_rte_field.display_id => {
                  item_id: requested_item_with_rte_field.id,
                  selected: true,
                  requested_item_value_attributes: {
                    "#{rte_field.name}": test_content
                  }
                }
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['error']).to be_present
        expect("#{rte_field.label} is too long").to(eq(json['error']['validation'].first['value'].first))
      end

      it 'Verify that the system handles large content efficiently', testID: '61774490' do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        rte_field = requested_item_with_rte_field.flat_fields.first
        html_tags_length = '<p></p>'.length
        content_length = ApiConstants::MAX_RTE_LENGTH_TEXT - html_tags_length
        test_content = '<p>' + ('a' * content_length) + '</p>'
        expect(test_content.length).to eq(ApiConstants::MAX_RTE_LENGTH_TEXT)
        post "/support/v2/catalog/items/#{requested_item_with_rte_field.display_id}/service_request",
            params: {
              requester_email: user.email,
              requested_for: user.email,
              requested_item_values: {
                requested_item_with_rte_field.display_id => {
                  item_id: requested_item_with_rte_field.id,
                  selected: true,
                  requested_item_value_attributes: {
                    "#{rte_field.name}": test_content
                  }
                }
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:created)
        json = parsed_response
        service_request_id = json['id']
        expect(service_request_id).to be_present
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: service_request_id)
        expect(ticket).to be_present
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item).to be_present
        saved_content = requested_item.requested_item_additional_value_ext.send(rte_field.column_name)
        expect(saved_content).to eq(test_content)
      end

      it 'Verify SR create when RTE field is created in the section field' do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        section_item = create_service_item(category.id)
        section_dropdown = get_field({ type: :custom_dropdown, generate_id: :true })
        section_dropdown[:field_options][:isSection] = true
        section_dropdown[:field_options][:section_info] = []
        section_dropdown[:fields] = []
        # Create RTE field for the section
        rte_field_in_section = get_field({ type: :custom_rich_text, generate_id: :true })
        section_dropdown[:fields] << rte_field_in_section
        # Associate RTE field with first choice
        first_choice = section_dropdown[:choices].first
        first_choice[:dependent_ids] = { field: [rte_field_in_section[:id]] }
        section_dropdown[:field_options][:section_info] << {
          sectionFields: [rte_field_in_section[:id]],
          sectionChoices: [first_choice[:value]]
        }
        section_dropdown[:field_options][:section_info] = section_dropdown[:field_options][:section_info].to_json
        section_item.fields = [section_dropdown]
        section_item.save!
        # Reload to get the actual field objects
        section_item.reload
        section_field = section_item.flat_fields.find(&:has_section?)
        rte_field = section_field.sec_fields.find(&:rich_text_field?)
        first_choice_value = section_field.choices.first.value
        test_content = '<p>RTE content in section field</p>'
        post "/support/v2/catalog/items/#{section_item.display_id}/service_request",
            params: {
              requester_email: user.email,
              requested_for: user.email,
              requested_item_values: {
                section_item.display_id => {
                  item_id: section_item.id,
                  selected: true,
                  requested_item_value_attributes: {
                    "#{section_field.name}": first_choice_value,
                    "#{rte_field.name}": test_content
                  }
                }
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:created)
        json = parsed_response
        service_request_id = json['id']
        expect(service_request_id).to be_present
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: service_request_id)
        expect(ticket).to be_present
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item).to be_present
        saved_content = requested_item.requested_item_additional_value_ext.send(rte_field.column_name)
        expect(saved_content).to eq(::Helpdesk::HtmlSanitizer.clean(test_content))
      end

      it 'Verify validation error for multiple RTE fields exceeding character limit' do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        multi_rte_item = create_service_item(category.id)
        multi_rte_item.fields = [
          get_field({ type: :custom_rich_text, label: 'RTE Field 1' }),
          get_field({ type: :custom_rich_text, label: 'RTE Field 2' })
        ]
        multi_rte_item.save!
        rte_fields = multi_rte_item.flat_fields
        long_content = 'a' * (ApiConstants::MAX_RTE_LENGTH_TEXT + 1)
        post "/support/v2/catalog/items/#{multi_rte_item.display_id}/service_request",
            params: {
              requester_email: user.email,
              requested_for: user.email,
              requested_item_values: {
                multi_rte_item.display_id => {
                  item_id: multi_rte_item.id,
                  selected: true,
                  requested_item_value_attributes: {
                    "#{rte_fields[0].name}": long_content,
                    "#{rte_fields[1].name}": long_content
                  }
                }
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['error']).to be_present
        expect("#{rte_fields.first.label} is too long").to(eq(json['error']['validation'].first['value'].first))
      end

      it 'Verify no noticeable lag when a service item has 5 RTE field', testID: '61774496' do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        multi_rte_item = create_service_item(category.id)
        multi_rte_item.fields = [
          get_field({ type: :custom_rich_text, label: 'RTE Field 1' }),
          get_field({ type: :custom_rich_text, label: 'RTE Field 2' }),
          get_field({ type: :custom_rich_text, label: 'RTE Field 3' }),
          get_field({ type: :custom_rich_text, label: 'RTE Field 4' }),
          get_field({ type: :custom_rich_text, label: 'RTE Field 5' })
        ]
        multi_rte_item.save!
        rte_fields = multi_rte_item.flat_fields
        test_content = '<p>Test content for RTE field</p>'
        custom_fields_params = {}
        rte_fields.each do |field|
          custom_fields_params[field.name] = test_content
        end
        start_time = Time.zone.now
        post "/support/v2/catalog/items/#{multi_rte_item.display_id}/service_request",
            params: {
              requester_email: user.email,
              requested_for: user.email,
              requested_item_values: {
                multi_rte_item.display_id => {
                  item_id: multi_rte_item.id,
                  selected: true,
                  requested_item_value_attributes: custom_fields_params
                }
              }
            }.to_json,
            headers: headers
        elapsed_time = Time.zone.now - start_time
        expect(response).to have_http_status(:created)
        expect(elapsed_time).to be < 3 # seconds
        json = parsed_response
        service_request_id = json['id']
        expect(service_request_id).to be_present
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: service_request_id)
        expect(ticket).to be_present
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item).to be_present
        rte_fields.each do |field|
          saved_content = requested_item.requested_item_additional_value_ext.send(field.column_name)
          expect(saved_content).to eq(test_content)
        end
      end
    end

    context '# attachment field' do
      before do
        enable_feature(:formula_attachment_fields)
        enable_flag(:itsm_sr_new_fields)
        Account.current.enable_support_v2
        allow(AssetHelper).to receive(:cdn_url).and_return('image.png')
        stub_attachment_virus_check
      end

      after do
        make_account_current
        disable_feature(:formula_attachment_fields)
        clear_flag(:itsm_sr_new_fields)
        Account.current.disable_support_v2
      end

      def post_support_v2_service_request(item, requested_item_values:, attachments: nil)
        headers['HTTP_COOKIE'] = generate_cookie(user)
        payload = {
          requester_email: user.email,
          requested_for: user.email,
          requested_item_values: requested_item_values
        }
        payload[:attachments] = attachments if attachments.present?
        post "/support/v2/catalog/items/#{item.display_id}/service_request",
            params: payload.to_json,
            headers: headers
      end

      it 'creates requested item and associates standalone attachments to the attachment field', testID: '61783236' do
        attachment_one = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        attachment_two = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2, allowed_file_types: %w(.jpg).to_json)
        field = item.flat_fields.find(&:attachment_field?)

        post_support_v2_service_request(
          item,
          requested_item_values: {
            item.display_id => {
              item_id: item.id,
              selected: true,
              requested_item_value_attributes: {
                "#{field.name}": [attachment_one.id, attachment_two.id]
              }
            }
          }
        )

        expect(response).to have_http_status(:created)
        json = parsed_response
        service_request_id = json['id']
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: service_request_id)
        expect(ticket).to be_present
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item).to be_present
        saved_ids = Helpdesk::Attachment.where(attachable_type: 'Catalog::RequestedItem', attachable_id: requested_item.id, parent_type: field.column_name).ids
        expect(saved_ids).to match_array([attachment_one.id, attachment_two.id])
      end

      it 'returns validation error when required attachment field is blank', testID: %w(61783233) do
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 1, allowed_file_types: %w(.jpg).to_json, required: true)
        field = item.flat_fields.find(&:attachment_field?)
        with_item_mandatory_field_validation_enabled do
          post_support_v2_service_request(
            item,
            requested_item_values: {
              item.display_id => {
                item_id: item.id,
                selected: true,
                requested_item_value_attributes: { "#{field.name}": [] }
              }
            }
          )
          expect(response).to have_http_status(:unprocessable_entity)
          json = parsed_response
          expect(json['error']).to be_present
        end
      end

      it 'rejects attachment with disallowed extension', testID: %w(61783237 61783258) do
        jpg_attachment = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, allowed_file_types: %w(.pdf).to_json)
        field = item.flat_fields.find(&:attachment_field?)

        post_support_v2_service_request(
          item,
          requested_item_values: {
            item.display_id => {
              item_id: item.id,
              selected: true,
              requested_item_value_attributes: { "#{field.name}": [jpg_attachment.id] }
            }
          }
        )

        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['error']).to be_present
      end

      it 'returns validation error when attachment count exceeds max_attachment_limit on place-request', testID: %w(test) do
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 1)
        field = item.flat_fields.find(&:attachment_field?)
        att_one = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        att_two = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')

        post_support_v2_service_request(
          item,
          requested_item_values: {
            item.display_id => {
              item_id: item.id,
              selected: true,
              requested_item_value_attributes: { "#{field.name}": [att_one.id, att_two.id] }
            }
          }
        )

        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['error']).to be_present
      end

      it 'returns validation error when invalid ids are passed for attachment field on place-request' do
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3)
        field = item.flat_fields.find(&:attachment_field?)
        invalid_id_one = invalid_attachment_id
        invalid_id_two = invalid_attachment_id

        post_support_v2_service_request(
          item,
          requested_item_values: {
            item.display_id => {
              item_id: item.id,
              selected: true,
              requested_item_value_attributes: { "#{field.name}": [invalid_id_one, invalid_id_two] }
            }
          }
        )

        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['error']).to be_present
      end

      it 'returns validation error when default attachments size exceeds max on place-request' do
        allow(AccountConstants).to receive(:max_attachment_size_limit).and_return(40)

        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, attachment_visibility: true)
        field = item.flat_fields.find(&:attachment_field?)
        default_att_one = build_attachment(type: 'UserDraft')
        default_att_two = build_attachment(type: 'UserDraft')
        update_attachment_size(default_att_one, 25 * 1024 * 1024)
        update_attachment_size(default_att_two, 20 * 1024 * 1024)

        post_support_v2_service_request(
          item,
          attachments: { item.display_id.to_s => "#{default_att_one.id},#{default_att_two.id}" },
          requested_item_values: {
            item.display_id => { item_id: item.id, selected: true, requested_item_value_attributes: { "#{field.name}": [] } }
          }
        )

        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['error']).to be_present
      end

      it 'returns validation error when custom field attachments size exceeds max on place-request', testID: %w(61783239) do
        allow(AccountConstants).to receive(:max_attachment_size_limit).and_return(40)

        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 5)
        field = item.flat_fields.find(&:attachment_field?)
        cf_att_one = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        cf_att_two = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        update_attachment_size(cf_att_one, 30 * 1024 * 1024)
        update_attachment_size(cf_att_two, 15 * 1024 * 1024)

        post_support_v2_service_request(
          item,
          requested_item_values: {
            item.display_id => {
              item_id: item.id,
              selected: true,
              requested_item_value_attributes: { "#{field.name}": [cf_att_one.id, cf_att_two.id] }
            }
          }
        )

        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['error']).to be_present
      end

      it 'returns validation error when default + custom field attachments size exceeds max on place-request' do
        allow(AccountConstants).to receive(:max_attachment_size_limit).and_return(40)

        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 5, attachment_visibility: true)
        field = item.flat_fields.find(&:attachment_field?)
        default_att = build_attachment(type: 'UserDraft')
        update_attachment_size(default_att, 30 * 1024 * 1024)
        cf_att = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        update_attachment_size(cf_att, 15 * 1024 * 1024)

        post_support_v2_service_request(
          item,
          attachments: { item.display_id.to_s => default_att.id.to_s },
          requested_item_values: {
            item.display_id => { item_id: item.id, selected: true, requested_item_value_attributes: { "#{field.name}": [cf_att.id] } }
          }
        )

        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['error']).to be_present
      end

      it 'returns validation error when child item attachment count exceeds max_attachment_limit' do
        parent_item = create_service_item(category.id)
        child_item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 1)
        make_item_as_bundle_item(parent_item, child_item)
        child_field = child_item.flat_fields.find(&:attachment_field?)
        att_one = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        att_two = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')

        post_support_v2_service_request(
          parent_item,
          requested_item_values: {
            parent_item.display_id => { item_id: parent_item.id, selected: true, requested_item_value_attributes: {} },
            child_item.display_id => {
              item_id: child_item.id,
              selected: true,
              requested_item_value_attributes: { "#{child_field.name}": [att_one.id, att_two.id] }
            }
          }
        )

        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['error']).to be_present
      end

      it 'returns validation error when child item custom field attachments size exceeds max' do
        allow(AccountConstants).to receive(:max_attachment_size_limit).and_return(40)
        parent_item = create_service_item(category.id)
        child_item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 5)
        make_item_as_bundle_item(parent_item, child_item)
        field = child_item.flat_fields.find(&:attachment_field?)
        cf_att_one = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        cf_att_two = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        update_attachment_size(cf_att_one, 30 * 1024 * 1024)
        update_attachment_size(cf_att_two, 15 * 1024 * 1024)

        post_support_v2_service_request(
          parent_item,
          requested_item_values: {
            parent_item.display_id => { item_id: parent_item.id, selected: true, requested_item_value_attributes: {} },
            child_item.display_id => {
              item_id: child_item.id,
              selected: true,
              requested_item_value_attributes: { "#{field.name}": [cf_att_one.id, cf_att_two.id] }
            }
          }
        )

        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['error']).to be_present
      end

      it 'returns validation error when child item default + custom field attachments size exceeds max' do
        allow(AccountConstants).to receive(:max_attachment_size_limit).and_return(40)
        parent_item = create_service_item(category.id)
        child_item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 5, attachment_visibility: true)
        make_item_as_bundle_item(parent_item, child_item)
        field = child_item.flat_fields.find(&:attachment_field?)
        default_att = build_attachment(type: 'UserDraft')
        update_attachment_size(default_att, 30 * 1024 * 1024)
        cf_att = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        update_attachment_size(cf_att, 15 * 1024 * 1024)

        post_support_v2_service_request(
          parent_item,
          attachments: { child_item.display_id.to_s => default_att.id.to_s },
          requested_item_values: {
            parent_item.display_id => { item_id: parent_item.id, selected: true, requested_item_value_attributes: {} },
            child_item.display_id => {
              item_id: child_item.id,
              selected: true,
              requested_item_value_attributes: { "#{field.name}": [cf_att.id] }
            }
          }
        )

        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['error']).to be_present
      end

      it 'successfully places request when child item attachment within limit and allowed types', testID: '61783252' do
        parent_item = create_service_item(category.id)
        child_item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, allowed_file_types: %w(.jpg .png).to_json)
        make_item_as_bundle_item(parent_item, child_item)
        field = child_item.flat_fields.find(&:attachment_field?)
        att = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')

        post_support_v2_service_request(
          parent_item,
          requested_item_values: {
            parent_item.display_id => { item_id: parent_item.id, selected: true, requested_item_value_attributes: {} },
            child_item.display_id => {
              item_id: child_item.id,
              selected: true,
              requested_item_value_attributes: { "#{field.name}": [att.id] }
            }
          }
        )

        expect(response).to have_http_status(:created)
        json = parsed_response
        service_request_id = json['id']
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: service_request_id)
        expect(ticket).to be_present
        child_ri = ticket.requested_catalog_items.find { |ri| ri.item_id == child_item.id }
        expect(child_ri).to be_present
        saved_ids = Helpdesk::Attachment.where(attachable_type: 'Catalog::RequestedItem', attachable_id: child_ri.id, parent_type: field.column_name).ids
        expect(saved_ids).to eq([att.id])
      end

      it 'returns validation error when required child attachment field is blank' do
        parent_item = create_service_item(category.id)
        child_item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, required: true)
        make_item_as_bundle_item(parent_item, child_item)
        field = child_item.flat_fields.find(&:attachment_field?)

        post_support_v2_service_request(
          parent_item,
          requested_item_values: {
            parent_item.display_id => { item_id: parent_item.id, selected: true, requested_item_value_attributes: {} },
            child_item.display_id => {
              item_id: child_item.id,
              selected: true,
              requested_item_value_attributes: { "#{field.name}": [] }
            }
          }
        )

        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['error']).to be_present
      end

      it 'returns validation error when child item attachment has disallowed extension' do
        parent_item = create_service_item(category.id)
        child_item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, allowed_file_types: %w(.pdf).to_json)
        make_item_as_bundle_item(parent_item, child_item)
        field = child_item.flat_fields.find(&:attachment_field?)
        att = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')

        post_support_v2_service_request(
          parent_item,
          requested_item_values: {
            parent_item.display_id => { item_id: parent_item.id, selected: true, requested_item_value_attributes: {} },
            child_item.display_id => {
              item_id: child_item.id,
              selected: true,
              requested_item_value_attributes: { "#{field.name}": [att.id] }
            }
          }
        )

        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['error']).to be_present
      end

      it 'accepts files with special characters in name', testID: 'test' do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, allowed_file_types: %w(.jpg).to_json)
        field = item.flat_fields.find(&:attachment_field?)
        att = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        update_attachment_extension(att, 'spécial_文件_файл @#&()[]{}! .jpg')

        post_support_v2_service_request(
          item,
          requested_item_values: {
            item.display_id => { item_id: item.id, selected: true, requested_item_value_attributes: { "#{field.name}": [att.id] } }
          }
        )
        expect(response).to have_http_status(:created)
      end

      it 'accepts files with spaces in name', testID: 'test' do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2, allowed_file_types: %w(.jpg).to_json)
        field = item.flat_fields.find(&:attachment_field?)
        att = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        update_attachment_extension(att, 'my file name 1.jpg')

        post_support_v2_service_request(
          item,
          requested_item_values: {
            item.display_id => { item_id: item.id, selected: true, requested_item_value_attributes: { "#{field.name}": [att.id] } }
          }
        )
        expect(response).to have_http_status(:created)
      end

      it 'accepts files with long names', testID: 'test' do
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2, allowed_file_types: %w(.jpg).to_json)
        field = item.flat_fields.find(&:attachment_field?)
        long_name = ('a' * 180) + '.jpg'
        att = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        update_attachment_extension(att, long_name)

        post_support_v2_service_request(
          item,
          requested_item_values: {
            item.display_id => { item_id: item.id, selected: true, requested_item_value_attributes: { "#{field.name}": [att.id] } }
          }
        )
        expect(response).to have_http_status(:created)
      end

      it 'accepts multiple files up to allowed limit', testID: %w(61783262 61783271) do
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, allowed_file_types: %w(.jpg).to_json)
        field = item.flat_fields.find(&:attachment_field?)
        a1 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        a2 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        a3 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')

        post_support_v2_service_request(
          item,
          requested_item_values: {
            item.display_id => { item_id: item.id, selected: true, requested_item_value_attributes: { "#{field.name}": [a1.id, a2.id, a3.id] } }
          }
        )
        expect(response).to have_http_status(:created)
      end

      it 'accepts only allowed file types', testID: %w(61783237 61783258) do
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, allowed_file_types: %w(.jpg .png).to_json)
        field = item.flat_fields.find(&:attachment_field?)
        jpg = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        png = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        update_attachment_extension(png, 'img.png')

        post_support_v2_service_request(
          item,
          requested_item_values: {
            item.display_id => { item_id: item.id, selected: true, requested_item_value_attributes: { "#{field.name}": [jpg.id, png.id] } }
          }
        )
        expect(response).to have_http_status(:created)
      end

      it 'accepts custom extensions when allowed', testID: %w(61783238) do
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2, allowed_file_types: %w(.customext).to_json)
        field = item.flat_fields.find(&:attachment_field?)
        att = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        update_attachment_extension(att, 'data.customext')

        post_support_v2_service_request(
          item,
          requested_item_values: {
            item.display_id => { item_id: item.id, selected: true, requested_item_value_attributes: { "#{field.name}": [att.id] } }
          }
        )
        expect(response).to have_http_status(:created)
      end

      it 'accepts files with different extensions when all are allowed', testID: %w(test) do
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, allowed_file_types: %w(.jpg .png .pdf).to_json)
        field = item.flat_fields.find(&:attachment_field?)
        jpg = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        png = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        pdf = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        update_attachment_extension(png, 'x.png')
        update_attachment_extension(pdf, 'y.pdf')

        post_support_v2_service_request(
          item,
          requested_item_values: {
            item.display_id => { item_id: item.id, selected: true, requested_item_value_attributes: { "#{field.name}": [jpg.id, png.id, pdf.id] } }
          }
        )
        expect(response).to have_http_status(:created)
      end

      it 'accepts files with different sizes as long as total is within limit', testID: 'test' do
        allow(AccountConstants).to receive(:max_attachment_size_limit).and_return(40)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3)
        field = item.flat_fields.find(&:attachment_field?)
        a1 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_extension(a1, 'a1.jpg'); update_attachment_size(a1, 1 * 1024 * 1024)
        a2 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_extension(a2, 'a2.jpg'); update_attachment_size(a2, 5 * 1024 * 1024)
        a3 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_extension(a3, 'a3.jpg'); update_attachment_size(a3, 10 * 1024 * 1024)
        post_support_v2_service_request(
          item,
          requested_item_values: {
            item.display_id => { item_id: item.id, selected: true, requested_item_value_attributes: { "#{field.name}": [a1.id, a2.id, a3.id] } }
          }
        )
        expect(response).to have_http_status(:created)
      end

      it 'accepts .zip files when allowed (compressed upload)', testID: 'test' do
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 1, allowed_file_types: %w(.zip).to_json)
        field = item.flat_fields.find(&:attachment_field?)
        zip = build_fixture_attachment('/attachment.txt', :attachments, attachable_type: 'UserDraft')
        update_attachment_extension(zip, 'archive.zip')

        post_support_v2_service_request(
          item,
          requested_item_values: {
            item.display_id => { item_id: item.id, selected: true, requested_item_value_attributes: { "#{field.name}": [zip.id] } }
          }
        )
        expect(response).to have_http_status(:created)
      end

      it 'accepts files after decompressing (e.g., .txt) when allowed', testID: 'test' do
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 1, allowed_file_types: %w(.txt).to_json)
        field = item.flat_fields.find(&:attachment_field?)
        txt = build_fixture_attachment('/attachment.txt', :attachments, attachable_type: 'UserDraft')
        update_attachment_extension(txt, 'report.txt')

        post_support_v2_service_request(
          item,
          requested_item_values: {
            item.display_id => { item_id: item.id, selected: true, requested_item_value_attributes: { "#{field.name}": [txt.id] } }
          }
        )
        expect(response).to have_http_status(:created)
      end

      it 'applies new validation when allowed types and limits change later', testID: %w(61783279) do
        item = create_service_item(category.id)
        # Initial: allow only .jpg and limit 1
        at_field = get_field({ type: :custom_attachment, label: 'Attach', generate_id: :true })
        at_field[:field_options][:max_attachment_limit] = 1
        at_field[:field_options][:allowed_file_types] = %w(.jpg).to_json
        item.fields = [at_field]
        item.save!
        item.reload
        field = item.flat_fields.find(&:attachment_field?)
        # Change: allow .jpg and .png and limit 2
        field.field_options['allowed_file_types'] = %w(.jpg .png).to_json
        field.field_options['max_attachment_limit'] = 2
        item.save!
        item.reload
        field = item.flat_fields.find(&:attachment_field?)
        a1 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        a2 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_extension(a2, 'x.png')

        post_support_v2_service_request(
          item,
          requested_item_values: {
            item.display_id => { item_id: item.id, selected: true, requested_item_value_attributes: { "#{field.name}": [a1.id, a2.id] } }
          }
        )
        expect(response).to have_http_status(:created)
      end

      it 'accepts duplicate file names', testID: %w(61783245 61783270) do
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2, allowed_file_types: %w(.jpg).to_json)
        field = item.flat_fields.find(&:attachment_field?)
        a1 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        a2 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        update_attachment_extension(a1, 'duplicate.jpg')
        update_attachment_extension(a2, 'duplicate.jpg')

        post_support_v2_service_request(
          item,
          requested_item_values: {
            item.display_id => { item_id: item.id, selected: true, requested_item_value_attributes: { "#{field.name}": [a1.id, a2.id] } }
          }
        )
        expect(response).to have_http_status(:created)
      end

      it 'accepts multiple large files close to 40MB across default and custom fields', testID: 'test' do
        allow(AccountConstants).to receive(:max_attachment_size_limit).and_return(40)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2, attachment_visibility: true)
        field = item.flat_fields.find(&:attachment_field?)
        default_att = build_attachment(type: 'UserDraft'); update_attachment_size(default_att, 20 * 1024 * 1024)
        cf_att = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_size(cf_att, 19 * 1024 * 1024)

        post_support_v2_service_request(
          item,
          attachments: { item.display_id.to_s => default_att.id.to_s },
          requested_item_values: {
            item.display_id => { item_id: item.id, selected: true, requested_item_value_attributes: { "#{field.name}": [cf_att.id] } }
          }
        )
        expect(response).to have_http_status(:created)
      end

      it 'enforces per-file/total size limit of 25MB when flag disabled', testID: %w(61783239 61783240) do
        allow(AccountConstants).to receive(:max_attachment_size_limit).and_return(25)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 1)
        field = item.flat_fields.find(&:attachment_field?)
        big = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_size(big, 26 * 1024 * 1024)

        post_support_v2_service_request(
          item,
          requested_item_values: {
            item.display_id => { item_id: item.id, selected: true, requested_item_value_attributes: { "#{field.name}": [big.id] } }
          }
        )
        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['error']).to be_present
      end

      it 'uses 40MB total size limit when attachment_40mb_limit flag is enabled', testID: %w(61783239) do
        allow(AccountConstants).to receive(:max_attachment_size_limit).and_return(40)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2, attachment_visibility: true)
        default_att = build_attachment(type: 'UserDraft'); update_attachment_size(default_att, 21 * 1024 * 1024)
        cf_field = item.flat_fields.find(&:attachment_field?)
        cf_att = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_size(cf_att, 20 * 1024 * 1024)

        post_support_v2_service_request(
          item,
          attachments: { item.display_id.to_s => default_att.id.to_s },
          requested_item_values: {
            item.display_id => { item_id: item.id, selected: true, requested_item_value_attributes: { "#{cf_field.name}": [cf_att.id] } }
          }
        )
        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['error']).to be_present
      end

      it 'handles large number of files gracefully for an attachment field', testID: '61783267' do
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 10, allowed_file_types: %w(.jpg).to_json)
        field = item.flat_fields.find(&:attachment_field?)
        attachments = Array.new(10) { build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft') }

        post_support_v2_service_request(
          item,
          requested_item_values: {
            item.display_id => {
              item_id: item.id,
              selected: true,
              requested_item_value_attributes: { field.name => attachments.map(&:id) }
            }
          }
        )

        expect(response).to have_http_status(:created)
        json = parsed_response
        service_request_id = json['id']
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: service_request_id)
        requested_item = ticket.requested_catalog_items.first
        saved_ids = Helpdesk::Attachment.where(attachable_type: 'Catalog::RequestedItem', attachable_id: requested_item.id, parent_type: field.column_name).ids
        expect(saved_ids).to match_array(attachments.map(&:id))
      end

      it 'handles high number of attachment fields gracefully on place-request', testID: '61783277' do
        item = create_service_item(category.id)
        attachment_fields = Array.new(10) do |i|
          fld = get_field({ type: :custom_attachment, label: "Att #{i + 1}", generate_id: :true, max_attachment_limit: 1 })
          fld[:field_options][:allowed_file_types] = %w(.jpg).to_json
          fld[:field_options][:displayed_to_requester] = 'true'
          fld[:field_options][:requester_can_edit] = 'true'
          fld
        end
        item.fields = attachment_fields
        item.save!
        item.reload

        flat = item.flat_fields.select(&:attachment_field?)
        expect(flat.count).to eq(10)
        attachments_by_parent_type = flat.each_with_object({}) do |fld, h|
          att = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
          h[fld.column_name] = att.id
        end
        requested_item_value_attributes = flat.each_with_object({}) do |fld, h|
          h[fld.name] = [attachments_by_parent_type[fld.column_name]]
        end

        post_support_v2_service_request(
          item,
          requested_item_values: {
            item.display_id => {
              item_id: item.id,
              selected: true,
              requested_item_value_attributes: requested_item_value_attributes
            }
          }
        )

        expect(response).to have_http_status(:created)
        json = parsed_response
        service_request_id = json['id']
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: service_request_id)
        requested_item = ticket.requested_catalog_items.first
        flat.each do |fld|
          saved_ids = Helpdesk::Attachment.where(attachable_type: 'Catalog::RequestedItem', attachable_id: requested_item.id, parent_type: fld.column_name).ids
          expect(saved_ids).to eq([attachments_by_parent_type[fld.column_name]])
        end
      end

      it 'handles high number of attachment fields and files gracefully on place-request', testID: '61783253' do
        item = create_service_item(category.id)
        attachment_fields = Array.new(10) do |i|
          fld = get_field({ type: :custom_attachment, label: "Att #{i + 1}", generate_id: :true, max_attachment_limit: 3 })
          fld[:field_options][:allowed_file_types] = %w(.jpg).to_json
          fld[:field_options][:displayed_to_requester] = 'true'
          fld[:field_options][:requester_can_edit] = 'true'
          fld
        end
        item.fields = attachment_fields
        item.save!
        item.reload

        flat = item.flat_fields.select(&:attachment_field?)
        expect(flat.count).to eq(10)
        attachments_by_parent_type = flat.each_with_object({}) do |fld, h|
          h[fld.column_name] = Array.new(3) { build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft').id }
        end
        requested_item_value_attributes = flat.each_with_object({}) do |fld, h|
          h[fld.name] = attachments_by_parent_type[fld.column_name]
        end

        post_support_v2_service_request(
          item,
          requested_item_values: {
            item.display_id => {
              item_id: item.id,
              selected: true,
              requested_item_value_attributes: requested_item_value_attributes
            }
          }
        )

        expect(response).to have_http_status(:created)
        json = parsed_response
        service_request_id = json['id']
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: service_request_id)
        requested_item = ticket.requested_catalog_items.first
        flat.each do |fld|
          saved_ids = Helpdesk::Attachment.where(attachable_type: 'Catalog::RequestedItem', attachable_id: requested_item.id, parent_type: fld.column_name).ids
          expect(saved_ids).to match_array(attachments_by_parent_type[fld.column_name])
        end
      end

      it 'validates attachment fields inside section fields as well', testID: '61783263' do
        section_item = create_service_item(category.id)
        section_dropdown = get_field({ type: :custom_dropdown, generate_id: :true })
        section_dropdown[:field_options][:isSection] = true
        section_dropdown[:field_options][:section_info] = []
        section_dropdown[:fields] = []
        at_field_in_section = get_field({ type: :custom_attachment, generate_id: :true, max_attachment_limit: 3 })
        # Allow only .jpg
        at_field_in_section[:field_options][:allowed_file_types] = %w(.jpg).to_json
        section_dropdown[:fields] << at_field_in_section
        first_choice = section_dropdown[:choices].first
        first_choice[:dependent_ids] = { field: [at_field_in_section[:id]] }
        section_dropdown[:field_options][:section_info] << {
          sectionFields: [at_field_in_section[:id]],
          sectionChoices: [first_choice[:value]]
        }
        section_dropdown[:field_options][:section_info] = section_dropdown[:field_options][:section_info].to_json
        section_item.fields = [section_dropdown]
        section_item.save!
        section_item.reload
        section_field = section_item.flat_fields.find(&:has_section?)
        at_field = section_field.sec_fields.find(&:attachment_field?)
        att = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')

        post_support_v2_service_request(
          section_item,
          requested_item_values: {
            section_item.display_id => {
              item_id: section_item.id,
              selected: true,
              requested_item_value_attributes: {
                "#{section_field.name}": section_field.choices.first.value,
                "#{at_field.name}": [att.id]
              }
            }
          }
        )
        expect(response).to have_http_status(:created)
      end
    end

    context '# custom validation' do
      before do
        enable_flag(:service_catalog_custom_validation)
        Account.current.enable_support_v2
        headers['HTTP_COOKIE'] = generate_cookie(user)
      end

      after do
        make_account_current
        clear_flag(:service_catalog_custom_validation)
        Account.current.disable_support_v2
      end

      it 'Verify single-line text field accepts valid input', testID: '61798876' do
        make_account_current
        visibility = ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
        item = create_service_item(
          category.id,
          visibility: visibility,
          workspace_id: Workspace.primary_workspace_display_id,
          applicable_to_workspace_ids: [Workspace.primary_workspace_display_id]
        )
        text_field = get_field(
          type: :custom_text,
          label: 'Single Line Text',
          name: "cf_custom_text_#{@account.id}"
        )
        text_field[:field_options][:validation_constraint] = '{{current_field}} != ""'
        text_field[:field_options][:validation_error_message] = 'Text is required'
        text_field[:field_options][:validation_type] = 'custom'
        item.fields = [text_field]
        item.save!
        item.reload

        text_field_obj = item.flat_fields.find { |f| f.label == 'Single Line Text' }
        expect(text_field_obj).to be_present
        valid_value = 'ValidInput123'

        post "/support/v2/catalog/items/#{item.display_id}/service_request",
             params: {
               requested_item_values: {
                 item.display_id => {
                   item_id: item.id,
                   selected: true,
                   requested_item_value_attributes: {
                     text_field_obj.name => valid_value
                   }
                 }
               },
               br_non_mandated_bundle_ids: '',
               requester_email: user.email,
               requested_for: user.email,
               requested_for_id: ''
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:created)
        json = parsed_response
        service_request_id = json['id']
        expect(service_request_id).to be_present

        make_account_current
        ticket = Account.current.tickets.find_by(display_id: service_request_id)
        expect(ticket).to be_present
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item).to be_present

        custom_values = requested_item.custom_field_values
        expect(custom_values[text_field_obj.name]).to eq(valid_value)
      end

      it 'Verify single-line text field rejects invalid input', testID: %w[61798882 61798905] do
        make_account_current
        visibility = ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
        item = create_service_item(
          category.id,
          visibility: visibility,
          workspace_id: Workspace.primary_workspace_display_id,
          applicable_to_workspace_ids: [Workspace.primary_workspace_display_id]
        )
        text_field = get_field(
          type: :custom_text,
          label: 'Single Line Text',
          name: "cf_custom_text_#{@account.id}"
        )
        text_field[:field_options][:validation_constraint] = "regexMatch({{current_field}}, '^.{5,}$')"
        text_field[:field_options][:validation_error_message] = 'Enter a valid text'
        text_field[:field_options][:validation_type] = 'custom'
        item.fields = [text_field]
        item.save!
        item.reload

        text_field_obj = item.flat_fields.find { |f| f.label == 'Single Line Text' }
        expect(text_field_obj).to be_present
        invalid_value = '123'  # fewer than 5 characters

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [{ 'result' => false }]
        )

        post "/support/v2/catalog/items/#{item.display_id}/service_request",
             params: {
               requested_item_values: {
                 item.display_id => {
                   item_id: item.id,
                   selected: true,
                   requested_item_value_attributes: {
                     text_field_obj.name => invalid_value
                   }
                 }
               },
               br_non_mandated_bundle_ids: '',
               requester_email: user.email,
               requested_for: user.email,
               requested_for_id: ''
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['error']).to be_present
        expect(json['error']['validation']).to be_present
        error_messages = json['error']['validation'].map { |e| e['message'] }
        expect(error_messages).to include('Enter a valid text')
      end

      it 'Verify number field accepts valid input', testID: '61798877' do
        make_account_current
        visibility = ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
        item = create_service_item(
          category.id,
          visibility: visibility,
          workspace_id: Workspace.primary_workspace_display_id,
          applicable_to_workspace_ids: [Workspace.primary_workspace_display_id]
        )
        number_field = get_field(type: :custom_big_number, label: 'Number Field', name: "cf_number_#{@account.id}")
        number_field[:field_options][:validation_constraint] = '^\\d+$'
        number_field[:field_options][:validation_error_message] = 'Enter a valid number'
        number_field[:field_options][:validation_type] = 'regex'
        item.fields = [number_field]
        item.save!
        item.reload
        field_obj = item.flat_fields.find { |f| f.label == 'Number Field' }
        valid_value = 50

        post "/support/v2/catalog/items/#{item.display_id}/service_request",
             params: {
               requested_item_values: {
                 item.display_id => {
                   item_id: item.id,
                   selected: true,
                   requested_item_value_attributes: { field_obj.name => valid_value }
                 }
               },
               br_non_mandated_bundle_ids: '',
               requester_email: user.email,
               requested_for: user.email,
               requested_for_id: ''
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:created)
        json = parsed_response
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: json['id'])
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item.custom_field_values[field_obj.name]).to eq(valid_value)
      end

      it 'Verify number field rejects invalid input', testID: %w[61798883 61798908] do
        make_account_current
        visibility = ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
        item = create_service_item(
          category.id,
          visibility: visibility,
          workspace_id: Workspace.primary_workspace_display_id,
          applicable_to_workspace_ids: [Workspace.primary_workspace_display_id]
        )
        number_field = get_field(type: :custom_big_number, label: 'Number Field', name: "cf_number_#{@account.id}")
        number_field[:field_options][:validation_constraint] = '^\\d+$'
        number_field[:field_options][:validation_error_message] = 'Enter a valid number'
        number_field[:field_options][:validation_type] = 'regex'
        item.fields = [number_field]
        item.save!
        item.reload
        field_obj = item.flat_fields.find { |f| f.label == 'Number Field' }
        invalid_value = 'abc'

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [{ 'result' => false }]
        )

        post "/support/v2/catalog/items/#{item.display_id}/service_request",
             params: {
               requested_item_values: {
                 item.display_id => {
                   item_id: item.id,
                   selected: true,
                   requested_item_value_attributes: { field_obj.name => invalid_value }
                 }
               },
               br_non_mandated_bundle_ids: '',
               requester_email: user.email,
               requested_for: user.email,
               requested_for_id: ''
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['error']['validation']).to be_present
        error_messages = json['error']['validation'].map { |e| e['message'] }
        expect(error_messages).to include('Enter a valid number')
      end

      it 'Verify decimal field accepts valid input', testID: '61798878' do
        make_account_current
        visibility = ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
        item = create_service_item(
          category.id,
          visibility: visibility,
          workspace_id: Workspace.primary_workspace_display_id,
          applicable_to_workspace_ids: [Workspace.primary_workspace_display_id]
        )
        decimal_field = get_field(type: :custom_decimal, label: 'Decimal Field', name: "cf_decimal_#{@account.id}")
        decimal_field[:field_options][:validation_constraint] = '^\\d+(\\.\\d+)?$'
        decimal_field[:field_options][:validation_error_message] = 'Enter a valid decimal number'
        decimal_field[:field_options][:validation_type] = 'regex'
        item.fields = [decimal_field]
        item.save!
        item.reload
        field_obj = item.flat_fields.find { |f| f.label == 'Decimal Field' }
        valid_value = 123.45

        post "/support/v2/catalog/items/#{item.display_id}/service_request",
             params: {
               requested_item_values: {
                 item.display_id => {
                   item_id: item.id,
                   selected: true,
                   requested_item_value_attributes: { field_obj.name => valid_value }
                 }
               },
               br_non_mandated_bundle_ids: '',
               requester_email: user.email,
               requested_for: user.email,
               requested_for_id: ''
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:created)
        json = parsed_response
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: json['id'])
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item.custom_field_values[field_obj.name]).to eq(valid_value)
      end

      it 'Verify decimal field rejects invalid input', testID: %W[61798884 61798909] do
        make_account_current
        visibility = ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
        item = create_service_item(
          category.id,
          visibility: visibility,
          workspace_id: Workspace.primary_workspace_display_id,
          applicable_to_workspace_ids: [Workspace.primary_workspace_display_id]
        )
        decimal_field = get_field(type: :custom_decimal, label: 'Decimal Field', name: "cf_decimal_#{@account.id}")
        decimal_field[:field_options][:validation_constraint] = '^\\d+(\\.\\d+)?$'
        decimal_field[:field_options][:validation_error_message] = 'Enter a valid decimal number'
        decimal_field[:field_options][:validation_type] = 'regex'
        item.fields = [decimal_field]
        item.save!
        item.reload
        field_obj = item.flat_fields.find { |f| f.label == 'Decimal Field' }
        invalid_value = 'invalid'

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [{ 'result' => false }]
        )

        post "/support/v2/catalog/items/#{item.display_id}/service_request",
             params: {
               requested_item_values: {
                 item.display_id => {
                   item_id: item.id,
                   selected: true,
                   requested_item_value_attributes: { field_obj.name => invalid_value }
                 }
               },
               br_non_mandated_bundle_ids: '',
               requester_email: user.email,
               requested_for: user.email,
               requested_for_id: ''
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['error']['validation']).to be_present
        error_messages = json['error']['validation'].map { |e| e['message'] }
        expect(error_messages).to include('Enter a valid decimal number')
      end

      it 'Verify date field accepts valid input', testID: '61798879' do
        make_account_current
        visibility = ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
        item = create_service_item(
          category.id,
          visibility: visibility,
          workspace_id: Workspace.primary_workspace_display_id,
          applicable_to_workspace_ids: [Workspace.primary_workspace_display_id]
        )
        date_field = get_field(type: :custom_date_time, label: 'Date Field', name: "cf_date_#{@account.id}", date_only: true)
        date_field[:field_options][:validation_constraint] = '^\\d{4}-\\d{2}-\\d{2}$'
        date_field[:field_options][:validation_error_message] = 'Enter a valid date'
        date_field[:field_options][:validation_type] = 'regex'
        item.fields = [date_field]
        item.save!
        item.reload
        field_obj = item.flat_fields.find { |f| f.label == 'Date Field' }
        valid_value = '2023-10-15'

        post "/support/v2/catalog/items/#{item.display_id}/service_request",
             params: {
               requested_item_values: {
                 item.display_id => {
                   item_id: item.id,
                   selected: true,
                   requested_item_value_attributes: { field_obj.name => valid_value }
                 }
               },
               br_non_mandated_bundle_ids: '',
               requester_email: user.email,
               requested_for: user.email,
               requested_for_id: ''
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:created)
        json = parsed_response
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: json['id'])
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item.custom_field_values[field_obj.name]).to be_present
      end

      it 'Verify date field rejects invalid input', testID: %w[61798885 61798907] do
        make_account_current
        visibility = ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
        item = create_service_item(
          category.id,
          visibility: visibility,
          workspace_id: Workspace.primary_workspace_display_id,
          applicable_to_workspace_ids: [Workspace.primary_workspace_display_id]
        )
        date_field = get_field(type: :custom_date_time, label: 'Date Field', name: "cf_date_#{@account.id}", date_only: true)
        date_field[:field_options][:validation_constraint] = '^\\d{4}-\\d{2}-\\d{2}$'
        date_field[:field_options][:validation_error_message] = 'Enter a valid date'
        date_field[:field_options][:validation_type] = 'regex'
        item.fields = [date_field]
        item.save!
        item.reload
        field_obj = item.flat_fields.find { |f| f.label == 'Date Field' }
        invalid_value = 'invalid-date'

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [{ 'result' => false }]
        )

        post "/support/v2/catalog/items/#{item.display_id}/service_request",
             params: {
               requested_item_values: {
                 item.display_id => {
                   item_id: item.id,
                   selected: true,
                   requested_item_value_attributes: { field_obj.name => invalid_value }
                 }
               },
               br_non_mandated_bundle_ids: '',
               requester_email: user.email,
               requested_for: user.email,
               requested_for_id: ''
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['error']['validation']).to be_present
        error_messages = json['error']['validation'].map { |e| e['message'] }
        expect(error_messages).to include('Enter a valid date')
      end

      it 'Verify URL field accepts valid input', testID: '61798880' do
        make_account_current
        visibility = ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
        item = create_service_item(
          category.id,
          visibility: visibility,
          workspace_id: Workspace.primary_workspace_display_id,
          applicable_to_workspace_ids: [Workspace.primary_workspace_display_id]
        )
        url_field = get_field(type: :custom_url, label: 'URL Field', name: "cf_url_#{@account.id}")
        url_field[:field_options][:validation_constraint] = '^https?://.+'
        url_field[:field_options][:validation_error_message] = 'Enter a valid URL'
        url_field[:field_options][:validation_type] = 'regex'
        item.fields = [url_field]
        item.save!
        item.reload
        field_obj = item.flat_fields.find { |f| f.label == 'URL Field' }
        valid_value = 'https://www.example.com'

        post "/support/v2/catalog/items/#{item.display_id}/service_request",
             params: {
               requested_item_values: {
                 item.display_id => {
                   item_id: item.id,
                   selected: true,
                   requested_item_value_attributes: { field_obj.name => valid_value }
                 }
               },
               br_non_mandated_bundle_ids: '',
               requester_email: user.email,
               requested_for: user.email,
               requested_for_id: ''
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:created)
        json = parsed_response
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: json['id'])
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item.custom_field_values[field_obj.name]).to eq(valid_value)
      end

      it 'Verify URL field rejects invalid input', testID: %w[61798886 61798906] do
        make_account_current
        visibility = ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
        item = create_service_item(
          category.id,
          visibility: visibility,
          workspace_id: Workspace.primary_workspace_display_id,
          applicable_to_workspace_ids: [Workspace.primary_workspace_display_id]
        )
        url_field = get_field(type: :custom_url, label: 'URL Field', name: "cf_url_#{@account.id}")
        url_field[:field_options][:validation_constraint] = '^https?://.+'
        url_field[:field_options][:validation_error_message] = 'Enter a valid URL'
        url_field[:field_options][:validation_type] = 'regex'
        item.fields = [url_field]
        item.save!
        item.reload
        field_obj = item.flat_fields.find { |f| f.label == 'URL Field' }
        invalid_value = 'invalid-url'

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [{ 'result' => false }]
        )

        post "/support/v2/catalog/items/#{item.display_id}/service_request",
             params: {
               requested_item_values: {
                 item.display_id => {
                   item_id: item.id,
                   selected: true,
                   requested_item_value_attributes: { field_obj.name => invalid_value }
                 }
               },
               br_non_mandated_bundle_ids: '',
               requester_email: user.email,
               requested_for: user.email,
               requested_for_id: ''
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['error']['validation']).to be_present
        error_messages = json['error']['validation'].map { |e| e['message'] }
        expect(error_messages).to include('Enter a valid URL')
      end

      it 'Verify checkbox field accepts valid input', testID: '61798881' do
        make_account_current
        visibility = ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
        item = create_service_item(
          category.id,
          visibility: visibility,
          workspace_id: Workspace.primary_workspace_display_id,
          applicable_to_workspace_ids: [Workspace.primary_workspace_display_id]
        )
        checkbox_field = get_field(type: :custom_checkbox, label: 'Checkbox Field', name: "cf_checkbox_#{@account.id}")
        checkbox_field[:field_options][:validation_constraint] = '^true$'
        checkbox_field[:field_options][:validation_error_message] = 'Checkbox must be checked'
        checkbox_field[:field_options][:validation_type] = 'regex'
        item.fields = [checkbox_field]
        item.save!
        item.reload
        field_obj = item.flat_fields.find { |f| f.label == 'Checkbox Field' }
        valid_value = true

        post "/support/v2/catalog/items/#{item.display_id}/service_request",
             params: {
               requested_item_values: {
                 item.display_id => {
                   item_id: item.id,
                   selected: true,
                   requested_item_value_attributes: { field_obj.name => valid_value }
                 }
               },
               br_non_mandated_bundle_ids: '',
               requester_email: user.email,
               requested_for: user.email,
               requested_for_id: ''
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:created)
        json = parsed_response
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: json['id'])
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item.custom_field_values[field_obj.name]).to eq(valid_value)
      end

      it 'Verify checkbox field rejects invalid input', testID: %w[61798887 61798910] do
        make_account_current
        visibility = ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
        item = create_service_item(
          category.id,
          visibility: visibility,
          workspace_id: Workspace.primary_workspace_display_id,
          applicable_to_workspace_ids: [Workspace.primary_workspace_display_id]
        )
        checkbox_field = get_field(type: :custom_checkbox, label: 'Checkbox Field', name: "cf_checkbox_#{@account.id}")
        checkbox_field[:field_options][:validation_constraint] = '^true$'
        checkbox_field[:field_options][:validation_error_message] = 'Checkbox must be checked'
        checkbox_field[:field_options][:validation_type] = 'regex'
        item.fields = [checkbox_field]
        item.save!
        item.reload
        field_obj = item.flat_fields.find { |f| f.label == 'Checkbox Field' }
        invalid_value = false

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [{ 'result' => false }]
        )

        post "/support/v2/catalog/items/#{item.display_id}/service_request",
             params: {
               requested_item_values: {
                 item.display_id => {
                   item_id: item.id,
                   selected: true,
                   requested_item_value_attributes: { field_obj.name => invalid_value }
                 }
               },
               br_non_mandated_bundle_ids: '',
               requester_email: user.email,
               requested_for: user.email,
               requested_for_id: ''
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['error']['validation']).to be_present
        error_messages = json['error']['validation'].map { |e| e['message'] }
        expect(error_messages).to include('Checkbox must be checked')
      end

      it 'Verify form submission is blocked if at least one field validation fails', testID: '61798889' do
        make_account_current
        visibility = ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
        item = create_service_item(
          category.id,
          visibility: visibility,
          workspace_id: Workspace.primary_workspace_display_id,
          applicable_to_workspace_ids: [Workspace.primary_workspace_display_id]
        )
        text_f = get_field(type: :custom_text, label: 'Text', name: "cf_text_#{@account.id}")
        text_f[:field_options][:validation_constraint] = '{{current_field}} != ""'
        text_f[:field_options][:validation_error_message] = 'Text is required'
        text_f[:field_options][:validation_type] = 'custom'
        number_f = get_field(type: :custom_big_number, label: 'Number', name: "cf_number_#{@account.id}")
        number_f[:field_options][:validation_constraint] = '{{current_field}} >= 1 && {{current_field}} <= 100'
        number_f[:field_options][:validation_error_message] = 'Enter a valid number'
        number_f[:field_options][:validation_type] = 'custom'
        item.fields = [text_f, number_f]
        item.save!
        item.reload

        text_obj = item.flat_fields.find { |f| f.label == 'Text' }
        number_obj = item.flat_fields.find { |f| f.label == 'Number' }

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [{ 'result' => true }, { 'result' => false }]
        )

        post "/support/v2/catalog/items/#{item.display_id}/service_request",
             params: {
               requested_item_values: {
                 item.display_id => {
                   item_id: item.id,
                   selected: true,
                   requested_item_value_attributes: {
                     text_obj.name => 'ValidText',
                     number_obj.name => 150
                   }
                 }
               },
               br_non_mandated_bundle_ids: '',
               requester_email: user.email,
               requested_for: user.email,
               requested_for_id: ''
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['error']['validation']).to be_present
        expect(json['error']['validation'].size).to eq(1)
        error_messages = json['error']['validation'].map { |e| e['message'] }
        expect(error_messages).to include('Enter a valid number')
      end

      it 'Verify validation rule does not execute if at least one of the placeholder fields is empty', testID: '61798890' do
        make_account_current
        visibility = ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
        item = create_service_item(
          category.id,
          visibility: visibility,
          workspace_id: Workspace.primary_workspace_display_id,
          applicable_to_workspace_ids: [Workspace.primary_workspace_display_id]
        )
        main_f = get_field(type: :custom_big_number, label: 'Main Field', name: "cf_main_#{@account.id}")
        main_f[:field_options][:validation_constraint] = '{{cf_main}} + {{cf_placeholder}} > 100'
        main_f[:field_options][:validation_error_message] = 'Sum must be greater than 100'
        main_f[:field_options][:validation_type] = 'custom'
        placeholder_f = get_field(type: :custom_big_number, label: 'Placeholder Field', name: "cf_placeholder_#{@account.id}", required: false)
        placeholder_f[:field_options][:validation_type] = nil
        item.fields = [main_f, placeholder_f]
        item.save!
        item.reload

        main_obj = item.flat_fields.find { |f| f.name.include?('cf_main') }

        post "/support/v2/catalog/items/#{item.display_id}/service_request",
             params: {
               requested_item_values: {
                 item.display_id => {
                   item_id: item.id,
                   selected: true,
                   requested_item_value_attributes: { main_obj.name => 150 }
                 }
               },
               br_non_mandated_bundle_ids: '',
               requester_email: user.email,
               requested_for: user.email,
               requested_for_id: ''
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:created)
        json = parsed_response
        expect(json['id']).to be_present
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: json['id'])
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item.custom_field_values[main_obj.name]).to eq(150)
      end

      it 'Verify form submission is successful when all fields have valid input', testID: '61798903' do
        make_account_current
        visibility = ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
        item = create_service_item(
          category.id,
          visibility: visibility,
          workspace_id: Workspace.primary_workspace_display_id,
          applicable_to_workspace_ids: [Workspace.primary_workspace_display_id]
        )
        text_f = get_field(type: :custom_text, label: 'Text', name: "cf_text_#{@account.id}")
        text_f[:field_options][:validation_constraint] = '{{current_field}} != ""'
        text_f[:field_options][:validation_error_message] = 'Required'
        text_f[:field_options][:validation_type] = 'custom'
        number_f = get_field(type: :custom_big_number, label: 'Number', name: "cf_number_#{@account.id}")
        number_f[:field_options][:validation_constraint] = '{{current_field}} >= 1 && {{current_field}} <= 100'
        number_f[:field_options][:validation_error_message] = 'Between 1 and 100'
        number_f[:field_options][:validation_type] = 'custom'
        decimal_f = get_field(type: :custom_decimal, label: 'Decimal', name: "cf_decimal_#{@account.id}")
        decimal_f[:field_options][:validation_constraint] = '{{current_field}} > 0'
        decimal_f[:field_options][:validation_error_message] = 'Must be positive'
        decimal_f[:field_options][:validation_type] = 'custom'
        date_f = get_field(type: :custom_date_time, label: 'Date', name: "cf_date_#{@account.id}", date_only: true)
        date_f[:field_options][:validation_constraint] = '{{current_field}} != null'
        date_f[:field_options][:validation_error_message] = 'Required'
        date_f[:field_options][:validation_type] = 'custom'
        url_f = get_field(type: :custom_url, label: 'URL', name: "cf_url_#{@account.id}")
        url_f[:field_options][:validation_constraint] = '{{current_field}} != ""'
        url_f[:field_options][:validation_error_message] = 'Required'
        url_f[:field_options][:validation_type] = 'custom'
        checkbox_f = get_field(type: :custom_checkbox, label: 'Checkbox', name: "cf_checkbox_#{@account.id}")
        checkbox_f[:field_options][:validation_constraint] = '{{current_field}} == true'
        checkbox_f[:field_options][:validation_error_message] = 'Must be checked'
        checkbox_f[:field_options][:validation_type] = 'custom'
        item.fields = [text_f, number_f, decimal_f, date_f, url_f, checkbox_f]
        item.save!
        item.reload

        text_obj = item.flat_fields.find { |f| f.label == 'Text' }
        number_obj = item.flat_fields.find { |f| f.label == 'Number' }
        decimal_obj = item.flat_fields.find { |f| f.label == 'Decimal' }
        date_obj = item.flat_fields.find { |f| f.label == 'Date' }
        url_obj = item.flat_fields.find { |f| f.label == 'URL' }
        checkbox_obj = item.flat_fields.find { |f| f.label == 'Checkbox' }

        post "/support/v2/catalog/items/#{item.display_id}/service_request",
             params: {
               requested_item_values: {
                 item.display_id => {
                   item_id: item.id,
                   selected: true,
                   requested_item_value_attributes: {
                     text_obj.name => 'ValidText',
                     number_obj.name => 50,
                     decimal_obj.name => 99.9,
                     date_obj.name => '2023-10-15',
                     url_obj.name => 'https://www.example.com',
                     checkbox_obj.name => true
                   }
                 }
               },
               br_non_mandated_bundle_ids: '',
               requester_email: user.email,
               requested_for: user.email,
               requested_for_id: ''
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:created)
        json = parsed_response
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: json['id'])
        requested_item = ticket.requested_catalog_items.first
        values = requested_item.custom_field_values
        expect(values[text_obj.name]).to eq('ValidText')
        expect(values[number_obj.name]).to eq(50)
        expect(values[decimal_obj.name]).to eq(99.9)
        expect(values[date_obj.name]).to be_present
        expect(values[url_obj.name]).to eq('https://www.example.com')
        expect(values[checkbox_obj.name]).to eq(true)
      end

      it 'Verify form submission is blocked when multiple fields have invalid input', testID: %w[61798904 61798917] do
        make_account_current
        visibility = ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
        item = create_service_item(
          category.id,
          visibility: visibility,
          workspace_id: Workspace.primary_workspace_display_id,
          applicable_to_workspace_ids: [Workspace.primary_workspace_display_id]
        )
        text_f = get_field(type: :custom_text, label: 'Text', name: "cf_text_#{@account.id}")
        text_f[:field_options][:validation_constraint] = '{{current_field}} != ""'
        text_f[:field_options][:validation_error_message] = 'Required'
        text_f[:field_options][:validation_type] = 'custom'
        number_f = get_field(type: :custom_big_number, label: 'Number', name: "cf_number_#{@account.id}")
        number_f[:field_options][:validation_constraint] = '{{current_field}} >= 1 && {{current_field}} <= 100'
        number_f[:field_options][:validation_error_message] = 'Enter a valid number'
        number_f[:field_options][:validation_type] = 'custom'
        decimal_f = get_field(type: :custom_decimal, label: 'Decimal', name: "cf_decimal_#{@account.id}")
        decimal_f[:field_options][:validation_constraint] = '{{current_field}} > 0'
        decimal_f[:field_options][:validation_error_message] = 'Enter a valid decimal'
        decimal_f[:field_options][:validation_type] = 'custom'
        item.fields = [text_f, number_f, decimal_f]
        item.save!
        item.reload

        text_obj = item.flat_fields.find { |f| f.label == 'Text' }
        number_obj = item.flat_fields.find { |f| f.label == 'Number' }
        decimal_obj = item.flat_fields.find { |f| f.label == 'Decimal' }

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [
            { 'result' => true },
            { 'result' => false },
            { 'result' => false }
          ]
        )

        post "/support/v2/catalog/items/#{item.display_id}/service_request",
             params: {
               requested_item_values: {
                 item.display_id => {
                   item_id: item.id,
                   selected: true,
                   requested_item_value_attributes: {
                     text_obj.name => 'ValidText',
                     number_obj.name => 150,
                     decimal_obj.name => -1
                   }
                 }
               },
               br_non_mandated_bundle_ids: '',
               requester_email: user.email,
               requested_for: user.email,
               requested_for_id: ''
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['error']['validation']).to be_present
        expect(json['error']['validation'].size).to be >= 2
        error_messages = json['error']['validation'].map { |e| e['message'] }
        expect(error_messages).to include('Enter a valid number')
        expect(error_messages).to include('Enter a valid decimal')
      end

      it 'Verify form submission should not block the user when no value is entered', testID: '61798912' do
        make_account_current
        visibility = ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
        item = create_service_item(
          category.id,
          visibility: visibility,
          workspace_id: Workspace.primary_workspace_display_id,
          applicable_to_workspace_ids: [Workspace.primary_workspace_display_id]
        )
        text_f = get_field(type: :custom_text, label: 'Optional Text', name: "cf_text_#{@account.id}", required: false)
        text_f[:field_options][:validation_constraint] = '{{current_field}} != ""'
        text_f[:field_options][:validation_error_message] = 'Required'
        text_f[:field_options][:validation_type] = 'custom'
        item.fields = [text_f]
        item.save!
        item.reload

        post "/support/v2/catalog/items/#{item.display_id}/service_request",
             params: {
               requested_item_values: {
                 item.display_id => {
                   item_id: item.id,
                   selected: true,
                   requested_item_value_attributes: {}
                 }
               },
               br_non_mandated_bundle_ids: '',
               requester_email: user.email,
               requested_for: user.email,
               requested_for_id: ''
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:created)
      end

      it 'Verify form submission is blocked when a field with regex validation fails', testID: '61798913' do
        make_account_current
        visibility = ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
        item = create_service_item(
          category.id,
          visibility: visibility,
          workspace_id: Workspace.primary_workspace_display_id,
          applicable_to_workspace_ids: [Workspace.primary_workspace_display_id]
        )
        text_f = get_field(type: :custom_text, label: 'Text', name: "cf_text_#{@account.id}")
        text_f[:field_options][:validation_constraint] = '^[A-Za-z]+$'
        text_f[:field_options][:validation_error_message] = 'Enter alphabets only'
        text_f[:field_options][:validation_type] = 'regex'
        item.fields = [text_f]
        item.save!
        item.reload
        field_obj = item.flat_fields.find { |f| f.label == 'Text' }

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [{ 'result' => false }]
        )

        post "/support/v2/catalog/items/#{item.display_id}/service_request",
             params: {
               requested_item_values: {
                 item.display_id => {
                   item_id: item.id,
                   selected: true,
                   requested_item_value_attributes: { field_obj.name => '123' }
                 }
               },
               br_non_mandated_bundle_ids: '',
               requester_email: user.email,
               requested_for: user.email,
               requested_for_id: ''
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['error']['validation']).to be_present
        error_messages = json['error']['validation'].map { |e| e['message'] }
        expect(error_messages).to include('Enter alphabets only')
      end

      it 'Verify form submission is blocked when a field with custom validation fails', testID: '61798914' do
        make_account_current
        visibility = ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
        item = create_service_item(
          category.id,
          visibility: visibility,
          workspace_id: Workspace.primary_workspace_display_id,
          applicable_to_workspace_ids: [Workspace.primary_workspace_display_id]
        )
        text_f = get_field(type: :custom_text, label: 'Text', name: "cf_text_#{@account.id}")
        text_f[:field_options][:validation_constraint] = "regexMatch({{current_field}}, '^.{5,}$')"
        text_f[:field_options][:validation_error_message] = 'Enter a valid value'
        text_f[:field_options][:validation_type] = 'custom'
        item.fields = [text_f]
        item.save!
        item.reload
        field_obj = item.flat_fields.find { |f| f.label == 'Text' }

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [{ 'result' => false }]
        )

        post "/support/v2/catalog/items/#{item.display_id}/service_request",
             params: {
               requested_item_values: {
                 item.display_id => {
                   item_id: item.id,
                   selected: true,
                   requested_item_value_attributes: { field_obj.name => 'ab' }
                 }
               },
               br_non_mandated_bundle_ids: '',
               requester_email: user.email,
               requested_for: user.email,
               requested_for_id: ''
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['error']['validation']).to be_present
        error_messages = json['error']['validation'].map { |e| e['message'] }
        expect(error_messages).to include('Enter a valid value')
      end

      it 'Verify form submission is successful when all fields pass regex validation', testID: '61798915' do
        make_account_current
        visibility = ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
        item = create_service_item(
          category.id,
          visibility: visibility,
          workspace_id: Workspace.primary_workspace_display_id,
          applicable_to_workspace_ids: [Workspace.primary_workspace_display_id]
        )
        text_f = get_field(type: :custom_text, label: 'Text', name: "cf_text_#{@account.id}")
        text_f[:field_options][:validation_constraint] = '^\\w+$'
        text_f[:field_options][:validation_error_message] = 'Invalid'
        text_f[:field_options][:validation_type] = 'regex'
        number_f = get_field(type: :custom_big_number, label: 'Number', name: "cf_number_#{@account.id}")
        number_f[:field_options][:validation_constraint] = '^\\d+$'
        number_f[:field_options][:validation_error_message] = 'Invalid'
        number_f[:field_options][:validation_type] = 'regex'
        item.fields = [text_f, number_f]
        item.save!
        item.reload

        text_obj = item.flat_fields.find { |f| f.label == 'Text' }
        number_obj = item.flat_fields.find { |f| f.label == 'Number' }

        post "/support/v2/catalog/items/#{item.display_id}/service_request",
             params: {
               requested_item_values: {
                 item.display_id => {
                   item_id: item.id,
                   selected: true,
                   requested_item_value_attributes: {
                     text_obj.name => 'ValidText',
                     number_obj.name => 42
                   }
                 }
               },
               br_non_mandated_bundle_ids: '',
               requester_email: user.email,
               requested_for: user.email,
               requested_for_id: ''
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:created)
        json = parsed_response
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: json['id'])
        requested_item = ticket.requested_catalog_items.first
        values = requested_item.custom_field_values
        expect(values[text_obj.name]).to eq('ValidText')
        expect(values[number_obj.name]).to eq(42)
      end

      it 'Verify form submission is successful when all fields pass custom validation', testID: '61798916' do
        make_account_current
        visibility = ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
        item = create_service_item(
          category.id,
          visibility: visibility,
          workspace_id: Workspace.primary_workspace_display_id,
          applicable_to_workspace_ids: [Workspace.primary_workspace_display_id]
        )
        text_f = get_field(type: :custom_text, label: 'Text', name: "cf_text_#{@account.id}")
        text_f[:field_options][:validation_constraint] = '{{current_field}} != ""'
        text_f[:field_options][:validation_error_message] = 'Required'
        text_f[:field_options][:validation_type] = 'custom'
        number_f = get_field(type: :custom_big_number, label: 'Number', name: "cf_number_#{@account.id}")
        number_f[:field_options][:validation_constraint] = '{{current_field}} >= 0'
        number_f[:field_options][:validation_error_message] = 'Must be non-negative'
        number_f[:field_options][:validation_type] = 'custom'
        item.fields = [text_f, number_f]
        item.save!
        item.reload

        text_obj = item.flat_fields.find { |f| f.label == 'Text' }
        number_obj = item.flat_fields.find { |f| f.label == 'Number' }

        post "/support/v2/catalog/items/#{item.display_id}/service_request",
             params: {
               requested_item_values: {
                 item.display_id => {
                   item_id: item.id,
                   selected: true,
                   requested_item_value_attributes: {
                     text_obj.name => 'ValidInput',
                     number_obj.name => 10
                   }
                 }
               },
               br_non_mandated_bundle_ids: '',
               requester_email: user.email,
               requested_for: user.email,
               requested_for_id: ''
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:created)
        json = parsed_response
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: json['id'])
        requested_item = ticket.requested_catalog_items.first
        values = requested_item.custom_field_values
        expect(values[text_obj.name]).to eq('ValidInput')
        expect(values[number_obj.name]).to eq(10)
      end

      it 'Verify Form Submission is Blocked for Invalid Field Data During SR Creation for Shared Fields', testID: '61810336' do
        make_account_current
        workspace = create_workspace(name: "sf_ws_#{@account.id}_#{SecureRandom.hex(4)}", primary: false)
        ref_form = workspace.build_service_catalog_reference_form(name: "sc_ref_#{workspace.display_id}", active: true)
        ref_form.save!

        shared_field_opts = {
          visible_in_portal: true,
          visible_in_agent_portal: true,
          displayed_to_requester: true,
          requester_can_edit: true,
          validation_type: 'regex',
          validation_constraint: '^[^@]+@[^@]+\\.[^@]+$',
          validation_error_message: 'Enter a valid email ID'
        }
        shared_field = ref_form.create_field(
          type: 1001,
          label: 'Email',
          required: false,
          field_options: shared_field_opts
        )
        expect(shared_field.errors).to be_empty

        visibility = ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
        item = create_service_item(
          category.id,
          visibility: visibility,
          workspace_id: workspace.display_id,
          applicable_to_workspace_ids: [workspace.display_id]
        )
        link_field_hash = ReferenceForm::FieldBlueprint.render_as_hash(shared_field, view: :link_hash, form: ref_form)
        item.create_field(link_field_hash)
        item.save!
        item.reload

        field_obj = item.flat_fields.find { |f| f.reference&.dig('field_id')&.to_s == shared_field.id.to_s }
        expect(field_obj).to be_present

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [{ 'result' => false }]
        )

        post "/support/v2/catalog/items/#{item.display_id}/service_request",
             params: {
               requested_item_values: {
                 item.display_id => {
                   item_id: item.id,
                   selected: true,
                   requested_item_value_attributes: { field_obj.name => 'invalid-email' }
                 }
               },
               br_non_mandated_bundle_ids: '',
               requester_email: user.email,
               requested_for: user.email,
               requested_for_id: ''
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['error']['validation']).to be_present
        error_messages = json['error']['validation'].map { |e| e['message'] }
        expect(error_messages).to include('Enter a valid email ID')

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [{ 'result' => true }]
        )

        post "/support/v2/catalog/items/#{item.display_id}/service_request",
             params: {
               requested_item_values: {
                 item.display_id => {
                   item_id: item.id,
                   selected: true,
                   requested_item_value_attributes: { field_obj.name => 'valid.email@example.com' }
                 }
               },
               br_non_mandated_bundle_ids: '',
               requester_email: user.email,
               requested_for: user.email,
               requested_for_id: ''
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:created)
        json = parsed_response
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: json['id'])
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item.custom_field_values[field_obj.name]).to eq('valid.email@example.com')
      end

      context '# bundle items' do
        it 'Validate Custom Field While Creating Bundle Item in SR', testID: '61810337' do
          make_account_current
          visibility = ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
          child_item = create_service_item(category.id, visibility: visibility)
          cf = get_field(type: :custom_text, label: 'Email', name: "cf_email_#{@account.id}")
          cf[:field_options][:validation_type] = 'regex'
          cf[:field_options][:validation_constraint] = '^[^@]+@[^@]+\\.[^@]+$'
          cf[:field_options][:validation_error_message] = 'Enter a valid email ID'
          child_item.fields = [cf]
          child_item.save!
          child_item.reload

          parent_item = create_service_item(category.id, visibility: visibility)
          pf = get_field(type: :custom_text, label: 'Note', name: "cf_note_#{@account.id}", required: false)
          pf[:field_options][:validation_type] = 'custom'
          pf[:field_options][:validation_constraint] = '{{current_field}} != ""'
          pf[:field_options][:validation_error_message] = 'Required'
          parent_item.fields = [pf]
          parent_item.save!
          parent_item.reload

          make_item_as_bundle_item(parent_item, child_item)

          child_field = child_item.flat_fields.find { |f| f.label == 'Email' }
          parent_field = parent_item.flat_fields.find { |f| f.label == 'Note' }

          allow(ExpressionEvaluationService).to receive(:call).and_return(
            { success: true, results: [{ 'result' => true }] },
            { success: true, results: [{ 'result' => false }] }
          )

          post "/support/v2/catalog/items/#{parent_item.display_id}/service_request",
               params: {
                 requested_item_values: {
                   parent_item.display_id => {
                     item_id: parent_item.id,
                     selected: true,
                     requested_item_value_attributes: { parent_field.name => 'Valid note' }
                   },
                   child_item.display_id => {
                     item_id: child_item.id,
                     selected: true,
                     requested_item_value_attributes: { child_field.name => 'invalid-email' }
                   }
                 },
                 br_non_mandated_bundle_ids: '',
                 requester_email: user.email,
                 requested_for: user.email,
                 requested_for_id: ''
               }.to_json,
               headers: headers

          expect(response).to have_http_status(:unprocessable_entity)
          json = parsed_response
          expect(json['error']['validation']).to be_present
          error_messages = json['error']['validation'].map { |e| e['message'] }
          expect(error_messages).to include('Enter a valid email ID')
        end

        it 'Validate Shared Field While Creating Bundle Item in SR', testID: '61810338' do
          make_account_current
          workspace = create_workspace(name: "sf_ws_#{@account.id}_#{SecureRandom.hex(4)}", primary: false)
          ref_form = workspace.build_service_catalog_reference_form(name: "sc_ref_#{workspace.display_id}", active: true)
          ref_form.save!

          shared_field_opts = {
            visible_in_portal: true,
            visible_in_agent_portal: true,
            displayed_to_requester: true,
            requester_can_edit: true,
            validation_type: 'regex',
            validation_constraint: '^[^@]+@[^@]+\\.[^@]+$',
            validation_error_message: 'Enter a valid email ID'
          }
          shared_field = ref_form.create_field(type: 1001, label: 'Email', required: false, field_options: shared_field_opts)
          expect(shared_field.errors).to be_empty

          visibility = ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
          child_item = create_service_item(category.id, visibility: visibility, workspace_id: workspace.display_id, applicable_to_workspace_ids: [workspace.display_id])
          link_hash = ReferenceForm::FieldBlueprint.render_as_hash(shared_field, view: :link_hash, form: ref_form)
          child_item.create_field(link_hash)
          child_item.save!
          child_item.reload

          parent_item = create_service_item(category.id, visibility: visibility, workspace_id: workspace.display_id, applicable_to_workspace_ids: [workspace.display_id])
          make_item_as_bundle_item(parent_item, child_item)

          child_field = child_item.flat_fields.find { |f| f.reference&.dig('field_id')&.to_s == shared_field.id.to_s }
          expect(child_field).to be_present

          allow(ExpressionEvaluationService).to receive(:call).and_return(
            success: true,
            results: [{ 'result' => false }]
          )

          post "/support/v2/catalog/items/#{parent_item.display_id}/service_request",
               params: {
                 requested_item_values: {
                   parent_item.display_id => { item_id: parent_item.id, selected: true, requested_item_value_attributes: {} },
                   child_item.display_id => {
                     item_id: child_item.id,
                     selected: true,
                     requested_item_value_attributes: { child_field.name => 'invalid-email' }
                   }
                 },
                 br_non_mandated_bundle_ids: '',
                 requester_email: user.email,
                 requested_for: user.email,
                 requested_for_id: ''
               }.to_json,
               headers: headers

          expect(response).to have_http_status(:unprocessable_entity)
          json = parsed_response
          expect(json['error']['validation']).to be_present
          error_messages = json['error']['validation'].map { |e| e['message'] }
          expect(error_messages).to include('Enter a valid email ID')
        end

        it 'Validate Validation Trigger When Multiple Bundle Items Exist', testID: '61810341' do
          make_account_current
          visibility = ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
          child_a = create_service_item(category.id, visibility: visibility)
          ca_f = get_field(type: :custom_text, label: 'Email A', name: "cf_a_#{@account.id}")
          ca_f[:field_options][:validation_type] = 'regex'
          ca_f[:field_options][:validation_constraint] = '^[^@]+@[^@]+\\.[^@]+$'
          ca_f[:field_options][:validation_error_message] = 'Enter a valid email'
          child_a.fields = [ca_f]
          child_a.save!
          child_a.reload

          child_c = create_service_item(category.id, visibility: visibility)
          cc_f = get_field(type: :custom_text, label: 'Email C', name: "cf_c_#{@account.id}")
          cc_f[:field_options][:validation_type] = 'regex'
          cc_f[:field_options][:validation_constraint] = '^[^@]+@[^@]+\\.[^@]+$'
          cc_f[:field_options][:validation_error_message] = 'Enter a valid email'
          child_c.fields = [cc_f]
          child_c.save!
          child_c.reload

          parent_item = create_service_item(category.id, visibility: visibility)
          parent_item.item_mappings_attributes = {
            child_a.id.to_s => { 'additional_item_id' => child_a.id.to_s, 'mandatory' => true },
            child_c.id.to_s => { 'additional_item_id' => child_c.id.to_s, 'mandatory' => true }
          }
          parent_item.package = true
          parent_item.save!

          ca_field = child_a.flat_fields.find { |f| f.label == 'Email A' }
          cc_field = child_c.flat_fields.find { |f| f.label == 'Email C' }

          allow(ExpressionEvaluationService).to receive(:call).and_return(
            { success: true, results: [{ 'result' => false }] },
            { success: true, results: [{ 'result' => false }] }
          )

          post "/support/v2/catalog/items/#{parent_item.display_id}/service_request",
               params: {
                 requested_item_values: {
                   parent_item.display_id => { item_id: parent_item.id, selected: 'true', requested_item_value_attributes: {} },
                   child_a.display_id => { item_id: child_a.id, selected: 'true', requested_item_value_attributes: { ca_field.name => 'bad' } },
                   child_c.display_id => { item_id: child_c.id, selected: 'true', requested_item_value_attributes: { cc_field.name => 'bad' } }
                 },
                 br_non_mandated_bundle_ids: '',
                 requester_email: user.email,
                 requested_for: user.email,
                 requested_for_id: ''
               }.to_json,
               headers: headers

          expect(response).to have_http_status(:unprocessable_entity)
          json = parsed_response
          expect(json['error']['validation']).to be_present
          error_messages = json['error']['validation'].map { |e| e['message'] }
          expect(error_messages).to include('Enter a valid email')
          expect(json['error']['validation'].size).to be >= 2
        end

        it 'Verify Validation Triggers in Parent Item but Fails in Bundle Child Item', testID: '61810342' do
          make_account_current
          visibility = ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
          child_item = create_service_item(category.id, visibility: visibility)
          cf = get_field(type: :custom_text, label: 'Email Address', name: "cf_child_email_#{@account.id}")
          cf[:field_options][:validation_type] = 'regex'
          cf[:field_options][:validation_constraint] = '^[^@]+@[^@]+\\.[^@]+$'
          cf[:field_options][:validation_error_message] = 'Enter a valid email ID'
          child_item.fields = [cf]
          child_item.save!
          child_item.reload

          parent_item = create_service_item(category.id, visibility: visibility)
          pf = get_field(type: :custom_text, label: 'Employee Email', name: "cf_parent_email_#{@account.id}")
          pf[:field_options][:validation_type] = 'regex'
          pf[:field_options][:validation_constraint] = '^[^@]+@[^@]+\\.[^@]+$'
          pf[:field_options][:validation_error_message] = 'Enter a valid email ID'
          parent_item.fields = [pf]
          parent_item.save!
          parent_item.reload

          make_item_as_bundle_item(parent_item, child_item)

          parent_field = parent_item.flat_fields.find { |f| f.label == 'Employee Email' }
          child_field = child_item.flat_fields.find { |f| f.label == 'Email Address' }

          # One return value per ExpressionEvaluationService.call: first for parent item, second for child item
          allow(ExpressionEvaluationService).to receive(:call).and_return(
            { success: true, results: [{ 'result' => false }] },
            { success: true, results: [{ 'result' => false }] }
          )

          post "/support/v2/catalog/items/#{parent_item.display_id}/service_request",
               params: {
                 requested_item_values: {
                   parent_item.display_id => {
                     item_id: parent_item.id,
                     selected: true,
                     requested_item_value_attributes: { parent_field.name => 'invalid-parent' }
                   },
                   child_item.display_id => {
                     item_id: child_item.id,
                     selected: true,
                     requested_item_value_attributes: { child_field.name => 'invalid-child' }
                   }
                 },
                 br_non_mandated_bundle_ids: '',
                 requester_email: user.email,
                 requested_for: user.email,
                 requested_for_id: ''
               }.to_json,
               headers: headers

          expect(response).to have_http_status(:unprocessable_entity)
          json = parsed_response
          expect(json['error']['validation']).to be_present
          error_messages = json['error']['validation'].map { |e| e['message'] }
          expect(error_messages).to include('Enter a valid email ID')
          expect(json['error']['validation'].size).to be >= 2
        end
      end
    end
  end

  describe 'GET /support/v2/tickets/:ticket_id' do
    context '# rich text field' do
      before do
        enable_feature(:rte_fields)
        enable_flag(:itsm_sr_new_fields)
        Account.current.enable_support_v2
        allow(AssetHelper).to receive(:cdn_url).and_return('image.png')
      end

      after do
        make_account_current
        disable_feature(:rte_fields)
        clear_flag(:itsm_sr_new_fields)
        Account.current.disable_support_v2
      end

      let(:requested_item_with_rte_field) { create_service_item_with_rte_field(category.id) }

      let(:rte_field) { requested_item_with_rte_field.flat_fields.first }
      let(:service_request) { create_service_request(requester_id: user.id) }
      let(:requested_item) { create_catalog_requested_item(service_request.id, requested_item_with_rte_field.id, 1) }
      let(:test_content) { '<p>Test Rich Text Field</p>' }
      let(:max_content) do
        html_tags_length = '<p></p>'.length
        content_length = ApiConstants::MAX_RTE_LENGTH_TEXT - html_tags_length
        '<p>' + ('a' * content_length) + '</p>'
      end

      before do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        requested_item.requested_item_value_attributes = { rte_field.name => test_content }
        requested_item.save!
      end

      it 'returns requested item rich text field content in ticket show response' do
        get "/support/v2/tickets/#{service_request.display_id}", headers: headers
        expect(response).to have_http_status(:ok)
        json = parsed_response

        requested_catalog_items = json.dig('ticket', 'requested_catalog_items')
        expect(requested_catalog_items).to be_present

        ri = requested_catalog_items.find { |x| x['id'].to_i == requested_item.id }
        expect(ri).to be_present

        rte_field_in_response = ri['fields'].find { |f| f['name'] == rte_field.name }
        expect(rte_field_in_response).to be_present
        expect(rte_field_in_response['value']).to eq(test_content)
      end

      it 'returns full max-size rich text field content in ticket show response' do
        expect(max_content.length).to eq(ApiConstants::MAX_RTE_LENGTH_TEXT)
        requested_item.requested_item_value_attributes = { rte_field.name => max_content }
        requested_item.save!

        get "/support/v2/tickets/#{service_request.display_id}", headers: headers
        expect(response).to have_http_status(:ok)
        json = parsed_response

        requested_catalog_items = json.dig('ticket', 'requested_catalog_items')
        ri = requested_catalog_items.find { |x| x['id'].to_i == requested_item.id }
        rte_field_in_response = ri['fields'].find { |f| f['name'] == rte_field.name }
        expect(rte_field_in_response['value']).to eq(max_content)
        expect(rte_field_in_response['value'].length).to eq(ApiConstants::MAX_RTE_LENGTH_TEXT)
      end
    end

    context '# attachment field' do
      before do
        enable_feature(:formula_attachment_fields)
        enable_flag(:itsm_sr_new_fields)
        Account.current.enable_support_v2
        allow(AssetHelper).to receive(:cdn_url).and_return('image.png')
        headers['HTTP_COOKIE'] = generate_cookie(user)
      end

      after do
        make_account_current
        disable_feature(:formula_attachment_fields)
        clear_flag(:itsm_sr_new_fields)
        Account.current.disable_support_v2
      end

      it 'shows pre-uploaded field attachments in ticket show response', testID: %w(61783228) do
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3)
        field = item.flat_fields.find(&:attachment_field?)
        service_request = create_service_request(requester_id: user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)

        pre = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'Catalog::RequestedItem')
        pre.update!(attachable_id: requested_item.id, parent_type: field.column_name)

        get "/support/v2/tickets/#{service_request.display_id}", headers: headers
        expect(response).to have_http_status(:ok)
        json = parsed_response

        requested_catalog_items = json.dig('ticket', 'requested_catalog_items')
        ri = requested_catalog_items.find { |x| x['id'].to_i == requested_item.id }
        expect(ri).to be_present

        field_in_response = ri['fields'].find { |f| f['name'] == field.name }
        expect(field_in_response).to be_present
        expect(field_in_response['value']).to be_an(Array)
        expect(field_in_response['value'].map { |h| h['id'] }).to include(pre.id)
      end

      it 'hides attachment field from ticket show when not displayed_to_requester', testID: '61783231' do
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3)
        field = item.flat_fields.find(&:attachment_field?)
        service_request = create_service_request(requester_id: user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)

        # Admin hides the field in requester portal
        field.field_options['displayed_to_requester'] = 'false'
        item.save!
        item.reload
        field = item.flat_fields.find(&:attachment_field?)

        pre = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'Catalog::RequestedItem')
        pre.update!(attachable_id: requested_item.id, parent_type: field.column_name)

        get "/support/v2/tickets/#{service_request.display_id}", headers: headers
        expect(response).to have_http_status(:ok)
        json = parsed_response

        requested_catalog_items = json.dig('ticket', 'requested_catalog_items')
        ri = requested_catalog_items.find { |x| x['id'].to_i == requested_item.id }
        expect(ri).to be_present
        expect(ri['fields'].any? { |f| f['name'] == field.name }).to be false
      end

      it 'returns empty value for empty attachment field on ticket show', testID: '61783243' do
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3)
        field = item.flat_fields.find(&:attachment_field?)
        service_request = create_service_request(requester_id: user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)

        get "/support/v2/tickets/#{service_request.display_id}", headers: headers
        expect(response).to have_http_status(:ok)
        json = parsed_response

        requested_catalog_items = json.dig('ticket', 'requested_catalog_items')
        ri = requested_catalog_items.find { |x| x['id'].to_i == requested_item.id }
        expect(ri).to be_present
        field_in_response = ri['fields'].find { |f| f['name'] == field.name }
        expect(field_in_response).to be_present
        expect(field_in_response['value']).to eq([])
      end

      it 'shows existing field attachments even if allowed file types change later', testID: 'test' do
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, allowed_file_types: %w(.jpg).to_json)
        field = item.flat_fields.find(&:attachment_field?)
        service_request = create_service_request(requester_id: user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)

        jpg = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'Catalog::RequestedItem')
        jpg.update!(attachable_id: requested_item.id, parent_type: field.column_name)

        # Admin changes allowed file types to .pdf (existing .jpg should still appear)
        field.field_options['allowed_file_types'] = %w(.pdf).to_json
        item.save!
        item.reload
        field = item.flat_fields.find(&:attachment_field?)

        get "/support/v2/tickets/#{service_request.display_id}", headers: headers
        expect(response).to have_http_status(:ok)
        json = parsed_response

        requested_catalog_items = json.dig('ticket', 'requested_catalog_items')
        ri = requested_catalog_items.find { |x| x['id'].to_i == requested_item.id }
        expect(ri).to be_present

        field_in_response = ri['fields'].find { |f| f['name'] == field.name }
        expect(field_in_response).to be_present
        expect(field_in_response['value'].map { |h| h['id'] }).to include(jpg.id)
      end
    end
  end

  describe 'GET /support/v2/tickets/:ticket_id/requested_items/:requested_item_id/edit' do
    context '# rich text field' do
      before do
        enable_feature(:rte_fields)
        enable_flag(:itsm_sr_new_fields)
        Account.current.enable_support_v2
        allow(AssetHelper).to receive(:cdn_url).and_return('image.png')
      end

      after do
        make_account_current
        disable_feature(:rte_fields)
        clear_flag(:itsm_sr_new_fields)
        Account.current.disable_support_v2
      end

      let(:requested_item_with_rte_field) { create_service_item_with_rte_field(category.id) }

      let(:rte_field) { requested_item_with_rte_field.flat_fields.first }
      let(:service_request) { create_service_request(requester_id: user.id) }
      let(:requested_item) { create_catalog_requested_item(service_request.id, requested_item_with_rte_field.id, 1) }
      let(:test_content) { '<p>Test Rich Text Field</p>' }
      let(:max_content) do
        html_tags_length = '<p></p>'.length
        content_length = ApiConstants::MAX_RTE_LENGTH_TEXT - html_tags_length
        '<p>' + ('a' * content_length) + '</p>'
      end

      before do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        requested_item.requested_item_value_attributes = { rte_field.name => test_content }
        requested_item.save!
      end

      it 'returns rich text field content in the edit API response' do
        get "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}/edit", headers: headers
        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json['requested_item']['custom_fields'][rte_field.api_name]).to eq(test_content)
      end

      it 'returns full max-size rich text field content in the edit API response' do
        expect(max_content.length).to eq(ApiConstants::MAX_RTE_LENGTH_TEXT)
        requested_item.requested_item_value_attributes = { rte_field.name => max_content }
        requested_item.save!

        get "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}/edit", headers: headers
        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json['requested_item']['custom_fields'][rte_field.api_name]).to eq(max_content)
        expect(json['requested_item']['custom_fields'][rte_field.api_name].length).to eq(ApiConstants::MAX_RTE_LENGTH_TEXT)
      end
    end

    context '# attachment field' do
      before do
        enable_feature(:formula_attachment_fields)
        enable_flag(:itsm_sr_new_fields)
        Account.current.enable_support_v2
        allow(AssetHelper).to receive(:cdn_url).and_return('image.png')
      end

      after do
        make_account_current
        disable_feature(:formula_attachment_fields)
        clear_flag(:itsm_sr_new_fields)
        Account.current.disable_support_v2
      end

      it '[Edit GET] keeps pre-uploaded files intact on edit form', testID: %w(61783228 61783241) do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3)
        field = item.flat_fields.find(&:attachment_field?)
        service_request = create_service_request(requester_id: user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        # Associate pre-uploaded attachment to requested item
        pre = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'Catalog::RequestedItem')
        pre.update!(attachable_id: requested_item.id, parent_type: field.column_name)

        get "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}/edit", headers: headers
        expect(response).to have_http_status(:ok)
        json = parsed_response
        cf = json['requested_item']['custom_fields'][field.api_name]
        expect(cf).to be_an(Array)
        ids = cf.map { |h| h['id'] }
        expect(ids).to include(pre.id)
      end

      it '[Edit GET] shows existing attachments even if allowed file types change later', testID: 'test' do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, allowed_file_types: %w(.jpg).to_json)
        field = item.flat_fields.find(&:attachment_field?)
        service_request = create_service_request(requester_id: user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        jpg = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'Catalog::RequestedItem')
        jpg.update!(attachable_id: requested_item.id, parent_type: field.column_name)
        # Admin changes allowed file types to .pdf (existing .jpg should still appear)
        field.field_options['allowed_file_types'] = %w(.pdf).to_json
        item.save!
        item.reload

        get "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}/edit", headers: headers
        expect(response).to have_http_status(:ok)
        json = parsed_response
        cf = json['requested_item']['custom_fields'][field.api_name]
        expect(cf.map { |h| h['id'] }).to include(jpg.id)
      end
    end
  end

  describe 'PUT /support/v2/tickets/:ticket_id/requested_items/:requested_item_id' do
    context '# rich text field' do
      before do
        enable_feature(:rte_fields)
        enable_flag(:itsm_sr_new_fields)
        Account.current.enable_support_v2
        allow(AssetHelper).to receive(:cdn_url).and_return('image.png')
      end

      after do
        make_account_current
        disable_feature(:rte_fields)
        clear_flag(:itsm_sr_new_fields)
        Account.current.disable_support_v2
      end

      let(:requested_item_with_rte_field) { create_service_item_with_rte_field(category.id) }

      context 'with standard RTE field setup' do
        let(:rte_field) { requested_item_with_rte_field.flat_fields.first }
        let(:service_request) { create_service_request(requester_id: user.id) }
        let(:requested_item) { create_catalog_requested_item(service_request.id, requested_item_with_rte_field.id, 1) }
        let(:initial_content) { '<p>Initial content</p>' }

        before do
          headers['HTTP_COOKIE'] = generate_cookie(user)
          requested_item.requested_item_value_attributes = { rte_field.name => initial_content }
          requested_item.save!
        end

        it 'Verify RTE fields handle emojis', testID: '61774502' do
          headers['HTTP_COOKIE'] = generate_cookie(user)
          test_content = '<p>Emojis: 😀 😃 😄 😁 😆 😅 😂 🤣 😊 😇</p>'
          put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
              params: {
                requested_item: {
                  custom_fields: {
                    "#{rte_field.api_name}": test_content
                  }
                }
              }.to_json,
              headers: headers
          expect(response).to have_http_status(:ok)
          json = parsed_response
          expect(json['custom_fields'][rte_field.api_name]).to eq(test_content)
        end

        it 'Verify RTE fields handle special characters', testID: '61774501' do
          headers['HTTP_COOKIE'] = generate_cookie(user)
          test_content = '<p>Special chars: !@#$%^&*()_+-=[]{}|;:\'",.<>/?`~</p>'
          put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
              params: {
                requested_item: {
                  custom_fields: {
                    "#{rte_field.api_name}": test_content
                  }
                }
              }.to_json,
              headers: headers
          expect(response).to have_http_status(:ok)
          json = parsed_response
          expect(json['custom_fields'][rte_field.api_name]).to eq(::Helpdesk::HtmlSanitizer.clean(test_content))
        end

        it 'Verify submission validates and saves RTE data within standard form submission time', testID: '61774480' do
          headers['HTTP_COOKIE'] = generate_cookie(user)
          test_content = '<p>Test Rich Text Field Content</p>'
          start_time = Time.zone.now
          put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
              params: {
                requested_item: {
                  custom_fields: {
                    "#{rte_field.api_name}": test_content
                  }
                }
              }.to_json,
              headers: headers
          elapsed_time = Time.zone.now - start_time
          expect(response).to have_http_status(:ok)
          expect(elapsed_time).to be < 3 # seconds
          json = parsed_response
          expect(json['custom_fields'][rte_field.api_name]).to eq(test_content)
        end

        it 'Verify that rich content copied from external apps is sanitized and retains supported formatting', testID: '61774473' do
          headers['HTTP_COOKIE'] = generate_cookie(user)
          # Simulate content from external apps (Word, Google Docs) with supported formatting
          test_content = '<p><strong>Bold text</strong> <em>Italic text</em> <u>Underlined</u> <a href="example.com">Link</a></p><p><span style="color: rgb(255, 0, 0);">Colored text</span></p>'
          put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
              params: {
                requested_item: {
                  custom_fields: {
                    "#{rte_field.api_name}": test_content
                  }
                }
              }.to_json,
              headers: headers
          expect(response).to have_http_status(:ok)
          json = parsed_response
          expect(json['custom_fields'][rte_field.api_name]).to eq(::Helpdesk::HtmlSanitizer.clean(test_content))
        end

        it 'Verify that a validation error is shown if RTE content exceeds the character limit', testID: '61774465' do
          headers['HTTP_COOKIE'] = generate_cookie(user)
          test_content = 'a' * (ApiConstants::MAX_RTE_LENGTH_TEXT + 1)
          put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
              params: {
                requested_item: {
                  custom_fields: {
                    "#{rte_field.api_name}": test_content
                  }
                }
              }.to_json,
              headers: headers
          expect(response).to have_http_status(:unprocessable_entity)
        end

        it 'Verify that the system prevents XSS attacks', testID: %w(61774492 61774489 61774468 61774467 61774461 61774462) do
          headers['HTTP_COOKIE'] = generate_cookie(user)
          test_content = '<p>Valid HTML</p><script>alert("XSS")</script><style>body { color: red; }</style><iframe src="malicious.html"></iframe>'
          put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
              params: {
                requested_item: {
                  custom_fields: {
                    "#{rte_field.api_name}": test_content
                  }
                }
              }.to_json,
              headers: headers
          expect(response).to have_http_status(:ok)
          json = parsed_response
          saved_content = json['custom_fields'][rte_field.api_name]
          expect(saved_content).to be_present
          expect(saved_content).not_to include('<script>')
          expect(saved_content).not_to include('<style>')
          expect(saved_content).not_to include('<iframe>')
          expect(saved_content).to include('<p>Valid HTML</p>')
        end
      end

      context 'with multiple RTE fields' do
        let(:multi_rte_item) do
          item = create_service_item(category.id)
          item.fields = [
            get_field({ type: :custom_rich_text, label: 'RTE Field 1' }),
            get_field({ type: :custom_rich_text, label: 'RTE Field 2' }),
            get_field({ type: :custom_rich_text, label: 'RTE Field 3' }),
            get_field({ type: :custom_rich_text, label: 'RTE Field 4' }),
            get_field({ type: :custom_rich_text, label: 'RTE Field 5' })
          ]
          item.save!
          item
        end
        let(:rte_fields) { multi_rte_item.flat_fields }
        let(:service_request) { create_service_request(requester_id: user.id) }
        let(:requested_item) { create_catalog_requested_item(service_request.id, multi_rte_item.id, 1) }
        let(:initial_content) { '<p>Initial content</p>' }

        before do
          headers['HTTP_COOKIE'] = generate_cookie(user)
          initial_values = rte_fields.each_with_object({}) { |field, initial_values| initial_values[field.name] = initial_content }
          requested_item.requested_item_value_attributes = initial_values
          requested_item.save!
        end

        it 'Verify that the system handles multiple RTE fields with large content efficiently', testID: '61774491' do
          headers['HTTP_COOKIE'] = generate_cookie(user)
          test_content = '<p>Test content for RTE field</p>'
          custom_fields_params = rte_fields.each_with_object({}) { |field, custom_fields_params| custom_fields_params[field.api_name] = test_content }
          start_time = Time.zone.now
          put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
              params: {
                requested_item: {
                  custom_fields: custom_fields_params
                }
              }.to_json,
              headers: headers
          elapsed_time = Time.zone.now - start_time
          expect(response).to have_http_status(:ok)
          expect(elapsed_time).to be < 4 # seconds
          json = parsed_response
          rte_fields.each { |field| expect(json['custom_fields'][field.api_name]).to eq(test_content) }
          start_time = Time.zone.now
          get "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}/edit",
              headers: headers
          elapsed_time = Time.zone.now - start_time
          expect(response).to have_http_status(:ok)
          expect(elapsed_time).to be < 2 # seconds
        end

        it 'Verify validation message is shown under each RTE field which exceeds size limit' do
          headers['HTTP_COOKIE'] = generate_cookie(user)
          long_content = 'a' * (ApiConstants::MAX_RTE_LENGTH_TEXT + 1)
          put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
              params: {
                requested_item: {
                  custom_fields: {
                    "#{rte_fields[0].api_name}": long_content,
                    "#{rte_fields[1].api_name}": long_content
                  }
                }
              }.to_json,
              headers: headers
          expect(response).to have_http_status(:unprocessable_entity)
        end
      end

      it 'Verify the requester add/edit form saves gracefully with maximum RTE fields each having maximum content size limit (16 MB)', testID: '61774498' do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        max_rte_item = create_service_item(category.id)
        max_rte_item.fields = [
          get_field({ type: :custom_rich_text, label: 'RTE Field 1' }),
          get_field({ type: :custom_rich_text, label: 'RTE Field 2' }),
          get_field({ type: :custom_rich_text, label: 'RTE Field 3' }),
          get_field({ type: :custom_rich_text, label: 'RTE Field 4' }),
          get_field({ type: :custom_rich_text, label: 'RTE Field 5' })
        ]
        max_rte_item.save!
        rte_fields = max_rte_item.flat_fields
        service_request = create_service_request(requester_id: user.id)
        requested_item = create_catalog_requested_item(service_request.id, max_rte_item.id, 1)
        html_tags_length = '<p></p>'.length
        content_length = ApiConstants::MAX_RTE_LENGTH_TEXT - html_tags_length
        max_content = '<p>' + ('a' * content_length) + '</p>'
        expect(max_content.length).to eq(ApiConstants::MAX_RTE_LENGTH_TEXT)
        initial_values = rte_fields.each_with_object({}) { |field, initial_values| initial_values[field.name] = '<p>Initial</p>' }
        requested_item.requested_item_value_attributes = initial_values
        requested_item.save!
        custom_fields_params = rte_fields.each_with_object({}) { |field, custom_fields_params| custom_fields_params[field.api_name] = max_content }
        put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              requested_item: {
                custom_fields: custom_fields_params
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
        json = parsed_response
        rte_fields.each { |field| expect(json['custom_fields'][field.api_name]).to eq(max_content) }
      end

      context 'with mandatory RTE field' do
        let(:mandatory_rte_item) do
          item = create_service_item(category.id)
          item.fields = [
            get_field({ type: :custom_rich_text, label: 'Mandatory RTE Field', required: true })
          ]
          item.save!
          item
        end
        let(:rte_field) { mandatory_rte_item.flat_fields.first }
        let(:service_request) { create_service_request(requester_id: user.id) }
        let(:requested_item) { create_catalog_requested_item(service_request.id, mandatory_rte_item.id, 1) }
        let(:initial_content) { '<p>Initial content</p>' }

        before do
          requested_item.requested_item_value_attributes = { rte_field.name => initial_content }
          requested_item.save!
        end

        it 'Verify validation error is shown if required RTE field is left empty on submit' do
          headers['HTTP_COOKIE'] = generate_cookie(user)
          put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
              params: {
                requested_item: {
                  custom_fields: {
                    "#{rte_field.api_name}": ''
                  }
                }
              }.to_json,
              headers: headers
          expect(response).to have_http_status(:unprocessable_entity)
        end

        it 'Verify RTE field honors mandatory property set by admin' do
          headers['HTTP_COOKIE'] = generate_cookie(user)
          expect(rte_field.required).to be true
          # Try to clear the mandatory field
          put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
              params: {
                requested_item: {
                  custom_fields: {
                    "#{rte_field.api_name}": ''
                  }
                }
              }.to_json,
              headers: headers
          expect(response).to have_http_status(:unprocessable_entity)
          valid_content = '<p>Valid mandatory content</p>'
          put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
              params: {
                requested_item: {
                  custom_fields: {
                    "#{rte_field.api_name}": valid_content
                  }
                }
              }.to_json,
              headers: headers
          expect(response).to have_http_status(:ok)
          json = parsed_response
          expect(json['custom_fields'][rte_field.api_name]).to eq(valid_content)
        end

        it 'Verify that an RTE field with only an embedded image and no text is accepted as not empty', testID: '61774472' do
          headers['HTTP_COOKIE'] = generate_cookie(user)
          image_only_html = '<p><img src="image.png" /></p>'

          put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
              params: {
                requested_item: {
                  custom_fields: {
                    "#{rte_field.api_name}": image_only_html
                  }
                }
              }.to_json,
              headers: headers

          expect(response).to have_http_status(:ok)
          json = parsed_response
          expect(json['custom_fields'][rte_field.api_name]).to eq(::Helpdesk::HtmlSanitizer.clean(image_only_html))
        end
      end
    end

    context '# attachment field' do
      before do
        enable_feature(:formula_attachment_fields)
        enable_flag(:itsm_sr_new_fields)
        Account.current.enable_support_v2
        allow(AssetHelper).to receive(:cdn_url).and_return('image.png')
        headers['HTTP_COOKIE'] = generate_cookie(user)
        stub_attachment_virus_check
      end

      after do
        make_account_current
        disable_feature(:formula_attachment_fields)
        clear_flag(:itsm_sr_new_fields)
        Account.current.disable_support_v2
      end

      it 'updates requested item by adding standalone attachments to the attachment field', testID: %w(61783242 61783268) do
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, allowed_file_types: %w(.jpg .png).to_json)
        # Seed a requested item without attachments
        service_request = create_service_request(requester_id: user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        field = item.flat_fields.find(&:attachment_field?)
        # Attach two files
        attachment_one = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        attachment_two = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              requested_item: {
                custom_fields: {
                  "#{field.api_name}": [attachment_one.id, attachment_two.id]
                }
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
        make_account_current
        ri = Account.current.requested_catalog_items.find(requested_item.id)
        saved = ri.field_attachments.where(parent_type: field.column_name)
        expect(saved.ids).to match_array([attachment_one.id, attachment_two.id])
      end

      it 'returns validation error when required attachment field is cleared' do
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, required: true)
        service_request = create_service_request(requester_id: user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        field = item.flat_fields.find(&:attachment_field?)
        put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              requested_item: {
                custom_fields: {
                  "#{field.api_name}": []
                }
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['error']).to be_present
      end

      it 'rejects attachment with disallowed extension', testID: %w(61783237 61783258) do
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, allowed_file_types: %w(.pdf).to_json)
        service_request = create_service_request(requester_id: user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        field = item.flat_fields.find(&:attachment_field?)
        attachment = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              requested_item: {
                custom_fields: {
                  "#{field.api_name}": [attachment.id]
                }
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['error']).to be_present
      end

      it 'returns validation error when attachment count exceeds max_attachment_limit on requested item edit' do
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 1, required: true)
        service_request = create_service_request(requester_id: user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        field = item.flat_fields.find(&:attachment_field?)

        att_one = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        att_two = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')

        put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              requested_item: {
                custom_fields: {
                  "#{field.api_name}": [att_one.id, att_two.id]
                }
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['error']).to be_present
      end

      it 'returns validation error when default attachments size exceeds max on requested item edit' do
        allow(AccountConstants).to receive(:max_attachment_size_limit).and_return(40)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, attachment_visibility: true)
        service_request = create_service_request(requester_id: user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        field = item.flat_fields.find(&:attachment_field?)
        default_att_one = build_attachment(type: 'UserDraft')
        default_att_two = build_attachment(type: 'UserDraft')
        update_attachment_size(default_att_one, 25 * 1024 * 1024)
        update_attachment_size(default_att_two, 20 * 1024 * 1024)

        put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              attachments: {
                item.display_id => "#{default_att_one.id}, #{default_att_two.id}"
              },
              requested_item: {
                custom_fields: { "#{field.api_name}": [] }
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['error']).to be_present
      end

      it 'returns validation error when custom field attachments size exceeds max on requested item edit' do
        allow(AccountConstants).to receive(:max_attachment_size_limit).and_return(40)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 5)
        service_request = create_service_request(requester_id: user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        field = item.flat_fields.find(&:attachment_field?)
        cf_att_one = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        cf_att_two = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        update_attachment_size(cf_att_one, 30 * 1024 * 1024)
        update_attachment_size(cf_att_two, 15 * 1024 * 1024)

        put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              requested_item: {
                custom_fields: {
                  "#{field.api_name}": [cf_att_one.id, cf_att_two.id]
                }
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['error']).to be_present
      end

      it 'returns validation error when default + custom field attachments size exceeds max on requested item edit' do
        allow(AccountConstants).to receive(:max_attachment_size_limit).and_return(40)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 5, attachment_visibility: true)
        service_request = create_service_request(requester_id: user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        field = item.flat_fields.find(&:attachment_field?)
        default_att_one = build_attachment(type: 'UserDraft')
        update_attachment_size(default_att_one, 30 * 1024 * 1024)
        cf_att = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        update_attachment_size(cf_att, 15 * 1024 * 1024)

        put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              attachments: {
                item.display_id => "#{default_att_one.id}"
              },
              requested_item: {
                custom_fields: {
                  "#{field.api_name}": [cf_att.id]
                }
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['error']).to be_present
      end

      it '[Edit] accepts multiple files up to allowed limit', testID: %w(61783242 61783268 61783262 61783271) do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, allowed_file_types: %w(.jpg .png).to_json)
        service_request = create_service_request(requester_id: user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        field = item.flat_fields.find(&:attachment_field?)
        a1 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        a2 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        a3 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_extension(a3, 'x.png')
        put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { requested_item: { custom_fields: { "#{field.api_name}": [a1.id, a2.id, a3.id] } } }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
        make_account_current
        ri = Account.current.requested_catalog_items.find(requested_item.id)
        saved = ri.field_attachments.where(parent_type: field.column_name)
        expect(saved.ids).to match_array([a1.id, a2.id, a3.id])
      end

      it '[Edit] accepts only allowed file types', testID: %w(61783237 61783258) do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2, allowed_file_types: %w(.jpg .png).to_json)
        service_request = create_service_request(requester_id: user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        field = item.flat_fields.find(&:attachment_field?)
        jpg = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        png = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_extension(png, 'f.png')
        put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { requested_item: { custom_fields: { "#{field.api_name}": [jpg.id, png.id] } } }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
      end

      it '[Edit] honors required property: cannot clear required field, accepts valid', testID: %w(61783233) do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2, required: true)
        service_request = create_service_request(requester_id: user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        field = item.flat_fields.find(&:attachment_field?)
        put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { requested_item: { custom_fields: { "#{field.api_name}": [] } } }.to_json,
            headers: headers
        expect(response).to have_http_status(:unprocessable_entity)
        make_account_current
        a1 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { requested_item: { custom_fields: { "#{field.api_name}": [a1.id] } } }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
      end

      it '[Edit] preserves order of multiple attachment fields in edit form', testID: %w(61783234) do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        item = create_service_item(category.id)
        at1 = get_field({ type: :custom_attachment, label: 'Att 1', max_attachment_limit: 3 })
        at2 = get_field({ type: :custom_attachment, label: 'Att 2', max_attachment_limit: 3 })
        at3 = get_field({ type: :custom_attachment, label: 'Att 3', max_attachment_limit: 3 })
        item.fields = [at1, at2, at3]
        item.save!
        expected_attachment_fields = item.flat_fields.select(&:attachment_field?)
        expected_api_names = expected_attachment_fields.map(&:api_name)
        service_request = create_service_request(requester_id: user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        get "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}/edit", headers: headers
        expect(response).to have_http_status(:ok)
        jr = parsed_response
        expect(jr['requested_item']['custom_fields'].keys).to eq(expected_api_names)
      end

      it '[Edit] shows error when total size exceeds 40 MB', testID: %w(61783239) do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        allow(AccountConstants).to receive(:max_attachment_size_limit).and_return(40)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3)
        service_request = create_service_request(requester_id: user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        field = item.flat_fields.find(&:attachment_field?)
        a1 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_size(a1, 25 * 1024 * 1024)
        a2 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_size(a2, 20 * 1024 * 1024)
        put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { requested_item: { custom_fields: { "#{field.api_name}": [a1.id, a2.id] } } }.to_json,
            headers: headers
        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['error']).to be_present
      end

      it '[Edit] accepts custom extensions when allowed', testID: %w(61783238) do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2, allowed_file_types: %w(.customext).to_json)
        service_request = create_service_request(requester_id: user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        field = item.flat_fields.find(&:attachment_field?)
        att = build_fixture_attachment('/attachment.txt', :attachments, attachable_type: 'UserDraft')
        update_attachment_extension(att, 'data.customext')
        put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { requested_item: { custom_fields: { "#{field.api_name}": [att.id] } } }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
      end

      it '[Edit] validates file count against allowed max', testID: 'test' do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2)
        service_request = create_service_request(requester_id: user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        field = item.flat_fields.find(&:attachment_field?)
        a1 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        a2 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        a3 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { requested_item: { custom_fields: { "#{field.api_name}": [a1.id, a2.id, a3.id] } } }.to_json,
            headers: headers
        expect(response).to have_http_status(:unprocessable_entity)
      end

      it '[Edit] accepts files within total allowed size', testID: 'test' do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        allow(AccountConstants).to receive(:max_attachment_size_limit).and_return(40)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3)
        service_request = create_service_request(requester_id: user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        field = item.flat_fields.find(&:attachment_field?)
        a1 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_size(a1, 10 * 1024 * 1024)
        a2 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_size(a2, 10 * 1024 * 1024)
        a3 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_size(a3, 20 * 1024 * 1024)
        put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { requested_item: { custom_fields: { "#{field.api_name}": [a1.id, a2.id, a3.id] } } }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
      end

      it '[Edit] accepts duplicate file names across files', testID: %w(61783245 61783270) do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2)
        service_request = create_service_request(requester_id: user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        field = item.flat_fields.find(&:attachment_field?)
        a1 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_extension(a1, 'dup.jpg')
        a2 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_extension(a2, 'dup.jpg')
        put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { requested_item: { custom_fields: { "#{field.api_name}": [a1.id, a2.id] } } }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
      end

      it '[Edit] applies new validation when allowed file types change', testID: %w(61783280) do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2, allowed_file_types: %w(.jpg).to_json)
        field = item.flat_fields.find(&:attachment_field?)
        service_request = create_service_request(requester_id: user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        # change to pdf only
        field.field_options['allowed_file_types'] = %w(.pdf).to_json
        item.save!
        a1 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { requested_item: { custom_fields: { "#{field.api_name}": [a1.id] } } }.to_json,
            headers: headers
        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['error']).to be_present
      end

      it '[Edit] validates existing tickets when file limits change', testID: %w(61783280) do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        item = create_service_item(category.id)
        at_field = get_field({ type: :custom_attachment, label: 'Attach', generate_id: :true })
        at_field[:field_options][:max_attachment_limit] = 3
        item.fields = [at_field]
        item.save!
        item.reload
        field = item.flat_fields.find(&:attachment_field?)
        service_request = create_service_request(requester_id: user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        a1 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        a2 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        # change limit to 1 then try to upload 2
        field.field_options['max_attachment_limit'] = 1
        item.save!
        put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { requested_item: { custom_fields: { "#{field.api_name}": [a1.id, a2.id] } } }.to_json,
            headers: headers
        expect(response).to have_http_status(:unprocessable_entity)
      end

      it '[Edit] accepts files with different extensions when allowed', testID: 'test' do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, allowed_file_types: %w(.jpg .png .pdf).to_json)
        field = item.flat_fields.find(&:attachment_field?)
        service_request = create_service_request(requester_id: user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        jpg = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        png = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_extension(png, 'a.png')
        pdf = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_extension(pdf, 'b.pdf')
        put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { requested_item: { custom_fields: { "#{field.api_name}": [jpg.id, png.id, pdf.id] } } }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
      end

      it '[Edit] accepts file of maximum allowed total size (40MB)', testID: 'test' do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        allow(AccountConstants).to receive(:max_attachment_size_limit).and_return(40)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 1)
        field = item.flat_fields.find(&:attachment_field?)
        service_request = create_service_request(requester_id: user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        big = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_size(big, 40 * 1024 * 1024)
        put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { requested_item: { custom_fields: { "#{field.api_name}": [big.id] } } }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
      end

      it '[Edit] accepts files with special characters in name', testID: 'test' do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2)
        field = item.flat_fields.find(&:attachment_field?)
        service_request = create_service_request(requester_id: user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        att = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        update_attachment_extension(att, 'spécial_文件_файл @#&()[]{}!.jpg')
        put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { requested_item: { custom_fields: { "#{field.api_name}": [att.id] } } }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
      end

      it '[Edit] accepts files with spaces in name', testID: 'test' do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2)
        field = item.flat_fields.find(&:attachment_field?)
        service_request = create_service_request(requester_id: user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        att = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_extension(att, 'my file name.jpg')
        put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { requested_item: { custom_fields: { "#{field.api_name}": [att.id] } } }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
      end

      it '[Edit] accepts files with long names', testID: 'test' do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2)
        field = item.flat_fields.find(&:attachment_field?)
        service_request = create_service_request(requester_id: user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        long_name = ('a' * 170) + '.jpg'
        att = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_extension(att, long_name)
        put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { requested_item: { custom_fields: { "#{field.api_name}": [att.id] } } }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
      end

      it '[Edit] accepts .zip files when allowed (compressed upload)', testID: 'test' do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 1, allowed_file_types: %w(.zip).to_json)
        field = item.flat_fields.find(&:attachment_field?)
        service_request = create_service_request(requester_id: user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        zip = build_fixture_attachment('/attachment.txt', :attachments, attachable_type: 'UserDraft'); update_attachment_extension(zip, 'archive.zip')
        put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { requested_item: { custom_fields: { "#{field.api_name}": [zip.id] } } }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
      end

      it '[Edit] accepts .txt files when allowed (decompressed upload)', testID: 'test' do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 1, allowed_file_types: %w(.txt).to_json)
        field = item.flat_fields.find(&:attachment_field?)
        service_request = create_service_request(requester_id: user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        txt = build_fixture_attachment('/attachment.txt', :attachments, attachable_type: 'UserDraft'); update_attachment_extension(txt, 'readme.txt')
        put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { requested_item: { custom_fields: { "#{field.api_name}": [txt.id] } } }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
      end

      it '[Edit] uses 40MB total size limit when attachment_40mb_limit flag is disabled', testID: 'test' do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        clear_flag(:attachment_40mb_limit)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2)
        field = item.flat_fields.find(&:attachment_field?)
        service_request = create_service_request(requester_id: user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        a1 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_size(a1, 21 * 1024 * 1024)
        a2 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_size(a2, 20 * 1024 * 1024)
        put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { requested_item: { custom_fields: { "#{field.api_name}": [a1.id, a2.id] } } }.to_json,
            headers: headers
        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['error']).to be_present
      end

      it '[Edit] attachment field validations work in section fields too', testID: 'test' do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        section_item = create_service_item(category.id)
        section_dropdown = get_field({ type: :custom_dropdown, generate_id: :true })
        section_dropdown[:field_options][:isSection] = true
        section_dropdown[:field_options][:section_info] = []
        section_dropdown[:fields] = []
        at_field_in_section = get_field({ type: :custom_attachment, generate_id: :true, max_attachment_limit: 3 })
        at_field_in_section[:field_options][:allowed_file_types] = %w(.jpg).to_json
        section_dropdown[:fields] << at_field_in_section
        choice = section_dropdown[:choices].first
        choice[:dependent_ids] = { field: [at_field_in_section[:id]] }
        section_dropdown[:field_options][:section_info] << {
          sectionFields: [at_field_in_section[:id]],
          sectionChoices: [choice[:value]]
        }
        section_dropdown[:field_options][:section_info] = section_dropdown[:field_options][:section_info].to_json
        section_item.fields = [section_dropdown]
        section_item.save!
        section_item.reload
        section_field = section_item.flat_fields.find(&:has_section?)
        att_field = section_field.sec_fields.find(&:attachment_field?)
        service_request = create_service_request(requester_id: user.id)
        requested_item = create_catalog_requested_item(service_request.id, section_item.id, 1)
        requested_item.build_requested_item_value
        requested_item.save
        att = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        make_account_current
        put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              requested_item: {
                custom_fields: {
                  "#{section_field.api_name}": section_field.choices.first.value,
                  "#{att_field.api_name}": [att.id]
                }
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
      end
    end

    context '# custom validation' do
      before do
        enable_flag(:service_catalog_custom_validation)
        Account.current.enable_support_v2
        headers['HTTP_COOKIE'] = generate_cookie(user)
      end

      after do
        make_account_current
        clear_flag(:service_catalog_custom_validation)
        Account.current.disable_support_v2
      end

      it 'Verify Form Submission is Blocked for Invalid Data During SR Update for Custom Fields', testID: '61810334' do
        make_account_current
        visibility = ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
        item = create_service_item(
          category.id,
          visibility: visibility,
          workspace_id: Workspace.primary_workspace_display_id,
          applicable_to_workspace_ids: [Workspace.primary_workspace_display_id]
        )
        text_f = get_field(type: :custom_text, label: 'Text', name: "cf_text_#{@account.id}")
        text_f[:field_options][:validation_constraint] = "regexMatch({{current_field}}, '^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\\.[a-zA-Z]{2,}$')"
        text_f[:field_options][:validation_error_message] = 'Enter a valid email ID'
        text_f[:field_options][:validation_type] = 'custom'
        item.fields = [text_f]
        item.save!
        item.reload

        service_request = create_service_request(requester_id: user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        field_obj = item.flat_fields.find { |f| f.label == 'Text' }
        requested_item.requested_item_value_attributes = { field_obj.name => 'valid.email@example.com' }
        requested_item.save!

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [{ 'result' => false }]
        )

        put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              requested_item: {
                custom_fields: {
                  field_obj.api_name => 'invalid-email'
                }
              }
            }.to_json,
            headers: headers

        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['errors']).to be_present
        error_messages = json['errors'].map { |e| e['message'] }
        expect(error_messages).to include('Enter a valid email ID')

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [{ 'result' => true }]
        )

        put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              requested_item: {
                custom_fields: {
                  field_obj.api_name => 'valid.email@example.com'
                }
              }
            }.to_json,
            headers: headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json['custom_fields'][field_obj.api_name]).to eq('valid.email@example.com')
      end

      it 'Verify Form Submission is Blocked for Invalid Data During SR Update for Shared Field', testID: '61810335' do
        make_account_current
        workspace = create_workspace(name: "sf_ws_#{@account.id}_#{SecureRandom.hex(4)}", primary: false)
        ref_form = workspace.build_service_catalog_reference_form(name: "sc_ref_#{workspace.display_id}", active: true)
        ref_form.save!

        shared_field_opts = {
          visible_in_portal: true,
          visible_in_agent_portal: true,
          displayed_to_requester: true,
          requester_can_edit: true,
          validation_type: 'regex',
          validation_constraint: '^[^@]+@[^@]+\\.[^@]+$',
          validation_error_message: 'Enter a valid email ID'
        }
        shared_field = ref_form.create_field(
          type: 1001,
          label: 'Email',
          required: false,
          field_options: shared_field_opts
        )
        expect(shared_field.errors).to be_empty

        visibility = ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
        item = create_service_item(
          category.id,
          visibility: visibility,
          workspace_id: workspace.display_id,
          applicable_to_workspace_ids: [workspace.display_id]
        )
        link_field_hash = ReferenceForm::FieldBlueprint.render_as_hash(shared_field, view: :link_hash, form: ref_form)
        item.create_field(link_field_hash)
        item.save!
        item.reload

        field_obj = item.flat_fields.find { |f| f.reference&.dig('field_id')&.to_s == shared_field.id.to_s }
        expect(field_obj).to be_present

        service_request = create_service_request(requester_id: user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        requested_item.requested_item_value_attributes = { field_obj.name => 'valid.email@example.com' }
        requested_item.save!

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [{ 'result' => false }]
        )

        put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              requested_item: {
                custom_fields: {
                  field_obj.api_name => 'invalid-email'
                }
              }
            }.to_json,
            headers: headers

        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['errors']).to be_present
        error_messages = json['errors'].map { |e| e['message'] }
        expect(error_messages).to include('Enter a valid email ID')

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [{ 'result' => true }]
        )

        put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              requested_item: {
                custom_fields: {
                  field_obj.api_name => 'valid.email@example.com'
                }
              }
            }.to_json,
            headers: headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json['custom_fields'][field_obj.api_name]).to eq('valid.email@example.com')
      end

      it 'Verify field validation is not bypassed if placeholder fields are hidden/disabled', testID: '61798895' do
        make_account_current
        visibility = ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
        item = create_service_item(
          category.id,
          visibility: visibility,
          workspace_id: Workspace.primary_workspace_display_id,
          applicable_to_workspace_ids: [Workspace.primary_workspace_display_id]
        )
        main_f = get_field(type: :custom_big_number, label: 'Main Field', name: "cf_main_#{@account.id}")
        main_f[:field_options][:validation_constraint] = '{{cf_main}} + {{cf_placeholder}} > 100'
        main_f[:field_options][:validation_error_message] = 'Sum must be greater than 100'
        main_f[:field_options][:validation_type] = 'custom'
        placeholder_f = get_field(type: :custom_big_number, label: 'Placeholder Field', name: "cf_placeholder_#{@account.id}", required: false)
        placeholder_f[:field_options][:validation_type] = nil
        placeholder_f[:field_options][:displayed_to_requester] = 'false'
        item.fields = [main_f, placeholder_f]
        item.save!
        item.reload

        service_request = create_service_request(requester_id: user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        main_obj = item.flat_fields.find { |f| f.name.include?('cf_main') }
        placeholder_obj = item.flat_fields.find { |f| f.name.include?('cf_placeholder') }
        requested_item.requested_item_value_attributes = { main_obj.name => 50, placeholder_obj.name => 60 }
        requested_item.save!

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [{ 'result' => false }]
        )

        put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              requested_item: {
                custom_fields: {
                  main_obj.api_name => 10
                }
              }
            }.to_json,
            headers: headers

        expect(response).to have_http_status(:unprocessable_entity)
        json = parsed_response
        expect(json['errors']).to be_present
        error_messages = json['errors'].map { |e| e['message'] }
        expect(error_messages).to include('Sum must be greater than 100')

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [{ 'result' => true }]
        )

        put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              requested_item: {
                custom_fields: {
                  main_obj.api_name => 50
                }
              }
            }.to_json,
            headers: headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json['custom_fields'][main_obj.api_name]).to eq(50)
      end

      context '# bundle items' do
        it 'Validate Custom Field While Updating Bundle Item in SR', testID: '61810339' do
          make_account_current
          visibility = ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
          child_item = create_service_item(category.id, visibility: visibility)
          cf = get_field(type: :custom_text, label: 'Email', name: "cf_email_#{@account.id}")
          cf[:field_options][:validation_type] = 'regex'
          cf[:field_options][:validation_constraint] = '^[^@]+@[^@]+\\.[^@]+$'
          cf[:field_options][:validation_error_message] = 'Enter a valid email ID'
          child_item.fields = [cf]
          child_item.save!
          child_item.reload

          parent_item = create_service_item(category.id, visibility: visibility)
          make_item_as_bundle_item(parent_item, child_item)

          child_field = child_item.flat_fields.find { |f| f.label == 'Email' }

          post "/support/v2/catalog/items/#{parent_item.display_id}/service_request",
               params: {
                 requested_item_values: {
                   parent_item.display_id => { item_id: parent_item.id, selected: true, requested_item_value_attributes: {} },
                   child_item.display_id => {
                     item_id: child_item.id,
                     selected: true,
                     requested_item_value_attributes: { child_field.name => 'valid@example.com' }
                   }
                 },
                 br_non_mandated_bundle_ids: '',
                 requester_email: user.email,
                 requested_for: user.email,
                 requested_for_id: ''
               }.to_json,
               headers: headers

          expect(response).to have_http_status(:created)
          json = parsed_response
          make_account_current
          ticket = Account.current.tickets.find_by(display_id: json['id'])
          child_ri = ticket.requested_catalog_items.find_by(item_id: child_item.id)
          expect(child_ri).to be_present

          allow(ExpressionEvaluationService).to receive(:call).and_return(
            success: true,
            results: [{ 'result' => false }]
          )

          put "/support/v2/tickets/#{ticket.display_id}/requested_items/#{child_ri.id}",
              params: {
                requested_item: {
                  custom_fields: { child_field.api_name => 'invalid-email' }
                }
              }.to_json,
              headers: headers

          expect(response).to have_http_status(:unprocessable_entity)
          json = parsed_response
          expect(json['errors']).to be_present
          error_messages = json['errors'].map { |e| e['message'] }
          expect(error_messages).to include('Enter a valid email ID')

          allow(ExpressionEvaluationService).to receive(:call).and_return(
            success: true,
            results: [{ 'result' => true }]
          )

          put "/support/v2/tickets/#{ticket.display_id}/requested_items/#{child_ri.id}",
              params: {
                requested_item: {
                  custom_fields: { child_field.api_name => 'valid@example.com' }
                }
              }.to_json,
              headers: headers

          expect(response).to have_http_status(:ok)
        end

        it 'Validate Shared Field While Updating Bundle Item in SR', testID: '61810340' do
          make_account_current
          workspace = create_workspace(name: "sf_ws_#{@account.id}_#{SecureRandom.hex(4)}", primary: false)
          ref_form = workspace.build_service_catalog_reference_form(name: "sc_ref_#{workspace.display_id}", active: true)
          ref_form.save!

          shared_field_opts = {
            visible_in_portal: true,
            visible_in_agent_portal: true,
            displayed_to_requester: true,
            requester_can_edit: true,
            validation_type: 'regex',
            validation_constraint: '^[^@]+@[^@]+\\.[^@]+$',
            validation_error_message: 'Enter a valid email ID'
          }
          shared_field = ref_form.create_field(type: 1001, label: 'Email', required: false, field_options: shared_field_opts)
          expect(shared_field.errors).to be_empty

          visibility = ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
          child_item = create_service_item(category.id, visibility: visibility, workspace_id: workspace.display_id, applicable_to_workspace_ids: [workspace.display_id])
          link_hash = ReferenceForm::FieldBlueprint.render_as_hash(shared_field, view: :link_hash, form: ref_form)
          child_item.create_field(link_hash)
          child_item.save!
          child_item.reload

          parent_item = create_service_item(category.id, visibility: visibility, workspace_id: workspace.display_id, applicable_to_workspace_ids: [workspace.display_id])
          make_item_as_bundle_item(parent_item, child_item)

          child_field = child_item.flat_fields.find { |f| f.reference&.dig('field_id')&.to_s == shared_field.id.to_s }
          expect(child_field).to be_present

          post "/support/v2/catalog/items/#{parent_item.display_id}/service_request",
               params: {
                 requested_item_values: {
                   parent_item.display_id => { item_id: parent_item.id, selected: true, requested_item_value_attributes: {} },
                   child_item.display_id => {
                     item_id: child_item.id,
                     selected: true,
                     requested_item_value_attributes: { child_field.name => 'valid@example.com' }
                   }
                 },
                 br_non_mandated_bundle_ids: '',
                 requester_email: user.email,
                 requested_for: user.email,
                 requested_for_id: ''
               }.to_json,
               headers: headers

          expect(response).to have_http_status(:created)
          json = parsed_response
          make_account_current
          ticket = Account.current.tickets.find_by(display_id: json['id'])
          child_ri = ticket.requested_catalog_items.find_by(item_id: child_item.id)
          expect(child_ri).to be_present

          allow(ExpressionEvaluationService).to receive(:call).and_return(
            success: true,
            results: [{ 'result' => false }]
          )

          put "/support/v2/tickets/#{ticket.display_id}/requested_items/#{child_ri.id}",
              params: {
                requested_item: {
                  custom_fields: { child_field.api_name => 'invalid-email' }
                }
              }.to_json,
              headers: headers

          expect(response).to have_http_status(:unprocessable_entity)
          json = parsed_response
          expect(json['errors']).to be_present
          error_messages = json['errors'].map { |e| e['message'] }
          expect(error_messages).to include('Enter a valid email ID')
        end
      end
    end
  end

  describe 'GET /support/v2/catalog/items/:catalog_item_id' do
    context '# rich text field' do
      before_all do
        make_account_current
        enable_feature(:rte_fields)
        enable_flag(:itsm_sr_new_fields)
        Account.current.enable_support_v2
      end

      before(:each) do
        allow(AssetHelper).to receive(:cdn_url).and_return('image.png')
      end

      after(:all) do
        make_account_current
        disable_feature(:rte_fields)
        clear_flag(:itsm_sr_new_fields)
        Account.current.disable_support_v2
      end

      it 'Verify that the order of fields in the add/edit form is as configured by the admin', testID: %w(61774447 61774455) do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        multi_rte_item = create_service_item(category.id)
        rte_field1 = get_field({ type: :custom_rich_text, label: 'RTE Field 1' })
        rte_field2 = get_field({ type: :custom_rich_text, label: 'RTE Field 2' })
        rte_field3 = get_field({ type: :custom_rich_text, label: 'RTE Field 3' })
        multi_rte_item.fields = [rte_field1, rte_field2, rte_field3]
        multi_rte_item.save!
        expected_rte_fields = multi_rte_item.flat_fields.select { |field| field.type_as_token == 'rich_text' }
        expect(expected_rte_fields.count).to eq(3)
        expected_labels = expected_rte_fields.map(&:label)
        expected_api_names = expected_rte_fields.map(&:name)
        get "/support/v2/catalog/items/#{multi_rte_item.id}", headers: headers
        expect(response).to have_http_status(:ok)
        item_response = parsed_response
        custom_fields = item_response['fields']
        rte_fields_in_response = custom_fields.select { |field| field['type'] == 'custom_rich_text' }
        expect(rte_fields_in_response.count).to eq(3)
        response_labels = rte_fields_in_response.map { |field| field['label'] }
        response_api_names = rte_fields_in_response.map { |field| field['name'] }
        expect(response_labels).to eq(expected_labels)
        expect(response_api_names).to eq(expected_api_names)
      end
    end

    context '# attachment field' do
      before_all do
        make_account_current
        enable_feature(:formula_attachment_fields)
        enable_flag(:itsm_sr_new_fields)
        Account.current.enable_support_v2
      end

      before(:each) do
        allow(AssetHelper).to receive(:cdn_url).and_return('image.png')
      end

      after(:all) do
        make_account_current
        disable_feature(:formula_attachment_fields)
        clear_flag(:itsm_sr_new_fields)
        Account.current.disable_support_v2
      end

      it 'Verify that the order of attachment fields in the add/edit form is as configured by the admin', testID: %w(61783227 61783234) do
        headers['HTTP_COOKIE'] = generate_cookie(user)
        item = create_service_item(category.id)
        at1 = get_field({ type: :custom_attachment, label: 'Att 1', max_attachment_limit: 3 })
        at2 = get_field({ type: :custom_attachment, label: 'Att 2', max_attachment_limit: 3 })
        at3 = get_field({ type: :custom_attachment, label: 'Att 3', max_attachment_limit: 3 })
        item.fields = [at1, at2, at3]
        item.save!

        expected_attachment_fields = item.flat_fields.select(&:attachment_field?)
        expect(expected_attachment_fields.count).to eq(3)
        expected_labels = expected_attachment_fields.map(&:label)
        expected_api_names = expected_attachment_fields.map(&:name)

        get "/support/v2/catalog/items/#{item.id}", headers: headers
        expect(response).to have_http_status(:ok)
        item_response = parsed_response
        custom_fields = item_response['fields']
        attachment_fields_in_response = custom_fields.select { |field| field['type'] == 'custom_attachment' }
        expect(attachment_fields_in_response.count).to eq(3)
        response_labels = attachment_fields_in_response.map { |field| field['label'] }
        response_api_names = attachment_fields_in_response.map { |field| field['name'] }
        expect(response_labels).to eq(expected_labels)
        expect(response_api_names).to eq(expected_api_names)
      end
    end
  end
end
