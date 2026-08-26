# frozen_string_literal: true

RSpec.describe 'API Requested Items', type: :request do
  include ::Catalog::ItemHelper
  include AttachmentHelper

  before_all do
    @account = make_account_current
  end

  let(:agent_user) { create(:user_agent) }
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(agent_user)
    }
  end

  let(:category) { create_service_category }

  describe 'POST /api/_/catalog/service-items/:catalog_item_id/place-request' do
    let(:catalog_item) { create_service_item(category.id, account_id: Account.current.id) }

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

      it 'creates requested item and associates standalone attachments to the attachment field' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        attachment_one = build_attachment(type: 'UserDraft')
        attachment_two = build_attachment(type: 'UserDraft')
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2, allowed_file_types: %w(.gif).to_json)
        field = item.flat_fields.first
        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
            params: {
              email: agent_user.email,
              custom_fields: {
                "#{field.api_name}": [attachment_one.id, attachment_two.id]
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
        json = parsed_response
        service_request_id = json['service_request']['id']
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: service_request_id)
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item).to be_present
        saved = requested_item.field_attachments.where(parent_type: field.column_name)
        expect(saved.ids).to match_array([attachment_one.id, attachment_two.id])
      end

      it 'returns validation error when required attachment field is blank', testID: '61783074' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 1, allowed_file_types: %w(.jpg).to_json, required: true)
        field = item.flat_fields.first
        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
            params: {
              email: agent_user.email,
              custom_fields: {
                "#{field.api_name}": []
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        expect(json['errors'].first['message']).to eq('It should not be blank as this is a mandatory field')
      end

      it 'returns validation error when invalid ids are passed for attachment field on place-request' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3)
        field = item.flat_fields.find(&:attachment_field?)
        invalid_id_one = invalid_attachment_id
        invalid_id_two = invalid_attachment_id

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
            params: {
              email: agent_user.email,
              custom_fields: {
                "#{field.api_name}": [invalid_id_one, invalid_id_two]
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        expect(json['errors']).to eq([{'field' => 'custom_field_attachments', 'message' => 'is invalid', 'code' => 'invalid_value'}])
      end

      it 'returns validation error when default attachments size exceeds max on place-request' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        allow(AccountConstants).to receive(:max_attachment_size_limit).and_return(40)

        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, attachment_visibility: true)
        default_att_one = build_attachment(type: 'UserDraft')
        default_att_two = build_attachment(type: 'UserDraft')
        update_attachment_size(default_att_one, 25 * 1024 * 1024)
        update_attachment_size(default_att_two, 20 * 1024 * 1024)

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: {
               email: agent_user.email,
               attachments: [default_att_one.id, default_att_two.id]
             }.to_json,
             headers: headers
        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        expect(json['errors'].first['message']).to eq('Total attachment(s) size is 45 MB, it should not exceed 40 MB')
      end

      it 'returns validation error when custom field attachments size exceeds max on place-request', testID: '61783077' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        allow(AccountConstants).to receive(:max_attachment_size_limit).and_return(40)

        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 5)
        field = item.flat_fields.find(&:attachment_field?)
        cf_att_one = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        cf_att_two = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        update_attachment_size(cf_att_one, 30 * 1024 * 1024)
        update_attachment_size(cf_att_two, 15 * 1024 * 1024)

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: {
               email: agent_user.email,
               custom_fields: {
                 "#{field.api_name}": [cf_att_one.id, cf_att_two.id]
               }
             }.to_json,
             headers: headers
        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        expect(json['errors'].first['message']).to eq('Total attachment(s) size is 45 MB, it should not exceed 40 MB')
      end

      it 'returns validation error when default + custom field attachments size exceeds max on place-request' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        allow(AccountConstants).to receive(:max_attachment_size_limit).and_return(40)

        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 5, attachment_visibility: true)
        field = item.flat_fields.find(&:attachment_field?)
        default_att = build_attachment(type: 'UserDraft')
        update_attachment_size(default_att, 30 * 1024 * 1024)
        cf_att = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        update_attachment_size(cf_att, 15 * 1024 * 1024)

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: {
               email: agent_user.email,
               attachments: [default_att.id],
               custom_fields: {
                 "#{field.api_name}": [cf_att.id]
               }
             }.to_json,
             headers: headers
        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        expect(json['errors'].first['message']).to eq('Total attachment(s) size is 45 MB, it should not exceed 40 MB')
      end

      it 'returns validation error when child item default attachments size exceeds max' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        allow(AccountConstants).to receive(:max_attachment_size_limit).and_return(40)
        parent_item = create_service_item(category.id)
        child_item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, attachment_visibility: true)
        make_item_as_bundle_item(parent_item, child_item)
        default_att_one = build_attachment(type: 'UserDraft')
        default_att_two = build_attachment(type: 'UserDraft')
        update_attachment_size(default_att_one, 25 * 1024 * 1024)
        update_attachment_size(default_att_two, 20 * 1024 * 1024)

        post "/api/_/catalog/service-items/#{parent_item.display_id}/place-request",
            params: {
              email: agent_user.email,
              child_items: [
                {
                  service_item_id: child_item.display_id,
                  attachments: [default_att_one.id, default_att_two.id]
                }
              ]
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        expect(json['errors'].first['field']).to eq('child_items_0_attachments')
        expect(json['errors'].first['message']).to eq('Total attachment(s) size is 45 MB, it should not exceed 40 MB')
      end

      it 'returns validation error when child item custom field attachments size exceeds max' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        allow(AccountConstants).to receive(:max_attachment_size_limit).and_return(40)
        parent_item = create_service_item(category.id)
        child_item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 5)
        make_item_as_bundle_item(parent_item, child_item)
        field = child_item.flat_fields.find(&:attachment_field?)
        cf_att_one = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        cf_att_two = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        update_attachment_size(cf_att_one, 30 * 1024 * 1024)
        update_attachment_size(cf_att_two, 15 * 1024 * 1024)

        post "/api/_/catalog/service-items/#{parent_item.display_id}/place-request",
            params: {
              email: agent_user.email,
              child_items: [
                {
                  service_item_id: child_item.display_id,
                  custom_fields: {
                    "#{field.api_name}": [cf_att_one.id, cf_att_two.id]
                  }
                }
              ]
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        expect(json['errors'].first['field']).to eq('child_items_0_attachments')
        expect(json['errors'].first['message']).to eq('Total attachment(s) size is 45 MB, it should not exceed 40 MB')
      end

      it 'returns validation error when child item default + custom field attachments size exceeds max' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        allow(AccountConstants).to receive(:max_attachment_size_limit).and_return(40)
        parent_item = create_service_item(category.id)
        child_item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 5, attachment_visibility: true)
        make_item_as_bundle_item(parent_item, child_item)
        field = child_item.flat_fields.find(&:attachment_field?)
        default_att = build_attachment(type: 'UserDraft')
        update_attachment_size(default_att, 30 * 1024 * 1024)
        cf_att = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        update_attachment_size(cf_att, 15 * 1024 * 1024)

        post "/api/_/catalog/service-items/#{parent_item.display_id}/place-request",
            params: {
              email: agent_user.email,
              child_items: [
                {
                  service_item_id: child_item.display_id,
                  attachments: [default_att.id],
                  custom_fields: {
                    "#{field.api_name}": [cf_att.id]
                  }
                }
              ]
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        expect(json['errors'].first['field']).to eq('child_items_0_attachments')
        expect(json['errors'].first['message']).to eq('Total attachment(s) size is 45 MB, it should not exceed 40 MB')
      end

      it 'successfully places request when child item attachment within limit and allowed types' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        parent_item = create_service_item(category.id)
        child_item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, allowed_file_types: %w(.jpg .png).to_json)
        make_item_as_bundle_item(parent_item, child_item)
        field = child_item.flat_fields.find(&:attachment_field?)
        att = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')

        post "/api/_/catalog/service-items/#{parent_item.display_id}/place-request",
            params: {
              email: agent_user.email,
              child_items: [
                {
                  service_item_id: child_item.display_id,
                  custom_fields: {
                    "#{field.api_name}": [att.id]
                  }
                }
              ]
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
        json = parsed_response
        service_request_id = json['service_request']['id']
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: service_request_id)
        expect(ticket).to be_present
        child_ri = ticket.requested_catalog_items.find { |ri| ri.item_id == child_item.id }
        expect(child_ri).to be_present
        saved = child_ri.field_attachments.where(parent_type: field.column_name)
        expect(saved.ids).to eq([att.id])
      end

      it 'returns validation error when required child attachment field is blank' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        parent_item = create_service_item(category.id)
        child_item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, required: true)
        make_item_as_bundle_item(parent_item, child_item)
        field = child_item.flat_fields.find(&:attachment_field?)

        post "/api/_/catalog/service-items/#{parent_item.display_id}/place-request",
            params: {
              email: agent_user.email,
              child_items: [
                {
                  service_item_id: child_item.display_id,
                  custom_fields: {
                    "#{field.api_name}": []
                  }
                }
              ]
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        expect(json['errors'].first['field']).to include('child_items_0_')
        expect(json['errors'].first['message']).to eq('It should not be blank as this is a mandatory field')
      end

      it 'accepts files with special characters in name', testID: '61783098' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, allowed_file_types: %w(.jpg).to_json)
        field = item.flat_fields.find(&:attachment_field?)
        att = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        update_attachment_extension(att, 'spécial_文件_файл @#&()[]{}! .jpg')

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: {
               email: agent_user.email,
               custom_fields: {
                 "#{field.api_name}": [att.id]
               }
             }.to_json,
             headers: headers
        expect(response).to have_http_status(:ok)
      end

      it 'accepts files with spaces in name', testID: '61783099' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2, allowed_file_types: %w(.jpg).to_json)
        field = item.flat_fields.find(&:attachment_field?)
        att = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        update_attachment_extension(att, 'my file name 1.jpg')

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: {
               email: agent_user.email,
               custom_fields: {
                 "#{field.api_name}": [att.id]
               }
             }.to_json,
             headers: headers
        expect(response).to have_http_status(:ok)
      end

      it 'accepts files with long names', testID: '61783100' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2, allowed_file_types: %w(.jpg).to_json)
        field = item.flat_fields.find(&:attachment_field?)
        long_name = ('a' * 180) + '.jpg'
        att = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        update_attachment_extension(att, long_name)

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: {
               email: agent_user.email,
               custom_fields: {
                 "#{field.api_name}": [att.id]
               }
             }.to_json,
             headers: headers
        expect(response).to have_http_status(:ok)
      end

      it 'accepts multiple files up to allowed limit', testID: '61783068' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, allowed_file_types: %w(.jpg).to_json)
        field = item.flat_fields.find(&:attachment_field?)
        a1 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        a2 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        a3 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: {
               email: agent_user.email,
               custom_fields: {
                 "#{field.api_name}": [a1.id, a2.id, a3.id]
               }
             }.to_json,
             headers: headers
        expect(response).to have_http_status(:ok)
      end

      it 'accepts only allowed file types', testID: %w(61783069 61783091) do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, allowed_file_types: %w(.jpg .png).to_json)
        field = item.flat_fields.find(&:attachment_field?)
        jpg = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        png = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        update_attachment_extension(png, 'img.png')

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: {
               email: agent_user.email,
               custom_fields: {
                 "#{field.api_name}": [jpg.id, png.id]
               }
             }.to_json,
             headers: headers
        expect(response).to have_http_status(:ok)
      end

      it 'accepts custom extensions when allowed', testID: '61783095' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2, allowed_file_types: %w(.customext).to_json)
        field = item.flat_fields.find(&:attachment_field?)
        att = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        update_attachment_extension(att, 'data.customext')

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: {
               email: agent_user.email,
               custom_fields: {
                 "#{field.api_name}": [att.id]
               }
             }.to_json,
             headers: headers
        expect(response).to have_http_status(:ok)
      end

      it 'accepts files with different extensions when all are allowed', testID: %w(61783096 61783102) do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, allowed_file_types: %w(.jpg .png .pdf).to_json)
        field = item.flat_fields.find(&:attachment_field?)
        jpg = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        png = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        pdf = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        update_attachment_extension(png, 'x.png')
        update_attachment_extension(pdf, 'y.pdf')

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: {
               email: agent_user.email,
               custom_fields: {
                 "#{field.api_name}": [jpg.id, png.id, pdf.id]
               }
             }.to_json,
             headers: headers
        expect(response).to have_http_status(:ok)
      end

      it 'accepts files with different sizes as long as total is within limit', testID: '61783101' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        allow(AccountConstants).to receive(:max_attachment_size_limit).and_return(40)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3)
        field = item.flat_fields.find(&:attachment_field?)
        a1 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_extension(a1, 'a1.jpg'); update_attachment_size(a1, 1 * 1024 * 1024)
        a2 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_extension(a2, 'a2.jpg'); update_attachment_size(a2, 5 * 1024 * 1024)
        a3 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_extension(a3, 'a3.jpg'); update_attachment_size(a3, 10 * 1024 * 1024)
        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: {
               email: agent_user.email,
               custom_fields: {
                 "#{field.api_name}": [a1.id, a2.id, a3.id]
               }
             }.to_json,
             headers: headers
        expect(response).to have_http_status(:ok)
      end

      it 'accepts .zip files when allowed (compressed upload)', testID: '61783109' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 1, allowed_file_types: %w(.zip).to_json)
        field = item.flat_fields.find(&:attachment_field?)
        zip = build_fixture_attachment('/attachment.txt', :attachments, attachable_type: 'UserDraft')
        update_attachment_extension(zip, 'archive.zip')

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: {
               email: agent_user.email,
               custom_fields: {
                 "#{field.api_name}": [zip.id]
               }
             }.to_json,
             headers: headers
        expect(response).to have_http_status(:ok)
      end

      it 'accepts files after decompressing (e.g., .txt) when allowed', testID: '61783110' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 1, allowed_file_types: %w(.txt).to_json)
        field = item.flat_fields.find(&:attachment_field?)
        txt = build_fixture_attachment('/attachment.txt', :attachments, attachable_type: 'UserDraft')
        update_attachment_extension(txt, 'report.txt')

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: {
               email: agent_user.email,
               custom_fields: {
                 "#{field.api_name}": [txt.id]
               }
             }.to_json,
             headers: headers
        expect(response).to have_http_status(:ok)
      end

      it 'applies new validation when allowed types and limits change later', testID: '61783112' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 1, allowed_file_types: %w(.jpg).to_json)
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

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: {
               email: agent_user.email,
               custom_fields: {
                 "#{field.api_name}": [a1.id, a2.id]
               }
             }.to_json,
             headers: headers
        expect(response).to have_http_status(:ok)
      end

      it 'accepts duplicate file names', testID: '61783080' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2, allowed_file_types: %w(.jpg).to_json)
        field = item.flat_fields.find(&:attachment_field?)
        a1 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        a2 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        update_attachment_extension(a1, 'duplicate.jpg')
        update_attachment_extension(a2, 'duplicate.jpg')

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: {
               email: agent_user.email,
               custom_fields: {
                 "#{field.api_name}": [a1.id, a2.id]
               }
             }.to_json,
             headers: headers
        expect(response).to have_http_status(:ok)
      end

      it 'handles attachment field deletion after form open by rejecting stale field', testID: '61783083' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 1, allowed_file_types: %w(.jpg).to_json)
        field = item.flat_fields.find(&:attachment_field?)
        stale_api_name = field.api_name
        # Admin removes the field after form open
        item.delete_field(field.id)
        att = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: {
               email: agent_user.email,
               custom_fields: {
                 "#{stale_api_name}": [att.id]
               }
             }.to_json,
             headers: headers
        expect(response).to have_http_status(:bad_request)
      end

      it 'accepts multiple large files close to 40MB across default and custom fields', testID: '61783084' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        allow(AccountConstants).to receive(:max_attachment_size_limit).and_return(40)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2, attachment_visibility: true)
        field = item.flat_fields.find(&:attachment_field?)
        default_att = build_attachment(type: 'UserDraft'); update_attachment_size(default_att, 20 * 1024 * 1024)
        cf_att = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_size(cf_att, 19 * 1024 * 1024)

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: {
               email: agent_user.email,
               attachments: [default_att.id],
               custom_fields: {
                 "#{field.api_name}": [cf_att.id]
               }
             }.to_json,
             headers: headers
        expect(response).to have_http_status(:ok)
      end

      it 'enforces per-file/total size limit of 25MB when flag disabled', testID: %w(61783078 61783120) do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        allow(AccountConstants).to receive(:max_attachment_size_limit).and_return(25)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 1)
        field = item.flat_fields.find(&:attachment_field?)
        big = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_size(big, 26 * 1024 * 1024)

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
          params: {
            email: agent_user.email,
            custom_fields: {
              "#{field.api_name}": [big.id]
            }
          }.to_json,
          headers: headers
        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        expect(json['errors'].first['message']).to include('it should not exceed 25 MB')
      end

      it 'uses 40MB total size limit when attachment_40mb_limit flag is enabled', testID: '61783079' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        allow(AccountConstants).to receive(:max_attachment_size_limit).and_return(40)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2, attachment_visibility: true)
        default_att = build_attachment(type: 'UserDraft'); update_attachment_size(default_att, 21 * 1024 * 1024)
        cf_field = item.flat_fields.find(&:attachment_field?)
        cf_att = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_size(cf_att, 20 * 1024 * 1024)

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: {
               email: agent_user.email,
               attachments: [default_att.id],
               custom_fields: { "#{cf_field.api_name}": [cf_att.id] }
             }.to_json,
             headers: headers
        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        expect(json['errors'].first['message']).to include('it should not exceed 40 MB')
      end

      it 'validates attachment fields inside section fields as well', testID: '61787473' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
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

        post "/api/_/catalog/service-items/#{section_item.display_id}/place-request",
             params: {
               email: agent_user.email,
               custom_fields: {
                 "#{section_field.api_name}": section_field.choices.first.value,
                 "#{at_field.api_name}": [att.id]
               }
             }.to_json,
             headers: headers
        expect(response).to have_http_status(:ok)
      end
    end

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

      it 'Verify RTE fields Place request - Success with rich text field', testID: '61774329' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        rte_field = requested_item_with_rte_field.flat_fields.first
        test_content = '<p>Test Rich Text Field</p>'
        post "/api/_/catalog/service-items/#{requested_item_with_rte_field.display_id}/place-request",
            params: {
              email: agent_user.email,
              custom_fields: {
                "#{rte_field.api_name}": test_content
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
        json = parsed_response
        service_request_id = json['service_request']['id']
        expect(service_request_id).to be_present
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: service_request_id)
        expect(ticket).to be_present
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item).to be_present
        expect(requested_item.requested_item_additional_value_ext.send(rte_field.column_name)).to eq(test_content)
      end

      it 'Verify RTE fields handle special characters', testID: '61774346' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        rte_field = requested_item_with_rte_field.flat_fields.first
        test_content = '<p>Special chars: !@#$%^&*()_+-=[]{}|;:\'",.<>/?`~</p>'
        post "/api/_/catalog/service-items/#{requested_item_with_rte_field.display_id}/place-request",
            params: {
              email: agent_user.email,
              custom_fields: {
                "#{rte_field.api_name}": test_content
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
        json = parsed_response
        service_request_id = json['service_request']['id']
        expect(service_request_id).to be_present
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: service_request_id)
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item.requested_item_additional_value_ext.send(rte_field.column_name)).to eq(::Helpdesk::HtmlSanitizer.clean(test_content))
      end

      it 'Verify RTE fields handle emojis', testID: '61774347' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        rte_field = requested_item_with_rte_field.flat_fields.first
        test_content = '<p>Emojis: 😀 😃 😄 😁 😆 😅 😂 🤣 😊 😇</p>'
        post "/api/_/catalog/service-items/#{requested_item_with_rte_field.display_id}/place-request",
            params: {
              email: agent_user.email,
              custom_fields: {
                "#{rte_field.api_name}": test_content
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
        json = parsed_response
        service_request_id = json['service_request']['id']
        expect(service_request_id).to be_present
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: service_request_id)
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item).to be_present
        expect(requested_item.requested_item_additional_value_ext.send(rte_field.column_name)).to eq(test_content)
      end

      it 'Verify system sanitizes HTML content', testID: %w(61774319 61774336) do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        rte_field = requested_item_with_rte_field.flat_fields.first
        test_content = '<p>Valid HTML</p><script>alert("XSS")</script><style>body { color: red; }</style>'
        post "/api/_/catalog/service-items/#{requested_item_with_rte_field.display_id}/place-request",
            params: {
              email: agent_user.email,
              custom_fields: {
                "#{rte_field.api_name}": test_content
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
        json = parsed_response
        service_request_id = json['service_request']['id']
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

      it 'Verify validation error for empty mandatory RTE field', testID: %w(61774320 61774313) do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        mandatory_rte_item = create_service_item(category.id)
        mandatory_rte_item.fields = [
          get_field({ type: :custom_rich_text, label: 'Mandatory RTE Field', required: true })
        ]
        mandatory_rte_item.save!
        rte_field = mandatory_rte_item.flat_fields.first
        post "/api/_/catalog/service-items/#{mandatory_rte_item.display_id}/place-request",
            params: {
              email: agent_user.email,
              custom_fields: {
                "#{rte_field.api_name}": ''
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        expect(json['errors'].first['field']).to eq('mandatory_rte_field')
        expect("Has 0 characters, it should have minimum of 1 characters and can have maximum of #{ApiConstants::MAX_RTE_LENGTH_TEXT} characters").to(eq(json['errors'].first['message']))
      end

      it 'Verify validation error for RTE content exceeding character limit', testID: '61774321' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        rte_field = requested_item_with_rte_field.flat_fields.first
        test_content = 'a' * (ApiConstants::MAX_RTE_LENGTH_TEXT + 1)
        post "/api/_/catalog/service-items/#{requested_item_with_rte_field.display_id}/place-request",
            params: {
              email: agent_user.email,
              custom_fields: {
                "#{rte_field.api_name}": test_content
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        expect(json['errors'].first['field']).to eq(rte_field.api_name)
        expect("Has #{ApiConstants::MAX_RTE_LENGTH_TEXT + 1} characters, it should have minimum of 1 characters and can have maximum of #{ApiConstants::MAX_RTE_LENGTH_TEXT} characters").to(eq(json['errors'].first['message']))
      end

      it 'Verify RTE field handles large content gracefully', testID: %w(61774333 61774343) do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        rte_field = requested_item_with_rte_field.flat_fields.first
        html_tags_length = '<p></p>'.length
        content_length = ApiConstants::MAX_RTE_LENGTH_TEXT - html_tags_length
        test_content = '<p>' + ('a' * content_length) + '</p>'
        expect(test_content.length).to eq(ApiConstants::MAX_RTE_LENGTH_TEXT)
        post "/api/_/catalog/service-items/#{requested_item_with_rte_field.display_id}/place-request",
            params: {
              email: agent_user.email,
              custom_fields: {
                "#{rte_field.api_name}": test_content
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
        json = parsed_response
        service_request_id = json['service_request']['id']
        expect(service_request_id).to be_present
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: service_request_id)
        expect(ticket).to be_present
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item).to be_present
        saved_content = requested_item.requested_item_additional_value_ext.send(rte_field.column_name)
        expect(saved_content).to eq(test_content)
      end

      it 'Verify SR create when RTE field is created in the section field', testID: '61774364' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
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
        post "/api/_/catalog/service-items/#{section_item.display_id}/place-request",
            params: {
              email: agent_user.email,
              custom_fields: {
                "#{section_field.api_name}": first_choice_value,
                "#{rte_field.api_name}": test_content
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
        json = parsed_response
        service_request_id = json['service_request']['id']
        expect(service_request_id).to be_present
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: service_request_id)
        expect(ticket).to be_present
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item).to be_present
        saved_content = requested_item.requested_item_additional_value_ext.send(rte_field.column_name)
        expect(saved_content).to eq(::Helpdesk::HtmlSanitizer.clean(test_content))
      end

      it 'Verify validation error for multiple RTE fields exceeding character limit', testID: '61774322' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        multi_rte_item = create_service_item(category.id)
        multi_rte_item.fields = [
          get_field({ type: :custom_rich_text, label: 'RTE Field 1' }),
          get_field({ type: :custom_rich_text, label: 'RTE Field 2' })
        ]
        multi_rte_item.save!
        rte_fields = multi_rte_item.flat_fields
        long_content = 'a' * (ApiConstants::MAX_RTE_LENGTH_TEXT + 1)
        post "/api/_/catalog/service-items/#{multi_rte_item.display_id}/place-request",
            params: {
              email: agent_user.email,
              custom_fields: {
                "#{rte_fields[0].api_name}": long_content,
                "#{rte_fields[1].api_name}": long_content
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        expect(json['errors'].first['field']).to eq(rte_fields[0].api_name)
        expect("Has #{ApiConstants::MAX_RTE_LENGTH_TEXT + 1} characters, it should have minimum of 1 characters and can have maximum of #{ApiConstants::MAX_RTE_LENGTH_TEXT} characters").to(eq(json['errors'].first['message']))
      end

      it 'Verify error message when invalid field is sent to the request', testID: '61774323' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        test_content = '<p>Test Rich Text Field</p>'
        post "/api/_/catalog/service-items/#{requested_item_with_rte_field.display_id}/place-request",
            params: {
              email: agent_user.email,
              custom_fields: {
                "invalid_rte_field": test_content
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:bad_request)
      end

      it 'Verify no noticeable lag when a service item has 5 RTE fields', testID: '61774340' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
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
          custom_fields_params[field.api_name] = test_content
        end
        start_time = Time.zone.now
        post "/api/_/catalog/service-items/#{multi_rte_item.display_id}/place-request",
            params: {
              email: agent_user.email,
              custom_fields: custom_fields_params
            }.to_json,
            headers: headers
        elapsed_time = Time.zone.now - start_time
        expect(response).to have_http_status(:ok)
        expect(elapsed_time).to be < 3 # seconds
        json = parsed_response
        service_request_id = json['service_request']['id']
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
  end

  describe 'GET /api/_/tickets/:ticket_id/requested_items/:requested_item_id/edit' do
    context '# attachment field - edit form' do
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

      it '[Edit GET] keeps pre-uploaded files intact on edit form', testID: '61783129' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3)
        field = item.flat_fields.find(&:attachment_field?)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        # Associate pre-uploaded attachment to requested item
        pre = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'Catalog::RequestedItem')
        pre.update!(attachable_id: requested_item.id, parent_type: field.column_name)

        get "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}/edit", headers: headers
        expect(response).to have_http_status(:ok)
        json = parsed_response
        cf = json['requested_item']['custom_fields'][field.api_name]
        expect(cf).to be_an(Array)
        ids = cf.map { |h| h['id'] }
        expect(ids).to include(pre.id)
      end

      it '[Edit GET] shows existing attachments even if allowed file types change later', testID: '61783149' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, allowed_file_types: %w(.jpg).to_json)
        field = item.flat_fields.find(&:attachment_field?)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        jpg = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'Catalog::RequestedItem')
        jpg.update!(attachable_id: requested_item.id, parent_type: field.column_name)
        # Admin changes allowed file types to .pdf (existing .jpg should still appear)
        field.field_options['allowed_file_types'] = %w(.pdf).to_json
        item.save!
        item.reload

        get "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}/edit", headers: headers
        expect(response).to have_http_status(:ok)
        json = parsed_response
        cf = json['requested_item']['custom_fields'][field.api_name]
        expect(cf.map { |h| h['id'] }).to include(jpg.id)
      end
    end
  end

  describe 'GET /api/_/tickets/:ticket_id/requested_items/:requested_item_id' do
    context '# attachment field - show' do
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

      it '[Show GET] returns requested item with pre-uploaded field attachments', testID: '61783182' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3)
        field = item.flat_fields.find(&:attachment_field?)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        pre = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'Catalog::RequestedItem')
        pre.update!(attachable_id: requested_item.id, parent_type: field.column_name)

        get "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}", headers: headers
        expect(response).to have_http_status(:ok)
        json = parsed_response
        cf = json['requested_item']['custom_fields'][field.api_name]
        expect(cf.map { |h| h['id'] }).to include(pre.id)
      end
    end
  end

  describe 'GET /api/_/tickets/:ticket_id/requested_items/:requested_item_id?view=more_info' do
    context '# attachment field - show more_info' do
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

      it '[Show GET more_info] returns requested item with pre-uploaded field attachments', testID: '61783183' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3)
        field = item.flat_fields.find(&:attachment_field?)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        pre = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'Catalog::RequestedItem')
        pre.update!(attachable_id: requested_item.id, parent_type: field.column_name)

        get "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}?view=more_info", headers: headers
        expect(response).to have_http_status(:ok)
        json = parsed_response
        cf = json['requested_item']['custom_fields'][field.api_name]
        expect(cf.map { |h| h['id'] }).to include(pre.id)
      end

      it '[Show GET more_info] shows both default attachments and custom field attachments with metadata', testID: %w(61783185 61783186 61783187 61783188 61783195 61783199 61783200 61783210 61783213 61783215 61783216 61783217 61783219 61783225 61787473) do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, attachment_visibility: true)
        field = item.flat_fields.find(&:attachment_field?)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        # default attachment
        default_att = create_requested_item_attachment(requested_item.id)
        update_attachment_extension(default_att, 'default_image.gif')
        update_attachment_size(default_att, 12345)
        # custom field attachments with mixed names and sizes
        jpg = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'Catalog::RequestedItem')
        update_attachment_extension(jpg, 'photo.jpg')
        update_attachment_size(jpg, 33 * 1024)
        jpg.update!(attachable_id: requested_item.id, parent_type: field.column_name)
        pdf = build_fixture_attachment('/attachment.txt', :attachments, attachable_type: 'Catalog::RequestedItem')
        update_attachment_extension(pdf, 'file.pdf')
        update_attachment_size(pdf, 55 * 1024)
        pdf.update!(attachable_id: requested_item.id, parent_type: field.column_name)

        get "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}?view=more_info", headers: headers
        expect(response).to have_http_status(:ok)
        body = parsed_response
        # default attachments section
        atts = body['requested_item']['attachments']
        expect(atts).to be_a(Array)
        expect(atts.any? { |a| a['name'] == 'default_image.gif' && a['size'].to_i == 12345 }).to be(true)
        # presence of url and content type for preview/download decisions
        expect(atts.first.key?('attachment_url')).to be(true)
        expect(atts.first.key?('content_type')).to be(true)
        # custom field values section
        cf_vals = body['requested_item']['custom_fields'][field.api_name]
        expect(cf_vals).to be_a(Array)
        expect(cf_vals.map { |h| h['name'] }).to include('photo.jpg', 'file.pdf')
        expect(cf_vals.map { |h| h['size'] }).to include(33 * 1024, 55 * 1024)
        # labels and order via item metadata
        item_cf = body['requested_item']['item']['custom_fields']
        attach_fields = item_cf.select { |f| f['field_type'] == 'custom_attachment' }
        expect(attach_fields.map { |f| f['label'] }).to include(field.label)
      end

      it '[Show GET more_info] handles duplicate names and mixed sizes' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3)
        field = item.flat_fields.find(&:attachment_field?)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        a1 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'Catalog::RequestedItem')
        update_attachment_extension(a1, 'dup.jpg'); update_attachment_size(a1, 10 * 1024)
        a1.update!(attachable_id: requested_item.id, parent_type: field.column_name)
        a2 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'Catalog::RequestedItem')
        update_attachment_extension(a2, 'dup.jpg'); update_attachment_size(a2, 20 * 1024)
        a2.update!(attachable_id: requested_item.id, parent_type: field.column_name)

        get "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}?view=more_info", headers: headers
        expect(response).to have_http_status(:ok)
        cf_vals = parsed_response['requested_item']['custom_fields'][field.api_name]
        dup_names = cf_vals.select { |h| h['name'] == 'dup.jpg' }
        expect(dup_names.size).to eq(2)
        expect(dup_names.map { |h| h['size'] }).to match_array([10 * 1024, 20 * 1024])
      end

      it '[Show GET more_info] includes section field attachments in custom_fields' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        section_item = create_service_item(category.id)
        section_dropdown = get_field({ type: :custom_dropdown, generate_id: :true })
        section_dropdown[:field_options][:isSection] = true
        section_dropdown[:field_options][:section_info] = []
        section_dropdown[:fields] = []
        at_field_in_section = get_field({ type: :custom_attachment, generate_id: :true, max_attachment_limit: 3 })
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
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, section_item.id, 1)
        requested_item.build_requested_item_value
        requested_item.save
        # attach to field
        att = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'Catalog::RequestedItem')
        att.update!(attachable_id: requested_item.id, parent_type: att_field.column_name)

        get "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}?view=more_info", headers: headers
        expect(response).to have_http_status(:ok)
        body = parsed_response
        cf_vals = body['requested_item']['custom_fields'][att_field.api_name]
        expect(cf_vals).to be_a(Array)
        expect(cf_vals.first['id']).to eq(att.id)
      end
    end
  end

  describe 'PUT /api/_/tickets/:ticket_id/requested_items/:requested_item_id' do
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

      it 'updates requested item by adding standalone attachments to the attachment field' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, allowed_file_types: %w(.jpg .png).to_json)
        # Seed a requested item without attachments
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        field = item.flat_fields.find(&:attachment_field?)
        # Attach two files
        attachment_one = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        attachment_two = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              custom_fields: {
                "#{field.api_name}": [attachment_one.id, attachment_two.id]
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json['requested_item']).to be_present
        make_account_current
        ri = Account.current.requested_catalog_items.find(requested_item.id)
        saved = ri.field_attachments.where(parent_type: field.column_name)
        expect(saved.ids).to match_array([attachment_one.id, attachment_two.id])
      end

      it 'returns validation error when required attachment field is cleared' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, required: true)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        field = item.flat_fields.find(&:attachment_field?)
        put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              custom_fields: {
                "#{field.api_name}": []
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        expect(json['errors'].first['message']).to eq('It should not be blank as this is a mandatory field')
      end

      it 'returns validation error when default attachments size exceeds max on requested item edit' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        allow(AccountConstants).to receive(:max_attachment_size_limit).and_return(40)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, attachment_visibility: true)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        default_att_one = build_attachment(type: 'UserDraft')
        default_att_two = build_attachment(type: 'UserDraft')
        update_attachment_size(default_att_one, 25 * 1024 * 1024)
        update_attachment_size(default_att_two, 20 * 1024 * 1024)

        put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              attachments: [default_att_one.id, default_att_two.id]
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        expect(json['errors'].first['message']).to eq('Total attachment(s) size is 45 MB, it should not exceed 40 MB')
      end

      it 'returns validation error when custom field attachments size exceeds max on requested item edit' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        allow(AccountConstants).to receive(:max_attachment_size_limit).and_return(40)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 5)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        field = item.flat_fields.find(&:attachment_field?)
        cf_att_one = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        cf_att_two = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        update_attachment_size(cf_att_one, 30 * 1024 * 1024)
        update_attachment_size(cf_att_two, 15 * 1024 * 1024)

        put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              custom_fields: {
                "#{field.api_name}": [cf_att_one.id, cf_att_two.id]
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        expect(json['errors'].first['message']).to eq('Total attachment(s) size is 45 MB, it should not exceed 40 MB')
      end

      it 'returns validation error when default + custom field attachments size exceeds max on requested item edit' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        allow(AccountConstants).to receive(:max_attachment_size_limit).and_return(40)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 5, attachment_visibility: true)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        field = item.flat_fields.find(&:attachment_field?)
        default_att_one = build_attachment(type: 'UserDraft')
        update_attachment_size(default_att_one, 30 * 1024 * 1024)
        cf_att = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        update_attachment_size(cf_att, 15 * 1024 * 1024)

        put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              attachments: [default_att_one.id],
              custom_fields: {
                "#{field.api_name}": [cf_att.id]
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        expect(json['errors'].first['message']).to eq('Total attachment(s) size is 45 MB, it should not exceed 40 MB')
      end

      it '[Edit] accepts multiple files up to allowed limit', testID: '61783130' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, allowed_file_types: %w(.jpg .png).to_json)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        field = item.flat_fields.find(&:attachment_field?)
        a1 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        a2 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        a3 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_extension(a3, 'x.png')
        put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { custom_fields: { "#{field.api_name}": [a1.id, a2.id, a3.id] } }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
        make_account_current
        ri = Account.current.requested_catalog_items.find(requested_item.id)
        saved = ri.field_attachments.where(parent_type: field.column_name)
        expect(saved.ids).to match_array([a1.id, a2.id, a3.id])
      end

      it '[Edit] accepts only allowed file types', testID: '61783131' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2, allowed_file_types: %w(.jpg .png).to_json)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        field = item.flat_fields.find(&:attachment_field?)
        jpg = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        png = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_extension(png, 'f.png')
        put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { custom_fields: { "#{field.api_name}": [jpg.id, png.id] } }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
      end

      it '[Edit] honors required property: cannot clear required field, accepts valid', testID: '61783137' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2, required: true)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        field = item.flat_fields.find(&:attachment_field?)
        put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { custom_fields: { "#{field.api_name}": [] } }.to_json,
            headers: headers
        expect(response).to have_http_status(:bad_request)
        make_account_current
        a1 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { custom_fields: { "#{field.api_name}": [a1.id] } }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
      end

      it '[Edit] preserves order of multiple attachment fields in edit form', testID: '61783138' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item(category.id)
        at1 = get_field({ type: :custom_attachment, label: 'Att 1', max_attachment_limit: 3 })
        at2 = get_field({ type: :custom_attachment, label: 'Att 2', max_attachment_limit: 3 })
        at3 = get_field({ type: :custom_attachment, label: 'Att 3', max_attachment_limit: 3 })
        item.fields = [at1, at2, at3]
        item.save!
        expected_attachment_fields = item.flat_fields.select(&:attachment_field?)
        expected_api_names = expected_attachment_fields.map(&:api_name)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        get "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}", headers: headers
        expect(response).to have_http_status(:ok)
        jr = parsed_response
        expect(jr['requested_item']['custom_fields'].keys).to eq(expected_api_names)
      end

      it '[Edit] shows error when total size exceeds 40 MB', testID: '61783140' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        allow(AccountConstants).to receive(:max_attachment_size_limit).and_return(40)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        field = item.flat_fields.find(&:attachment_field?)
        a1 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_size(a1, 25 * 1024 * 1024)
        a2 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_size(a2, 20 * 1024 * 1024)
        put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { custom_fields: { "#{field.api_name}": [a1.id, a2.id] } }.to_json,
            headers: headers
        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors'].first['message']).to include('it should not exceed 40 MB')
      end

      it '[Edit] accepts custom extensions when allowed', testID: '61783142' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2, allowed_file_types: %w(.customext).to_json)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        field = item.flat_fields.find(&:attachment_field?)
        att = build_fixture_attachment('/attachment.txt', :attachments, attachable_type: 'UserDraft')
        update_attachment_extension(att, 'data.customext')
        put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { custom_fields: { "#{field.api_name}": [att.id] } }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
      end

      it '[Edit] validates file count against allowed max', testID: '61783143' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        field = item.flat_fields.find(&:attachment_field?)
        a1 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        a2 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        a3 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { custom_fields: { "#{field.api_name}": [a1.id, a2.id, a3.id] } }.to_json,
            headers: headers
        expect(response).to have_http_status(:bad_request)
      end

      it '[Edit] accepts files within total allowed size', testID: '61783144' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        allow(AccountConstants).to receive(:max_attachment_size_limit).and_return(40)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        field = item.flat_fields.find(&:attachment_field?)
        a1 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_size(a1, 10 * 1024 * 1024)
        a2 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_size(a2, 10 * 1024 * 1024)
        a3 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_size(a3, 20 * 1024 * 1024)
        put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { custom_fields: { "#{field.api_name}": [a1.id, a2.id, a3.id] } }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
      end

      it '[Edit] accepts duplicate file names across files', testID: '61783146' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        field = item.flat_fields.find(&:attachment_field?)
        a1 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_extension(a1, 'dup.jpg')
        a2 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_extension(a2, 'dup.jpg')
        put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { custom_fields: { "#{field.api_name}": [a1.id, a2.id] } }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
      end

      it '[Edit] rejects updates when attachment field is deleted after form open', testID: '61783148' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 1)
        field = item.flat_fields.find(&:attachment_field?)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        stale_api = field.api_name
        # delete field post open
        item.delete_field(field.id)
        a1 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { custom_fields: { "#{stale_api}": [a1.id] } }.to_json,
            headers: headers
        expect(response).to have_http_status(:bad_request)
      end

      it '[Edit] validates existing tickets when file limits change', testID: '61783151' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item(category.id)
        at_field = get_field({ type: :custom_attachment, label: 'Attach', generate_id: :true })
        at_field[:field_options][:max_attachment_limit] = 3
        item.fields = [at_field]
        item.save!
        item.reload
        field = item.flat_fields.find(&:attachment_field?)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        a1 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        a2 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        # change limit to 1 then try to upload 2
        field.field_options['max_attachment_limit'] = 1
        item.save!
        put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { custom_fields: { "#{field.api_name}": [a1.id, a2.id] } }.to_json,
            headers: headers
        expect(response).to have_http_status(:bad_request)
      end

      it '[Edit] accepts files with different extensions when allowed', testID: '61783161' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, allowed_file_types: %w(.jpg .png .pdf).to_json)
        field = item.flat_fields.find(&:attachment_field?)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        jpg = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        png = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_extension(png, 'a.png')
        pdf = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_extension(pdf, 'b.pdf')
        put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { custom_fields: { "#{field.api_name}": [jpg.id, png.id, pdf.id] } }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
      end

      it '[Edit] accepts file of maximum allowed total size (40MB)', testID: '61783162' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        allow(AccountConstants).to receive(:max_attachment_size_limit).and_return(40)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 1)
        field = item.flat_fields.find(&:attachment_field?)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        big = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_size(big, 40 * 1024 * 1024)
        put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { custom_fields: { "#{field.api_name}": [big.id] } }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
      end

      it '[Edit] accepts files with special characters in name', testID: '61783163' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2)
        field = item.flat_fields.find(&:attachment_field?)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        att = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        update_attachment_extension(att, 'spécial_文件_файл @#&()[]{}!.jpg')
        put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { custom_fields: { "#{field.api_name}": [att.id] } }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
      end

      it '[Edit] accepts files with spaces in name', testID: '61783164' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2)
        field = item.flat_fields.find(&:attachment_field?)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        att = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_extension(att, 'my file name.jpg')
        put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { custom_fields: { "#{field.api_name}": [att.id] } }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
      end

      it '[Edit] accepts files with long names', testID: '61783165' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2)
        field = item.flat_fields.find(&:attachment_field?)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        long_name = ('a' * 170) + '.jpg'
        att = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_extension(att, long_name)
        put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { custom_fields: { "#{field.api_name}": [att.id] } }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
      end

      it '[Edit] accepts .zip files when allowed (compressed upload)', testID: '61783170' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 1, allowed_file_types: %w(.zip).to_json)
        field = item.flat_fields.find(&:attachment_field?)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        zip = build_fixture_attachment('/attachment.txt', :attachments, attachable_type: 'UserDraft'); update_attachment_extension(zip, 'archive.zip')
        put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { custom_fields: { "#{field.api_name}": [zip.id] } }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
      end

      it '[Edit] accepts .txt files when allowed (decompressed upload)', testID: '61783171' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 1, allowed_file_types: %w(.txt).to_json)
        field = item.flat_fields.find(&:attachment_field?)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        txt = build_fixture_attachment('/attachment.txt', :attachments, attachable_type: 'UserDraft'); update_attachment_extension(txt, 'readme.txt')
        put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { custom_fields: { "#{field.api_name}": [txt.id] } }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
      end

      it '[Edit] uses 40MB total size limit when attachment_40mb_limit flag is disabled', testID: '61783178' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        clear_flag(:attachment_40mb_limit)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2)
        field = item.flat_fields.find(&:attachment_field?)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        a1 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_size(a1, 21 * 1024 * 1024)
        a2 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft'); update_attachment_size(a2, 20 * 1024 * 1024)
        put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { custom_fields: { "#{field.api_name}": [a1.id, a2.id] } }.to_json,
            headers: headers
        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors'].first['message']).to include('it should not exceed 40 MB')
      end

      it '[Edit] attachment field validations work in section fields too', testID: '61787473' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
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
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, section_item.id, 1)
        requested_item.build_requested_item_value
        requested_item.save
        att = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        make_account_current
        put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              custom_fields: {
                "#{section_field.api_name}": section_field.choices.first.value,
                "#{att_field.api_name}": [att.id]
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
      end
    end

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
        let(:service_request) { create_service_request(requester_id: agent_user.id) }
        let(:requested_item) { create_catalog_requested_item(service_request.id, requested_item_with_rte_field.id, 1) }
        let(:initial_content) { '<p>Initial content</p>' }

        before do
          headers['HTTP_COOKIE'] = generate_cookie(agent_user)
          requested_item.requested_item_value_attributes = { rte_field.name => initial_content }
          requested_item.save!
        end

        it 'Verify RTE fields handle emojis', testID: %w(61774393 61774435) do
          headers['HTTP_COOKIE'] = generate_cookie(agent_user)
          test_content = '<p>Emojis: 😀 😃 😄 😁 😆 😅 😂 🤣 😊 😇</p>'
          put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
              params: {
                custom_fields: {
                  "#{rte_field.api_name}": test_content
                }
              }.to_json,
              headers: headers
          expect(response).to have_http_status(:ok)
          json = parsed_response
          expect(json['requested_item']['custom_fields'][rte_field.api_name]).to eq(test_content)
        end

        it 'Verify RTE fields handle special characters', testID: %w(61774392 61774434) do
          headers['HTTP_COOKIE'] = generate_cookie(agent_user)
          test_content = '<p>Special chars: !@#$%^&*()_+-=[]{}|;:\'",.<>/?`~</p>'
          put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
              params: {
                custom_fields: {
                  "#{rte_field.api_name}": test_content
                }
              }.to_json,
              headers: headers
          expect(response).to have_http_status(:ok)
          json = parsed_response
          expect(json['requested_item']['custom_fields'][rte_field.api_name]).to eq(::Helpdesk::HtmlSanitizer.clean(test_content))
        end

        it 'Verify submission validates and saves RTE data within standard form submission time', testID: '61774371' do
          headers['HTTP_COOKIE'] = generate_cookie(agent_user)
          test_content = '<p>Test Rich Text Field Content</p>'
          start_time = Time.zone.now
          put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
              params: {
                custom_fields: {
                  "#{rte_field.api_name}": test_content
                }
              }.to_json,
              headers: headers
          elapsed_time = Time.zone.now - start_time
          expect(response).to have_http_status(:ok)
          expect(elapsed_time).to be < 3 # seconds
          json = parsed_response
          expect(json['requested_item']['custom_fields'][rte_field.api_name]).to eq(test_content)
        end

        it 'Verify system sanitizes HTML and retains supported formatting when agent pastes rich content from external apps', testID: '61774366' do
          headers['HTTP_COOKIE'] = generate_cookie(agent_user)
          # Simulate content from external apps (Word, Google Docs) with supported formatting
          test_content = '<p><strong>Bold text</strong> <em>Italic text</em> <u>Underlined</u> <a href="example.com">Link</a></p><p><span style="color: rgb(255, 0, 0);">Colored text</span></p>'
          put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
              params: {
                custom_fields: {
                  "#{rte_field.api_name}": test_content
                }
              }.to_json,
              headers: headers
          expect(response).to have_http_status(:ok)
          json = parsed_response
          expect(json['requested_item']['custom_fields'][rte_field.api_name]).to eq(::Helpdesk::HtmlSanitizer.clean(test_content))
        end

        it 'Verify validation error is shown if RTE content exceeds character limit', testID: '61774362' do
          headers['HTTP_COOKIE'] = generate_cookie(agent_user)
          test_content = 'a' * (ApiConstants::MAX_RTE_LENGTH_TEXT + 1)
          put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
              params: {
                custom_fields: {
                  "#{rte_field.api_name}": test_content
                }
              }.to_json,
              headers: headers
          expect(response).to have_http_status(:bad_request)
          json = parsed_response
          expect(json['errors']).to be_present
          expect(json['errors'].first['field']).to eq(rte_field.api_name)
          expect("Has #{ApiConstants::MAX_RTE_LENGTH_TEXT + 1} characters, it should have minimum of 1 characters and can have maximum of #{ApiConstants::MAX_RTE_LENGTH_TEXT} characters").to(eq(json['errors'].first['message']))
        end

        it 'Verify system sanitizes content to prevent unsupported tags', testID: '61774359' do
          headers['HTTP_COOKIE'] = generate_cookie(agent_user)
          test_content = '<p>Valid HTML</p><script>alert("XSS")</script><style>body { color: red; }</style><iframe src="malicious.html"></iframe>'
          put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
              params: {
                custom_fields: {
                  "#{rte_field.api_name}": test_content
                }
              }.to_json,
              headers: headers
          expect(response).to have_http_status(:ok)
          json = parsed_response
          saved_content = json['requested_item']['custom_fields'][rte_field.api_name]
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
        let(:service_request) { create_service_request(requester_id: agent_user.id) }
        let(:requested_item) { create_catalog_requested_item(service_request.id, multi_rte_item.id, 1) }
        let(:initial_content) { '<p>Initial content</p>' }

        before do
          headers['HTTP_COOKIE'] = generate_cookie(agent_user)
          initial_values = rte_fields.each_with_object({}) { |field, initial_values| initial_values[field.name] = initial_content }
          requested_item.requested_item_value_attributes = initial_values
          requested_item.save!
        end

        it 'Verify no noticeable lag when a service item has 5 RTE fields', testID: %w(61774388 61774426) do
          headers['HTTP_COOKIE'] = generate_cookie(agent_user)
          test_content = '<p>Test content for RTE field</p>'
          custom_fields_params = rte_fields.each_with_object({}) { |field, custom_fields_params| custom_fields_params[field.api_name] = test_content }
          start_time = Time.zone.now
          put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
              params: {
                custom_fields: custom_fields_params
              }.to_json,
              headers: headers
          elapsed_time = Time.zone.now - start_time
          expect(response).to have_http_status(:ok)
          expect(elapsed_time).to be < 4 # seconds
          json = parsed_response
          rte_fields.each { |field| expect(json['requested_item']['custom_fields'][field.api_name]).to eq(test_content) }
          start_time = Time.zone.now
          get "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
              headers: headers
          elapsed_time = Time.zone.now - start_time
          expect(response).to have_http_status(:ok)
          expect(elapsed_time).to be < 2 # seconds
        end

        it 'Verify validation message is shown under each RTE field which exceeds size limit', testID: '61774363' do
          headers['HTTP_COOKIE'] = generate_cookie(agent_user)
          long_content = 'a' * (ApiConstants::MAX_RTE_LENGTH_TEXT + 1)
          put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
              params: {
                custom_fields: {
                  "#{rte_fields[0].api_name}": long_content,
                  "#{rte_fields[1].api_name}": long_content
                }
              }.to_json,
              headers: headers
          expect(response).to have_http_status(:bad_request)
          json = parsed_response
          expect(json['errors']).to be_present
          expect(json['errors'].length).to be >= 2
          error_fields = json['errors'].map { |error| error['field'] }
          expect(error_fields).to include(rte_fields[0].api_name)
          expect(error_fields).to include(rte_fields[1].api_name)
        end
      end

      it 'Verify agent form saves gracefully with maximum RTE fields each having maximum content size limit (5 MB)', testID: %w(61774385 61774423) do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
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
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, max_rte_item.id, 1)
        html_tags_length = '<p></p>'.length
        content_length = ApiConstants::MAX_RTE_LENGTH_TEXT - html_tags_length
        max_content = '<p>' + ('a' * content_length) + '</p>'
        expect(max_content.length).to eq(ApiConstants::MAX_RTE_LENGTH_TEXT)
        initial_values = rte_fields.each_with_object({}) { |field, initial_values| initial_values[field.name] = '<p>Initial</p>' }
        requested_item.requested_item_value_attributes = initial_values
        requested_item.save!
        custom_fields_params = rte_fields.each_with_object({}) { |field, custom_fields_params| custom_fields_params[field.api_name] = max_content }
        put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              custom_fields: custom_fields_params
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:ok)
        json = parsed_response
        rte_fields.each { |field| expect(json['requested_item']['custom_fields'][field.api_name]).to eq(max_content) }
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
        let(:service_request) { create_service_request(requester_id: agent_user.id) }
        let(:requested_item) { create_catalog_requested_item(service_request.id, mandatory_rte_item.id, 1) }
        let(:initial_content) { '<p>Initial content</p>' }

        before do
          requested_item.requested_item_value_attributes = { rte_field.name => initial_content }
          requested_item.save!
        end

        it 'Verify validation error is shown if required RTE field is left empty on submit', testID: '61774361' do
          headers['HTTP_COOKIE'] = generate_cookie(agent_user)
          put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
              params: {
                custom_fields: {
                  "#{rte_field.api_name}": ''
                }
              }.to_json,
              headers: headers
          expect(response).to have_http_status(:bad_request)
          json = parsed_response
          expect(json['errors']).to be_present
          expect(json['errors'].first['field']).to eq(rte_field.api_name)
          expect("Has 0 characters, it should have minimum of 1 characters and can have maximum of #{ApiConstants::MAX_RTE_LENGTH_TEXT} characters").to(eq(json['errors'].first['message']))
        end

        it 'Verify RTE field honors mandatory property set by admin', testID: '61774354' do
          headers['HTTP_COOKIE'] = generate_cookie(agent_user)
          expect(rte_field.required).to be true
          # Try to clear the mandatory field
          put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
              params: {
                custom_fields: {
                  "#{rte_field.api_name}": ''
                }
              }.to_json,
              headers: headers
          expect(response).to have_http_status(:bad_request)
          json = parsed_response
          expect(json['errors']).to be_present
          expect(json['errors'].first['field']).to eq(rte_field.api_name)
          # Verify it accepts valid content
          valid_content = '<p>Valid mandatory content</p>'
          put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
              params: {
                custom_fields: {
                  "#{rte_field.api_name}": valid_content
                }
              }.to_json,
              headers: headers
          expect(response).to have_http_status(:ok)
          json = parsed_response
          expect(json['requested_item']['custom_fields'][rte_field.api_name]).to eq(valid_content)
        end
      end
    end
  end

  describe 'GET /api/_/catalog/service-items/:id' do
    context '# rich text field order' do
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

      it 'Verify RTE field order in the form get API response', testID: %w(61774314 61774306 61774357 61774394) do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        multi_rte_item = create_service_item(category.id)
        rte_field1 = get_field({ type: :custom_rich_text, label: 'RTE Field 1' })
        rte_field2 = get_field({ type: :custom_rich_text, label: 'RTE Field 2' })
        rte_field3 = get_field({ type: :custom_rich_text, label: 'RTE Field 3' })
        multi_rte_item.fields = [rte_field1, rte_field2, rte_field3]
        multi_rte_item.save!
        expected_rte_fields = multi_rte_item.flat_fields.select { |field| field.type_as_token == 'rich_text' }
        expect(expected_rte_fields.count).to eq(3)
        expected_labels = expected_rte_fields.map(&:label)
        expected_api_names = expected_rte_fields.map(&:api_name)
        get "/api/_/catalog/service-items/#{multi_rte_item.id}", headers: headers
        expect(response).to have_http_status(:ok)
        item_response = parsed_response
        custom_fields = item_response['service_item']['custom_fields']
        rte_fields_in_response = custom_fields.select { |field| field['type'] == ::Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_rich_text] }
        expect(rte_fields_in_response.count).to eq(3)
        response_positions = rte_fields_in_response.map { |field| field['position'] }
        response_labels = rte_fields_in_response.map { |field| field['label'] }
        response_api_names = rte_fields_in_response.map { |field| field['api_name'] || field['name'] }
        expect(response_positions).to eq([1, 2, 3])
        expect(response_labels).to eq(expected_labels)
        expect(response_api_names).to eq(expected_api_names)
      end
    end
  end

  describe 'GET /api/_/tickets/:ticket_id/requested_items/:requested_item_id/custom-attachment-fields' do
    context '# attachment field - custom-attachment-fields' do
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

      it '[GET custom-attachment-fields] returns array of custom field attachments with URLs' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3)
        field = item.flat_fields.find(&:attachment_field?)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        a1 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'Catalog::RequestedItem')
        a1.update!(attachable_id: requested_item.id, parent_type: field.column_name)
        a2 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'Catalog::RequestedItem')
        a2.update!(attachable_id: requested_item.id, parent_type: field.column_name)

        get "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}/custom-attachment-fields", headers: headers
        expect(response).to have_http_status(:ok)
        arr = parsed_response['custom_attachment_fields']
        expect(arr).to be_a(Array)
        expect(arr.size).to be >= 2
        expect(arr.first['attachment_url']).to be_present
        expect(arr.first['parent_id']).to eq(requested_item.id)
      end

      it '[GET custom-attachment-fields] returns empty array when no field attachments present' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)

        get "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}/custom-attachment-fields", headers: headers
        expect(response).to have_http_status(:ok)
        arr = parsed_response['custom_attachment_fields']
        expect(arr).to eq([])
      end
    end
  end

  describe 'Workflow Engine' do
    include WorkflowsHelper

    context '# Workflow triggers' do
      before do
        enable_feature(:rte_fields)
        enable_feature(:formula_attachment_fields)
        enable_feature(:workflow)
        enable_flag(:itsm_sr_new_fields)
        Account.current.enable_support_v2
        Workspace.primary_workspace.make_current
        allow(AssetHelper).to receive(:cdn_url).and_return('image.png')
      end

      after do
        make_account_current
        disable_feature(:rte_fields)
        disable_feature(:formula_attachment_fields)
        clear_flag(:itsm_sr_new_fields)
        Account.current.disable_support_v2
      end

      it 'Verify workflow triggers when RTE field condition is met and sets priority to urgent', testID: %w(61792348 61792351 61792392 61792405) do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        multi_rte_item = create_service_item(category.id)
        multi_rte_item.fields = [
          get_field({ type: :custom_rich_text, label: 'RTE Field 1' }),
          get_field({ type: :custom_rich_text, label: 'RTE Field 2' }),
          get_field({ type: :custom_rich_text, label: 'RTE Field 3' })
        ]
        multi_rte_item.save!
        rte_fields = multi_rte_item.flat_fields
        workflow_config = {
          name: "RTE Not Empty Condition Workflow - #{Faker::Name.name}",
          description: 'Workflow to set priority when RTE field is not empty',
          status: Workflow::STATES[:active],
          position: 1,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          workspace_id: Workspace.current.display_id,
          additional_config: {
            1 => { c: '1', r: '1' },
            20001 => { c: '2', r: '1' },
            40001 => { c: '3', r: '1' }
          },
          events: [{
            wf_node: 1,
            data: { performer: { 'type' => '3' }, events: [{ name: 'service_request', value: 'create' }] },
            flow: { 1 => 20001, 20001 => { 1 => 40001 } },
            label: 'Service request is raised',
            nodes: [
              {
                wf_node: 20001,
                data: {
                  any: [{
                    evaluate_on: 'ticket',
                    name: 'requested_catalog_items',
                    parent_value: '',
                    multilevel_key: 'Ticket Fields',
                    multilevel_label: 'Ticket Fields.Requested items',
                    operator: 'includes_any',
                    value: [multi_rte_item.id.to_s],
                    subconditions: {
                      multi_rte_item.id.to_s => [{
                        name: rte_fields[0].name,
                        operator: 'is_not_empty',
                        field_type: 'custom_rich_text'
                      },
                      {
                        name: rte_fields[1].name,
                        operator: 'is_empty',
                        field_type: 'custom_rich_text'
                      },
                      {
                        name: rte_fields[2].name,
                        operator: 'contains',
                        field_type: 'custom_rich_text',
                        value: 'test'
                      }]
                    }
                  }]
                },
                label: 'Check RTE Field Not Empty'
              },
              {
                wf_node: 40001,
                data: {
                  target: 'ticket',
                  actions: [{ name: 'priority', value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] }]
                },
                label: 'Set Priority Urgent'
              }
            ]
          }]
        }
        create_consolidated_workflow(workflow_config)
        post "/api/_/catalog/service-items/#{multi_rte_item.display_id}/place-request",
          params: {
            email: agent_user.email,
            custom_fields: {
              "#{rte_fields[0].api_name}": 'Test',
              "#{rte_fields[1].api_name}": '<p><img src="inline/attachment?token=" style="width: auto;" class="fr-fil fr-dib" data-id="2219574"></p>',
              "#{rte_fields[2].api_name}": '<p>test content</p>'
            }
          }.to_json,
          headers: headers
        expect(response).to have_http_status(:ok)
        json = parsed_response
        service_request_id = json['service_request']['id']
        expect(service_request_id).to be_present
        make_account_current
        ActsAsTenant.current_tenant = Account.current
        service_request = Account.current.tickets.find_by(display_id: service_request_id)
        expect(service_request.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium])
        Sidekiq::Testing.inline! do
          enqueue_workflow({ 'service_request' => 'create' }, service_request.id, agent_user.id, 'Helpdesk::Ticket'.freeze)
        end
        service_request.reload
        expect(service_request.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent])
      end

      it 'Verify workflow triggers when Attachment field conditions (is_empty and is_not_empty) are met and sets priority to urgent', testID: %w(61792349 61792352 61792353 61792405) do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        multi_attachment_item = create_service_item(category.id)
        multi_attachment_item.fields = [
          get_field({ type: :custom_attachment, label: 'Attachment Field 1', max_attachment_limit: 3 }),
          get_field({ type: :custom_attachment, label: 'Attachment Field 2', required: false, max_attachment_limit: 3}),
        ]
        multi_attachment_item.save!
        attachment_fields = multi_attachment_item.flat_fields.select(&:attachment_field?)
        workflow_config = {
          name: "Attachment Is Empty/Not Empty Condition Workflow - #{Faker::Name.name}",
          description: 'Workflow to set priority when attachment field conditions are met',
          status: Workflow::STATES[:active],
          position: 1,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          workspace_id: Workspace.current.display_id,
          additional_config: {
            1 => { c: '1', r: '1' },
            20001 => { c: '2', r: '1' },
            40001 => { c: '3', r: '1' }
          },
          events: [{
            wf_node: 1,
            data: { performer: { 'type' => '3' }, events: [{ name: 'service_request', value: 'create' }] },
            flow: { 1 => 20001, 20001 => { 1 => 40001 } },
            label: 'Service request is raised',
            nodes: [
              {
                wf_node: 20001,
                data: {
                  any: [{
                    evaluate_on: 'ticket',
                    name: 'requested_catalog_items',
                    parent_value: '',
                    multilevel_key: 'Ticket Fields',
                    multilevel_label: 'Ticket Fields.Requested items',
                    operator: 'includes_any',
                    value: [multi_attachment_item.id.to_s],
                    subconditions: {
                      multi_attachment_item.id.to_s => [{
                        name: attachment_fields[0].name,
                        operator: 'is_not_empty',
                        field_type: 'custom_attachment',
                        column_name: attachment_fields[0].column_name
                      },
                      {
                        name: attachment_fields[1].name,
                        operator: 'is_empty',
                        field_type: 'custom_attachment',
                        column_name: attachment_fields[1].column_name
                      }]
                    }
                  }]
                },
                label: 'Check Attachment Field Is Empty/Not Empty'
              },
              {
                wf_node: 40001,
                data: {
                  target: 'ticket',
                  actions: [{ name: 'priority', value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] }]
                },
                label: 'Set Priority Urgent'
              }
            ]
          }]
        }
        create_consolidated_workflow(workflow_config)
        att1 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        att2 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        post "/api/_/catalog/service-items/#{multi_attachment_item.display_id}/place-request",
          params: {
            email: agent_user.email,
            custom_fields: {
              "#{attachment_fields[0].api_name}": [att1.id, att2.id]
            }
          }.to_json,
          headers: headers
        expect(response).to have_http_status(:ok)
        json = parsed_response
        service_request_id = json['service_request']['id']
        expect(service_request_id).to be_present
        make_account_current
        ActsAsTenant.current_tenant = Account.current
        service_request = Account.current.tickets.find_by(display_id: service_request_id)
        expect(service_request.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium])
        Sidekiq::Testing.inline! do
          enqueue_workflow({ 'service_request' => 'create' }, service_request.id, agent_user.id, 'Helpdesk::Ticket'.freeze)
        end
        service_request.reload
        expect(service_request.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent])
      end

      it 'Verify workflow engine includes RTE, Attachment and shared fields in field picker and triggers correctly', testID: %w(61792393) do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        combined_fields_item = create_service_item(category.id)
        combined_fields_item.fields = [
          get_field({ type: :custom_rich_text, label: 'RTE Field' }),
          get_field({ type: :custom_attachment, label: 'Attachment Field', max_attachment_limit: 3, required: false }),
          get_field({ type: :custom_text, label: 'Text Field' }),
          get_field({ type: :custom_dropdown, label: 'Dropdown Field' })
        ]
        combined_fields_item.save!
        all_fields = combined_fields_item.flat_fields
        rte_field = all_fields.find { |f| f.field_type.to_s.include?('rich_text') }
        attachment_field = all_fields.find(&:attachment_field?)
        text_field = all_fields.find { |f| f.field_type.to_sym == :custom_text }
        dropdown_field = all_fields.find { |f| f.field_type.to_sym == :custom_dropdown }
        workflow_config = {
          name: "Combined RTE, Attachment and Shared Fields Workflow - #{Faker::Name.name}",
          description: 'Workflow to verify RTE, Attachment and shared fields in field picker',
          status: Workflow::STATES[:active],
          position: 1,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          workspace_id: Workspace.current.display_id,
          additional_config: {
            1 => { c: '1', r: '1' },
            20001 => { c: '2', r: '1' },
            40001 => { c: '3', r: '1' }
          },
          events: [{
            wf_node: 1,
            data: { performer: { 'type' => '3' }, events: [{ name: 'service_request', value: 'create' }] },
            flow: { 1 => 20001, 20001 => { 1 => 40001 } },
            label: 'Service request is raised',
            nodes: [
              {
                wf_node: 20001,
                data: {
                  any: [{
                    evaluate_on: 'ticket',
                    name: 'requested_catalog_items',
                    parent_value: '',
                    multilevel_key: 'Ticket Fields',
                    multilevel_label: 'Ticket Fields.Requested items',
                    operator: 'includes_any',
                    value: [combined_fields_item.id.to_s],
                    subconditions: {
                      combined_fields_item.id.to_s => [
                        {
                          name: rte_field.name,
                          operator: 'is_not_empty',
                          field_type: 'custom_rich_text'
                        },
                        {
                          name: attachment_field.name,
                          operator: 'is_not_empty',
                          field_type: 'custom_attachment',
                          column_name: attachment_field.column_name
                        },
                        {
                          name: text_field.name,
                          operator: 'is_not_empty',
                          field_type: 'custom_text'
                        },
                        {
                          name: dropdown_field.name,
                          operator: 'is_not_empty',
                          field_type: 'custom_dropdown'
                        }
                      ]
                    }
                  }]
                },
                label: 'Check RTE, Attachment and Shared Fields'
              },
              {
                wf_node: 40001,
                data: {
                  target: 'ticket',
                  actions: [{ name: 'priority', value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] }]
                },
                label: 'Set Priority Urgent'
              }
            ]
          }]
        }
        create_consolidated_workflow(workflow_config)
        att1 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        dropdown_choice = dropdown_field.choices.first.value
        post "/api/_/catalog/service-items/#{combined_fields_item.display_id}/place-request",
          params: {
            email: agent_user.email,
            custom_fields: {
              "#{rte_field.api_name}": '<p>RTE content with rich text</p>',
              "#{attachment_field.api_name}": [att1.id],
              "#{text_field.api_name}": 'Sample text value',
              "#{dropdown_field.api_name}": dropdown_choice
            }
          }.to_json,
          headers: headers
        expect(response).to have_http_status(:ok)
        json = parsed_response
        service_request_id = json['service_request']['id']
        expect(service_request_id).to be_present
        make_account_current
        ActsAsTenant.current_tenant = Account.current
        service_request = Account.current.tickets.find_by(display_id: service_request_id)
        expect(service_request.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium])
        Sidekiq::Testing.inline! do
          enqueue_workflow({ 'service_request' => 'create' }, service_request.id, agent_user.id, 'Helpdesk::Ticket'.freeze)
        end
        service_request.reload
        expect(service_request.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent])
      end

      it 'Verify workflow handles gracefully when RTE and Attachment fields used in workflow are later deleted', testID: %w(61792387) do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        combined_item = create_service_item(category.id)
        combined_item.fields = [
          get_field({ type: :custom_rich_text, label: 'RTE Field To Delete' }),
          get_field({ type: :custom_attachment, label: 'Attachment Field To Delete', max_attachment_limit: 3 }),
          get_field({ type: :custom_text, label: 'Text Field' })
        ]
        combined_item.save!
        all_fields = combined_item.flat_fields
        rte_field = all_fields.find { |f| f.field_type.to_s.include?('rich_text') }
        attachment_field = all_fields.find(&:attachment_field?)
        text_field = all_fields.find { |f| f.field_type.to_sym == :custom_text }
        workflow_config = {
          name: "RTE and Attachment Field Deletion Workflow - #{Faker::Name.name}",
          description: 'Workflow to verify graceful handling when RTE and Attachment fields are deleted',
          status: Workflow::STATES[:active],
          position: 1,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          workspace_id: Workspace.current.display_id,
          additional_config: {
            1 => { c: '1', r: '1' },
            20001 => { c: '2', r: '1' },
            40001 => { c: '3', r: '1' }
          },
          events: [{
            wf_node: 1,
            data: { performer: { 'type' => '3' }, events: [{ name: 'service_request', value: 'create' }] },
            flow: { 1 => 20001, 20001 => { 1 => 40001 } },
            label: 'Service request is raised',
            nodes: [
              {
                wf_node: 20001,
                data: {
                  any: [{
                    evaluate_on: 'ticket',
                    name: 'requested_catalog_items',
                    parent_value: '',
                    multilevel_key: 'Ticket Fields',
                    multilevel_label: 'Ticket Fields.Requested items',
                    operator: 'includes_any',
                    value: [combined_item.id.to_s],
                    subconditions: {
                      combined_item.id.to_s => [
                        {
                          name: rte_field.name,
                          operator: 'is_not_empty',
                          field_type: 'custom_rich_text'
                        },
                        {
                          name: attachment_field.name,
                          operator: 'is_not_empty',
                          field_type: 'custom_attachment',
                          column_name: attachment_field.column_name
                        },
                        {
                          name: text_field.name,
                          operator: 'is_not_empty',
                          field_type: 'custom_text'
                        }
                      ]
                    }
                  }]
                },
                label: 'Check RTE and Attachment Fields Not Empty'
              },
              {
                wf_node: 40001,
                data: {
                  target: 'ticket',
                  actions: [{ name: 'priority', value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] }]
                },
                label: 'Set Priority Urgent'
              }
            ]
          }]
        }
        create_consolidated_workflow(workflow_config)
        att1 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        post "/api/_/catalog/service-items/#{combined_item.display_id}/place-request",
          params: {
            email: agent_user.email,
            custom_fields: {
              "#{rte_field.api_name}": '<p>RTE content before field deletion</p>',
              "#{attachment_field.api_name}": [att1.id],
              "#{text_field.api_name}": 'Some text value'
            }
          }.to_json,
          headers: headers
        expect(response).to have_http_status(:ok)
        json = parsed_response
        service_request_id = json['service_request']['id']
        expect(service_request_id).to be_present
        make_account_current
        ActsAsTenant.current_tenant = Account.current
        service_request = Account.current.tickets.find_by(display_id: service_request_id)
        expect(service_request.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium])
        combined_item.update_field(rte_field.id, deleted: true)
        combined_item.update_field(attachment_field.id, deleted: true)
        combined_item.reload
        expect do
          Sidekiq::Testing.inline! do
            enqueue_workflow({ 'service_request' => 'create' }, service_request.id, agent_user.id, 'Helpdesk::Ticket'.freeze)
          end
        end.not_to raise_error
        service_request.reload
        expect(service_request.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent])
      end
    end
  end
end
