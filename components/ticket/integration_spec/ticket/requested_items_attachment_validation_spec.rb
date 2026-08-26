# frozen_string_literal: true

# Attachment validation specs (with updated expect statements) moved from requested_items_spec.rb
# to reduce main file size and group attachment validation expectations.
RSpec.describe 'API Requested Items - Attachment validation', type: :request do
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

      it 'rejects attachment with disallowed extension', testID: '61783075' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        jpg_attachment = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, allowed_file_types: %w(.pdf).to_json)
        field = item.flat_fields.first
        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
            params: {
              email: agent_user.email,
              custom_fields: {
                "#{field.api_name}": [jpg_attachment.id]
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        expect(json['errors'].first['message']).to include('JPG files are no longer supported')
      end

      it 'returns validation error when attachment count exceeds max_attachment_limit on place-request', testID: %w(61783076 61783092) do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 1)
        field = item.flat_fields.find(&:attachment_field?)
        att_one = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        att_two = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
            params: {
              email: agent_user.email,
              custom_fields: {
                "#{field.api_name}": [att_one.id, att_two.id]
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        expect(json['errors'].first['message']).to include('your admin has set a limit of 1 file')
      end

      it 'returns validation error when child item attachment count exceeds max_attachment_limit' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        parent_item = create_service_item(category.id)
        child_item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 1)
        make_item_as_bundle_item(parent_item, child_item)
        child_field = child_item.flat_fields.find(&:attachment_field?)
        att_one = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        att_two = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')

        post "/api/_/catalog/service-items/#{parent_item.display_id}/place-request",
            params: {
              email: agent_user.email,
              child_items: [
                {
                  service_item_id: child_item.display_id,
                  custom_fields: {
                    "#{child_field.api_name}": [att_one.id, att_two.id]
                  }
                }
              ]
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        expect(json['errors'].first['field']).to include('child_items_0_')
        expect(json['errors'].first['message']).to include('your admin has set a limit of 1 file')
      end

      it 'returns validation error when child item attachment has disallowed extension' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        parent_item = create_service_item(category.id)
        child_item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, allowed_file_types: %w(.pdf).to_json)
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
        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        expect(json['errors'].first['field']).to include('child_items_0_')
        expect(json['errors'].first['message']).to include('JPG files are no longer supported')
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

      it 'rejects attachment with disallowed extension', testID: '61783141' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, allowed_file_types: %w(.pdf).to_json)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        field = item.flat_fields.find(&:attachment_field?)
        attachment = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              custom_fields: {
                "#{field.api_name}": [attachment.id]
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        expect(json['errors'].first['message']).to include('JPG files are no longer supported')
      end

      it 'returns validation error when attachment count exceeds max_attachment_limit on requested item edit' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 1, required: true)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        field = item.flat_fields.find(&:attachment_field?)

        att_one = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        att_two = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')

        put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              custom_fields: {
                "#{field.api_name}": [att_one.id, att_two.id]
              }
            }.to_json,
            headers: headers
        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        expect(json['errors'].first['message']).to include('your admin has set a limit of 1 file')
      end

      it '[Edit] applies new validation when allowed file types change', testID: '61783150' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2, allowed_file_types: %w(.jpg).to_json)
        field = item.flat_fields.find(&:attachment_field?)
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        # change to pdf only
        field.field_options['allowed_file_types'] = %w(.pdf).to_json
        item.save!
        a1 = build_fixture_attachment('/image33kb.jpg', :attachments, attachable_type: 'UserDraft')
        put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: { custom_fields: { "#{field.api_name}": [a1.id] } }.to_json,
            headers: headers
        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors'].first['message']).to include('JPG files are no longer supported')
      end
    end
  end
end
