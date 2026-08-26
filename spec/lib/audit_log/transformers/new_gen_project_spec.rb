# frozen_string_literal: true
require 'spec_helper'
load 'support/audit_log/new_gen_project_helper.rb'

describe AuditLog::Transformers::NewGenProject do
  let(:klass) { AuditLog::Transformers::NewGenProject }

  describe '# create' do
    it "tranforms project creation" do
      hypertrail_response = mock_project_response(:create, {})
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expect(transformed[0]).to include('Created project')
    end

    it "tranforms project create with blank changes" do
      hypertrail_response = mock_project_response(:update, {})
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform
      expect(transformed).to eq(nil)
    end

    it "tranforms project creation through jira" do
      hypertrail_response = mock_project_response(:update, { source_of_creation: 'jira' })
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expect(transformed[0]).to include('via Jira import')
    end

    it "tranforms project creation through clone" do
      hypertrail_response = mock_project_response(:create, { source_of_creation: 'clone' })
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expect(transformed[0]).to include('as a clone of project')
    end
  end

  describe '# update' do
    it "tranforms project update name change" do
      hypertrail_response = mock_project_response(:update, { property_change: 'name', changes: ['ITPM Audit Logs', 'ITPM Audit Logs updated'] })
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expect(transformed[0]).to include('Modified project name from')
    end

    it "tranforms project archived" do
      hypertrail_response = mock_project_response(:update, { property_change: 'state', changes: %w[active deactivated] })
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expect(transformed[0]).to include('Archived project')
    end

    it "tranforms project restored" do
      hypertrail_response = mock_project_response(:update, { property_change: 'state', changes: %w[deactivated active] })
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expect(transformed[0]).to include('Restored project')
    end

    it "tranforms project deleted" do
      hypertrail_response = mock_project_response(:update, { property_change: 'state', changes: %w[active deleted] })
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expect(transformed[0]).to include('Deleted project')
    end

    it "tranforms project deleted with name change" do
      hypertrail_response = mock_project_response(:update, { property_change: 'state', changes: %w[active deleted], multiple_changes: {
        'state': %w[active deleted],
        'name': %w[project_name deleted_project_name]
      }})
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expect(transformed[0]).to include('Deleted project')
    end

    it "tranforms project manager assigned" do
      hypertrail_response = mock_project_response(:update, { property_change: 'owner_id', changes: [nil, User.last.id] })
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expect(transformed[0]).to include('Assigned')
      expect(transformed[0]).to include('Project Manager')
    end

    it "tranforms project manager modified" do
      hypertrail_response = mock_project_response(:update, { property_change: 'owner_id', changes: [User.first.id, User.last.id] })
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expect(transformed[0]).to include('Updated')
      expect(transformed[0]).to include('Project Manager')
    end

    it "tranforms project manager modified and manager user is forgotten" do
      hypertrail_response = mock_project_response(:update, { property_change: 'owner_id', changes: [nil, User.last.id + 5] })
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expect(transformed[0]).to include(I18n.t("audit_log.jolt_common.description.forgotten_user"))
    end

    it "tranforms project manager removed" do
      hypertrail_response = mock_project_response(:update, { property_change: 'owner_id', changes: [User.last.id, nil] })
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expect(transformed[0]).to include('Removed')
      expect(transformed[0]).to include('Project Manager')
    end

    it "tranforms project privacy update" do
      hypertrail_response = mock_project_response(:update, { property_change: 'public_workspace', changes: [false, true] })
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expect(transformed[0]).to include('Modified privacy from <strong>Visible only to project members</strong> to <strong>Visible to everyone</strong>')
    end

    it "tranforms project privacy update" do
      hypertrail_response = mock_project_response(:update, { property_change: 'public_workspace', changes: [true, false] })
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expect(transformed[0]).to include('Modified privacy from <strong>Visible to everyone</strong> to <strong>Visible only to project members</strong>')
    end

    it "tranforms project status update" do
      hypertrail_response = mock_project_response(:update, { property_change: 'status_id', changes: %w[open in_progress] })
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expect(transformed[0]).to include('Status modified from')
    end

    it "tranforms project time zone update" do
      hypertrail_response = mock_project_response(:update, { property_change: 'time_zone', changes: %w[Karachi Chennai] })
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expect(transformed[0]).to include('Modified timezone from')
    end

    it "tranforms project time zone update negative offset" do
      hypertrail_response = mock_project_response(:update, { property_change: 'time_zone', changes: %w[Karachi Hawaii] })
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expect(transformed[0]).to include('Modified timezone from')
    end

    it "tranforms project name change with other wrong changes" do
      hypertrail_response = mock_project_response(:update, { multiple_changes: {
        'state': %w[active initializing],
        'name': %w[project_name deleted_project_name] ,
        'priority': %w[low medium]
      }})
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expect(transformed[0]).to include('Modified project name from')
    end

    it "tranforms project working hours update" do
      hypertrail_response = mock_project_response(:update, { property_change: 'working_hours', changes: [
        {
          "1": {
            "beginning_of_workday": "10:00",
            "end_of_workday": "17:00"
          },
          "2": {
            "beginning_of_workday": "09:00",
            "end_of_workday": "17:00"
          },
          "3": {
            "beginning_of_workday": "10:00",
            "end_of_workday": "17:00"
          }
        },
        {
          "3": {
            "beginning_of_workday": "09:00",
            "end_of_workday": "17:00"
          },
          "4": {
            "beginning_of_workday": "09:00",
            "end_of_workday": "17:00"
          },
          "5": {
            "beginning_of_workday": "09:00",
            "end_of_workday": "17:00"
          }
        }]
      })
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expect(transformed[0]).to include('Modified working days from')
      expect(transformed[1]).to include('Modified working time from')
    end

    it "tranforms project working hours update with no days diff" do
      hypertrail_response = mock_project_response(:update, { property_change: 'working_hours', changes: [
        {
          "1": {
            "beginning_of_workday": "10:00",
            "end_of_workday": "17:00"
          },
          "2": {
            "beginning_of_workday": "09:00",
            "end_of_workday": "17:00"
          },
          "3": {
            "beginning_of_workday": "10:00",
            "end_of_workday": "17:00"
          }
        },
        {
          "1": {
            "beginning_of_workday": "09:00",
            "end_of_workday": "17:00"
          },
          "2": {
            "beginning_of_workday": "10:00",
            "end_of_workday": "17:00"
          },
          "3": {
            "beginning_of_workday": "09:00",
            "end_of_workday": "17:00"
          }
        }]
      })
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expect(transformed[0]).to include('Modified working time from')
    end

    it "tranforms project working days update with no hours diff" do
      hypertrail_response = mock_project_response(:update, { property_change: 'working_hours', changes: [
        {
          "1": {
            "beginning_of_workday": "09:00",
            "end_of_workday": "17:00"
          },
          "2": {
            "beginning_of_workday": "09:00",
            "end_of_workday": "17:00"
          },
          "3": {
            "beginning_of_workday": "09:00",
            "end_of_workday": "17:00"
          }
        },
        {
          "3": {
            "beginning_of_workday": "09:00",
            "end_of_workday": "17:00"
          },
          "4": {
            "beginning_of_workday": "09:00",
            "end_of_workday": "17:00"
          }
        }]
      })
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expect(transformed[0]).to include('Modified working days from ')
    end
  end
end
