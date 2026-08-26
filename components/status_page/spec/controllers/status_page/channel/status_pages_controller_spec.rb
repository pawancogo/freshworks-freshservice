# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe StatusPage::Channel::StatusPagesController, type: :controller, v2_controller: true do
  routes { StatusPage::Engine.routes }
  include WorkspacesHelper
  include RolesHelper
  before do
    @account.features.status_page.create
    @account.reload
  end

  describe '#update' do
    context 'with invalid authentication' do
      it 'with nil responds forbidden' do
        request.headers['Authorization'] = nil
        put :update, params: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, id: Faker::Number.number(digits: 8), status_page: {} }, format: :json
        expect(response).to have_http_status(:forbidden)
      end

      it 'with non-token header responds forbidden' do
        request.headers['Authorization'] = "Bearer #{JWT.encode({ iss: 'status_page', exp: Time.now.utc - 5.days }, AuthHelper.get_service_secret('status_page'))}"
        put :update, params: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, id: Faker::Number.number(digits: 8), status_page: {} }, format: :json
        expect(response).to have_http_status(:forbidden)
      end

      shared_examples 'invalid_token' do |label, auth_key|
        it "with #{label} responds Unauthorized" do
          request.headers['Authorization'] = auth_key
          put :update, params: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, id: Faker::Number.number(digits: 8), status_page: {} }, format: :json
          expect(response).to have_http_status(:unauthorized)
        end
      end

      include_examples 'invalid_token', 'non jwt token', 'Token LoremIpsum'
      include_examples 'invalid_token', 'jwt with invalid secret', "Token #{JWT.encode({ iss: 'status_page', exp: Time.now.utc + 5.days }, 'abcd')}"
      include_examples 'invalid_token', 'jwt with invalid issuer', "Token #{JWT.encode({ iss: 'abcd', exp: Time.now.utc + 5.days }, AuthHelper.get_service_secret('status_page'))}"
      include_examples 'invalid_token', 'expired token', "Token #{JWT.encode({ iss: 'status_page', exp: Time.now.utc - 5.days }, AuthHelper.get_service_secret('status_page'))}"
    end

    context 'with valid authentication' do
      before do
        request.headers['Authorization'] = "Token #{JWT.encode({ iss: 'status_page', exp: 2.days.from_now.to_i }, AuthHelper.get_service_secret('status_page'))}"
      end

      let(:status_pages) { save_status_page_config(count: 3) }
      let(:status_page_id) { status_pages.config[:status_pages].first[:id] }

      context 'with ESM feature' do
        before do
          @primary_workspace = Workspace.primary_workspace
          @primary_workspace.make_current
          status_pages
        end

        context 'invalid scenarios' do
          context 'when workspace ID is invalid' do
            it 'renders forbidden error' do
              put :update, params: { workspace_id: Faker::Number.number(digits: 8), id: Faker::Number.number(digits: 8), status_page: {} }, format: :json
              expect(response).to have_http_status(:forbidden)
              expect(parsed_response).to eq({ 'code' => 'access_denied', 'message' => 'You are not authorized to perform this action.' })
            end
          end

          context 'when status page ID is invalid' do
            it 'returns not found' do
              put :update, params: { workspace_id: primary_workspace.display_id, id: Faker::Number.number(digits: 8), status_page: { name: Faker::Lorem.word } }, format: :json
              expect(response).to have_http_status(:not_found)
            end
          end

          context 'when invalid params is given' do
            context 'when unpermitted params is passed' do
              let(:params) do
                {
                  invalid: Faker::Lorem.word
                }
              end

              it 'renders error' do
                put :update, params: { workspace_id: primary_workspace.display_id, id: status_page_id, status_page: params }, format: :json
                expect(response).to have_http_status(:bad_request)
                expect(parsed_response['errors'][0]['field']).to eq('invalid')
                expect(parsed_response['errors'][0]['code']).to eq('invalid_field')
              end
            end

            context 'when domain is invalid' do
              let(:params) do
                {
                  domain: Faker::Lorem.word
                }
              end

              it 'renders error' do
                put :update, params: { workspace_id: primary_workspace.display_id, id: status_page_id, status_page: params }, format: :json
                expect(response).to have_http_status(:bad_request)
                expect(parsed_response['errors'][0]['field']).to eq('domain')
                expect(parsed_response['errors'][0]['code']).to eq('invalid_value')
              end
            end

            context 'when custom domain is invalid' do
              let(:params) do
                {
                  custom_domain: Faker::Lorem.word
                }
              end

              it 'renders error' do
                put :update, params: { workspace_id: primary_workspace.display_id, id: status_page_id, status_page: params }, format: :json
                expect(response).to have_http_status(:bad_request)
                expect(parsed_response['errors'][0]['field']).to eq('custom_domain')
                expect(parsed_response['errors'][0]['code']).to eq('invalid_value')
              end
            end
          end
        end

        context 'valid scenarios' do
          context 'when name is updated' do
            let(:params) do
              {
                name: Faker::Lorem.word
              }
            end

            it 'returns updated response' do
              expected_response = status_pages.config[:status_pages].first.tap { |hash| hash[:name] = params[:name] }.transform_keys(&:to_s)
              put :update, params: { workspace_id: primary_workspace.display_id, id: status_page_id, status_page: params }, format: :json
              expect(response).to have_http_status(:success)
              expect(parsed_response['status_page']).to eq(expected_response)
            end
          end

          context 'when domain is updated' do
            let(:params) do
              {
                domain: "#{Faker::Internet.domain_word}.status.freshgenie.com"
              }
            end

            it 'returns updated response' do
              expected_response = status_pages.config[:status_pages].first.tap { |hash| hash[:domain] = params[:domain] }.transform_keys(&:to_s)
              put :update, params: { workspace_id: primary_workspace.display_id, id: status_page_id, status_page: params }, format: :json
              expect(response).to have_http_status(:success)
              expect(parsed_response['status_page']).to eq(expected_response)
            end
          end

          context 'when custom domain is updated' do
            let(:params) do
              {
                custom_domain: "#{Faker::Internet.domain_word}.#{Faker::Internet.domain_name}"
              }
            end

            it 'returns updated response' do
              expected_response = status_pages.config[:status_pages].first.tap { |hash| hash[:custom_domain] = params[:custom_domain] }.transform_keys(&:to_s)
              put :update, params: { workspace_id: primary_workspace.display_id, id: status_page_id, status_page: params }, format: :json
              expect(response).to have_http_status(:success)
              expect(parsed_response['status_page']).to eq(expected_response)
            end
          end
        end
      end
    end
  end

  describe '#destroy' do
    context 'with invalid authentication' do
      it 'with nil responds forbidden' do
        request.headers['Authorization'] = nil
        delete :destroy, params: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, id: Faker::Number.number(digits: 8) }, format: :json
        expect(response).to have_http_status(:forbidden)
      end

      it 'with non-token header responds forbidden' do
        request.headers['Authorization'] = "Bearer #{JWT.encode({ iss: 'status_page', exp: Time.now.utc - 5.days }, AuthHelper.get_service_secret('status_page'))}"
        delete :destroy, params: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, id: Faker::Number.number(digits: 8) }, format: :json
        expect(response).to have_http_status(:forbidden)
      end

      shared_examples 'invalid_token' do |label, auth_key|
        it "with #{label} responds Unauthorized" do
          request.headers['Authorization'] = auth_key
          delete :destroy, params: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, id: Faker::Number.number(digits: 8) }, format: :json
          expect(response).to have_http_status(:unauthorized)
        end
      end

      include_examples 'invalid_token', 'non jwt token', 'Token LoremIpsum'
      include_examples 'invalid_token', 'jwt with invalid secret', "Token #{JWT.encode({ iss: 'status_page', exp: Time.now.utc + 5.days }, 'abcd')}"
      include_examples 'invalid_token', 'jwt with invalid issuer', "Token #{JWT.encode({ iss: 'abcd', exp: Time.now.utc + 5.days }, AuthHelper.get_service_secret('status_page'))}"
      include_examples 'invalid_token', 'expired token', "Token #{JWT.encode({ iss: 'status_page', exp: Time.now.utc - 5.days }, AuthHelper.get_service_secret('status_page'))}"
    end
    context 'with valid authentication' do
      before do
        request.headers['Authorization'] = "Token #{JWT.encode({ iss: 'status_page', exp: 2.days.from_now.to_i }, AuthHelper.get_service_secret('status_page'))}"
      end

      context 'with ESM feature' do
        before do
          @primary_workspace = Workspace.primary_workspace
          @primary_workspace.make_current
          @account.reload
        end
        let(:status_pages) { save_status_page_config(count: 3)&.config&.[](:status_pages) }
        let(:status_page_id) { status_pages.first[:id] }
        context 'for invalid cases' do
          it 'returns error when workspace ID is invalid' do
            delete :destroy, params: { workspace_id: Faker::Number.number(digits: 8), id: status_page_id }, format: :json
            expect(response).to have_http_status(:forbidden)
            parsed_response = JSON.parse(response.body)
            expect(parsed_response).to eq({ 'code' => 'access_denied', 'message' => 'You are not authorized to perform this action.' })
          end
          let(:status_pages) { save_status_page_config(count: 3)&.config&.[](:status_pages) }
          let(:status_page_id) { status_pages.first[:id] }

          context 'for invalid cases' do
            it 'returns error when workspace ID is invalid' do
              delete :destroy, params: { workspace_id: Faker::Number.number(digits: 8), id: status_page_id }, format: :json
              expect(response).to have_http_status(:forbidden)
              parsed_response = JSON.parse(response.body)
              expect(parsed_response).to eq({ 'code' => 'access_denied', 'message' => 'You are not authorized to perform this action.' })
            end
            it 'returns not_found when status page id is invalid' do
              delete :destroy, params: { workspace_id: primary_workspace.display_id, id: Faker::Number.number(digits: 8) }, format: :json
              expect(response).to have_http_status(:not_found)
            end
            it 'returns not_found when status page config is not found' do
              # Calling this to create the config record
              status_page_id
              Config.destroy_status_page!
              delete :destroy, params: { workspace_id: primary_workspace.display_id, id: status_page_id }, format: :json
              expect(response).to have_http_status(:not_found)
              expect(parsed_response).to eq({ 'message' => 'Status page not found for this account' })
            end
          end
          context 'for valid cases' do
            context 'when workspace has multiple status pages' do
              it 'destroys status page' do
                delete :destroy, params: { workspace_id: primary_workspace.display_id, id: status_page_id }, format: :json
                expect(response).to have_http_status(:no_content)
                status_pages = Config.status_page_config(primary_workspace)[:status_pages]
                expect(status_pages.map { |status_page| status_page[:id] }).not_to include(status_page_id)
                expect(status_pages.count).to eq(2)
              end
            end
            context 'When workspace has single status page' do
              let(:status_pages) { save_status_page_config&.config&.[](:status_pages) }
              it 'destroys status page' do
                delete :destroy, params: { workspace_id: primary_workspace.display_id, id: status_page_id }, format: :json
                expect(response).to have_http_status(:no_content)
                expect(Config.status_page_config(primary_workspace)[:status_pages]).to be_blank
              end
            end
          end
        end
      end
    end
  end
end
