# frozen_string_literal: true

require 'spec_helper'

describe Support::V2::Catalog::ItemsController do
  include GroupHelper
  include APIAuthHelper
  include Catalog::ItemHelper
  include Itil::RequesterGroupHelper
  include AttachmentHelper
  include WorkspaceHelper
  include UsersHelper
  include Catalog::ItemHelper
  include ClientHelper
  include Itil::MultiportalHelper
  include DepartmentsTestHelper
  setup :activate_authlogic

  before_all do
    @account.features.service_catalog.create
    @category = create_service_category
    @package = create_service_item_with_additional_items(@category.id)
    @item = create_service_item(@category.id)
    @error_keys = ["error"]
    @show_keys = %w[id display_id name description quantity_visibility requested_for icon_url short_description
      attachment_visibility cc_enabled? cc_only_company? ci_type_id package loaned? fields locations attachment_mandatory category]
    @additional_items_keys = %w[id name display_id short_description description quantity_visibility icon_url mandatory attachment_mandatory attachment_visibility]
    @service_request_keys = %w[id subject human_display_id workspace_id]
    @business_rules_key = %w[business_rules user items_data]
    @user = create_dummy_customer
    @sd_agent_role = @account.roles.find_by(name: 'IT Agent')
    @admin_agent = get_admin
    @requester_group = create_requester_group(@account)
    @requester_group_user = add_new_user(@account, requester_group_ids: [@requester_group.id])
    @requester_group_item = create_service_item(@category.id, group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level], requester_group_visibilities: {group_id: @requester_group.id})
    Integrations::Application.install_or_update('freshdesk', @account.id, {fd_domain: @account.full_domain, integration_id: Random.rand(100)})
  end

  before(:each) do
    allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
  end

  describe '#business_rules' do
    context 'when business rules enabled' do
      it 'responds with rule details' do
        log_in(create_dummy_customer)
        item = create_service_item(@category.id)
        rule_data = {'action_data': {'action': [{'name': %W(cf_test_1 cf_number_2), 'property': 'unmandate'}]}, 'condition_data': {'any': nil}}
        business_rule = FactoryBot.build(:business_rule, rule_data: rule_data, flags: 1, 'module_type': 2, 'form_type': 2, item_id: item.display_id)
        business_rule.save(validate: false)
        get :business_rules, params: { form_type: 'edit_form', item_id: item.display_id }, format: :json
        expect(response).to have_http_status(:ok)
        expect(parse_json(response).keys).to match_array(@business_rules_key)
        @account.features.business_rules.destroy
      end

      it 'responds with rule details condition data' do
        log_in(create_dummy_customer)
        item = create_service_item(@category.id)
        rule_data = {'action_data': {'action': nil}, 'condition_data': {'all': [{'name': 'cf_test_1', 'operator': 'is', 'value': 'official', 'evaluate_on': 'service_request', 'field_type': 'custom_text'}, {'name': 'cf_abc_1', 'nested_levels': 'cf_general_2', 'operator': 'is', 'value': 'official', 'evaluate_on': 'service_request', 'field_type': 'custom_text'}]}}
        business_rule = FactoryBot.build(:business_rule, rule_data: rule_data, flags: 1, 'module_type': 2, 'form_type': 2, item_id: item.display_id)
        business_rule.save(validate: false)
        get :business_rules, params: { form_type: 'edit_form', item_id: item.display_id }, format: :json
        expect(response).to have_http_status(:ok)
        expect(parse_json(response).keys).to match_array(@business_rules_key)
        @account.features.business_rules.destroy
      end
    end

    context 'when disable search requester business rule is enabled' do
      before(:each) do
        @account.features.business_rules.create
        @item = create_service_item(@category.id)
        rule_data = {'action_data': {'action': [{'name': ['search_requester'], 'property': 'disable'}]}, 'condition_data': {'all': nil}}
        business_rule = FactoryBot.build(:business_rule, rule_data: rule_data, flags: 1, 'module_type': 2, 'form_type': 1, item_id: @item.id)
        business_rule.save(validate: false)
        @requester = create_dummy_customer
        log_in(@requester)
      end

      it 'allows requester to create service request for item with disable search requester rule' do
        post :service_request, params: { requester_email: @requester.email, requested_for_email: @requester.email,
          requested_item_values: { "#{@item.display_id}": { item_id: "#{@item.id}", selected: true, requested_item_value_attributes: {} } }, id: "#{@item.display_id}"
        }, format: :json
        expect(response).to have_http_status(:created)
        expect(JSON.parse(response.body).keys).to include('id', 'subject', 'human_display_id')
        @account.features.business_rules.destroy
      end
    end
  end

  describe '#show' do
    context 'when item is found' do
      it 'responds with catalog item' do
        log_in(create_dummy_customer)
        item = create_service_item(@category.id)
        get :show, params: { id: item.display_id }, format: :json
        expect(response).to have_http_status(:ok)
        expect(parse_json(response).keys).to match_array(@show_keys)
      end
    end

    context 'when item is not found' do
      it 'responds with not found' do
        log_in(create_dummy_customer)
        get :show, params: { id: -1 }, format: :json
        expect(response).to have_http_status(:not_found)
      end
    end

    context 'when user is not logged in' do
      it 'response with unauthorized error' do
        item = create_service_item(@category.id)
        get :show, params: { id: item.display_id }, format: :json
        expect(response).to have_http_status(:unauthorized)
        expect(session['return_to']).to include("/support/catalog/items/#{item.id}")
        expect(session['return_to']).to include("json")
      end
    end

    context 'when freddy trace id is present' do
      it 'calls freddy feedback' do
        log_in(create_dummy_customer)
        item = create_service_item(@category.id)
        params = { id: item.display_id, trace_id: '1234' }
        expect_any_instance_of(ServiceBot::Freddy::Feedback).to receive(:call)
        get :show, params: params, format: :json
      end
    end

    context 'when freddy trace id is not present' do
      it 'does not call freddy feedback' do
        log_in(create_dummy_customer)
        item = create_service_item(@category.id)
        params = { id: item.display_id }
        expect_any_instance_of(ServiceBot::Freddy::Feedback).not_to receive(:call)
        get :show, params: params, format: :json
      end
    end
  end

  describe "#additional_items" do

    context "when user not logged in" do
      it 'returns unauthorized error message' do
        get :additional_items, params: { id: @package.display_id }, format: :json
        expect(response).to have_http_status(:unauthorized)
      end
    end

    context "when user is logged in" do

      context "when service catalog feature is disabled" do
        it 'returns forbidden error message' do
          begin
            Account.current.features.service_catalog.destroy!
            log_in(create_dummy_customer)
            get :additional_items, params: { id: @package.display_id }, format: :json
            expect(response).to have_http_status(:forbidden)
            expect(parse_json(response).keys).to match_array(@error_keys)
          ensure
            Account.current.features.service_catalog.create
          end
        end
      end

      context "when service catalog feature is enabled" do

        context "when item is found" do
          it 'return with items json' do
            log_in(create_dummy_customer)
            get :additional_items, params: { id: @package.display_id }, format: :json
            expect(response).to have_http_status(:ok)
            expect(parse_json(response)["additional_items"].first.keys).to match_array(@additional_items_keys)
          end

          it 'return with items json with translations' do
            allow(MultiLingual::TranslationService).to receive(:should_translate?).and_return(true)
            log_in(create_dummy_customer)
            get :additional_items, params: { id: @package.display_id }, format: :json
            expect(response).to have_http_status(:ok)
            expect(parse_json(response)['additional_items'].first.keys).to match_array(@additional_items_keys)
          end
        end

        context "when item is not found" do
          it 'returns not_found error message' do
            log_in(create_dummy_customer)
            get :additional_items, params: { id: -1 }, format: :json
            expect(response).to have_http_status(:not_found)
          end
        end

      end
    end
  end

  describe "#service_request" do
    context 'when request raised from mobile' do
      it 'shows the source as phone in ticket' do
        allow_any_instance_of(Support::Catalog::Items::PlaceOrder).to receive(:is_native_mobile?).and_return(true)
        log_in(create_dummy_customer)
        post :service_request, params: { requester_email: @customer.email, requested_for_email: @customer.email, is_parent: '',
          requested_item_values: { "#{@item.display_id}": { item_id: "#{@item.id}", requested_item_value_attributes: {  } }}, id: "#{@item.display_id}" }, format: :json
        expect(response).to have_http_status(:success)
        source = Account.current.tickets.find_by(display_id: JSON.parse(response.body)['id']).source
        expect(source).to eq(TicketConstants::SOURCE_KEYS_BY_TOKEN[:phone])
      end
    end

    context "When a customer places a Service Request" do
      it 'returns service_request_keys when service request placed successfully' do
        log_in(create_dummy_customer)
        post :service_request, params: { requester_email: @customer.email, requested_for_email: @customer.email, is_parent: "",
          requested_item_values: { "#{@item.display_id}": { item_id: "#{@item.id}", requested_item_value_attributes: {  } }}, id: "#{@item.display_id}" }, format: :json
        expect(response).to have_http_status(:success)
        service_request = JSON.parse response.body
        expect(service_request.keys).to eq(@service_request_keys)
        expect(assigns[:service_request].requester.id).to eq(@customer.id)
      end
      it 'returns forbidden message when invalid emails are given' do
        @account.features.restricted_helpdesk.create
        @account.features.helpdesk_restriction_toggle.create
        @account.helpdesk_permissible_domains.new(domain: "freshservicedev.com").save
        user = create_dummy_customer
        invalid_emails = 'test1@invalidfreshservicedev.com'
        log_in(user)
        post :service_request, params: { requester_email: invalid_emails, requested_for_email: invalid_emails, is_parent: "",
          requested_item_values: { "#{@item.display_id}": { item_id: "#{@item.id}", requested_item_value_attributes: {  } }}, id: "#{@item.display_id}" }, format: :json
        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.body).to include(invalid_emails)
        expect(parse_json(response).keys).to match_array(@error_keys)
        @account.reload
        @account.reset_feature_from_cache_variable
        @account.features.restricted_helpdesk.destroy
        @account.features.helpdesk_restriction_toggle.destroy
        restricted_domain = @account.helpdesk_permissible_domains.find_by(domain: "freshservicedev.com")
        restricted_domain.destroy if restricted_domain
      end
      it "returns forbidden error message when item isn't accessible" do
        log_in(create_dummy_customer)
        post :service_request, params: { requester_email: @customer.email, requested_for_email: @customer.email, is_parent: "",
        requested_item_values: { "#{@item.display_id}": { item_id: '-1', requested_item_value_attributes: {  }, selected: 'true'}}, id: "#{@item.display_id}" }, format: :json
        expect(response).to have_http_status(:forbidden)
        expect(parse_json(response).keys).to match_array(@error_keys)
      end
      it "returns unprocessable entity error message when service request isn't placed" do
        log_in(create_dummy_customer)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:save_ticket).and_return(false)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:errors).and_return(ActiveModel::Errors.new(Helpdesk::Ticket.new).tap { |e| e.add(:error, "Service Request couldn't be placed") })
        post :service_request, params: { requester_email: @customer.email, requested_for_email: @customer.email, is_parent: "",
          requested_item_values: { "#{@item.display_id}": { item_id: "#{@item.id}", requested_item_value_attributes: {  } }}, id: "#{@item.display_id}" }, format: :json
        expect(response).to have_http_status(:unprocessable_entity)
        expect(parse_json(response).keys).to match_array(@error_keys)
        service_request = JSON.parse response.body
        expect(service_request.dig('error', 'error')).to eq(["Service Request couldn't be placed"])
      end

      context '#validate_mandatory_fields' do
        context 'when all mandatory field values present' do
          it 'creates the service request without error' do
            allow_any_instance_of(Catalog::MandatoryItemFieldValidator).to receive(:call).and_return(true)
            log_in(create_dummy_customer)
            post :service_request, params: { requester_email: @customer.email, requested_for_email: @customer.email, is_parent: '',
              requested_item_values: { "#{@item.display_id}": { item_id: "#{@item.id}", requested_item_value_attributes: {  } }}, id: "#{@item.display_id}" }, format: :json
            expect(response).to have_http_status(:success)
          end
        end

        context 'mandatory field values is missing' do
          context 'when validation flag is enabled' do
            it 'show mandatory field missing message' do
              begin
                BaseRedis.sadd(Redis::RedisKeys::ITEM_MANDATORY_FIELD_VALIDATION_ENABLED, Account.current.id)
                allow_any_instance_of(Catalog::MandatoryItemFieldValidator).to receive(:call).and_return(false)
                log_in(create_dummy_customer)
                post :service_request, params: { requester_email: @customer.email, requested_for_email: @customer.email, is_parent: '',
                  requested_item_values: { "#{@item.display_id}": { item_id: "#{@item.id}", requested_item_value_attributes: {  } }}, id: "#{@item.display_id}" }, format: :json
                expect(response).to have_http_status(422)
                error_response = JSON.parse(response.body)
                expect(error_response['error']['mandatory'].first).to eq(I18n.t('closure_rules.ticket_errors.mandatory_fields'))
              ensure
                BaseRedis.srem(Redis::RedisKeys::ITEM_MANDATORY_FIELD_VALIDATION_ENABLED, Account.current.id)
              end
            end
          end

          context 'when validation flag is disabled' do
            it 'logs the error and submit the service request' do
              allow(Rails.logger).to receive(:error)
              allow_any_instance_of(Catalog::MandatoryItemFieldValidator).to receive(:call).and_return(false)
              log_in(create_dummy_customer)
              post :service_request, params: { requester_email: @customer.email, requested_for_email: @customer.email, is_parent: '',
                requested_item_values: { "#{@item.display_id}": { item_id: "#{@item.id}", requested_item_value_attributes: {  } }}, id: "#{@item.display_id}" }, format: :json
              expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
              expect(Rails.logger).to have_received(:error).with(include("#{I18n.t('closure_rules.ticket_errors.mandatory_fields')}")).once
            end
          end
        end

        context 'content fields' do
          it 'should not raise error for custom_static_rich_text field is required' do
            BaseRedis.sadd(Redis::RedisKeys::ITEM_MANDATORY_FIELD_VALIDATION_ENABLED, Account.current.id)
            log_in(create_dummy_customer)
            item = create_service_item_with_custom_dropdown_field_and_content_field(@category.id, { required: true })
            field_data = { item.custom_fields.first.name => 'Text' }
            post :service_request, params: { requester_email: @customer.email, requested_for_email: @customer.email, is_parent: '',
                                             requested_item_values: { item.display_id.to_s => { item_id: item.id, requested_item_value_attributes: field_data } }, id: item.display_id }, format: :json
            expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          ensure
            BaseRedis.srem(Redis::RedisKeys::ITEM_MANDATORY_FIELD_VALIDATION_ENABLED, Account.current.id)
          end
        end
      end

      it 'should throw access denied error when requester cannot edit that field' do
        log_in(create_dummy_customer)
        item = create_catalog_item_with_2_custom_fields
        item.custom_fields.first.field_options['requester_can_edit'] = 'false'
        item.save
        field_data = { item.custom_fields.first.name => 'Text' }
        post :service_request, params: { requester_email: @customer.email, requested_for_email: @customer.email, is_parent: '',
                                         requested_item_values: { item.display_id.to_s => { item_id: item.id, requested_item_value_attributes: field_data }}, id: item.display_id }, format: :json
        expect(response).to have_http_status(422)
      end

      it 'should not throw unprocessable entity error when nested child fields has no requester_can_edit option' do
        log_in(create_dummy_customer)
        item = create_service_item(@category.id)
        fields = [get_field({ type: :nested_field }), get_field({ type: :custom_dropdown })]
        fields[0]['fields'][0]['field_options']['requester_can_edit'] = nil
        fields[0]['fields'][0]['field_options']['displayed_to_requester'] = nil
        item.fields = fields
        item.save
        field_data = { item.custom_fields.first.name => 'category 1', item.custom_fields.first.fields.first.name => 'subcategory 1' }
        post :service_request, params: { requester_email: @customer.email, requested_for_email: @customer.email, is_parent: '',
                                         requested_item_values: { item.display_id.to_s => { item_id: item.id, requested_item_value_attributes: field_data } }, id: item.display_id }, format: :json
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should not throw unprocessable entity error when nested child fields has no visible_in_portal option' do
        log_in(create_dummy_customer)
        item = create_service_item(@category.id)
        fields = [get_field({ type: :nested_field }), get_field({ type: :custom_dropdown })]
        fields[1][:field_options][:visible_in_portal] = nil
        item.fields = fields
        item.save
        field_data = { item.custom_fields.first.name => 'category 1', item.custom_fields.first.fields.first.name => 'subcategory 1' }
        post :service_request, params: { requester_email: @customer.email, requested_for_email: @customer.email, is_parent: '',
                                         requested_item_values: { item.display_id.to_s => { item_id: item.id, requested_item_value_attributes: field_data } }, id: item.display_id }, format: :json
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      end
    end

    context 'when ITEM_TYPE_FIELD_VALIDATION_ENABLED is enabled' do
      context 'when valid params are passed' do
        it 'creates service request' do
          user = create_dummy_customer
          log_in(user)
          sr_item = create_service_item(@category.id)
          add_custom_fields_to_item(sr_item)
          BaseRedis.set_key(Redis::RedisKeys::ITEM_TYPE_FIELD_VALIDATION_ENABLED, true)
          allow_any_instance_of(Support::Catalog::ItemsValidator).to receive(:valid?).and_return(true)
          post :service_request, params: {
            requested_item_values: { "#{sr_item.display_id}": { item_id: "#{sr_item.id}"}}, id: "#{sr_item.display_id}" }, format: :json
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        end

        it 'creates service request with default subject even if subject param is passed' do
          user = create_dummy_customer
          log_in(user)
          sr_item = create_service_item(@category.id)
          subject = Faker::Lorem.characters(number: 10)
          expected_subject = "Request for : #{sr_item.name}"
          add_custom_fields_to_item(sr_item)
          BaseRedis.set_key(Redis::RedisKeys::ITEM_TYPE_FIELD_VALIDATION_ENABLED, true)
          allow_any_instance_of(Support::Catalog::ItemsValidator).to receive(:valid?).and_return(true)
          post :service_request, params: {
            requested_item_values: { "#{sr_item.display_id}": { item_id: "#{sr_item.id}"}}, id: "#{sr_item.display_id}" }, format: :json
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          parsed_response = JSON.parse(response.body)
          expect(parsed_response['subject']).to eq(expected_subject)
          expect(parsed_response['subject']).not_to eq(subject)
        end
      end
      context 'when invalid params are passed' do
        it 'returns unprocessable entity' do
          user = create_dummy_customer
          log_in(user)
          sr_item = create_service_item(@category.id)
          add_custom_fields_to_item(sr_item)
          sr_item.reload
          custom_field = sr_item.all_custom_fields.find { |f| f.field_type.to_s == 'custom_text' }
          expect(custom_field).to be_present
          BaseRedis.set_key(Redis::RedisKeys::ITEM_TYPE_FIELD_VALIDATION_ENABLED, true)
          # Stub valid? to return false and populate @errors; stubbing false without assigning @errors leaves
          # errors empty, so item_field_type_validator_valid? would return true after exclude_br and skip 422.
          allow_any_instance_of(Support::Catalog::ItemsValidator).to receive(:valid?) do |instance|
            instance.instance_variable_set(:@errors, [
              {
                field: custom_field.api_name,
                message: 'Invalid',
                code: 'invalid_value',
                meta: { type: 'inline' }
              }
            ])
            false
          end
          post :service_request, params: {
            requested_item_values: { "#{sr_item.display_id}": { item_id: "#{sr_item.id}", requested_item_value_attributes: {} }}, id: "#{sr_item.display_id}" }, format: :json
          expect(response).to have_http_status(:unprocessable_entity)
        end
      end
    end

    context 'when ITEM_TYPE_FIELD_VALIDATION_ENABLED is disable' do
      it 'creates service request' do
        user = create_dummy_customer
        log_in(user)
        sr_item = create_service_item(@category.id)
        add_custom_fields_to_item(sr_item)
        BaseRedis.remove_key(Redis::RedisKeys::ITEM_TYPE_FIELD_VALIDATION_ENABLED)
        allow_any_instance_of(Support::Catalog::ItemsValidator).to receive(:valid?).and_return(true)
        post :service_request, params: {
          requested_item_values: { "#{sr_item.display_id}": { item_id: "#{sr_item.id}"}}, id: "#{sr_item.display_id}" }, format: :json
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      end
    end

    context 'when setting department_id from support portal' do
      let(:department) { create_department(account_id: @account.id) }
      let(:non_main_portal) { create_itil_portal(department.id) }
      let(:main_portal) { @account.main_portal }
      let(:user) { create_dummy_customer }
      let(:sr_item) { create_service_item(@category.id) }

      before(:each) do
        log_in(user)
        allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
        allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
      end

      it 'when portal is not main portal, sets department_id from portal' do
        allow(Portal).to receive(:current).and_return(non_main_portal)
        non_main_portal.reload

        post :service_request, params: {
          requested_item_values: { "#{sr_item.display_id}": { item_id: "#{sr_item.id}"}},
          id: "#{sr_item.display_id}",
        }, format: :json

        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        service_request = Account.current.tickets.find_by(display_id: JSON.parse(response.body)['id'])
        expect(service_request.department_id).to eq(department.id)
      end

      it 'when portal is main portal, does not set department_id from portal' do
        allow(Portal).to receive(:current).and_return(main_portal)

        post :service_request, params: {
          requested_item_values: { "#{sr_item.display_id}": { item_id: "#{sr_item.id}"}},
          id: "#{sr_item.display_id}",
        }, format: :json

        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        service_request = Account.current.tickets.find_by(display_id: JSON.parse(response.body)['id'])
        expect(service_request.department_id).to be_nil
      end

      it 'when current portal is not set' do
        allow(Portal).to receive(:current).and_return(nil)

        post :service_request, params: {
          requested_item_values: { "#{sr_item.display_id}": { item_id: "#{sr_item.id}"}},
          id: "#{sr_item.display_id}",
        }, format: :json

        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        service_request = Account.current.tickets.find_by(display_id: JSON.parse(response.body)['id'])
        expect(service_request.department_id).to be_nil
      end
    end

    it 'should not raise a SR when logged in requester raises a item for another requester without access' do
      user = add_new_user(@account)
      log_in(@requester_group_user)
      post :service_request, format: :json, params: { requester_email: user.email, requested_for: user.email, requested_item_values: { @requester_group_item.display_id.to_s => { "item_id": @requester_group_item.id, selected: 'true' } }, id: @requester_group_item.display_id }
      expect(response).to have_http_status(403)
      expect(JSON.parse(response.body)['error']['requester']).to eq(I18n.t('catalog.service_request.item_access_denied_error'))
    end

    it 'should raise a SR when logged in requester raised a item for another requester with group access' do
      user = add_new_user(@account, requester_group_ids: [@requester_group.id])
      log_in(@requester_group_user)
      post :service_request, format: :json, params: { requester_email: user.email, requested_for: user.email, requested_item_values: { @requester_group_item.display_id.to_s => { "item_id": @requester_group_item.id, selected: 'true' } }, id: @requester_group_item.display_id }
      expect(assigns[:service_request].requested_catalog_items.map(&:item_id)).to include(@requester_group_item.id)
      expect(assigns[:service_request].requester.id).to eq(user.id)
    end

    it 'should raise a SR when logged in requester raises a item for a agent with visibility to the item' do
      log_in(@requester_group_user)
      post :service_request, format: :json, params: { requester_email: @admin_agent.email, requested_for: @admin_agent.email, requested_item_values: { @requester_group_item.display_id.to_s => { "item_id": @requester_group_item.id, selected: 'true' } }, id: @requester_group_item.display_id }
      expect(assigns[:service_request].requested_catalog_items.map(&:item_id)).to include(@requester_group_item.id)
      expect(assigns[:service_request].requester.id).to eq(@admin_agent.id)
    end

    context 'when item has attachment mandatory' do
      it 'should raise a service request with attachment' do
        log_in(create_dummy_customer)
        service_item = create_service_item( @category.id, { attachment_visibility: 'true', attachment_mandatory: 'true' } )
        attachment = create_user_draft_attachment
        post :service_request, params: { requester_email: @customer.email, attachments: { service_item.display_id.to_s => attachment.id.to_s },
          cloud_attachments: { service_item.display_id.to_s => [{ name: 'test1.jpg', attachment_url: 'https://drive.google.com/file/d/test1.jpg', provider: 'google_drive' }] },
          requested_item_values: { "#{service_item.display_id}": { item_id: "#{service_item.id}", selected: true, requested_item_value_attributes: {  } }},
          id: "#{service_item.display_id}" }, format: :json
        expect(response).to have_http_status(:success)
        response_body = JSON.parse response.body
        service_request = Account.current.tickets.find_by(display_id: response_body['id'])
        expect(response_body['subject']).to eq(service_request.subject)
        expect(service_request.attachments[0].id).to eq(attachment.id)
        expect(service_request.attachments[0].content_file_name).to eq(attachment.content_file_name)
      end

      it 'should not raise a service request without attachment' do
        log_in(create_dummy_customer)
        service_item = create_service_item( @category.id, { attachment_visibility: 'true', attachment_mandatory: 'true' } )
        post :service_request, params: { requester_email: @customer.email,
          requested_item_values: { "#{service_item.display_id}": { item_id: "#{service_item.id}", selected: true, requested_item_value_attributes: {  } }},
          id: "#{service_item.display_id}" }, format: :json
        expect(response).to have_http_status(:unprocessable_entity)
        response_body = JSON.parse response.body
        expect(response_body['error']['attachments']).to eq(I18n.t('project.attachment_save_failed'))
      end

      it 'should not raise a service request without attachment when business rules applied on other fields' do
        @account.features.business_rules.create
        service_item = create_service_item( @category.id, { attachment_visibility: 'true', attachment_mandatory: 'true' } )
        rule_data = {'action_data': {'action': [{'name': ['cf_test_1'], 'property': 'unmandate'}]}, 'condition_data': {'all': nil}}
        business_rule = FactoryBot.build(:business_rule, rule_data: rule_data, flags: 1, item_id: service_item.id)
        business_rule.save(validate: false)
        allow(service_item).to receive(:business_rules).and_return([business_rule])
        log_in(create_dummy_customer)
        post :service_request, params: { requester_email: @customer.email,
          requested_item_values: { "#{service_item.display_id}": { item_id: "#{service_item.id}", selected: true, requested_item_value_attributes: {  } }},
          id: "#{service_item.display_id}" }, format: :json
        expect(response).to have_http_status(:unprocessable_entity)
        response_body = JSON.parse response.body
        expect(response_body['error']['attachments']).to eq(I18n.t('project.attachment_save_failed'))
        @account.features.business_rules.destroy
      end

      it 'should raise a service request without attachment when business rules applied on attachment with unmandate property' do
        @account.features.business_rules.create
        service_item = create_service_item( @category.id, { attachment_visibility: 'true', attachment_mandatory: 'true' } )
        rule_data = {'action_data': {'action': [{'name': ['attachment_ids'], 'property': 'unmandate'}]}, 'condition_data': {'all': nil}}
        business_rule = FactoryBot.build(:business_rule, rule_data: rule_data, flags: 1, item_id: service_item.id)
        business_rule.save(validate: false)
        allow_any_instance_of(Catalog::Item).to receive(:business_rules).and_return([business_rule])
        log_in(create_dummy_customer)
        post :service_request, params: { requester_email: @customer.email,
          requested_item_values: { "#{service_item.display_id}": { item_id: "#{service_item.id}", selected: true, requested_item_value_attributes: {  } }},
          id: "#{service_item.display_id}" }, format: :json
        expect(response).to have_http_status(:success)
        response_body = JSON.parse response.body
        service_request = Account.current.tickets.find_by(display_id: response_body['id'])
        expect(response_body['subject']).to eq(service_request.subject)
        @account.features.business_rules.destroy
      end

      it 'should raise a service request with attachment with item level attachments' do
        allow_any_instance_of(Account).to receive(:itsm_sr_item_attachment?).and_return(true)
        log_in(create_dummy_customer)
        service_item = create_service_item( @category.id, { attachment_visibility: 'true', attachment_mandatory: 'true' } )
        attachment = create_user_draft_attachment
        post :service_request, params: { requester_email: @customer.email, attachments: { service_item.display_id.to_s => attachment.id.to_s },
          cloud_attachments: { service_item.display_id.to_s => [{ name: 'test1.jpg', attachment_url: 'https://drive.google.com/file/d/test1.jpg', provider: 'google_drive' }] },
          requested_item_values: { "#{service_item.display_id}": { item_id: "#{service_item.id}", selected: true, requested_item_value_attributes: {  } }},
          id: "#{service_item.display_id}" }, format: :json
        expect(response).to have_http_status(:success)
        response_body = JSON.parse response.body
        service_request = Account.current.tickets.find_by(display_id: response_body['id'])
        expect(response_body['subject']).to eq(service_request.subject)
        expect(service_request.requested_catalog_items.first.default_attachments[0].id).to eq(attachment.id)
        expect(service_request.requested_catalog_items.first.default_attachments[0].content_file_name).to eq(attachment.content_file_name)
      end
    end

    context 'when the account mode is MSP', account_mode: :msp do
      let(:workspace) { create_client(@account, state: Workspace::WORKSPACE_STATE[:published]) }
      let(:category) { create_service_category }
      let(:user) { add_new_user(@account, workspace_id: workspace.display_id) }

      before(:each) do
        log_in(user)
      end

      context 'when item is accessible to client workspace' do
        let(:item_workspace_specific) { create_service_dummy_item_form(category.id, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [workspace.display_id] }) }

        it 'sets workspace_id param to user.tagged_workspace_id' do
          item_workspace_specific
          post :service_request, params: { requester_email: user.email, requested_for_email: user.email, is_parent: '', requested_item_values: { "#{item_workspace_specific.display_id}": { item_id: "#{item_workspace_specific.id}", requested_item_value_attributes: {} }}, id: "#{item_workspace_specific.display_id}" }, format: :json
          expect(response).to have_http_status(:created)
          expect(controller.params[:workspace_id]).to eq(user.tagged_workspace_id)
        end

        it 'when the item has applicable_to_client' do
          result = WorkspaceStrategies::Helpers::ServiceCatalog.fetch(:item_visibility, item_workspace_specific, user.tagged_workspace_id)
          expect(result).to be_truthy
        end
      end

      context 'when item is not accessible to client workspace' do
        let(:workspace1) { create_client(@account, state: Workspace::WORKSPACE_STATE[:published]) }
        let(:item_workspace_specific) { create_service_dummy_item_form(category.id, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [workspace1.display_id] }) }

        it 'does not set workspace_id param' do
          item_workspace_specific
          post :service_request, params: { requester_email: user.email, requested_for_email: user.email, is_parent: '', requested_item_values: { "#{item_workspace_specific.display_id}": { item_id: "#{item_workspace_specific.id}", requested_item_value_attributes: {} }}, id: "#{item_workspace_specific.display_id}" }, format: :json
          expect(response).to have_http_status(:not_found)
          expect(controller.params[:workspace_id]).to be_nil
        end

        it 'when the item has no applicable_to_client' do
          allow(WorkspaceStrategies::Helpers::ServiceCatalog).to receive(:fetch).with(:item_visibility, item_workspace_specific, user.tagged_workspace_id).and_return(false)
          result = WorkspaceStrategies::Helpers::ServiceCatalog.fetch(:item_visibility, item_workspace_specific, user.tagged_workspace_id)
          expect(result).to be_falsey
        end
      end
    end
  end

  describe '#index for multi level category' do

    before do
      allow_any_instance_of(Account).to receive(:current).and_return(@account)
      allow_any_instance_of(Workspace).to receive(:current).and_return(Workspace.primary_workspace)
      allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(true)
      allow_any_instance_of(Account).to receive(:should_show_category_hierarchy?).and_return(true)
      allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
    end

    context 'With valid logged in user' do
      before(:each) do
        log_in(@user)
      end

      it 'should fetch items' do
        total_items = @account.catalog_items.visible.visible_to_user(@user).limit(30).size
        total_categories = @account.catalog_categories.visible.visible_categories(@user).length
        get :index, format: :json
        expect(response).to have_http_status(:ok)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['items']['catalog_items'].size).to be_eql(total_items)
        expect(parsed_response['categories'].length).to be_eql(total_categories)
      end

      it 'should fetch only items of a particular category' do
        sample_category = @account.catalog_categories.first
        catalog_items_under_category = @account.catalog_items.where(category_id: sample_category.id).limit(30).count
        get :index, params: { category_id: sample_category.id }, format: :json
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['items']['catalog_items'].size).to be_eql(catalog_items_under_category)
      end

      it 'should fetch only items of a invalid category' do
        sample_category = @account.catalog_categories.last
        get :index, params: { category_id: sample_category.id + 10000 }, format: :json
        parsed_response = JSON.parse(response.body)
        expect(parsed_response).to eq({ 'error' => 'Record Not Found' })
      end

      it 'should list visible categories when category hierarchy enabled' do
        category = create_service_category
        category.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft]
        category.save
        get :index, params: { requester_email: @user.email }, format: 'json'
        expect(response).to be_successful
        parse_json(response)['categories'].should_not include(category.name)
      end

      it 'when there is no accessible catgories exist' do
        category = create_service_category
        service = ::ServiceObjects::Catalog::FetchVisibleParentService.new(false, nil, [], false)
        allow(service).to receive(:all_root_categories?).and_return(false)
        allow(service).to receive(:fetch_accessible_ancestry_categories).and_return([])
        result = service.send(:fetch_user_acessible_parent_categories, [category])
        expect(response).to be_successful
        expect(result).to eq([category])
      end

      it 'should fetch only items of a particular category with search term' do
        sample_category = @account.catalog_categories.first
        get :index, params: { search_term: Faker::Lorem.word, category_id: sample_category.id }, format: :json
        expect(response).to be_successful
      end

      it 'should fetch only items of a particular category with search term without category' do
        get :index, params: { search_term: Faker::Lorem.word }, format: :json
        expect(response).to be_successful
      end

      context 'when flatten_categories controls flat list and blueprint parent_ids (web, not native mobile)' do
        let!(:flatten_parent_category) do
          cat = create_service_category
          cat.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s
          cat.save!
          cat.reload
        end

        let!(:flatten_child_category) do
          create_child_service_category(
            parent_id: flatten_parent_category.id,
            visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s
          ).tap(&:reload)
        end

        before do
          allow(@account).to receive(:portal_category_customization_enabled?).and_return(false)
          allow(controller).to receive(:is_native_mobile?).and_return(false)
        end

        it 'returns flattened categories and parent_ids derived from flat list when flatten_categories is true' do
          get :index, params: { flatten_categories: 'true' }, format: :json

          expect(response).to have_http_status(:ok)
          parsed = JSON.parse(response.body)
          category_ids = parsed['categories'].map { |c| c['id'] }
          expect(category_ids).to include(flatten_parent_category.id, flatten_child_category.id)

          parent_json = parsed['categories'].find { |c| c['id'] == flatten_parent_category.id }
          child_json = parsed['categories'].find { |c| c['id'] == flatten_child_category.id }
          expect(child_json['depth']).to eq(1)
          expect(parent_json['depth']).to eq(0)
          expect(parent_json['hierarchy_info']['has_sub_category']).to be(true)
        end

        it 'returns root-level categories and hierarchy parent_ids when flatten_categories is absent' do
          get :index, format: :json

          expect(response).to have_http_status(:ok)
          parsed = JSON.parse(response.body)
          category_ids = parsed['categories'].map { |c| c['id'] }
          expect(category_ids).to include(flatten_parent_category.id)
          expect(category_ids).not_to include(flatten_child_category.id)
        end
      end
    end
  end

  describe 'Iframe Request for Freshdesk Integration' do
    before_all do
      @jwt_payload = {timezone: 'Asia/Kolkata', fd_ticket_id: Random.rand(999), iat: Time.now.to_i, exp: (Time.zone.now + 30.minutes).to_i, iss: 'freshdesk', email: 'naren@yopmail.com', locale: :en}
    end

    it 'responds with catalog item' do
      item = create_service_item(@category.id)
      jwt_token = JWT.encode(@jwt_payload, AuthHelper.get_service_secret('freshdesk'))
      get :show, params: { id: item.display_id, page_type: 'freshdesk', Authorization: "Token #{jwt_token}" }, format: :json
      expect(response).to have_http_status(:ok)
      expect(parse_json(response).keys).to match_array(@show_keys)
    end

    it 'responds with catalog item - Exception V2 Portal' do
      item = create_service_item(@category.id)
      @jwt_payload[:exp] = (Time.zone.now - 20.minutes).to_i
      jwt_token = JWT.encode(@jwt_payload, AuthHelper.get_service_secret('freshdesk'))
      get :show, params: { id: item.display_id, page_type: 'freshdesk', Authorization: "Token #{jwt_token}" }, format: :json
      expect(response).to have_http_status(:ok)
      expect(parse_json(response).keys).to match_array(['access_denied'])
    end

    it 'responds with catalog item - Exception V1 Portal' do
      item = create_service_item(@category.id)
      @jwt_payload[:exp] = (Time.zone.now - 20.minutes).to_i
      jwt_token = JWT.encode(@jwt_payload, AuthHelper.get_service_secret('freshdesk'))
      allow_any_instance_of(Support::V2::Catalog::ItemsController).to receive(:controller_path).and_return('support/catalog/items')
      get :show, params: { id: item.display_id, page_type: 'freshdesk', Authorization: "Token #{jwt_token}" }, format: :json
      expect(response).to have_http_status(:ok)
      expect(parse_json(response).keys).to match_array(['access_denied'])
    end

    it 'returns service_request_keys when service request placed successfully' do
      begin
        @jwt_payload[:exp] = (Time.zone.now + 20.minutes).to_i
        jwt_token = JWT.encode(@jwt_payload, AuthHelper.get_service_secret('freshdesk'))
        allow_any_instance_of(FreshRequest::Client).to receive(:post).and_return('')
        post :service_request, params: { requester_email: @customer.email, fd_ticket_id: Random.rand(999), requested_for_email: @customer.email, is_parent: '',
        requested_item_values: { "#{@item.display_id}": { item_id: "#{@item.id}", requested_item_value_attributes: {  } }}, id: "#{@item.display_id}", page_type: 'freshdesk', Authorization: "Token #{jwt_token}" }, format: :json, as: :html
        expect(response).to have_http_status(:success)
      end
    end

    it 'returns service_request_keys when service request placed successfully - Reference Exception' do
      @jwt_payload[:exp] = (Time.zone.now + 20.minutes).to_i
      jwt_token = JWT.encode(@jwt_payload, AuthHelper.get_service_secret('freshdesk'))
      attachment = build_attachment
      post :service_request, params: { requester_email: @customer.email, fd_ticket_id: Random.rand(999), requested_for_email: @customer.email, is_parent: '',
        requested_item_values: { "#{@item.display_id}": { item_id: "#{@item.id}", requested_item_value_attributes: {  } }}, attachments: { "#{@item.id}": "#{attachment.id}" }, id: "#{@item.display_id}", page_type: 'freshdesk', Authorization: "Token #{jwt_token}" }, format: :json, as: :html
      expect(response).to have_http_status(:success)
      service_request = JSON.parse response.body
      expect(service_request.keys).to eq(@service_request_keys)
      expect(assigns[:service_request].requester.id).to eq(@customer.id)
    end
  end

  describe 'Get #index' do
    context 'Without logging in' do
      it 'should redirect to login page' do
        get :index, format: :json
        expect(response).to have_http_status(:unauthorized)
        response.body.should include 'You must be logged in to perform this action'
      end

      context 'when account is in MSP mode', account_mode: :msp do
        it 'should redirect to login page' do
          get :index, format: :json
          expect(response).to have_http_status(:unauthorized)
          response.body.should include 'You must be logged in to perform this action'
        end
      end
    end

    context 'With valid logged in user' do
      before(:each) do
        log_in(@user)
      end
      it 'should fetch items' do
        total_items = @account.catalog_items.visible.visible_to_user(@user).limit(30).size
        total_categories = @account.catalog_categories.visible.visible_categories(@user).length
        get :index, format: :json
        expect(response).to have_http_status(:ok)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response["items"]["catalog_items"].size).to be_eql(total_items)
        expect(parsed_response['categories'].length).to be_eql(total_categories)
      end

      it 'should fetch only items of a particular category' do
        sample_category = @account.catalog_categories.first
        catalog_items_under_category = @account.catalog_items.where(category_id: sample_category.id).limit(30).count
        get :index, params: { category_id: sample_category.id }, format: :json
        parsed_response = JSON.parse(response.body)
        expect(parsed_response["items"]["catalog_items"].size).to be_eql(catalog_items_under_category)
      end

      context 'when account is in MSP mode', account_mode: :msp do
        let(:category) { create_service_category }
        let(:workspace) { create_client(@account, name: 'Client1', state: Workspace::WORKSPACE_STATE[:published]) }
        let(:workspace2) { create_client(@account, name: 'Client2', state: Workspace::WORKSPACE_STATE[:published]) }
        let(:user) { add_new_user(@account, workspace_id: workspace.display_id) }
        let(:user2) { add_new_user(@account, workspace_id: workspace2.display_id) }
        let(:item_all_clients) { create_service_dummy_item_form(category.id, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] }) }
        let(:item_workspace_specific) { create_service_dummy_item_form(category.id, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [workspace.display_id] }) }
        let(:item_workspace2_specific) { create_service_dummy_item_form(category.id, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [workspace2.display_id] }) }

        before(:each) do
          log_in(user)
          item_all_clients
          item_workspace_specific
          item_workspace2_specific
        end

        context 'when user is accessible to specific workspace' do
          it 'shows all clients applicable items that are not workspace-specific' do
            get :index, format: :json
            expect(response).to have_http_status(:ok)
            item_ids = parsed_response['items']['catalog_items'].map { |i| i['id'] }
            expect(item_ids).to include(item_all_clients.id)
          end

          it 'shows items specific to the user workspace' do
            get :index, format: :json
            expect(response).to have_http_status(:ok)
            item_ids = parsed_response['items']['catalog_items'].map { |i| i['id'] }
            expect(item_ids).to include(item_workspace_specific.id)
          end

          it 'does not show items specific to other workspaces' do
            get :index, format: :json
            expect(response).to have_http_status(:ok)
            item_ids = parsed_response['items']['catalog_items'].map { |i| i['id'] }
            expect(item_ids).not_to include(item_workspace2_specific.id)
          end

          context 'when the service item with multiple workspace' do
            before(:each) do
              item_workspace_specific.applicable_to_workspace_ids = [workspace.display_id, workspace2.display_id]
              item_workspace_specific.save!
            end

            it 'shows items applicable to multiple workspaces when user workspace is included' do
              get :index, format: :json
              expect(response).to have_http_status(:ok)
              item_ids = parsed_response['items']['catalog_items'].map { |i| i['id'] }
              expect(item_ids).to include(item_workspace_specific.id)
            end

            context 'when the service item has with additional item mappings' do
              let(:additional_item) { create_service_dummy_item_form(category.id, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [workspace.display_id] }) }

              before(:each) do
                item_workspace_specific.item_mappings.create!(additional_item_id: additional_item.id, mandatory: true, position: 1, account_id: @account.id)
              end

              it 'shows correct additional item mappings for accessible items' do
                get :index, format: :json
                expect(response).to have_http_status(:ok)
                item_ids = parsed_response['items']['catalog_items'].map { |i| i['id'] }
                expect(item_ids).to include(item_workspace_specific.id, additional_item.id)
              end
            end
          end
        end

        context 'when requesting popular items' do
          let(:popular_items_key) { Redis::RedisKeys::POPULAR_ITEMS % { account_id: @account.id } }
          let(:formatted_data) { Catalog::Item.where(id: item_ids).map { |item| { name: item.name, display_id: item.display_id } } }
          let(:item_ids) { Array.new(5) { create_service_dummy_item_form(category.id, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [workspace.display_id] }) }.map(&:id) }

          before do
            allow_any_instance_of(Account).to receive(:mee_portal_popular_items?).and_return(true)
          end

          context 'with performance fix enabled' do
            before do
              allow_any_instance_of(Account).to receive(:popular_item_performance_fix_enabled?).and_return(true)
              BaseRedis.remove_key(popular_items_key)
            end

            it 'returns cached popular items from accessible workspace only' do
              get :index, params: { popular: true }, format: :json
              expect(response).to have_http_status(:ok)
              parsed_response = JSON.parse(response.body)['items']['popular'].map { |item| item['id'] }
              expect(parsed_response).to match_array(Catalog::PopularItems.new.from_db.keys)
              expect(BaseRedis.get_key(popular_items_key)).to be_present
            end

            context 'when items are older than a month' do
              let(:item) { create_service_dummy_item_form(category.id, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [workspace.display_id] }) }
              let(:service_request) { create_service_request(requester_id: user.id) }
              let(:requested_catalog_item) { create_catalog_requested_item(service_request.id, item.id, true) }

              before(:each) do
                requested_catalog_item.created_at = 2.months.ago
                requested_catalog_item.save!
              end

              it 'excludes items older than a month from accessible workspace' do
                get :index, params: { popular: true }, format: :json
                expect(response).to have_http_status(:ok)
                parsed_response = JSON.parse(response.body)['items']['popular'].map { |item| item['id'] }
                expect(parsed_response).not_to include(item.id)
              end
            end
          end
        end
      end
    end

    context 'with no service_catalog feature' do
      it 'should display feature not available error' do
        begin
          log_in(@user)
          Account.current.features.service_catalog.destroy!
          get :index, format: :json
          expect(response).to have_http_status(:forbidden)
        ensure
          Account.current.features.service_catalog.create
        end
      end
    end

    context 'when popular item is enabled' do
      let(:popular_items_key) { Redis::RedisKeys::POPULAR_ITEMS % { account_id: @account.id } }
      let(:formatted_data) do
        Catalog::Item.where(id: item_ids).map do |item|
          { name: item.name, display_id: item.display_id }
        end
      end
      let(:item_ids) { Array.new(5) { create_service_item(@category.id) }.map(&:id) }

      before do
        log_in(@user)
      end

      it 'returns cached popular items from last 30 days' do
        BaseRedis.remove_key(popular_items_key)
        get :index, format: :json
        parsed_response = JSON.parse(response.body)['items']['popular'].map { |item| item['id'] }
        expect(response).to have_http_status(:ok)
        expect(parsed_response).to match_array(Catalog::PopularItems.new.from_db.keys)
        expect(BaseRedis.get_key(popular_items_key)).to be_present
      end

      it 'excludes items older than a month' do
        BaseRedis.remove_key(popular_items_key)
        item = create_service_item(@category.id)
        sr = create_service_request(requester_id: @user.id)
        requested_catalog_item = create_catalog_requested_item(sr.id, item.id, true)
        requested_catalog_item.created_at = 2.months.ago
        requested_catalog_item.save
        get :index, format: :json
        parsed_response = JSON.parse(response.body)['items']['popular'].map { |item| item['id'] }
        expect(response).to have_http_status(:ok)
        expect(parsed_response).not_to include(item.id)
      end

      context 'when popular parameter is false' do
        it 'excludes popular items from response' do
          get :index, params: { popular: false }, format: :json
          parsed_response = JSON.parse(response.body)['items'].keys
          expect(response).to have_http_status(:ok)
          expect(parsed_response).not_to include('popular')
        end
      end
    end
  end

  describe 'Service Request subject placeholder with custom multiselect dropdowns' do
    context 'when both dropdowns are selected' do
      it 'liquidates the ticket subject with both dropdown choices selected' do
        log_in(create_dummy_customer)
        item = create_service_item_with_2_multiselect_dropdown_field(@category.id, { liquidate_subject: true })
        ms_dropdown_choices1 = item.multi_select_dropdown_fields.first.choices.map(&:id)
        ms_dropdown_choices2 = item.multi_select_dropdown_fields.second.choices.map(&:id)
        field_data = { item.fields.first.name => ms_dropdown_choices1.first, item.fields.second.name => ms_dropdown_choices2.first  }
        post :service_request, params: { requester_email: @customer.email, requested_for_email: @customer.email, is_parent: '',
                                         requested_item_values: { "#{item.display_id}": { item_id: "#{item.id}", requested_item_value_attributes: field_data } }, id: "#{item.display_id}" }, format: :json
        expect(response).to have_http_status(:success)
        expect(JSON.parse(response.body).dig('subject')).to eq("Request for #{item.name}: #{item.multi_select_dropdown_fields.first.choices.first.value} : #{item.multi_select_dropdown_fields.second.choices.first.value}")
      end
    end

    context 'when only first dropdown is selected' do
      it 'liquidates the ticket subject with first dropdown choices selected' do
        log_in(create_dummy_customer)
        item = create_service_item_with_2_multiselect_dropdown_field(@category.id, { liquidate_subject: true })
        ms_dropdown_choices1 = item.multi_select_dropdown_fields.first.choices.map(&:id)
        field_data = { item.fields.first.name => ms_dropdown_choices1.first  }
        post :service_request, params: { requester_email: @customer.email, requested_for_email: @customer.email, is_parent: '',
                                         requested_item_values: { "#{item.display_id}": { item_id: "#{item.id}", requested_item_value_attributes: field_data } }, id: "#{item.display_id}" }, format: :json
        expect(response).to have_http_status(:success)
        expect(JSON.parse(response.body).dig('subject')).to eq("Request for #{item.name}: #{item.multi_select_dropdown_fields.first.choices.first.value} :")
      end
    end

    context 'when only second dropdown is selected' do
      it 'liquidates the ticket subject with second dropdown choices selected' do
        log_in(create_dummy_customer)
        item = create_service_item_with_2_multiselect_dropdown_field(@category.id, { liquidate_subject: true })
        ms_dropdown_choices2 = item.multi_select_dropdown_fields.second.choices.map(&:id)
        field_data = {  item.fields.second.name => ms_dropdown_choices2.first  }
        post :service_request, params: { requester_email: @customer.email, requested_for_email: @customer.email, is_parent: '',
                                         requested_item_values: { "#{item.display_id}": { item_id: "#{item.id}", requested_item_value_attributes: field_data } }, id: "#{item.display_id}" }, format: :json
        expect(response).to have_http_status(:success)
        expect(JSON.parse(response.body).dig('subject')).to include(item.multi_select_dropdown_fields.second.choices.first.value)
        expect(JSON.parse(response.body).dig('subject')).to eq("Request for #{item.name}: : #{item.multi_select_dropdown_fields.second.choices.first.value}")

      end
    end

    context 'when none of the dropdown choices are selected' do
      it 'liquidates the ticket subject without dropdown choices' do
        log_in(create_dummy_customer)
        item = create_service_item_with_2_multiselect_dropdown_field(@category.id, { liquidate_subject: true })
        post :service_request, params: { requester_email: @customer.email, requested_for_email: @customer.email, is_parent: '',
                                         requested_item_values: { "#{item.display_id}": { item_id: "#{item.id}", requested_item_value_attributes: {} } }, id: "#{item.display_id}" }, format: :json
        expect(response).to have_http_status(:success)
        expect(JSON.parse(response.body).dig('subject')).to eq("Request for #{item.name}: :")
      end
    end
  end

  describe '#handle_formula_fields' do
    let(:controller_instance) { described_class.new }
    let(:category) { create_service_category }
    let(:catalog_item) { create_service_item(category.id) }
    let(:formula_field_hash) { get_field(type: :custom_text) }

    before do
      formula_field_hash['field_options'] = { formula: 'true', expr: '#{name}' }
      catalog_item.fields = [formula_field_hash]
      catalog_item.save!

      allow(controller_instance).to receive(:current_account).and_return(Account.current)
      controller_instance.instance_variable_set(:@item, catalog_item)
    end

    it 'iterates through requested_item_values and processes each (lines 186-188)' do
      params_hash = ActionController::Parameters.new(
        requested_item_values: {
          '1' => {
            item_id: catalog_item.id.to_s,
            requested_item_value_attributes: { 'name' => 'Test Item' }
          },
          '2' => {
            item_id: catalog_item.id.to_s,
            requested_item_value_attributes: { 'name' => 'Another Item' }
          }
        }
      )

      allow(controller_instance).to receive(:params).and_return(params_hash)
      allow(FormService::Formula::Adapters::CatalogItemAdapter).to receive(:new).and_return(double('Adapter'))
      allow(FormService::Formula::FieldHandler).to receive(:call)

      controller_instance.send(:handle_formula_fields)

      # Verify it processes all values (line 186)
      expect(FormService::Formula::FieldHandler).to have_received(:call).twice

      # Verify each value gets item assigned (line 188)
      expect(params_hash[:requested_item_values]['1'][:item]).to eq(catalog_item)
      expect(params_hash[:requested_item_values]['2'][:item]).to eq(catalog_item)
    end

    it 'finds different catalog_item when item_id does not match @item (line 187)' do
      other_catalog_item = create_service_item(category.id)

      params_hash = ActionController::Parameters.new(
        requested_item_values: {
          '1' => {
            item_id: other_catalog_item.id.to_s,
            requested_item_value_attributes: { 'name' => 'Test' }
          }
        }
      )

      allow(controller_instance).to receive(:params).and_return(params_hash)
      portal_items_scope = double('Catalog::Item::FromPortalWorkspaces')
      allow(portal_items_scope).to receive(:find_by).with(id: other_catalog_item.id).and_return(other_catalog_item)
      allow(Account.current.catalog_items).to receive(:from_portal_workspaces).and_return(portal_items_scope)
      allow(FormService::Formula::Adapters::CatalogItemAdapter).to receive(:new).and_return(double('Adapter'))
      allow(FormService::Formula::FieldHandler).to receive(:call)

      controller_instance.send(:handle_formula_fields)

      # Line 190: resolve item via portal-scoped relation when item_id != @item.id
      expect(portal_items_scope).to have_received(:find_by).with(id: other_catalog_item.id)
      expect(params_hash[:requested_item_values]['1'][:item]).to eq(other_catalog_item)
    end

    it 'calls combine_date_time_params_for_formula before FieldHandler (lines 191-193)' do
      params_hash = ActionController::Parameters.new(
        requested_item_values: {
          '1' => {
            item_id: catalog_item.id.to_s,
            requested_item_value_attributes: {
              'field_date' => '2026-02-06',
              'field_time' => '14:30'
            }
          }
        }
      )

      allow(controller_instance).to receive(:params).and_return(params_hash)
      allow(controller_instance).to receive(:combine_date_time_params_for_formula)
      allow(FormService::Formula::Adapters::CatalogItemAdapter).to receive(:new).and_return(double('Adapter'))
      allow(FormService::Formula::FieldHandler).to receive(:call)

      controller_instance.send(:handle_formula_fields)

      # Line 191: Verifies combine_date_time_params_for_formula is called
      expect(controller_instance).to have_received(:combine_date_time_params_for_formula)
        .with(params_hash[:requested_item_values]['1'][:requested_item_value_attributes])

      # Lines 192-193: Verifies adapter and field handler are called
      expect(FormService::Formula::Adapters::CatalogItemAdapter).to have_received(:new).with(catalog_item)
      expect(FormService::Formula::FieldHandler).to have_received(:call)
    end
  end

  describe '#exclude_br_custom_validation_errors' do
    let_it_be(:category) { create_service_category }
    let_it_be(:catalog_item) { create_service_item(category.id) }
    let(:validator) do
      v = Support::Catalog::ItemsValidator.new(item: catalog_item, params: {})
      v.instance_variable_set(:@errors, [
        {
          field: 'cf_text_1',
          message: 'Invalid',
          code: 'invalid_value',
          meta: { type: 'inline' }
        }
      ])
      v.instance_variable_set(:@item_field_name_error, {
        catalog_item.id.to_s => [
          {
            error_key: 'cf_text_1',
            error_value: :custom_validation,
            field_name: 'cf_text_1'
          }
        ]
      })
      v
    end

    before do
      controller.instance_variable_set(:@item, catalog_item)
      allow(controller).to receive(:item_field_type_validator).and_return(validator)
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: String-key params carry a valid JWT listing the field as BR-excluded for this item
    # Impact: Custom validation errors cleared so the request can proceed when business rules allow
    it 'removes hash errors when JWT exclusions include the field for this catalog item id' do
      payload = {
        catalog_item.id.to_s => {
          'hidden' => [].to_json,
          'disabled' => ['cf_text_1'].to_json
        }
      }
      token = JWT.encode(payload, '', 'HS256')
      allow(controller).to receive(:params).and_return(
        ActionController::Parameters.new(ApiRequestedItemsHelper::BR_TOKEN_PARAM => token)
      )

      controller.send(:exclude_br_custom_validation_errors)

      expect(validator.errors).to be_empty
    end

    # Classification: Medium Importance
    # Type: Edge Case
    # Scenario: Same JWT payload submitted with symbol-key params (Rails permit-style)
    # Impact: Exclusion still applied; avoids missing token when clients use indifferent access
    it 'accepts br_validation_excludes as a symbol key on params' do
      payload = {
        catalog_item.id.to_s => {
          'hidden' => [].to_json,
          'disabled' => ['cf_text_1'].to_json
        }
      }
      token = JWT.encode(payload, '', 'HS256')
      allow(controller).to receive(:params).and_return(
        ActionController::Parameters.new(ApiRequestedItemsHelper::BR_TOKEN_PARAM.to_sym => token)
      )

      controller.send(:exclude_br_custom_validation_errors)

      expect(validator.errors).to be_empty
    end

    # Classification: High Importance
    # Type: Edge Case
    # Scenario: Token present but field_exclusions resolves empty (invalid or empty JWT payload)
    # Impact: Validator errors must remain; unsafe to strip validation without explicit exclusions
    it 'does not remove errors when field_exclusions from JWT is blank' do
      allow(controller).to receive(:params).and_return(
        ActionController::Parameters.new(ApiRequestedItemsHelper::BR_TOKEN_PARAM => 'jwt-token')
      )
      allow(controller).to receive(:field_exclusions_for_custom_validation).and_return({})

      controller.send(:exclude_br_custom_validation_errors)

      expect(validator.errors).not_to be_empty
    end

    # Classification: High Importance
    # Type: Edge Case
    # Scenario: JWT parses but does not list this field in exclusions for this catalog item
    # Impact: Field stays invalid; prevents over-broad clearing of real validation failures
    it 'does not remove errors when the field is not listed for this item' do
      allow(controller).to receive(:params).and_return(
        ActionController::Parameters.new(ApiRequestedItemsHelper::BR_TOKEN_PARAM => 'jwt-token')
      )
      allow(controller).to receive(:field_exclusions_for_custom_validation).and_return(
        { catalog_item.id.to_s => ['other_field'] }
      )

      controller.send(:exclude_br_custom_validation_errors)

      expect(validator.errors).not_to be_empty
    end
  end

  describe '#validate_params' do
    let_it_be(:validate_params_category) { create_service_category }
    let_it_be(:validate_params_item) { create_service_item(validate_params_category.id) }

    before do
      controller.instance_variable_set(:@item, validate_params_item)
    end

    # Classification: Medium Importance
    # Type: Edge Case
    # Scenario: Item field validator is invalid but BR JWT removes every error in exclude_br_custom_validation_errors
    # Impact: item_field_type_validator_valid? returns true when exclusions fully clear API-style validator errors (no 422)
    it 'returns without unprocessable_entity when errors are empty after exclude_br' do
      validator = Support::Catalog::ItemsValidator.new(item: validate_params_item, params: {})
      validator.instance_variable_set(:@errors, [
        {
          field: 'cf_text_1',
          message: 'Invalid',
          code: 'invalid_value',
          meta: { type: 'inline' }
        }
      ])
      validator.instance_variable_set(:@item_field_name_error, {
        validate_params_item.id.to_s => [
          {
            error_key: 'cf_text_1',
            error_value: :custom_validation,
            field_name: 'cf_text_1'
          }
        ]
      })
      allow(controller).to receive(:item_field_type_validator).and_return(validator)
      allow(validator).to receive(:valid?).and_return(false)
      payload = {
        validate_params_item.id.to_s => {
          'hidden' => [].to_json,
          'disabled' => ['cf_text_1'].to_json
        }
      }
      token = JWT.encode(payload, '', 'HS256')
      allow(controller).to receive(:params).and_return(
        ActionController::Parameters.new(ApiRequestedItemsHelper::BR_TOKEN_PARAM => token)
      )

      expect(controller).not_to receive(:unprocessable_entity)

      controller.send(:validate_params)

      expect(validator.errors).to be_empty
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Item field validator is invalid and BR pass does not clear remaining errors
    # Impact: validate_params renders unprocessable_entity with validation payload to the portal client
    it 'calls unprocessable_entity when errors remain after exclude_br' do
      validator = Support::Catalog::ItemsValidator.new(item: validate_params_item, params: {})
      validator.instance_variable_set(:@errors, [
        {
          field: 'cf_text_1',
          message: 'Invalid',
          code: 'invalid_value',
          meta: { type: 'inline' }
        }
      ])
      validator.instance_variable_set(:@item_field_name_error, {})
      allow(controller).to receive(:item_field_type_validator).and_return(validator)
      allow(validator).to receive(:valid?).and_return(false)
      allow(controller).to receive(:params).and_return(
        ActionController::Parameters.new(ApiRequestedItemsHelper::BR_TOKEN_PARAM => 'jwt-token')
      )
      allow(controller).to receive(:field_exclusions_for_custom_validation).and_return({})

      expect(controller).to receive(:unprocessable_entity).with(
        message: { validation: validator.errors }
      )

      controller.send(:validate_params)
    end
  end
end
