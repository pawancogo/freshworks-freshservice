# frozen_string_literal: true

require_relative '../../../spec_helper'

module Ams
  module Channel
    RSpec.describe ItilChangesController, type: :controller, v2_controller: true do
      routes { Ams::Engine.routes }

      include JsonPattern
      include ChannelAuthHelper
      include(::Itil::ChangeHelper)
      # include Cmdb::CmdbTestHelper

      let(:asset_ids) { [Faker::Number.number] }
      let(:device_ids) { [Faker::Number.number] }
      let(:maintenance_window) { create_change_window({ type: :maintenance_window }) }
      let(:change_obj) { create_change({ change_window_id: maintenance_window.id }) }

      before do
        allow_any_instance_of(::Ams::AlertSuppressedItilChangesService).to receive(:call).and_return([change_obj])
      end

      describe '#index' do
        context 'with successful authentication and valid params' do
          before do
            request.headers['Authorization'] = "Token #{JWT.encode({ iss: 'ams', exp: 2.days.from_now.to_i }, ::AuthHelper.get_service_secret('ams'))}"
          end

          context 'with valid params' do
            it 'gives list of related changes' do
              get :index, controller_params({ asset_ids: asset_ids.join(','), include: 'window', alert_occurrence_time: Time.zone.now })
              expect(response).to have_http_status(:ok)
              expect(parsed_response).to have_key('itil_changes')
              expect(parsed_response['itil_changes'].first['id']).to eq(change_obj.id)
              expect(parsed_response['itil_changes'].first['window']['id']).to eq(maintenance_window.id)
            end
          end

          context 'with invalid params' do
            it 'gives list of related changes' do
              get :index, controller_params({ invalid_params: asset_ids.join(','), include: 'window', alert_occurrence_time: Time.zone.now })
              expect(response).to have_http_status(:unprocessable_entity)
              expect(parsed_response['description']).to eq('Validation failed')
              expect(parsed_response['errors'][0]).to eq({ 'field' => 'invalid_params', 'message' => 'Unexpected/invalid field in request', 'code' => 'invalid_field' })
            end
          end
        end
      end

      def create_change_window(params = {})
        change_event = create_change_event(params)
        change_window = FactoryBot.build(:itil_change_window, default_change_window_params(params, change_event))
        change_window.save
        change_window
      end

      def default_change_window_params(params, change_event)
        {
          name: Faker::Lorem.words(number: 10).join(' '),
          description: Faker::Lorem.paragraph,
          start_time: params[:start_time] || Time.now.utc.strftime('%d-%m-%Y,%I:%M %p'),
          end_time: params[:end_time] || (Time.now.utc + 15.minutes).strftime('%d-%m-%Y,%I:%M %p'),
          account_id: @account.id,
          change_event_id: params[:change_event_id] || change_event.id,
          last_updated_by: params[:last_updated_by] || @account.users.first.id,
          user_list: params[:user_list],
          workspace_id: params[:workspace_id],
          status_page_ref_id: params[:status_page_ref_id],
          alert_suppression: params[:alert_suppression]
        }
      end

      def create_change_event(params = {})
        change_event = FactoryBot.build(:itil_change_event,
          account_id: @account.id,
          event_type: Itil::ChangeEvent::EVENT_TYPES[params[:type]] || Itil::ChangeEvent::EVENT_TYPES[:maintenance_window],
          additional_info: params[:additional_info] || nil,
          reminder_info: params[:reminder_info] || { meeting_reminder: { subject: Faker::Lorem.sentence(word_count: 4), description: Faker::Lorem.paragraph } },
          criteria: params[:change_event] ? params[:change_event][:criteria] : nil)
        change_event.save
        change_event
      end

      describe '#open_changes' do
        context 'with successful authentication' do
          before do
            @account.enable_itam_powered_from_device42!
            maintenance_window.update!(meta_info: { alert_suppression: true }, start_time: Time.zone.now.utc.iso8601, end_time: (Time.zone.now.utc + 15.minutes).iso8601)
            request.headers['Authorization'] = "Token #{JWT.encode({ iss: 'ams', exp: 2.days.from_now.to_i }, ::AuthHelper.get_service_secret('ams'))}"
            @account.cmdb_requests.new(requestable_type: 'Itil::Change', requestable_id: change_obj.id, item_id: device_ids.first, item_type: Itam::Cmdb::Request::ITEM_TYPE[:devices], added_by: 0).save!
          end

          after do
            @account.clear_itam_powered_from_device42!
          end

          it 'gives list of related changes' do
            get :open_changes, controller_params({ device_ids: device_ids.join(','), alert_occurrence_time: Time.zone.now.utc.iso8601 })
            expect(response).to have_http_status(:ok)
            expect(parsed_response).to have_key('associated_changes')
            expect(parsed_response['associated_changes'].first['id']).to eq(change_obj.id)
            expect(parsed_response['associated_changes'].first['window']['id']).to eq(maintenance_window.id)
          end

          it 'gives list of shared related changes for device and resource without generating duplicate changes in response' do
            resource_ids = [Faker::Number.number]
            @account.cmdb_requests.new(requestable_type: 'Itil::Change', requestable_id: change_obj.id, item_id: resource_ids.first, item_type: Itam::Cmdb::Request::ITEM_TYPE[:resources], added_by: 0).save!
            get :open_changes, controller_params({ device_ids: device_ids.join(','), resource_ids: resource_ids.join(','), alert_occurrence_time: Time.zone.now.utc.iso8601 })
            expect(response).to have_http_status(:ok)
            expect(parsed_response).to have_key('associated_changes')
            expect(parsed_response['associated_changes'].size).to eq(1)
            expect(parsed_response['associated_changes'].first['id']).to eq(change_obj.id)
            expect(parsed_response['associated_changes'].first['window']['id']).to eq(maintenance_window.id)
          end

          it 'gives empty list of related changes if alert_occurrence_time is absent from any of the change_window start and end time' do
            get :open_changes, controller_params({ device_ids: device_ids.join(','), alert_occurrence_time: (Time.zone.now.utc + 30.minutes).iso8601 })
            expect(response).to have_http_status(:ok)
            expect(parsed_response).to have_key('associated_changes')
            expect(parsed_response['associated_changes'].size).to be(0)
          end

          it 'gives empty list of related changes if alert_occurrence_time is not passed' do
            get :open_changes, controller_params({ device_ids: device_ids.join(','), include: 'window' })
            expect(parsed_response['description']).to eq('Validation failed')
            expect(parsed_response['errors'][0]).to eq({ 'field' => 'alert_occurrence_time', 'message' => 'It should not be blank as this is a mandatory field', 'code' => 'invalid_value' })
          end

          it 'gives empty list of related changes if CI ID(s) are absent' do
            allow(RestClient::Request).to receive(:execute).and_return(double('response', code: 200, body: {}))
            get :open_changes, controller_params({ alert_occurrence_time: (Time.zone.now.utc + 30.minutes).iso8601})
            expect(parsed_response['description']).to eq('Validation failed')
            expect(parsed_response['errors'][0]).to eq({ 'field' => 'base', 'message' => 'At least one of asset_ids, device_ids, resource_ids, or businessapp_ids must be present and non-empty.', 'code' => 'invalid_value' })
          end

          it 'gives error response if alert_occurrence_time format is not ISO 8601' do
            get :open_changes, controller_params({ device_ids: device_ids.join(','), alert_occurrence_time: (Time.zone.now.utc + 30.minutes) })
            expect(parsed_response['description']).to eq('Validation failed')
            expect(parsed_response['errors'][0]).to eq({ 'field' => 'alert_occurrence_time', 'message' => 'It should be a valid date in the \'combined date and time ISO8601\' format', 'code' => 'invalid_value' })
          end
        end
      end
    end
  end
end
