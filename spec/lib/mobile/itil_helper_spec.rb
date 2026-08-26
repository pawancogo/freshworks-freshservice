# frozen_string_literal: true
require 'spec_helper'

describe Mobile::ItilHelper do
  include WorkspaceHelper
  include Helpdesk::AccessibleElements
  include Itil::ChangeHelper
  include TicketTemplateHelper
  include GroupHelper

  context 'ESM fetch fields for mobile esm' do
    describe 'esm disabled cases' do
      it 'get filter fields' do
        mobile_obj = Object.new.extend(Mobile::ItilHelper)
        allow(mobile_obj).to receive(:cname).and_return('change')
        response = mobile_obj.safe_send(:fetch_fields, true, Account.current)
        expect(response.length).to eq(Change::Filter::ESM_MOBILE_FILTER_OPTIONS.length)
      end

      it 'get change fields' do
        mobile_obj = Object.new.extend(Mobile::ItilHelper)
        allow(mobile_obj).to receive(:cname).and_return('change')
        response = mobile_obj.safe_send(:fetch_fields, false, Account.current)
        expect(response.length).to eq(Account.current.change_fields_from_cache.length)
      end
    end
    describe 'esm enabled cases' do
      before_all do
        @workspace_field = seed_workspace_field(@account.id, {type: 'change'})
        create_pcr_field_mapping(@account.id, {workspace_id: Workspace.primary_workspace.display_id, type: Itil::ChangeField})
      end

      it 'get filter fields when esm enabled' do

        mobile_obj = Object.new.extend(Mobile::ItilHelper)
        allow(mobile_obj).to receive(:cname).and_return('change')
        response = mobile_obj.safe_send(:fetch_fields, true, Workspace.primary_workspace)
        expect(response.length).to eq(Change::Filter::ESM_MOBILE_FILTER_OPTIONS.length)
      end

      it 'get change fields when esm enabled' do

        mobile_obj = Object.new.extend(Mobile::ItilHelper)
        allow(mobile_obj).to receive(:cname).and_return('change')
        response = mobile_obj.safe_send(:fetch_fields, false, Workspace.primary_workspace)
        expect(response.length).to eq(Workspace.primary_workspace.change_fields_from_cache.length)
      end

      it 'get mobile ticket fields when esm enabled' do
        mobile_obj = Object.new.extend(Mobile::ItilHelper)
        Object.new.extend(ApiFormFieldMethods)
        User.first.make_current
        allow(mobile_obj).to receive(:cname).and_return('change')
        allow(mobile_obj).to receive(:current_account).and_return(@account)
        allow(mobile_obj).to receive(:department_search_enabled?).and_return(:false)
        allow(mobile_obj).to receive(:params).and_return({})
        mobile_obj.safe_send(:mobile_form_fields, false, false, Workspace.primary_workspace)
        User.reset_current
      end

      it 'get ticket fields when esm enabled' do
        change = create_change

        response = change.to_mob_json
        expect(response['change'].key?('workspace_id')).to eq(true)
      end

      it 'get change details when custom planning fields present in two different workspaces' do
        create_change_planning_field(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, label: 'test_mob_change')
        create_change_planning_field(workspace_id: 10, label: 'test_mob_change2')
        change = create_change
        response = change.to_mob_json
        expect(response['change']['planning_fields'].any? { |field| field[:label] == 'test_mob_change' }).to be(true)
      end

      it 'get ticket fields when esm enabled' do

        mobile_obj = Object.new.extend(Mobile::ItilHelper)
        Object.new.extend(ApiFormFieldMethods)
        User.first.make_current
        mobile_obj.safe_send(:mobile_api_workspace, Workspace.primary_workspace.display_id)
        User.reset_current
      end

      it 'get ticket fields when esm enabled' do

        mobile_obj = Object.new.extend(Helpdesk::AccessibleElements)
        create_sample_tkt_templates
        visible_elmts = Account.current.ticket_templates
        mobile_obj.instance_variable_set('@access_types', {})
        mobile_obj.safe_send(:template_hash, visible_elmts, nil, false)
      end
    end
  end
end
