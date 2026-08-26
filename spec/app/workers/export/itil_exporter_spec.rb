# frozen_string_literal: true
require 'spec_helper'
RSpec.describe Export::ItilExporter do
  include Itil::ChangeHelper
  include Itil::ProblemHelper
  include Itil::ReleaseHelper

  context 'when non-breaking space characters is present in description' do
    it 'should be removed from description for change' do
      change = create_change
      change.change_body.description = Faker::Lorem.paragraph + "\u00A0"
      change.save
      export_obj = Export::ItilExporter.new(export_params_constructor('change'))
      export_obj.safe_send(:initialize_params)
      export_obj.instance_variable_set('@current_account', @account)
      export_obj.instance_variable_set('@current_user', @agent)
      exported_change = export_obj.safe_send(:export_data)
      expect(exported_change.last[2].match?(/\u00A0+/)).to be_falsey
    end

    it 'should be removed from description for problem' do
      create_problem({description: Faker::Lorem.paragraph + "\u00A0"})
      export_obj = Export::ItilExporter.new(export_params_constructor('problem'))
      export_obj.safe_send(:initialize_params)
      export_obj.instance_variable_set('@current_account', @account)
      export_obj.instance_variable_set('@current_user', @agent)
      exported_problem = export_obj.safe_send(:export_data)
      expect(exported_problem.last[2].match?(/\u00A0+/)).to be_falsey
    end

    it 'should be removed from description for release' do
      release = create_release
      release.release_body.description = Faker::Lorem.paragraph + "\u00A0"
      release.save
      export_obj = Export::ItilExporter.new(export_params_constructor('release'))
      export_obj.safe_send(:initialize_params)
      export_obj.instance_variable_set('@current_account', @account)
      export_obj.instance_variable_set('@current_user', @agent)
      exported_release = export_obj.safe_send(:export_data)
      expect(exported_release.last[2].match?(/\u00A0+/)).to be_falsey
    end
  end

  %w(problem change release).each do |mod|
    describe "should export for #{mod}" do
      before(:each) do
        @new_ws = create_workspaces({ name: 'IT-NEW', template_type: 1 })
        @item = safe_send("create_#{mod}", { description: "#{Faker::Lorem.paragraph}\u00A0" } )
        @item.save
      end

      it 'if workspace_id not passed' do
        export_obj = Export::ItilExporter.new(export_params_constructor(mod))
        export_obj.safe_send(:initialize_params)
        exported_item = export_obj.safe_send(:export)
        expect(exported_item.from).to eq(["it@localhost.freshgenie.com"])
        exported_ws = export_obj.safe_send(:get_current_workspace)
        expect(exported_ws.display_id).to eq(@account.workspaces.primary_workspace.display_id)
      end

      it 'if workspace_id passed is global' do
        export_obj = Export::ItilExporter.new(export_params_constructor(mod).merge(workspace_id: 1))
        export_obj.safe_send(:initialize_params)
        exported_item = export_obj.safe_send(:export)
        expect(exported_item.from).to eq(["it@localhost.freshgenie.com"])
        exported_ws = export_obj.safe_send(:get_current_workspace)
        expect(exported_ws.display_id).to eq(@account.workspaces.primary_workspace.display_id)
      end

      it 'if non-primary workspace_id is passed' do
        test_item = safe_send("create_#{mod}", { workspace_id: @new_ws.display_id })
        export_obj = Export::ItilExporter.new(export_params_constructor(mod).merge(workspace_id: @new_ws.display_id))
        export_obj.safe_send(:initialize_params)
        exported_item = export_obj.safe_send(:export)
        exported_ws = export_obj.safe_send(:get_current_workspace)
        expect(exported_ws.display_id).to eq(@new_ws.display_id)
        expect(exported_item.from).to eq([@new_ws.primary_email_config.reply_email])
      ensure
        test_item&.destroy
      end
    end
  end

  def export_params_constructor(mod)
    { data_hash: [{condition: 'created_at', operator: 'is_greater_than', type: 'default', value: 'six_months'}],
                        state_filter: 'created_at', date_filter: '30', start_date: '30'.to_i.days.ago.beginning_of_day.to_s, end_date: Time.zone.now.end_of_day.to_s, export_fields: { 'display_id' => "#{mod.camelize} Id",
                                                                                                                                                                                       'subject' => 'Subject', 'description' => 'Description', 'status_name' => 'Status', 'priority_name' => 'Priority',
                                                                                                                                                                                       'department_name' => 'Department', 'requester_info' => 'Requester', 'owner' => 'Agent Name', 'group_name' => 'Group', 'change_type_name' => 'change_type'}, custom_fields: {}, format: 'csv', export_type: "#{mod}", current_user_id: @agent.id }
  end
end
