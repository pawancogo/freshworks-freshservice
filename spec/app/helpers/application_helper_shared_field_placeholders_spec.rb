# frozen_string_literal: false
require 'spec_helper'
RSpec.describe ApplicationHelper, type: :helper do
  let(:account) { @account.make_current }

  describe '#sr_field_placeholders_with_shared_fields' do
    let(:workspace) { @account.workspaces.first }

    before do
      workspace.make_current
      @account.make_current
    end

    context 'when there are shared field placeholders' do
      before do
        mock_placeholders = [
          ['{{ticket.sf_cf_test}}', 'Test Shared Field', 'Test Shared Field', 'ticket_sf_cf_test', { nested: [] }]
        ]
        allow(helper).to receive(:sr_shared_field_placeholders).with('ticket').and_return(mock_placeholders)
      end

      it 'includes shared_field key in the result' do
        placeholders = helper.sr_field_placeholders_with_shared_fields

        expect(placeholders).to have_key(:default)
        expect(placeholders[:default][:placeholders]).to be_an(Array)
        expect(placeholders).to have_key(:shared_field)
        expect(placeholders[:shared_field][:visibility]).to eq(1)
      end

      it 'includes tooltip_info in shared_field' do
        placeholders = helper.sr_field_placeholders_with_shared_fields

        expect(placeholders[:shared_field][:tooltip_info]).to be_present
      end

      # Covers application_helper.rb lines 936-937, 940, 948-949, 957 (sr_field_placeholders_with_shared_fields + present? block)
      it 'returns result with default and shared_field keys when shared_field_placeholders present' do
        placeholders = helper.sr_field_placeholders_with_shared_fields

        expect(placeholders[:default]).to include(name: I18n.t('admin.workflow.placeholders.default_fields'), visibility: 1)
        expect(placeholders[:shared_field]).to include(
          name: I18n.t('admin.workflow.placeholders.shared_fields'),
          label: I18n.t('admin.workflow.placeholders.shared_fields'),
          visibility: 1,
          tooltip_info: I18n.t('admin.workflow.placeholders.shared_fields_tooltip')
        )
        expect(placeholders[:shared_field][:placeholders]).to be_an(Array)
        expect(placeholders[:shared_field][:placeholders]).not_to be_empty
      end
    end

    context 'when there are no shared field placeholders' do
      before do
        allow(helper).to receive(:sr_shared_field_placeholders).with('ticket').and_return([])
      end

      it 'does not include shared_field key in the result' do
        placeholders = helper.sr_field_placeholders_with_shared_fields

        expect(placeholders).to have_key(:default)
        expect(placeholders).not_to have_key(:shared_field)
      end
    end

    context 'when shared field placeholders return nil' do
      before do
        allow(helper).to receive(:sr_shared_field_placeholders).with('ticket').and_return(nil)
      end

      it 'does not include shared_field key when placeholders are nil' do
        placeholders = helper.sr_field_placeholders_with_shared_fields

        expect(placeholders).not_to have_key(:shared_field)
      end
    end
  end

  describe '#ticket_fields_misc_placeholders' do
    let(:placeholders) { { tickets: [], ticket_fields: [] } }
    let(:default_fields_custom_label) { { urgency: 'Urgency', impact: 'Impact' } }
    let(:workspace) { @account.workspaces.first }

    before do
      workspace.make_current
      @account.make_current
      allow(helper).to receive(:current_account).and_return(@account)
      allow(helper).to receive(:email_notifications_obj).and_return(nil)
    end

    context 'when service catalog feature is included' do
      before do
        # Stub generic first so specific stubs (defined after) take precedence for those arguments
        allow(@account).to receive(:features_included?).and_return(false)
        allow(@account).to receive(:features_included?).with(:service_catalog).and_return(true)
        allow(@account).to receive(:features_included?).with(:default_category).and_return(false)
        # Ensure helper's Account.current.itsm_wf_sf_placeholders? uses our @account stubs
        allow(Account).to receive(:current).and_return(@account)
      end

      context 'when wf_exp_feature is true and itsm_wf_sf_placeholders? is true' do
        before do
          allow(@account).to receive(:itsm_wf_sf_placeholders?).and_return(true)
        end

        it 'assigns place_holders[:service_item] via sr_field_placeholders_with_shared_fields (covers then branch 908-909)' do
          expected = helper.sr_field_placeholders_with_shared_fields
          helper.ticket_fields_misc_placeholders(placeholders, default_fields_custom_label, true)

          expect(placeholders[:service_item]).to eq(expected)
          expect(placeholders[:service_item]).to have_key(:default)
          expect(placeholders[:service_item][:default][:placeholders]).to be_an(Array)
        end

        context 'when shared fields exist' do
          before do
            mock_shared = [
              ['{{ticket.sf_cf_test}}', 'Test Shared Field', 'Test Shared Field', 'ticket_sf_cf_test', { nested: [] }]
            ]
            allow(helper).to receive(:sr_shared_field_placeholders).with('ticket').and_return(mock_shared)
          end

          it 'includes shared_field key in service_item placeholders (covers wf_exp_feature && itsm_wf_sf_placeholders? branch)' do
            helper.ticket_fields_misc_placeholders(placeholders, default_fields_custom_label, true)

            expect(placeholders[:service_item]).to have_key(:shared_field)
            expect(placeholders[:service_item][:shared_field][:placeholders]).to be_an(Array)
          end
        end
      end

      context 'when wf_exp_feature is false' do
        it 'uses sr_field_placeholders (covers else branch 911)' do
          helper.ticket_fields_misc_placeholders(placeholders, default_fields_custom_label, false)

          expect(placeholders[:service_item]).to be_an(Array)
          expect(placeholders[:service_item]).not_to be_a(Hash)
          expect(placeholders[:service_item].first).to include('{{ticket.service_requested_for}}')
        end
      end

      context 'when itsm_wf_sf_placeholders? is false' do
        before do
          allow(@account).to receive(:itsm_wf_sf_placeholders?).and_return(false)
        end

        it 'uses sr_field_placeholders even when wf_exp_feature is true (covers else branch 911)' do
          helper.ticket_fields_misc_placeholders(placeholders, default_fields_custom_label, true)

          expect(placeholders[:service_item]).to be_an(Array)
          expect(placeholders[:service_item]).not_to be_a(Hash)
          expect(placeholders[:service_item].first).to include('{{ticket.service_requested_for}}')
        end
      end
    end

    context 'when service catalog feature is not included' do
      before do
        allow(@account).to receive(:features_included?).and_return(false)
      end

      it 'does not set service_item key' do
        helper.ticket_fields_misc_placeholders(placeholders, default_fields_custom_label, true)

        expect(placeholders).not_to have_key(:service_item)
      end
    end

    context 'when email_notifications_obj token is :pir_approval' do
      before do
        allow(@account).to receive(:features_included?).and_return(true)
        email_notification = double('EmailNotification', token: :pir_approval)
        allow(helper).to receive(:email_notifications_obj).and_return(email_notification)
      end

      it 'does not set service_item key' do
        helper.ticket_fields_misc_placeholders(placeholders, default_fields_custom_label, true)

        expect(placeholders).not_to have_key(:service_item)
      end
    end
  end

  describe '#requester_placeholders' do
    it 'includes field_type in requester placeholders' do
      helper_obj = Object.new.extend(ApplicationHelper)
      allow(helper_obj).to receive(:current_account).and_return(@account)
      result = helper_obj.send(:requester_placeholders, 'ticket', true, true)
      expect(result.first[4]).to eq({ field_type: 'text' })
      expect(result.last[4]).to eq({ field_type: 'text' })
    end
  end

  describe '#requested_for_placeholders' do
    it 'includes field_type in requested_for placeholders' do
      helper_obj = Object.new.extend(ApplicationHelper)
      result = helper_obj.send(:requested_for_placeholders, 'ticket', true, true)
      expect(result.first[4]).to eq({ field_type: 'text' })
      expect(result.last[4]).to eq({ field_type: 'text' })
    end
  end

  describe '#sr_field_placeholders' do
    it 'includes field_type in service request field placeholders' do
      result = ApplicationHelper.sr_field_placeholders
      expect(result.first[4]).to eq({ field_type: 'text' })
      expect(result.last[4]).to eq({ field_type: 'text' })
    end
  end

  describe '#add_due_by_time_placeholder' do
    it 'includes field_type in due_by_time placeholder' do
      helper_obj = Object.new.extend(ApplicationHelper)
      result = helper_obj.send(:add_due_by_time_placeholder, true)
      expect(result[4]).to eq({ nested: [['{{ticket.due_by_time_iso}}', I18n.t('custom_reports.ticket.field.due_by_time_iso'), '', 'ticket_due_by_time_iso', { field_type: 'text' }]], field_type: 'text' })
    end
  end
end
