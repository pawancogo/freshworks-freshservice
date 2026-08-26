# frozen_string_literal: true
require 'spec_helper'
require(Rails.root.join('spec/support/channel/internal/auth_helper.rb'))
module Channel
  module Internal
    RSpec.describe AttachmentsController, type: :controller, v2_controller: true do
      include JsonPattern
      include Channel::Internal::AuthHelper
      include Itil::AttachmentHelper

      before do
        setup
        stub_private_api
        @controller.request.env['HTTP_AUTHORIZATION'] = auth_token
      end

      describe 'Employee Journeys' do
        let(:expected_keys) { %w[attachable_type attachment_url canonical_path canonical_url content_type created_at has_access id name parent_id size updated_at uploaded_by] }

        before(:each) do
          Account.current.features.journeys.create if !Account.current.features_included?(:journeys)
        end

        context 'When Journey feature is not present' do
          it '#Attachments Get should return access denied' do
            Account.current.features.journeys.destroy
            get(:index, params: controller_params(ids: [Faker::Number.number(digits: 1).to_s, Faker::Number.number(digits: 1).to_s])[:params])
            expect(response).to have_http_status(:forbidden)
          end
        end

        context 'When Journey feature is present #Index' do
          before(:each) do
            2.times { build_itil_attachment('UserDraft') }
          end
          let(:attachments) { Account.current.itil_attachments }
          let(:first_attachment_id) { attachments.first.id }
          let(:second_attachment_id) { attachments.second.id }

          it 'Attachments returns bad_request without ids' do
            get(:index, params: controller_params[:params])
            response_data = JSON.parse(response.body)
            expect(response).to have_http_status(:bad_request)
            expect('blank_attachment_ids').to(eq(response_data['code']))
          end

          it 'Attachments returns list of attachments as passed in params' do
            get(:index, params: controller_params(ids: [first_attachment_id.to_s, second_attachment_id.to_s])[:params])
            expect(response).to have_http_status(:ok)
            expect(parsed_response['attachments'].size).to eq(2)
            expect(parsed_response['attachments'].first.keys).to match_array(expected_keys)
            expect(parsed_response['attachments'].first['id']).to eq(first_attachment_id)
            expect(parsed_response['attachments'].second['id']).to eq(second_attachment_id)
          end

          after(:each) do
            Account.current.itil_attachments.each(&:destroy)
          end
        end

        context 'When Journey feature is present #Show' do
          before(:each) do
            build_itil_attachment('UserDraft')
          end
          let(:attachment_id) { Account.current.itil_attachments.first.id }

          it 'Attachments returns a particualr attachment' do
            get(:show, params: controller_params(id: attachment_id)[:params])
            expect(response).to have_http_status(:ok)
            expect(parsed_response.size).to eq(1)
            expect(parsed_response['attachment'].keys).to match_array(expected_keys)
            expect(parsed_response['attachment']['id']).to eq(attachment_id)
          end

          after(:each) do
            Account.current.itil_attachments.each(&:destroy)
          end
        end

        context 'When Journey feature is present #associate' do
          before(:each) do
            2.times { build_itil_attachment('UserDraft') }
          end
          let(:attachments) { Account.current.itil_attachments }
          let(:first_attachment_id) { attachments.first.id }
          let(:second_attachment_id) { attachments.second.id }
          let(:attachable_type) { 'Journey' }
          let(:attachable_id) { Faker::Number.number(digits: 2) }

          it 'should return bad_request when ids is not present in the params' do
            put(:associate, params: controller_params[:params])
            response_data = JSON.parse(response.body)
            expect(response).to have_http_status(:bad_request)
            expect('blank_attachment_ids').to(eq(response_data['code']))
          end

          it 'should return bad_request when attachable_id and attachable_type is not present in the params' do
            put(:associate, params: controller_params(ids: "#{first_attachment_id}, #{second_attachment_id}")[:params])
            response_data = JSON.parse(response.body)
            expect(response).to have_http_status(:bad_request)
            expect('blank_attachable_details').to(eq(response_data['code']))
          end

          it 'should return not_found given attachment ids is not present' do
            put(:associate, params: controller_params(ids: "#{Faker::Number.number(digits: 3)}", attachable_id: attachable_id, attachable_type: attachable_type)[:params])
            expect(response).to have_http_status(:not_found)
          end

          it 'should update the given list of attachments attachable_type to Journey and update attachable_id' do
            put(:associate, params: controller_params(ids: "#{first_attachment_id}, #{second_attachment_id}", attachable_id: attachable_id, attachable_type: attachable_type)[:params])
            expect(response).to have_http_status(:ok)
            expect(parsed_response['attachments'].size).to eq(2)
            expect(parsed_response['attachments'].first.keys).to match_array(expected_keys)
            expect(parsed_response['attachments'].first['attachable_type']).to eq(attachable_type)
            expect(parsed_response['attachments'].first['parent_id']).to eq(attachable_id)
            expect(parsed_response['attachments'].first['id']).to eq(first_attachment_id)
          end

          after(:each) do
            Account.current.itil_attachments.each(&:destroy)
          end
        end

        context 'When Journey feature is present #Destroy' do
          before(:each) do
            2.times { build_itil_attachment('Journey') }
          end
          let(:attachments) { Account.current.itil_attachments }
          let(:first_attachment_id) { attachments.first.id }
          let(:second_attachment_id) { attachments.second.id }

          it 'Attachments destroy returns bad_request without ids' do
            delete :destroy, params: {}, format: :json
            response_data = JSON.parse(response.body)
            expect(response).to have_http_status(:bad_request)
            expect('blank_attachment_ids').to(eq(response_data['code']))
          end

          it 'Destroy Attachments passed in params' do
            delete :destroy, params: { ids: [first_attachment_id.to_s, second_attachment_id.to_s] }, format: :json
            expect(response).to have_http_status(:no_content)
          end

          after(:each) do
            Account.current.itil_attachments.each(&:destroy)
          end
        end

        context 'When Journey feature is present #update_and_delete_associations' do
          let(:attachable_type) { 'JourneyConfigActivity' }
          let(:attachable_id) { Faker::Number.number(digits: 6) }

          describe 'validate_update_and_delete_params' do
            it 'should return bad_request when both ids_to_associate and ids_to_delete are blank' do
              put(:update_and_delete_associations, params: controller_params[:params])
              response_data = JSON.parse(response.body)
              expect(response).to have_http_status(:bad_request)
              expect('blank_attachment_ids').to(eq(response_data['code']))
            end

            it 'should return bad_request when ids_to_associate is present but attachable_id is blank' do
              build_itil_attachment('UserDraft')
              attachment_id = Account.current.itil_attachments.first.id
              put(:update_and_delete_associations, params: controller_params(ids_to_associate: attachment_id.to_s, attachable_type: attachable_type)[:params])
              response_data = JSON.parse(response.body)
              expect(response).to have_http_status(:bad_request)
              expect('blank_attachable_details').to(eq(response_data['code']))
              Account.current.itil_attachments.each(&:destroy)
            end

            it 'should return bad_request when ids_to_associate is present but attachable_type is blank' do
              build_itil_attachment('UserDraft')
              attachment_id = Account.current.itil_attachments.first.id
              put(:update_and_delete_associations, params: controller_params(ids_to_associate: attachment_id.to_s, attachable_id: attachable_id)[:params])
              response_data = JSON.parse(response.body)
              expect(response).to have_http_status(:bad_request)
              expect('blank_attachable_details').to(eq(response_data['code']))
              Account.current.itil_attachments.each(&:destroy)
            end

            it 'should pass validation when ids_to_associate is present with attachable_id and attachable_type' do
              build_itil_attachment('UserDraft')
              attachment_id = Account.current.itil_attachments.first.id
              put(:update_and_delete_associations, params: controller_params(ids_to_associate: attachment_id.to_s, attachable_id: attachable_id, attachable_type: attachable_type)[:params])
              expect(response).to have_http_status(:ok)
              Account.current.itil_attachments.each(&:destroy)
            end

            it 'should pass validation when only ids_to_delete is present' do
              build_itil_attachment('Journey')
              attachment_id = Account.current.itil_attachments.first.id
              put(:update_and_delete_associations, params: controller_params(ids_to_delete: attachment_id.to_s)[:params])
              expect(response).to have_http_status(:ok)
              Account.current.itil_attachments.each(&:destroy)
            end
          end

          describe 'load_and_validate_update_and_delete_objects' do
            it 'should return not_found when ids_to_associate contains non-existent attachment ids' do
              put(:update_and_delete_associations, params: controller_params(ids_to_associate: "#{Faker::Number.number(digits: 6)}", attachable_id: attachable_id, attachable_type: attachable_type)[:params])
              expect(response).to have_http_status(:not_found)
            end

            it 'should return not_found when ids_to_delete contains non-existent attachment ids' do
              put(:update_and_delete_associations, params: controller_params(ids_to_delete: "#{Faker::Number.number(digits: 6)}")[:params])
              expect(response).to have_http_status(:not_found)
            end
          end

          describe 'update_and_delete_associations - success scenarios' do
            it 'should successfully associate attachments only' do
              2.times { build_itil_attachment('UserDraft') }
              attachments = Account.current.itil_attachments
              attachment_ids = attachments.map(&:id).join(',')

              put(:update_and_delete_associations, params: controller_params(ids_to_associate: attachment_ids, attachable_id: attachable_id, attachable_type: attachable_type)[:params])

              expect(response).to have_http_status(:ok)
              expect(parsed_response['attachments']).to be_present
              expect(parsed_response['attachments'].size).to eq(2)
              attachments.reload
              attachments.each do |attachment|
                expect(attachment.attachable_type).to eq(attachable_type)
                expect(attachment.attachable_id).to eq(attachable_id)
              end
              Account.current.itil_attachments.each(&:destroy)
            end

            it 'should successfully delete attachments only (apply_associate_attachments returns when items_to_associate blank)' do
              2.times { build_itil_attachment('Journey') }
              attachments = Account.current.itil_attachments
              attachment_ids = attachments.map(&:id)

              put(:update_and_delete_associations, params: controller_params(ids_to_delete: attachment_ids.join(','))[:params])

              expect(response).to have_http_status(:ok)
              expect(parsed_response['success']).to eq(true)
              attachment_ids.each do |id|
                expect(Itil::Attachment.find_by(id: id)).to be_nil
              end
            end

            it 'should successfully associate and delete attachments in same request' do
              2.times { build_itil_attachment('UserDraft') }
              2.times { build_itil_attachment('Journey') }
              attachments = Account.current.itil_attachments
              to_associate = attachments.select { |a| a.attachable_type == 'UserDraft' }
              to_delete = attachments.select { |a| a.attachable_type == 'Journey' }

              put(:update_and_delete_associations, params: controller_params(
                ids_to_associate: to_associate.map(&:id).join(','),
                ids_to_delete: to_delete.map(&:id).join(','),
                attachable_id: attachable_id,
                attachable_type: attachable_type
              )[:params])

              expect(response).to have_http_status(:ok)
              expect(parsed_response['attachments']).to be_present

              to_associate.each do |attachment|
                attachment.reload
                expect(attachment.attachable_type).to eq(attachable_type)
                expect(attachment.attachable_id).to eq(attachable_id)
              end

              to_delete.each do |attachment|
                expect(Itil::Attachment.find_by(id: attachment.id)).to be_nil
              end

              Account.current.itil_attachments.each(&:destroy)
            end
          end

          describe 'update_and_delete_associations - failure scenarios and transaction rollback' do
            it 'should rollback transaction when update_all fails to update expected count' do
              build_itil_attachment('UserDraft')
              attachment = Account.current.itil_attachments.first
              original_attachable_type = attachment.attachable_type
              original_attachable_id = attachment.attachable_id

              allow(Itil::Attachment).to receive(:where).and_wrap_original do |method, *args|
                relation = method.call(*args)
                allow(relation).to receive(:update_all).and_return(0) if relation.klass == Itil::Attachment
                relation
              end

              put(:update_and_delete_associations, params: controller_params(
                ids_to_associate: attachment.id.to_s,
                attachable_id: attachable_id,
                attachable_type: attachable_type
              )[:params])

              expect(response).to have_http_status(:bad_request)
              response_data = JSON.parse(response.body)
              expect(response_data['code']).to eq('opertion_failure')

              # Verify rollback - attachment should not be updated
              attachment.reload
              expect(attachment.attachable_type).to eq(original_attachable_type)
              expect(attachment.attachable_id).to eq(original_attachable_id)
              Account.current.itil_attachments.each(&:destroy)
            end

            it 'should rollback transaction when destroy! fails' do
              build_itil_attachment('UserDraft')
              build_itil_attachment('Journey')
              attachments = Account.current.itil_attachments
              to_associate = attachments.find { |a| a.attachable_type == 'UserDraft' }
              to_delete = attachments.find { |a| a.attachable_type == 'Journey' }
              original_attachable_type = to_associate.attachable_type

              # Mock destroy! to raise exception
              allow_any_instance_of(Itil::Attachment).to receive(:destroy!).and_raise(ActiveRecord::RecordNotDestroyed.new('Cannot destroy'))

              put(:update_and_delete_associations, params: controller_params(
                ids_to_associate: to_associate.id.to_s,
                ids_to_delete: to_delete.id.to_s,
                attachable_id: attachable_id,
                attachable_type: attachable_type
              )[:params])

              expect(response).to have_http_status(:bad_request)
              response_data = JSON.parse(response.body)
              expect(response_data['code']).to eq('opertion_failure')

              # Verify rollback - association should be reverted
              to_associate.reload
              expect(to_associate.attachable_type).to eq(original_attachable_type)

              # Verify rollback - deletion should not happen
              expect(Itil::Attachment.find_by(id: to_delete.id)).to be_present
              Account.current.itil_attachments.each(&:destroy)
            end
          end

          describe 'validate_all_ids_found (for associate action)' do
            before(:each) do
              2.times { build_itil_attachment('UserDraft') }
            end
            let(:attachments) { Account.current.itil_attachments }
            let(:first_attachment_id) { attachments.first.id }
            let(:second_attachment_id) { attachments.second.id }

            it 'should return not_found when some requested ids are not found' do
              invalid_id = Faker::Number.number(digits: 6)
              put(:associate, params: controller_params(ids: "#{first_attachment_id},#{invalid_id}", attachable_id: attachable_id, attachable_type: attachable_type)[:params])
              expect(response).to have_http_status(:not_found)
              Account.current.itil_attachments.each(&:destroy)
            end

            it 'should pass when all requested ids are found' do
              put(:associate, params: controller_params(ids: "#{first_attachment_id},#{second_attachment_id}", attachable_id: attachable_id, attachable_type: attachable_type)[:params])
              expect(response).to have_http_status(:ok)
              Account.current.itil_attachments.each(&:destroy)
            end
          end
        end

        context 'When Journey feature is present #clone' do
          let(:clone_params) do
            {
              attachment_ids: [1, 2],
              source_account_id: 1,
              target_account_id: 2,
              attachable_id: 1234,
              attachable_type: 'JourneyConfigActivity'
            }
          end

          describe 'validate_clone_params' do
            it 'returns bad_request with invalid_request when attachment_ids is blank' do
              post(:clone, params: controller_params(clone_params.except(:attachment_ids), false)[:params])
              response_data = JSON.parse(response.body)
              expect(response).to have_http_status(:bad_request)
              expect(response_data['code']).to eq('invalid_request')
              expect(response_data['message']).to include('attachment_ids')
            end

            it 'returns bad_request with invalid_request when attachment_ids is not an array' do
              post(:clone, params: controller_params(clone_params.merge(attachment_ids: '1,2'), false)[:params])
              response_data = JSON.parse(response.body)
              expect(response).to have_http_status(:bad_request)
              expect(response_data['code']).to eq('invalid_request')
            end

            it 'returns bad_request with invalid_request when source_account_id is blank' do
              post(:clone, params: controller_params(clone_params.merge(source_account_id: nil), false)[:params])
              response_data = JSON.parse(response.body)
              expect(response).to have_http_status(:bad_request)
              expect(response_data['code']).to eq('invalid_request')
              expect(response_data['message']).to include('source_account_id')
            end

            it 'returns bad_request with invalid_request when attachable_id is blank' do
              post(:clone, params: controller_params(clone_params.merge(attachable_id: nil), false)[:params])
              response_data = JSON.parse(response.body)
              expect(response).to have_http_status(:bad_request)
              expect(response_data['code']).to eq('invalid_request')
              expect(response_data['message']).to include('attachable_id')
            end

            it 'returns bad_request with invalid_request when attachable_type is blank' do
              post(:clone, params: controller_params(clone_params.merge(attachable_type: nil), false)[:params])
              response_data = JSON.parse(response.body)
              expect(response).to have_http_status(:bad_request)
              expect(response_data['code']).to eq('invalid_request')
              expect(response_data['message']).to include('attachable_type')
            end
          end

          describe 'clone action' do
            it 'returns success with attachment_ids array when clone_attachments returns ids' do
              allow(@controller).to receive(:clone_attachments).and_return([101, 102])
              post(:clone, params: controller_params(clone_params, false)[:params])
              expect(response).to have_http_status(:ok)
              expect(parsed_response['attachment_ids']).to eq([101, 102])
            end

            it 'returns attachment_ids with null for failed clones preserving order' do
              allow(@controller).to receive(:clone_attachments).and_return([101, nil, 103])
              post(:clone, params: controller_params(clone_params.merge(attachment_ids: [1, 2, 3]), false)[:params])
              expect(response).to have_http_status(:ok)
              expect(parsed_response['attachment_ids']).to eq([101, nil, 103])
            end
          end

          describe 'clone_attachments integration (full path coverage)' do
            before do
              allow(Sharding).to receive(:select_shard_of).and_yield
              allow(Account).to receive(:fetch_by_id).with(Account.current.id).and_return(Account.current)
              allow(Account.current).to receive(:make_current).and_return(true)
            end

            it 'clones attachments when source and target are same account' do
              build_itil_attachment('Journey')
              att = Account.current.itil_attachments.first
              allow(att).to receive(:expiring_url).with('original', 7.days.to_i).and_return('https://example.com/presigned')
              allow_any_instance_of(Itil::Attachment).to receive(:content_remote_url=).and_return(nil)

              post(:clone, params: controller_params({
                attachment_ids: [att.id],
                source_account_id: Account.current.id,
                target_account_id: Account.current.id,
                attachable_id: 9999,
                attachable_type: 'JourneyConfigActivity'
              }, false)[:params])

              expect(response).to have_http_status(:ok)
              expect(parsed_response['attachment_ids']).to be_an(Array)
              expect(parsed_response['attachment_ids'].size).to eq(1)
              expect(parsed_response['attachment_ids'].first).to be_a(Integer)
              Account.current.itil_attachments.each(&:destroy)
            end

            it 'clone_one_attachment returns nil when source_id is blank' do
              data = { content_file_name: 'x.rb', content_content_type: 'text/plain', content_file_size: 1, content_remote_url: 'http://x' }
              result = @controller.send(:clone_one_attachment, nil, data, attachable_id: 1, attachable_type: 'JourneyConfigActivity')
              expect(result).to be_nil
            end

            it 'clone_one_attachment returns nil when data is blank' do
              result = @controller.send(:clone_one_attachment, 1, nil, attachable_id: 1, attachable_type: 'JourneyConfigActivity')
              expect(result).to be_nil
            end

            it 'clone_one_attachment returns nil when data is empty hash' do
              result = @controller.send(:clone_one_attachment, 1, {}, attachable_id: 1, attachable_type: 'JourneyConfigActivity')
              expect(result).to be_nil
            end

            it 'clone_one_attachment success path: save! and return id' do
              build_itil_attachment('Journey')
              att = Account.current.itil_attachments.first
              allow(att).to receive(:expiring_url).with('original', 7.days.to_i).and_return('https://example.com/presigned')
              allow_any_instance_of(Itil::Attachment).to receive(:content_remote_url=).and_return(nil)

              post(:clone, params: controller_params({
                attachment_ids: [att.id],
                source_account_id: Account.current.id,
                target_account_id: Account.current.id,
                attachable_id: 8888,
                attachable_type: 'JourneyConfigActivity'
              }, false)[:params])

              expect(response).to have_http_status(:ok)
              expect(parsed_response['attachment_ids'].size).to eq(1)
              new_id = parsed_response['attachment_ids'].first
              expect(new_id).to be_a(Integer)
              expect(Itil::Attachment.find_by(id: new_id)).to be_present
              expect(Itil::Attachment.find(new_id).attachable_id).to eq(8888)
              Account.current.itil_attachments.each(&:destroy)
            end

            it 'clone_one_attachment called directly hits save! and returns id' do
              build_itil_attachment('Journey')
              att = Account.current.itil_attachments.first
              data = {
                content_file_name: att.content_file_name,
                content_content_type: att.content_content_type,
                content_file_size: att.content_file_size,
                content_remote_url: 'https://example.com/presigned'
              }
              allow_any_instance_of(Itil::Attachment).to receive(:content_remote_url=).and_return(nil)

              result = @controller.send(:clone_one_attachment, att.id, data, attachable_id: 7777, attachable_type: 'JourneyConfigActivity')

              expect(result).to be_a(Integer)
              expect(Itil::Attachment.find_by(id: result)).to be_present
              expect(Itil::Attachment.find(result).attachable_id).to eq(7777)
              Account.current.itil_attachments.each(&:destroy)
            end

            it 'clones within source when target_account_id is omitted and logs (log_clone_target_omitted)' do
              build_itil_attachment('Journey')
              att = Account.current.itil_attachments.first
              allow(att).to receive(:expiring_url).with('original', 7.days.to_i).and_return('https://example.com/presigned')
              allow_any_instance_of(Itil::Attachment).to receive(:content_remote_url=).and_return(nil)
              allow(Rails.logger).to receive(:info).and_call_original
              expect(Rails.logger).to receive(:info).with(a_string_matching(/target_account_id omitted.*source_account_id=#{Account.current.id}/))

              post(:clone, params: controller_params({
                attachment_ids: [att.id],
                source_account_id: Account.current.id,
                attachable_id: 9999,
                attachable_type: 'JourneyConfigActivity'
              }, false)[:params])

              expect(response).to have_http_status(:ok)
              Account.current.itil_attachments.each(&:destroy)
            end

            it 'uses target_account_id from params when present (clone_target_account_id); log_clone_target_omitted does not log' do
              build_itil_attachment('Journey')
              att = Account.current.itil_attachments.first
              allow(att).to receive(:expiring_url).with('original', 7.days.to_i).and_return('https://example.com/presigned')
              allow_any_instance_of(Itil::Attachment).to receive(:content_remote_url=).and_return(nil)
              target_account_id = Account.current.id + 1
              allow(Account).to receive(:fetch_by_id).with(Account.current.id).and_return(Account.current)
              allow(Account).to receive(:fetch_by_id).with(target_account_id).and_return(Account.current)

              allow(Rails.logger).to receive(:info).and_call_original

              post(:clone, params: controller_params({
                attachment_ids: [att.id],
                source_account_id: Account.current.id,
                target_account_id: target_account_id,
                attachable_id: 9999,
                attachable_type: 'JourneyConfigActivity'
              }, false)[:params])

              expect(response).to have_http_status(:ok)
              expect(parsed_response['attachment_ids'].size).to eq(1)
              expect(parsed_response['attachment_ids'].first).to be_a(Integer)
              expect(Rails.logger).not_to have_received(:info).with(a_string_matching(/target_account_id omitted/))
              Account.current.itil_attachments.each(&:destroy)
            end

            it 'returns nil for attachment_ids that are not found in source (missing from data_by_id)' do
              build_itil_attachment('Journey')
              att = Account.current.itil_attachments.first
              allow(att).to receive(:expiring_url).with('original', 7.days.to_i).and_return('https://example.com/presigned')
              allow_any_instance_of(Itil::Attachment).to receive(:content_remote_url=).and_return(nil)
              # Request att.id and 99999; only att.id exists in DB so 99999 gets nil
              post(:clone, params: controller_params({
                attachment_ids: [att.id, 99999],
                source_account_id: Account.current.id,
                target_account_id: Account.current.id,
                attachable_id: 9999,
                attachable_type: 'JourneyConfigActivity'
              }, false)[:params])

              expect(response).to have_http_status(:ok)
              expect(parsed_response['attachment_ids'].size).to eq(2)
              expect(parsed_response['attachment_ids'][0]).to be_a(Integer)
              expect(parsed_response['attachment_ids'][1]).to be_nil
              Account.current.itil_attachments.each(&:destroy)
            end

            it 'returns nils when source_ids_to_fetch is empty (fetch_source_attachments_bulk returns {} for blank)' do
              post(:clone, params: controller_params({
                attachment_ids: [0],
                source_account_id: Account.current.id,
                target_account_id: Account.current.id,
                attachable_id: 9999,
                attachable_type: 'JourneyConfigActivity'
              }, false)[:params])

              expect(response).to have_http_status(:ok)
              expect(parsed_response['attachment_ids']).to eq([nil])
            end

            it 'clone creates Attachment and preserves filename with spaces and parentheses' do
              build_itil_attachment('Journey')
              att = Account.current.itil_attachments.first
              att.update_column(:content_file_name, 'check_journeys (7).rb')
              allow(att).to receive(:expiring_url).with('original', 7.days.to_i).and_return('https://example.com/presigned')
              allow_any_instance_of(Itil::Attachment).to receive(:content_remote_url=).and_return(nil)

              post(:clone, params: controller_params({
                attachment_ids: [att.id],
                source_account_id: Account.current.id,
                target_account_id: Account.current.id,
                attachable_id: 8888,
                attachable_type: 'JourneyConfigActivity'
              }, false)[:params])

              expect(response).to have_http_status(:ok)
              new_id = parsed_response['attachment_ids'].first
              expect(new_id).to be_a(Integer)
              expect(Itil::Attachment.find(new_id).content_file_name).to eq('check_journeys (7).rb')
              Account.current.itil_attachments.each(&:destroy)
            end

            it 'logs error and returns nil when save! raises in clone_one_attachment' do
              build_itil_attachment('Journey')
              att = Account.current.itil_attachments.first
              allow(att).to receive(:expiring_url).with('original', 7.days.to_i).and_return('https://example.com/presigned')
              allow_any_instance_of(Itil::Attachment).to receive(:save!).and_wrap_original do |method, *args|
                rec = method.receiver
                raise(ActiveRecord::RecordInvalid.new(rec)) if rec.id.nil?
                method.call(*args)
              end

              expect(Rails.logger).to receive(:error).with(a_string_matching(/Clone failed for source_id=#{att.id}/))

              post(:clone, params: controller_params({
                attachment_ids: [att.id],
                source_account_id: Account.current.id,
                target_account_id: Account.current.id,
                attachable_id: 9999,
                attachable_type: 'JourneyConfigActivity'
              }, false)[:params])

              expect(response).to have_http_status(:ok)
              expect(parsed_response['attachment_ids']).to eq([nil])
              Account.current.itil_attachments.each(&:destroy)
            end

            it 'rescue StandardError in clone_one_attachment logs error with message and backtrace' do
              build_itil_attachment('Journey')
              att = Account.current.itil_attachments.first
              allow(att).to receive(:expiring_url).with('original', 7.days.to_i).and_return('https://example.com/presigned')
              allow_any_instance_of(Itil::Attachment).to receive(:content_remote_url=).and_return(nil)
              allow_any_instance_of(Itil::Attachment).to receive(:save!).and_wrap_original do |method, *args|
                rec = method.receiver
                raise StandardError.new('simulated clone failure') if rec.id.nil?
                method.call(*args)
              end

              expect(Rails.logger).to receive(:error).with(a_string_matching(/Clone failed for source_id=#{att.id}.*simulated clone failure/))

              post(:clone, params: controller_params({
                attachment_ids: [att.id],
                source_account_id: Account.current.id,
                target_account_id: Account.current.id,
                attachable_id: 9999,
                attachable_type: 'JourneyConfigActivity'
              }, false)[:params])

              expect(response).to have_http_status(:ok)
              expect(parsed_response['attachment_ids']).to eq([nil])
              Account.current.itil_attachments.each(&:destroy)
            end

            describe '#set_original_filename_for_clone' do
              it 'returns early when file_name is blank' do
                attachment = double('Attachment')
                expect(attachment).not_to receive(:content)
                @controller.send(:set_original_filename_for_clone, attachment, nil)
                @controller.send(:set_original_filename_for_clone, attachment, '')
              end

              it 'sets queue[:original].original_filename when queue has :original adapter' do
                attachment = double('Attachment')
                original_adapter = double('original', :original_filename= => nil)
                queue = { original: original_adapter }
                content = double('content', queued_for_write: queue)
                allow(attachment).to receive(:content).and_return(content)
                allow(attachment).to receive(:content_file_name=)

                @controller.send(:set_original_filename_for_clone, attachment, 'report.pdf')

                expect(original_adapter).to have_received(:original_filename=).with('report.pdf')
                expect(attachment).to have_received(:content_file_name=).with('report.pdf')
              end
            end
          end
        end
      end
    end
  end
end
