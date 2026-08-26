# frozen_string_literal: true

require 'spec_helper'
require_relative 'slack_form_field_helpers'

RSpec.describe ServiceBot::ExperienceHandler::Slack::ServiceRequest::RequestedItemModalSave do

  include SlackFormFieldHelpers
  include Catalog::ItemHelper
  include TicketHelper
  FIELD_TYPES = [:custom_text, :custom_dropdown, :custom_big_number, :custom_decimal, :custom_paragraph, :custom_date_time, :custom_checkbox]

  before { @agent.make_current }
  before_all do
    @account = Account.fetch_by_id(@account.id)
    @account.make_current
    @agent.make_current
    @category = create_service_category
    @item = create_catalog_item_with_custom_fields
    @item2 = create_catalog_item_with_number_field
  end

  def create_catalog_item_with_custom_fields
    item = create_service_item(@category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
    item_fields = FIELD_TYPES.map { |type| get_field({type: type, label: Faker::Name.first_name }) }
    item_fields << get_field({type: :custom_date_time, date_only: true, label: Faker::Name.first_name })
    item.fields = item_fields
    item.save
    item
  end

  def create_catalog_item_with_number_field
    item = create_service_item(@category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
    item.fields = [get_field({type: :custom_big_number, label: Faker::Name.first_name })]
    item.save
    item
  end

  def valid_request_params
    request_params(@item.display_id, construct_slack_form(@item.servicebot_fields))
  end

  def valid_request_params_requester
    request_params(@item.display_id, construct_slack_form(@item.servicebot_fields))
  end

  def invalid_request_params
    request_params(@item.display_id, construct_slack_form)
  end

  def item_not_found_params
    item = create_service_item(@category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
    item.fields = [get_field({type: :custom_big_number, label: Faker::Name.first_name })]
    item.save
    display_id = item.display_id
    item.destroy!
    request_params(display_id, construct_slack_form)
  end

  def error_request_params
    form_field_values = default_slack_form.tap { |block| block['requester_email'].tap { |action| action['requester_email_id'].tap { |element| element.delete('value') } } }
    request_params(@item.display_id, form_field_values)
  end

  def invalid_requester_params
    form_field_values = default_slack_form.tap { |block| block['requester_email'].tap { |action| action['requester_email_id'].tap { |element| element['value'] = 'Junk@junkioe.com' } } }
    request_params(@item.display_id, form_field_values)
  end

  def invalid_number_request_params
    form_field_values = slack_number_form(@item2.servicebot_fields[0], 922337203685477580711)
    request_params(@item2.display_id, form_field_values)
  end

  def request_params(item_display_id, form_field_values)
    {
    "app_users": [
      {
        "role": 2,
        "user_id": 3,
        "profile": {
          "is_oauth_done": 1,
          "bot": false,
          "profile_id": 3,
          "name": "Sivakumar Arumugam",
          "is_bot": false,
          "profile_unique_id": "#{@agent.email}",
          "external_user_id": "U025UUP1G9J"
        }
      }
    ],
    "client": {
      "channel_unique_id": "T01E2HECPHA",
      "account_id": "#{@account.id}",
      "account_domain": "suryabot-jun-3-prestaging.freshmrr.com",
      "account_cname": "",
      "org_id": 320442483083144950,
      "name": "fs-bifrost-test",
      "owner_application_id": 3,
      "channel_id": 1569,
      "application_id": 15
    },
    "action_block": {
      "payload_type": "view_submission",
      "payload": {
        "view": {
          "submit": {
            "emoji": true,
            "text": "Submit",
            "type": "plain_text"
          },
          "blocks": [],
          "externalId": "",
          "privateMetadata": "{\"display_id\":#{item_display_id},\"parent_thread_id\":\"1624864752.013000\",\"group_id\":1416,\"trace_id\":\"ca3b43d2-cebd-48fe-adf8-ef2e67520ea3\"}",
          "type": "modal",
          "title": {
            "emoji": true,
            "text": "Place Request",
            "type": "plain_text"
          },
          "clearOnClose": false,
          "previousViewId": nil,
          "appInstalledTeamId": "T01E2HECPHA",
          "rootViewId": "V0265BEK8MC",
          "submitDisabled": nil,
          "callbackId": "{\"action_id\":\"FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_SAVE_IN_GROUP_SUBMIT\"}",
          "teamId": "T01E2HECPHA",
          "appId": "A0147QT6QJ0",
          "notifyOnClose": false,
          "id": "V0265BEK8MC",
          "state": {
            "values": form_field_values
          },
          "botId": "B024KKAC20Y",
          "close": {
            "emoji": true,
            "text": "Cancel",
            "type": "plain_text"
          },
          "hash": "1624864850.wtLRwtVe"
        },
        "apiAppId": "A0147QT6QJ0",
        "enterprise": nil,
        "triggerId": "2228795634785.1478592431588.df27ed1d2b7f499e359f55eaa649f81d",
        "enterpriseInstall": false,
        "team": {
          "domain": "fs-bifrost-test",
          "id": "T01E2HECPHA",
          "enterpriseId": nil,
          "enterpriseName": nil
        },
        "type": "view_submission",
        "responseUrls": nil,
        "user": {
          "teamId": "T01E2HECPHA",
          "name": "sivakumar.arumugam",
          "id": "U025UUP1G9J",
          "username": "sivakumar.arumugam"
        },
        "cleared": false,
        "token": "dummy"
      },
      "action_id": "FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_SAVE_IN_GROUP_SUBMIT",
      "scope": "GROUP"
    },
    "channel_type": "SLACK",
    "request_id": "0428f1f8-f619-4e65-962f-e5b6cc1fbeb3",
    "version": "channel",
    "id": "slack"
  }.with_indifferent_access
end

  def multi_select_payload(selected_options)
    {
      test: {
        "multi_static_select-action": {
          "type": "multi_static_select",
          "selectedOptions": selected_options
        }
      }
    }
  end
  # rubocop:enable Style/StringLiterals, Layout/SpaceAroundOperators, Metrics/MethodLength

  context 'when modal form is submitted from slack to place Service Request' do
    it 'returns valid SR ticket detail when valid param is passed as agent' do
      response = ServiceBot::ExperienceHandler::Slack::ServiceRequest::RequestedItemModalSave.new(params: valid_request_params).call
      expect(response.keys).to match_array([:type, :view])
      expect(response[:view].keys).to match_array(%w(type callback_id private_metadata close title blocks))
      expect(response[:view]['callback_id']).to eq('FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_SUCCESS_IN_GROUP_SUBMIT')
    end

    it 'returns valid SR ticket detail when valid param is passed as requester' do
      requester = add_new_user(@account)
      requester.helpdesk_agent = false
      requester.save!
      requester.make_current
      response = ServiceBot::ExperienceHandler::Slack::ServiceRequest::RequestedItemModalSave.new(params: valid_request_params).call
      expect(response.keys).to match_array([:type, :view])
      expect(response[:view].keys).to match_array(%w(type callback_id private_metadata close title blocks))
      expect(response[:view]['callback_id']).to eq('FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_SUCCESS_IN_GROUP_SUBMIT')
    end

    it 'returns valid SR ticket detail when invalid param is passed as requester' do
      requester = add_new_user(@account)
      requester.helpdesk_agent = false
      requester.save!
      requester.make_current
      @account.features.restricted_helpdesk.create
      @account.features.helpdesk_restriction_toggle.create
      @account.helpdesk_permissible_domains.new(domain: 'freshservicedev.com').save
      @account.reload
      response = ServiceBot::ExperienceHandler::Slack::ServiceRequest::RequestedItemModalSave.new(params: invalid_requester_params).call
      expect(response.keys).to match_array([:type, :view])
      expect(response[:view].keys).to match_array(%w(type callback_id private_metadata close title blocks))
      expect(response[:view]['callback_id']).to eq('FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_ERROR_IN_GROUP_SUBMIT')
      @account.reset_feature_from_cache_variable
      @account.features.restricted_helpdesk.destroy
      @account.features.helpdesk_restriction_toggle.destroy
      restricted_domain = @account.helpdesk_permissible_domains.find_by(domain: 'freshservicedev.com')
      restricted_domain.destroy if restricted_domain
    end

    it 'returns validation error message when form fields are not passed' do
      response = ServiceBot::ExperienceHandler::Slack::ServiceRequest::RequestedItemModalSave.new(params: invalid_request_params).call
      expect(response.keys).to match_array([:type, :view])
      expect(response[:view].keys).to match_array(%w(type callback_id private_metadata close title blocks))
      expect(response[:view]['callback_id']).to eq('FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_ERROR_IN_GROUP_SUBMIT')
    end

    it 'returns unknown error message when invalid param is passed' do
      response = ServiceBot::ExperienceHandler::Slack::ServiceRequest::RequestedItemModalSave.new(params: error_request_params).call
      expect(response.keys).to match_array([:type, :view])
      expect(response[:view].keys).to match_array(%w(type callback_id private_metadata close title blocks))
      expect(response[:view]['callback_id']).to eq('FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_ERROR_IN_GROUP_SUBMIT')
    end

    it 'returns unknown error message when invalid number is passed' do
      response = ServiceBot::ExperienceHandler::Slack::ServiceRequest::RequestedItemModalSave.new(params: invalid_number_request_params).call
      expect(response.keys).to match_array([:type, :view])
      expect(response[:view].keys).to match_array(%w(type callback_id private_metadata close title blocks))
      expect(response[:view]['callback_id']).to eq('FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_ERROR_IN_GROUP_SUBMIT')
    end

    it 'returns valid SR ticket detail when params has checkbox option ' do
      response = ServiceBot::ExperienceHandler::Slack::ServiceRequest::RequestedItemModalSave.new(params: valid_request_params).call
      expect(response.keys).to match_array([:type, :view])
      expect(response[:view].keys).to match_array(%w(type callback_id private_metadata close title blocks))
      expect(response[:view]['callback_id']).to eq('FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_SUCCESS_IN_GROUP_SUBMIT')
    end

    it 'returns item not found modal in slack' do
      response = ServiceBot::ExperienceHandler::Slack::ServiceRequest::RequestedItemModalSave.new(params: item_not_found_params).call
      expect(response.keys).to match_array([:type, :view])
      expect(response[:view].keys).to match_array(%w(type title close blocks))
      expect(response[:view]['title'].keys).to match_array(%w(type text emoji))
      expect(response[:view]['title']['text']).to eq('Requested Items')
      expect(response[:view]['blocks'].length).to eq(1)
      expect(response[:view]['blocks'][0].keys).to match_array(%w(type text))
      expect(response[:view]['blocks'][0]['text'].keys).to match_array(%w(type text))
      expect(response[:view]['blocks'][0]['text']['text']).to eq(I18n.t('answer_bot.templates.item_not_found'))
    end

    context 'When form has section fields and valid param is passed as agent' do
      it 'returns valid SR ticket detail' do
        item = create_service_item(@category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
        item.fields = [get_field({type: :nested_field}), get_field({type: :custom_dropdown}), get_field({type: :section_dynamic_field})]
        item.save
        slack_payload = construct_slack_form(item.servicebot_fields)
        section_name = item.servicebot_fields[2].name
        set_value = slack_payload[section_name].values.first
        set_key = slack_payload[section_name].keys.first
        set_value[:selectedOption][:value] = item.servicebot_fields[2].choices[0].value
        slack_payload[section_name] = {"#{set_key}":set_value}
        params = request_params(item.display_id, slack_payload)
        response = ServiceBot::ExperienceHandler::Slack::ServiceRequest::RequestedItemModalSave.new(params: params).call
        expect(response.keys).to match_array([:type, :view])
        expect(response[:view].keys).to match_array(%w(type callback_id private_metadata close title blocks))
      end
    end

    context 'When form has section fields with nested_field' do
      it 'returns valid SR ticket detail' do
        nested_field_item = create_service_item_with_custom_nested_fields(@category.id, { liquidate_subject: true })
        allow_any_instance_of(Catalog::ItemFormField).to receive(:section_for).and_return([nested_field_item.servicebot_fields[0]])
        item = create_service_item(@category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
        item.fields = [get_field({type: :nested_field}), get_field({type: :custom_dropdown}), get_field({type: :section_dynamic_field})]
        item.save
        slack_payload = construct_slack_form(item.servicebot_fields)
        section_name = item.servicebot_fields[2].name
        set_value = slack_payload[section_name].values.first
        set_key = slack_payload[section_name].keys.first
        set_value[:selectedOption][:value] = item.servicebot_fields[2].choices[0].value
        slack_payload[section_name] = {"#{set_key}":set_value}
        params = request_params(item.display_id, slack_payload)
        response = ServiceBot::ExperienceHandler::Slack::ServiceRequest::RequestedItemModalSave.new(params: params).call
        expect(response.keys).to match_array([:type, :view])
        expect(response[:view].keys).to match_array(%w(type callback_id private_metadata close title blocks))
      end
    end

    context 'When form has multiselect dropdown and has data' do
      it 'returns valid SR ticket detail' do
        item = create_service_item(@category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
        item.fields = [get_field({type: :custom_dropdown})]
        item.save
        options = [{
          "text": {
            "type": "plain_text",
            "text": "*this is plain_text text*",
            "emoji": true
          },
          "value": "value-0"
        }
        ]
        params = request_params(item.display_id, multi_select_payload(options))
        response = ServiceBot::ExperienceHandler::Slack::ServiceRequest::RequestedItemModalSave.new(params: params).call
        expect(response.keys).to match_array([:type, :view])
        expect(response[:view].keys).to match_array(%w(type callback_id private_metadata close title blocks))
      end
    end

    context 'When form has multiselect dropdown and has no data' do
      it 'returns valid SR ticket detail' do
        item = create_service_item(@category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
        item.fields = [get_field({type: :custom_dropdown})]
        item.save
        params = request_params(item.display_id, multi_select_payload(nil))
        response = ServiceBot::ExperienceHandler::Slack::ServiceRequest::RequestedItemModalSave.new(params: params).call
        expect(response.keys).to match_array([:type, :view])
        expect(response[:view].keys).to match_array(%w(type callback_id private_metadata close title blocks))
      end
    end

    it 'closes auto ticket when mee_slack_auto_ticket_creation is enabled' do
      allow_any_instance_of(Account).to receive(:mee_slack_auto_ticket_creation?).and_return(true)
      ticket = create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, requester_id: @agent.id })
      ServicebotThread.create!(
        user_id: @agent.id,
        threadable: ticket,
        thread_id: '1624864752.013000',
        channel: :slack,
        scope: :group_scope,
        meta: { auto_ticket: true }
      )
      allow(ServicebotThread).to receive(:auto_ticket).and_call_original
      handler = ServiceBot::ExperienceHandler::Slack::ServiceRequest::RequestedItemModalSave.new(params: {})
      allow(handler).to receive(:meta_data_context).and_return({ 'parent_thread_id' => '1624864752.013000', 'group_thread_id' => '1624864752.013000' })
      allow(handler).to receive(:item).and_return(double('Item', blank?: false))
      allow(handler).to receive(:place_service_request?).and_return(true)
      allow(handler).to receive(:success_view).and_return({ view: { callback_id: 'success' } })
      allow(handler).to receive(:send_confirmation_message)
      allow(handler).to receive(:add_emoji_to_thread)
      handler.call
      expect(ServicebotThread).to have_received(:auto_ticket)
      expect(ticket.reload.status).to eq(Ticket::TicketField::TicketStatus::CLOSED)
    end

    it 'does not close auto ticket when mee_slack_auto_ticket_creation is disabled' do
      allow_any_instance_of(Account).to receive(:mee_slack_auto_ticket_creation?).and_return(false)
      ticket = create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, requester_id: @agent.id })
      ServicebotThread.create!(
        user_id: @agent.id,
        threadable: ticket,
        thread_id: '1624864752.013000',
        channel: :slack,
        scope: :group_scope,
        meta: { auto_ticket: true }
      )
      handler = ServiceBot::ExperienceHandler::Slack::ServiceRequest::RequestedItemModalSave.new(params: {})
      allow(handler).to receive(:meta_data_context).and_return({ 'parent_thread_id' => '1624864752.013000', 'group_thread_id' => '1624864752.013000' })
      allow(handler).to receive(:item).and_return(double('Item', blank?: false))
      allow(handler).to receive(:place_service_request?).and_return(true)
      allow(handler).to receive(:success_view).and_return({ view: { callback_id: 'success' } })
      allow(handler).to receive(:send_confirmation_message)
      allow(handler).to receive(:add_emoji_to_thread)
      handler.call
      expect(ticket.reload.status).to eq(Ticket::TicketField::TicketStatus::OPEN)
    end

    it 'handles when slack auto ticket thread does not exist' do
      allow_any_instance_of(Account).to receive(:mee_slack_auto_ticket_creation?).and_return(true)
      handler = ServiceBot::ExperienceHandler::Slack::ServiceRequest::RequestedItemModalSave.new(params: {})
      allow(handler).to receive(:meta_data_context).and_return({ 'parent_thread_id' => 'non_existent_thread', 'group_thread_id' => 'non_existent_thread' })
      allow(handler).to receive(:item).and_return(double('Item', blank?: false))
      allow(handler).to receive(:place_service_request?).and_return(true)
      allow(handler).to receive(:success_view).and_return({ view: { callback_id: 'success' } })
      allow(handler).to receive(:send_confirmation_message)
      allow(handler).to receive(:add_emoji_to_thread)
      expect { handler.call }.not_to raise_error
    end

    it 'handles when slack auto ticket thread exists but threadable is nil' do
      allow_any_instance_of(Account).to receive(:mee_slack_auto_ticket_creation?).and_return(true)
      orphaned_thread = double('ServicebotThread', threadable: nil)
      auto_ticket_relation = double('auto_ticket_relation')
      allow(ServicebotThread).to receive(:auto_ticket).and_return(auto_ticket_relation)
      allow(auto_ticket_relation).to receive(:find_by).and_return(orphaned_thread)

      handler = ServiceBot::ExperienceHandler::Slack::ServiceRequest::RequestedItemModalSave.new(params: {})
      allow(handler).to receive(:meta_data_context).and_return({ 'parent_thread_id' => '1624864752.013000', 'group_thread_id' => '1624864752.013000' })
      allow(handler).to receive(:item).and_return(double('Item', blank?: false))
      allow(handler).to receive(:place_service_request?).and_return(true)
      allow(handler).to receive(:success_view).and_return({ view: { callback_id: 'success' } })
      allow(handler).to receive(:send_confirmation_message)
      allow(handler).to receive(:add_emoji_to_thread)
      expect { handler.call }.not_to raise_error
    end
  end

  it 'returns a response with a title containing the item name' do
    response = described_class.new(params: valid_request_params).call
    expect(response[:view]['title']['text']).to include(@item.name.truncate(20))
  end

  it 'returns a response with a title containing the item name in error template' do
    response =  described_class.new(params: invalid_request_params).call
    expect(response[:view]['title']['text']).to include(@item.name.truncate(20))
  end
end
