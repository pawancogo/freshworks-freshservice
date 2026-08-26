# frozen_string_literal: true

require_relative '../../integration_spec_helper'
require Rails.root.join('spec/support/itil/it_task_field_helper.rb')

# Integration tests for RTE task fields API (Ticket, Problem, Change, Release).
::RSpec.describe 'API RTE Task Fields', type: :request do
  include Itil::ItTaskFieldHelper

  before(:each) do
    @account = make_account_current
  end

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end

  let(:headers_for_get) { headers.except('CONTENT_TYPE', 'Content-Type') }

  let(:rte_limit) { 5 }

  def put_task_fields(mod, fields_array)
    put "#{task_field_update_path(mod)}.json",
        params: { task_field_param_key(mod).to_sym => fields_array.to_json },
        as: :json,
        headers: headers
  end

  Itil::ItTaskFieldHelper::TASKABLE_MODULES.each do |mod|
    describe "#{mod} module" do
      before do
        reset_task_form(mod)
      end

      describe "GET #{'/api/_/'}#{mod}_task_fields" do
        it "returns 200 with an array of task fields for #{mod} module" do
          get task_field_update_path(mod), params: { page: 1, per_page: 100 }, headers: headers_for_get
          expect(response).to have_http_status(:ok)
          json = JSON.parse(response.body)
          expect(json).to have_key(task_field_root_key(mod))
          expect(json[task_field_root_key(mod)]).to be_an(Array)
        end
      end

      describe "PUT #{'/api/_/'}#{mod}_task_fields" do
        describe 'RTE field management' do
          context 'when RTE features are enabled' do
            before do
              enable_feature(:rte_fields)
              enable_flag(:itsm_task_new_field_types)
            end

            after do
              make_account_current
              disable_feature(:rte_fields)
              clear_flag(:itsm_task_new_field_types)
            end
            # Verify admin can set a label for the RTE field for Ticket module - 61801689
            # Verify admin can set a label for the RTE field for Problem module - 61801631
            # Verify admin can set a label for the RTE field for Change module - 61801602
            # Verify admin can set a label for the RTE field for Release module - 61801660
            it "Verify admin can set a label for the RTE field for #{mod} module", testID: %w[61801689 61801602 61801631 61801660] do
              custom_label = "Custom RTE #{mod} #{SecureRandom.hex(4)}"
              payload = build_payload_with_rte_fields(mod, 1, label: custom_label, name_prefix: "gf_rte_custom_#{mod}")
              put_task_fields(mod, payload)
              expect(response).to have_http_status(:ok)
              parsed = JSON.parse(response.body)
              rte = (parsed[task_field_root_key(mod)] || []).find { |f| f['label'] == custom_label }
              expect(rte).to be_present
              expect(rte['type']).to eq(rte_field_type)
            end

            # Verify admin can add up to 5 RTE fields in Enterprise & Pro plan for Ticket module - 61801691
            # Verify admin can add up to 5 RTE fields in Enterprise & Pro plan for Problem module - 61801633
            # Verify admin can add up to 5 RTE fields in Enterprise & Pro plan for Change module - 61801604
            # Verify admin can add up to 5 RTE fields in Enterprise & Pro plan for Release module - 61801662
            it "Verify admin can add up to 5 RTE fields in Enterprise & Pro plan for #{mod} module", testID: %w[61801691 61801604 61801633 61801662] do
              payload = build_payload_with_rte_fields(mod, rte_limit)
              put_task_fields(mod, payload)
              expect(response).to have_http_status(:ok)
              parsed = JSON.parse(response.body)
              rte_fields = (parsed[task_field_root_key(mod)] || []).select { |f| f['type'] == rte_field_type }
              expect(rte_fields.size).to eq(rte_limit)
            end

            # Verify error message when admin tries to add a 6th RTE field and save the field manager for Ticket module - 61801693
            # Verify error message when admin tries to add a 6th RTE field and save the field manager for Problem module - 61801635
            # Verify error message when admin tries to add a 6th RTE field and save the field manager for Change module - 61801606
            # Verify error message when admin tries to add a 6th RTE field and save the field manager for Release module - 61801664
            it "Verify error message when admin tries to add a 6th RTE field and save the field manager for #{mod} module", testID: %w[61801693 61801606 61801635 61801664] do
              payload = build_payload_with_rte_fields(mod, rte_limit + 1)
              put_task_fields(mod, payload)
              expect(response).to have_http_status(:bad_request)
              parsed = JSON.parse(response.body)
              error_msg = parsed.dig('message', 'error_msg')
              expect(error_msg).to be_an(Array)
              expect(error_msg.join).to include('Max custom fields reached')
            end

            # Verify admin can edit an existing RTE field for Ticket module - 61801695
            # Verify admin can edit an existing RTE field for Problem module - 61801637
            # Verify admin can edit an existing RTE field for Change module - 61801608
            # Verify admin can edit an existing RTE field for Release module - 61801666
            it "Verify admin can edit an existing RTE field for #{mod} module", testID: %w[61801695 61801608 61801637 61801666] do
              payload = build_payload_with_rte_fields(mod, 1, label: 'Original RTE', name_prefix: "gf_rte_edit_#{mod}")
              put_task_fields(mod, payload)
              expect(response).to have_http_status(:ok)
              current = JSON.parse(response.body)[task_field_root_key(mod)]
              rte = current.find { |f| f['name'] == "gf_rte_edit_#{mod}" }
              rte['label'] = 'Edited RTE Label'
              put_task_fields(mod, current)
              expect(response).to have_http_status(:ok)
              parsed = JSON.parse(response.body)
              edited = (parsed[task_field_root_key(mod)] || []).find { |f| f['name'] == "gf_rte_edit_#{mod}" }
              expect(edited['label']).to eq('Edited RTE Label')
            end

            # Verify admin can delete an RTE field for Ticket module - 61801696
            # Verify admin can delete an RTE field for Problem module - 61801638
            # Verify admin can delete an RTE field for Change module - 61801609
            # Verify admin can delete an RTE field for Release module - 61801667
            it "Verify admin can delete an RTE field for #{mod} module", testID: %w[61801696 61801609 61801638 61801667] do
              payload = build_payload_with_rte_fields(mod, 1, label: 'RTE To Delete', name_prefix: "gf_rte_del_#{mod}")
              put_task_fields(mod, payload)
              expect(response).to have_http_status(:ok)
              current = JSON.parse(response.body)[task_field_root_key(mod)]
              rte = current.find { |f| f['name'] == "gf_rte_del_#{mod}" }
              rte['deleted'] = true
              put_task_fields(mod, current)
              expect(response).to have_http_status(:ok)
              parsed = JSON.parse(response.body)
              deleted_field = (parsed[task_field_root_key(mod)] || []).find { |f| f['name'] == "gf_rte_del_#{mod}" }
              expect(deleted_field).to be_nil
            end
          end

          context 'when plan does not support RTE (lower plans / feature disabled)' do
            before do
              disable_feature(:rte_fields)
              clear_flag(:itsm_task_new_field_types)
              Account.current.clear_account_additional_settings_from_cache
            end

            after do
              make_account_current
              enable_feature(:rte_fields) unless Account.current.features_included?(:rte_fields)
              enable_flag(:itsm_task_new_field_types) unless Account.current.itsm_task_new_field_types?
            end

            # Verify admin can't add RTE fields for lower plans for Ticket module - 61801702
            # Verify admin can't add RTE fields for lower plans for Problem module - 61801644
            # Verify admin can't add RTE fields for lower plans for Change module - 61801615
            # Verify admin can't add RTE fields for lower plans for Release module - 61801673
            it "Verify admin can't add RTE fields for lower plans for #{mod}", testID: %w[61801702 61801615 61801644 61801673] do
              payload = build_payload_with_rte_fields(mod, 1, name_prefix: "gf_rte_#{mod}")
              put_task_fields(mod, payload)
              expect(response).to have_http_status(:bad_request)
              parsed = JSON.parse(response.body)
              error_msg = Array(parsed.dig('message', 'error_msg')).join
              expect(error_msg).to include('field type is invalid')
            end

            # Verify the add RTE field option is not available to the admin if the feature is disabled for Ticket module - 61801709
            # Verify the add RTE field option is not available to the admin if the feature is disabled for Problem module - 61801651
            # Verify the add RTE field option is not available to the admin if the feature is disabled for Change module - 61801622
            # Verify the add RTE field option is not available to the admin if the feature is disabled for Release module - 61801680
            it "Verify the add RTE field option is not available to the admin if the feature is disabled for #{mod} module", testID: %w[61801709 61801622 61801651 61801680] do
              enable_feature(:rte_fields)
              Account.current.clear_account_features_cache
              payload = build_payload_with_rte_fields(mod, 1, name_prefix: "gf_rte_#{mod}")
              put_task_fields(mod, payload)
              expect(response).to have_http_status(:bad_request)
              parsed = JSON.parse(response.body)
              error_msg = Array(parsed.dig('message', 'error_msg')).join
              expect(error_msg).to include('field type is invalid')
            end
          end
        end
      end
    end
  end
end
