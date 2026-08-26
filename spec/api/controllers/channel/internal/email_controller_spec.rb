require 'spec_helper'
require(Rails.root.join('spec/support/channel/internal/auth_helper.rb'))
module Channel
  module Internal
    RSpec.describe EmailController, type: :controller, v2_controller: true do
      include JsonPattern
      include Channel::Internal::AuthHelper
      include EmailTestHelper
      include EmailConfigsHelper
      before do
        setup
        stub_private_api
        @controller.request.env["HTTP_AUTHORIZATION"] = auth_token
      end
      it "outbound with invalid datatype params" do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          post(:outbound, construct_params(invalid_outbound_datatype_params))
          assert_response(422)
          assert_queue_size(0)
          response_hash = JSON.parse(response.body)
          expect("Validation failed").to(eq(response_hash["description"]))
          match_json([data_type_error(:field => :to, :expected => "Array", :given => "String"), data_type_error(:field => :cc, :expected => "Array", :given => "String"), data_type_error(:field => :bcc, :expected => "Array", :given => "String"), data_type_error(:field => :reply_to, :expected => "Array", :given => "String"), data_type_error(:field => :subject, :expected => "String", :given => "Array"), data_type_error(:field => :body, :expected => "String", :given => "Array")])
        end
      end
      it "outbound with invalid fields" do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          post(:outbound, construct_params(invalid_field_params))
          assert_response(422)
          assert_queue_size(0)
          response_hash = JSON.parse(response.body)
          expect("Validation failed").to(eq(response_hash["description"]))
          match_json([bad_request_error_pattern(:agent_notification, :invalid_field)])
        end
      end
      it "outbound with invalid email params" do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          post(:outbound, construct_params(invalid_email_params))
          assert_response(422)
          assert_queue_size(0)
          response_hash = JSON.parse(response.body)
          expect("Validation failed").to(eq(response_hash["description"]))
        end
      end
      it "outbound with max email count params" do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          post(:outbound, construct_params(invalid_max_email_params))
          assert_response(422)
          assert_queue_size(0)
          response_hash = JSON.parse(response.body)
          expect("Validation failed").to(eq(response_hash["description"]))
          match_json([max_plus_email_count_error(:field => :to), max_plus_email_count_error(:field => :cc), max_plus_email_count_error(:field => :bcc), max_plus_email_count_error(:field => :reply_to)])
        end
      end
      it "outbound with max plus string length" do
        input_hash = valid_outbound_params
        input_hash[:subject] = Faker::Lorem.characters(number: 300)
        input_hash[:body] = Faker::Lorem.characters(number: 65555)
        post(:outbound, construct_params(input_hash))
        assert_response(422)
        assert_queue_size(0)
        response_hash = JSON.parse(response.body)
        expect("Validation failed").to(eq(response_hash["description"]))
        match_json([{ :field => :subject, :message => "Has 300 characters, it should have minimum of 0 characters and can have maximum of 255 characters", :code => :invalid_value }, { :field => :body, :message => "Has 65555 characters, it should have minimum of 0 characters and can have maximum of 65535 characters", :code => :invalid_value }])
      end
      it "outbound with missing param" do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          post(:outbound, construct_params(:email => ({ :subject => Faker::Lorem.sentence(word_count: 30) })))
          assert_response(422)
          assert_queue_size(0)
          response_hash = JSON.parse(response.body)
          expect("Validation failed").to(eq(response_hash["description"]))
          match_json([bad_request_error_pattern(:to, :missing_field)])
        end
      end
      it "outbound with valid params" do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          post(:outbound, construct_params(:email => valid_outbound_params))
          assert_response(202)
          assert_queue_size(1)
        end
      end
      it 'outbound with valid params with user_ids and email configs uses reply_email by default' do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          email_config = create_email_config
          request_params = valid_outbound_params_with_user_id
          request_params[:email_config_id] = [email_config.id]
          expect(EmailNotifier).to receive(:send_with_sidekiq).with(:trigger, hash_including(from: email_config.reply_email))
          post :outbound, params: { email: request_params }
          assert_response(202)
        end
      end

      it 'outbound with set_friendly_email as true passes friendly_email as from address' do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          email_config = create_email_config
          request_params = valid_outbound_params_with_user_id
          request_params[:email_config_id] = [email_config.id]
          request_params[:set_friendly_email] = true
          expect(EmailNotifier).to receive(:send_with_sidekiq).with(:trigger, hash_including(from: email_config.friendly_email))
          post :outbound, params: { email: request_params }
          assert_response(202)
        end
      end

      it 'outbound with set_friendly_email as false uses reply_email' do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          email_config = create_email_config
          request_params = valid_outbound_params_with_user_id
          request_params[:email_config_id] = [email_config.id]
          request_params[:set_friendly_email] = false
          expect(EmailNotifier).to receive(:send_with_sidekiq).with(:trigger, hash_including(from: email_config.reply_email))
          post :outbound, params: { email: request_params }
          assert_response(202)
        end
      end

      it 'outbound with set_friendly_email as true but invalid email_config_id falls back to default_email' do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          request_params = valid_outbound_params_with_user_id
          request_params[:email_config_id] = [Faker::Number.number(digits: 3)]
          request_params[:set_friendly_email] = true
          expect(EmailNotifier).to receive(:send_with_sidekiq).with(:trigger, hash_including(from: nil))
          post :outbound, params: { email: request_params }
          assert_response(202)
        end
      end

      it 'outbound with valid params with user_ids, ws_id' do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          request_params = valid_outbound_params_with_ws_id
          post :outbound, params: { email: request_params }
          assert_response(202)
          assert_queue_size(1)
        end
      end

      it 'outbound with invalid email_config_id falls back to default_email' do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          request_params = valid_outbound_params_with_user_id
          request_params[:email_config_id] = [Faker::Number.number(digits: 3)]
          expect(EmailNotifier).to receive(:send_with_sidekiq).with(:trigger, hash_including(from: @controller.send(:current_context).default_email))
          post :outbound, params: { email: request_params }
          assert_response(202)
        end
      end
      it "outbound with invalid to roles datatype params" do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          params = valid_outbound_params.merge!(:to_roles => "manage_account")
          post(:outbound, construct_params(params))
          assert_response(422)
          assert_queue_size(0)
        end
      end
      it "outbound with empty to roles params" do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          post(:outbound, construct_params(:email => valid_outbound_params.merge!(:to_roles => ([""]))))
          assert_response(422)
          assert_queue_size(0)
        end
      end
      it "outbound with valid to roles params" do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          post(:outbound, construct_params(:email => valid_outbound_params.merge!(:to_roles => (["manage_account", "manage_schedules"]))))
          assert_response(202)
          assert_queue_size(1)
        end
      end
      it "outbound with invalid to roles without existing to params" do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          params = valid_outbound_params
          params.delete(:to)
          params.merge!(:to_roles => Faker::Name.first_name)
          post(:outbound, construct_params(:email => params))
          assert_response(422)
        end
      end
      it "outbound with invalid to workspace roles datatype params" do
        begin
          (Sidekiq::Worker.clear_all
          Sidekiq::Testing.fake! do
            setup_before_esm_test
            params = valid_outbound_params.merge!(:to_workspace_roles => "manage_account")
            post(:outbound, construct_params(params))
            assert_response(422)
            assert_queue_size(0)
          end)
        ensure
          cleanup_after_esm_test
        end
      end
      it "outbound with valid to workspace roles params" do
        begin
          (Sidekiq::Worker.clear_all
          Sidekiq::Testing.fake! do
            setup_before_esm_test
            post(:outbound, construct_params(:email => valid_outbound_params.merge!(workspace_roles_params)))
            assert_response(202)
            assert_queue_size(1)
          end)
        ensure
          cleanup_after_esm_test
        end
      end
      it "outbound with valid to workspace and empty roles params" do
        begin
          (Sidekiq::Worker.clear_all
          Sidekiq::Testing.fake! do
            setup_before_esm_test
            post(:outbound, construct_params(:email => valid_outbound_params.merge!(valid_workspace_invalid_roles_params)))
            assert_response(422)
            assert_queue_size(0)
          end)
        ensure
          cleanup_after_esm_test
        end
      end
      it "outbound with invalid two to workspace and empty roles params" do
        begin
          (Sidekiq::Worker.clear_all
          Sidekiq::Testing.fake! do
            setup_before_esm_test
            to_workspace_roles = { :to_workspace_roles => ([{ :workspace_id => Workspace.find_by(:template_type => Workspace::TEMPLATE_TYPE[:it]).display_id, :roles => ([""]) }, { :workspace_id => Workspace.find_by(:template_type => Workspace::TEMPLATE_TYPE[:it]).display_id, :roles => ([""]) }]) }
            post(:outbound, construct_params(:email => valid_outbound_params.merge!(to_workspace_roles)))
            assert_response(422)
            assert_queue_size(0)
          end)
        ensure
          cleanup_after_esm_test
        end
      end
      it "outbound with valid to workspace roles without existing to params and to roles" do
        begin
          (Sidekiq::Worker.clear_all
          Sidekiq::Testing.fake! do
            setup_before_esm_test
            params = valid_outbound_params
            params.merge!(workspace_roles_params)
            expect(EmailNotifier).to receive(:trigger).with(:to => ([@agent.email]), :body => params[:body], :subject => params[:subject]).at_most(:once)
            post(:outbound, construct_params(:email => params))
            assert_response(202)
            assert_queue_size(1)
          end)
        ensure
          cleanup_after_esm_test
        end
      end
      it "outbound with invalid workspace no email triggered" do
        begin
          (Sidekiq::Worker.clear_all
          Sidekiq::Testing.fake! do
            setup_before_esm_test
            params = valid_outbound_params
            params.merge!(invalid_workspace_roles_params)
            post(:outbound, construct_params(:email => params))
            expect(EmailNotifier).to receive(:trigger).with(:to => ([@agent.email]), :body => params[:body], :subject => params[:subject]).never
            assert_response(202)
            assert_queue_size(1)
          end)
        ensure
          cleanup_after_esm_test
        end
      end
      it "templated outbound with invalid template id" do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          post(:templated_outbound, construct_params(:id => 0, :email => ({ :to => ([Faker::Internet.email]) })))
          assert_response(404)
          assert_queue_size(0)
          match_json(:message => "There is no record matching the id: 0")
        end
      end
      it "templated outbound with invalid params" do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          email_notification = Account.current.email_notifications.first
          email_notification.touch
          post(:templated_outbound, construct_params(:id => 0, :email => ({ :to => ([Faker::Internet.email]) })))
          assert_response(404)
          assert_queue_size(0)
          match_json(:message => "There is no record matching the id: 0")
        end
      end
      it "templated outbound with valid template id" do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          email_notification = Account.current.email_notifications.first
          email_notification.touch
          post(:templated_outbound, construct_params(:id => email_notification.id, :email => ({ :to => ([Faker::Internet.email]) })))
          assert_response(202)
          assert_queue_size(1)
        end
      end
      it "templated outbound with valid template id and valid workspace id" do
        begin
          (Sidekiq::Worker.clear_all
          Sidekiq::Testing.fake! do
            setup_before_esm_test
            allow_any_instance_of(Workspace).to receive(:email_notifications).and_return(Account.current.email_notifications)
            post(:templated_outbound, construct_params(:workspace_id => Workspace.find_by(:template_type => Workspace::TEMPLATE_TYPE[:it]).display_id, :id => Account.current.email_notifications.first.id, :email => ({ :to => ([Faker::Internet.email]) })))
            assert_response(202)
            assert_queue_size(1)
          end)
        ensure

          cleanup_after_esm_test
        end
      end

      context 'when user_ids are passed' do
        let(:params) { valid_outbound_params.except!(:to) }

        context 'with invalid format' do
          it 'throws error' do
            post :outbound, params: { email: params.merge!(user_ids: 'invalid') }
            expect(response).to have_http_status(:unprocessable_entity)
          end
        end

        context 'with valid format' do
          context 'when to param is not present' do
            it 'throws error' do
              post :outbound, params: { email: params.merge!(user_ids: [Faker::Number.number(digits: 10)]) }
              expect(response).to have_http_status(:unprocessable_entity)
              response_hash = JSON.parse(response.body)
              expect(response_hash['description']).to eq('Validation failed')
              expect(response_hash['errors']).to eq([{'field' => 'to', 'message' => 'It should not be blank as this is a mandatory field', 'code' => 'invalid_value'}])
            end
          end

          context 'when to param is present' do
            let(:params) { valid_outbound_params.merge!(user_ids: [Faker::Number.number(digits: 10)]) }

            it 'enqueues the worker to send email' do
              expect(EmailNotifier).to receive(:send_with_sidekiq).with(:trigger, hash_including(to: params[:to], body: params[:body], subject: params[:subject]))
              post :outbound, params: { email: params }
              expect(response).to have_http_status(:accepted)
            end
          end

          it 'enqueues the worker to send email' do
            expect(EmailNotifier).to receive(:send_with_sidekiq).with(:trigger, hash_including(to: [@agent.email], body: params[:body], subject: params[:subject]))
            post :outbound, params: { email: params.merge!(user_ids: [@agent.id]) }
            expect(response).to have_http_status(:accepted)
          end
        end
      end

      context 'when attachments are passed' do
        it 'enqueues the worker to send email when it is empty' do
          params = valid_outbound_params.merge!(attachments: [])
          expect(EmailNotifier).to receive(:send_with_sidekiq).with(:trigger, hash_including(to: params[:to], body: params[:body], subject: params[:subject], attachments: params[:attachments]))
          post :outbound, params: { email: params }
          expect(response).to have_http_status(:accepted)
        end

        it 'throws error when empty hash is given' do
          post :outbound, params: { email: valid_outbound_params.merge!(attachments: [{}]) }
          expect(response).to have_http_status(:unprocessable_entity)
          response_hash = JSON.parse(response.body)
          expect(response_hash['description']).to eq('Validation failed')
          expect(response_hash['errors']).to eq([{'field' => 'attachments', 'message' => 'It should be of type String', 'code' => 'missing_field', 'nested_field' => 'attachments.[0].name'}])
        end

        context 'with invalid hash' do
          it 'throws error when invalid key is passed' do
            post :outbound, params: { email: valid_outbound_params.merge!(attachments: [{dummy: Faker::Lorem.word}]) }
            expect(response).to have_http_status(:unprocessable_entity)
            response_hash = JSON.parse(response.body)
            expect(response_hash['description']).to eq('Validation failed')
            expect(response_hash['errors']).to eq([{'field' => 'attachments', 'message' => 'It should be of type String', 'code' => 'missing_field', 'nested_field' => 'attachments.[0].name'}])
          end

          it 'throws error when name is missing' do
            post :outbound, params: { email: valid_outbound_params.merge!(attachments: [{content: Faker::Lorem.word, content_type: Faker::Lorem.word}]) }
            expect(response).to have_http_status(:unprocessable_entity)
            response_hash = JSON.parse(response.body)
            expect(response_hash['description']).to eq('Validation failed')
            expect(response_hash['errors']).to eq([{'field' => 'attachments', 'message' => 'It should be of type String', 'code' => 'missing_field', 'nested_field' => 'attachments.[0].name'}])
          end

          it 'throws error when content is missing' do
            post :outbound, params: { email: valid_outbound_params.merge!(attachments: [{name: Faker::Lorem.word, content_type: Faker::Lorem.word}]) }
            expect(response).to have_http_status(:unprocessable_entity)
            response_hash = JSON.parse(response.body)
            expect(response_hash['description']).to eq('Validation failed')
            expect(response_hash['errors']).to eq([{'field' => 'attachments', 'message' => 'It should be of type String', 'code' => 'missing_field', 'nested_field' => 'attachments.[0].content'}])
          end

          it 'throws error when content_type is missing' do
            post :outbound, params: { email: valid_outbound_params.merge!(attachments: [{name: Faker::Lorem.word, content: Faker::Lorem.word}]) }
            expect(response).to have_http_status(:unprocessable_entity)
            response_hash = JSON.parse(response.body)
            expect(response_hash['description']).to eq('Validation failed')
            expect(response_hash['errors']).to eq([{'field' => 'attachments', 'message' => 'It should be of type String', 'code' => 'missing_field', 'nested_field' => 'attachments.[0].content_type'}])
          end

          it 'throws error when length of name is greater than max length' do
            post :outbound, params: { email: valid_outbound_params.merge!(attachments: [{name: Faker::Lorem.characters(number: ApiConstants::MAX_LENGTH_STRING + 1), content: Faker::Lorem.word, content_type: Faker::Lorem.word}]) }
            expect(response).to have_http_status(:unprocessable_entity)
            response_hash = JSON.parse(response.body)
            expect(response_hash['description']).to eq('Validation failed')
            expect(response_hash['errors']).to eq([{'field' => 'attachments', 'message' => "Has #{ApiConstants::MAX_LENGTH_STRING + 1} characters, it can have maximum of #{ApiConstants::MAX_LENGTH_STRING} characters", 'code' => 'invalid_value', 'nested_field' => 'attachments.[0].name'}])
          end

          it 'throws error when length of content_type is greater than max length' do
            post :outbound, params: { email: valid_outbound_params.merge!(attachments: [{name: Faker::Lorem.word, content: Faker::Lorem.word, content_type: Faker::Lorem.characters(number: ApiConstants::MAX_LENGTH_STRING + 1)}]) }
            expect(response).to have_http_status(:unprocessable_entity)
            response_hash = JSON.parse(response.body)
            expect(response_hash['description']).to eq('Validation failed')
            expect(response_hash['errors']).to eq([{'field' => 'attachments', 'message' => "Has #{ApiConstants::MAX_LENGTH_STRING + 1} characters, it can have maximum of #{ApiConstants::MAX_LENGTH_STRING} characters", 'code' => 'invalid_value', 'nested_field' => 'attachments.[0].content_type'}])
          end
        end

        context 'with valid hash' do
          it 'enqueues the worker to send email' do
            params = valid_outbound_params.merge!(attachments: [{name: Faker::Lorem.word, content: Faker::Lorem.word, content_type: Faker::Lorem.word}])
            expect(EmailNotifier).to receive(:send_with_sidekiq).with(:trigger, hash_including(to: params[:to], body: params[:body], subject: params[:subject], attachments: params[:attachments]))
            post :outbound, params: { email: params }
            expect(response).to have_http_status(:accepted)
          end
        end
      end

      describe 'outbound_email_by_user_id' do
        before_all do
          @params = { s3_file_path: 'data/file.zip', template: '1', error_message: '', app_name: 'azure_devops' }
        end

        context 'when params are invalid' do
          it 'should return 400 response if s3_file_path is invalid' do
            post :outbound_email_by_user_id, params: { email: @params.merge(s3_file_path: 123) }
            expect(response).to have_http_status(:unprocessable_entity)
          end

          it 'should return 400 response if template is invalid' do
            post :outbound_email_by_user_id, params: { email: @params.merge(template: 123) }
            expect(response).to have_http_status(:unprocessable_entity)

            post :outbound_email_by_user_id, params: { email: @params.merge(template: 'email_back') }
            expect(response).to have_http_status(:unprocessable_entity)

            post :outbound_email_by_user_id, params: { email: @params.merge(template: '35') }
            expect(response).to have_http_status(:unprocessable_entity)
          end

          it 'should return 400 response if error_message is invalid' do
            post :outbound_email_by_user_id, params: { email: @params.merge(error_message: 123) }
            expect(response).to have_http_status(:unprocessable_entity)
          end

          it 'should return 400 response if app_name is invalid' do
            post :outbound_email_by_user_id, params: { email: @params.merge(app_name: 123) }
            expect(response).to have_http_status(:unprocessable_entity)

            post :outbound_email_by_user_id, params: { email: @params.merge(app_name: 'bucket') }
            expect(response).to have_http_status(:unprocessable_entity)
          end
        end

        context 'when params are valid' do
          it 'should return 202 response if params are valid' do
            post :outbound_email_by_user_id, params: { email: @params }
            expect(response).to have_http_status(:accepted)
          end
        end
      end

      private
      def setup_before_esm_test

      end
      def cleanup_after_esm_test

      end
    end
  end
end
