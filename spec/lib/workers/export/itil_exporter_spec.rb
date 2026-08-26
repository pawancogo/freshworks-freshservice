# frozen_string_literal: true
require 'spec_helper'
RSpec.describe Workers::Export::ItilExporter do
  include Itil::ChangeHelper
  include Itil::ProblemHelper
  include Itil::ReleaseHelper

  context 'when export is initiated' do
    %w[change problem release].each do |module_name|
      it "should export data for #{module_name}" do
        obj = send("create_#{module_name}")
        export_obj = Workers::Export::ItilExporter.new(export_params_constructor(module_name))
        export_obj.safe_send(:initialize_params)
        export_obj.instance_variable_set('@current_account', @account)
        export_obj.instance_variable_set('@current_user', @agent)
        exported_objects = export_obj.safe_send(:export_data)

        # the object the was created above should be present in the export
        # since the first column in export_fields is display_id, we can compare display id with first column
        expect(exported_objects.last[0]).to be(obj.display_id)
      end
    end
  end

  def export_params_constructor(mod)
    { data_hash: [{condition: 'created_at', operator: 'is_greater_than', type: 'default', value: 'six_months'}],
      state_filter: 'created_at', date_filter: '30', start_date: '30'.to_i.days.ago.beginning_of_day.to_s, end_date: Time.zone.now.end_of_day.to_s, export_fields: { 'display_id' => "#{mod.camelize} Id",
                                                                                                                                                                     'subject' => 'Subject', 'description' => 'Description', 'status_name' => 'Status', 'priority_name' => 'Priority',
                                                                                                                                                                     'department_name' => 'Department', 'requester_info' => 'Requester', 'owner' => 'Agent Name', 'group_name' => 'Group'}, custom_fields: {}, format: 'csv', export_type: "#{mod}", current_user_id: @agent.id }
  end
end
