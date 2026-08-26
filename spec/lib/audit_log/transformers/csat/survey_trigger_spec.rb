# frozen_string_literal: true

require 'spec_helper'

describe AuditLog::Transformers::Csat::SurveyTrigger do

  let(:klass) { AuditLog::Transformers::Csat::SurveyTrigger }

  context 'Survey trigger Audit' do

    before(:each) do
      allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(true))
      allow_any_instance_of(Account).to(receive(:itsm_csat_audit_logs?).and_return(true))
    end

    it 'create survey trigger' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/create.json')
      hypertrail_response = read_json_file(input_file_path)
      trigger_name = hypertrail_response[:data][:content][:properties][:name]
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = []
      expected_output << [I18n.t('audit_log.survey_trigger.create.name',  name: trigger_name )]
      expect(transformed[0]).to eq(expected_output[0])
    end

    it 'create survey trigger with empty channels' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/create_with_empty_channels.json')
      hypertrail_response = read_json_file(input_file_path)
      trigger_name = hypertrail_response[:data][:content][:properties][:name]
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = []
      expected_output << [I18n.t('audit_log.survey_trigger.create.name',  name: trigger_name )]
      expect(transformed.flatten).not_to include('Added trigger channel')
    end

    it 'update survey trigger' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
      hypertrail_response = read_json_file(input_file_path)
      portal_content = hypertrail_response[:data][:content][:changes][:channels][:PORTAL][:portal_content][1]
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = []
      expected_output << [I18n.t('audit_log.survey_trigger.update.trigger')]
      expected_output << [I18n.t('audit_log.survey_trigger.update.name',  old_name: 'survey test', new_name: 'survey test 1' )]
      expect(transformed[0]).to eq(expected_output[0])
      expect(transformed[1]).to eq(expected_output[1])
    end

    it 'update survey trigger on channel update' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update_channel.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = []
      expected_output << [I18n.t('audit_log.survey_trigger.update.channel')]
      expected_output << [I18n.t('audit_log.survey_trigger.create.add_channel',  channel_name: 'Email' )]
      expected_output << [I18n.t('audit_log.survey_trigger.update.removed_channel',  channel_name: 'Teams' )]
      expect(transformed[9]).to eq(expected_output)
    end

    it 'update survey trigger on portal content update' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update_with_portal_content_change.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = []
      expected_output << [I18n.t('audit_log.survey_trigger.update.channel')]
      expected_output << [I18n.t('audit_log.survey_trigger.create.portal_content', content: 'Rate your experience regarding this ticket updated.' )]
      expect(transformed[1]).to eq(expected_output)
    end

    it 'update survey trigger on portal button content update' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update_with_portal_btn_content_change.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = []
      expected_output << [I18n.t('audit_log.survey_trigger.update.channel')]
      expected_output << [I18n.t('audit_log.survey_trigger.create.button_placeholder_content', content: 'Take the survey new' )]
      expect(transformed[1]).to eq(expected_output)
    end

    it 'destroy survey trigger' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/destroy.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = []
      expected_output << [I18n.t('audit_log.survey_trigger.destroy.name')]
      expect(transformed).to eq(expected_output)
    end

    it 'should return empty if update survey trigger without changes' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
      hypertrail_response = read_json_file(input_file_path)
      hypertrail_response[:data][:content][:changes] = {}
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform
      expect(transformed).to eq(nil)
    end

    it 'state change - deactivate survey trigger' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/state_change.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = []
      expected_output << [I18n.t('audit_log.survey_trigger.update.trigger')]
      expected_output << [I18n.t('audit_log.survey_trigger.update.deactivate')]
      expect(transformed).to eq(expected_output)
    end

    it 'state change - activate survey trigger' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/state_change.json')
      hypertrail_response = read_json_file(input_file_path)
      hypertrail_response[:data][:content][:changes][:active] = %w[false true]
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = []
      expected_output << [I18n.t('audit_log.survey_trigger.update.trigger')]
      expected_output << [I18n.t('audit_log.survey_trigger.update.activate')]
      expect(transformed).to eq(expected_output)
    end

    it 'should transform major incident type in event' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
      hypertrail_response = read_json_file(input_file_path)
      hypertrail_response[:data][:content][:changes] = {}
      hypertrail_response[:data][:content][:changes][:event] = { "1_agent_manually": { operation: "deleted" }, "2_major_incident_type": { from_id: [nil, "--"], to_id: [nil, "28"] } }
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = [I18n.t('audit_log.survey_trigger.update.trigger')]
      expect(transformed[0]).to eq(expected_output)
      expect(transformed.size).to eq(3)
    end

    it 'add channel survey trigger' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
      hypertrail_response = read_json_file(input_file_path)
      hypertrail_response[:data][:content][:changes][:channels]['EMAIL'] = { 'id': [nil, 'SC_-113'], 'type': [nil, 'EMAIL'] }
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expect(transformed.size).to eq(10)
    end

    it 'removed channel survey trigger' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
      hypertrail_response = read_json_file(input_file_path)
      hypertrail_response[:data][:content][:changes][:channels]['EMAIL'] = { 'id': ['SC_-113', nil], 'type': ['EMAIL', nil] }
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = [I18n.t('audit_log.survey_trigger.update.removed_channel',  channel_name: 'Email' )]
      expect(transformed[9][3]).to eq(expected_output)
      expect(transformed.size).to eq(10)
    end

    it 'removed support portal channel survey trigger' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
      hypertrail_response = read_json_file(input_file_path)
      hypertrail_response[:data][:content][:changes][:channels][:PORTAL] = { 'id': ['SC_-113', nil], 'type': ['PORTAL', nil] }
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expect(transformed.size).to eq(10)
    end

    it 'should show email_embed survey trigger when hidden key not present' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
      hypertrail_response = read_json_file(input_file_path)
      hypertrail_response[:data][:content][:changes][:channels][:EMAIL_EMBED] = { 'id': [nil, 'SC_-113'], 'type': ['EMAIL_EMBED', nil] }
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expect(transformed.size).to eq(10)
    end

    it 'update support portal content channel survey trigger' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
      hypertrail_response = read_json_file(input_file_path)
      hypertrail_response[:data][:content][:changes] = {}
      hypertrail_response[:data][:content][:changes][:channels] = {
        'PORTAL': { 'type': ['PORTAL', nil], 'button_placeholder_content': ['abc', nil], 'portal_content': ['abc', nil] }
      }
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = [I18n.t('audit_log.survey_trigger.update.trigger')]
      expect(transformed[0]).to eq(expected_output)
    end

    it 'response should empty if survey_name is same' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
      hypertrail_response = read_json_file(input_file_path)
      hypertrail_response[:data][:content][:changes] = {}
      hypertrail_response[:data][:content][:changes][:survey_info] = [{ 'name': 'new survey', 'state': 'ACTIVE', 'workspace_id': '2' }, { 'name': 'new survey', 'state': 'ACTIVE', 'workspace_id': '2' }]
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = []
      expected_output << [I18n.t('audit_log.survey_trigger.update.trigger')]
      expect(transformed).to eq(expected_output)
    end

    it 'return nil if csat_survey_serv flag is disabled' do
      allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(false))
      input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform
      expect(transformed).to eq(nil)
    end

    it 'return nil if itsm_csat_audit_logs flag is disabled' do
      allow_any_instance_of(Account).to(receive(:itsm_csat_audit_logs?).and_return(false))
      input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform
      expect(transformed).to eq(nil)
    end

    it 'trigger type changed' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
      hypertrail_response = read_json_file(input_file_path)
      hypertrail_response[:data][:content][:changes] = {}
      hypertrail_response[:data][:content][:changes][:trigger_type] = %w[transactional scheduled]
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = []
      expected_output << [I18n.t('audit_log.survey_trigger.update.trigger')]
      expected_output << [I18n.t('audit_log.survey_trigger.update.type',  old_val: 'transactional', new_val: 'scheduled' )]
      expect(transformed).to eq(expected_output)
    end

    it 'reorder trigger' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
      hypertrail_response = read_json_file(input_file_path)
      hypertrail_response[:data][:content][:changes] = {}
      hypertrail_response[:data][:content][:changes][:position] = [1, 2]
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = []
      expected_output << [I18n.t('audit_log.survey_trigger.update.trigger')]
      expected_output << [I18n.t('audit_log.survey_trigger.update.position',  old_pos: 1, new_pos: 2 )]
      expect(transformed).to eq(expected_output)
    end

    it 'removed regulate' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
      hypertrail_response = read_json_file(input_file_path)
      hypertrail_response[:data][:content][:changes] = {}
      hypertrail_response[:data][:content][:changes][:regulate] = [{ count: 1, expiry: 2 }, nil]
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = []
      expected_output << [I18n.t('audit_log.survey_trigger.update.trigger')]
      expected_output << [I18n.t('audit_log.survey_trigger.update.removed_regulate',  count: 1, expiry: 2 )]
      expect(transformed).to eq(expected_output)
    end

    it 'create regulate' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
      hypertrail_response = read_json_file(input_file_path)
      hypertrail_response[:data][:content][:changes] = {}
      hypertrail_response[:data][:content][:changes][:regulate] = { count: [nil, 1], expiry: [nil, 2] }
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = []
      expected_output << [I18n.t('audit_log.survey_trigger.update.trigger')]
      expected_output << [I18n.t('audit_log.survey_trigger.create.regulate',  count: 1, expiry: 2 )]
      expect(transformed).to eq(expected_output)
    end

    it 'removed survey link expire' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
      hypertrail_response = read_json_file(input_file_path)
      hypertrail_response[:data][:content][:changes] = {}
      hypertrail_response[:data][:content][:changes][:survey_link_expiry_in_days] = [30, nil]
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = []
      expected_output << [I18n.t('audit_log.survey_trigger.update.trigger')]
      expected_output << [I18n.t('audit_log.survey_trigger.update.expiry_removed')]
      expect(transformed).to eq(expected_output)
    end

    it 'create reminder days' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
      hypertrail_response = read_json_file(input_file_path)
      hypertrail_response[:data][:content][:changes] = {}
      hypertrail_response[:data][:content][:changes][:reminder_days] = [ [], [2] ]
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = []
      expected_output << [I18n.t('audit_log.survey_trigger.update.trigger')]
      expected_output << [I18n.t('audit_log.survey_trigger.create.1_reminder',  val: 2)]
      expect(transformed).to eq(expected_output)
    end

    it 'removed reminder days' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
      hypertrail_response = read_json_file(input_file_path)
      hypertrail_response[:data][:content][:changes] = {}
      hypertrail_response[:data][:content][:changes][:reminder_days] = [ [2], [] ]
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = []
      expected_output << [I18n.t('audit_log.survey_trigger.update.trigger')]
      expected_output << [I18n.t('audit_log.survey_trigger.update.1_reminder_removed')]
      expect(transformed).to eq(expected_output)
    end

    it 'update reminder days - add reminder' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
      hypertrail_response = read_json_file(input_file_path)
      hypertrail_response[:data][:content][:changes] = {}
      hypertrail_response[:data][:content][:changes][:reminder_days] = [ [2, 3], [2, 3, 4] ]
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = []
      expected_output << [I18n.t('audit_log.survey_trigger.update.trigger')]
      expected_output << [I18n.t('audit_log.survey_trigger.create.3_reminder',  val: 4 )]
      expect(transformed).to eq(expected_output)
    end

    it 'update reminder days - remove reminder' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
      hypertrail_response = read_json_file(input_file_path)
      hypertrail_response[:data][:content][:changes] = {}
      hypertrail_response[:data][:content][:changes][:reminder_days] = [ [2, 3], [2] ]
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = []
      expected_output << [I18n.t('audit_log.survey_trigger.update.trigger')]
      expected_output << [I18n.t('audit_log.survey_trigger.update.2_reminder_removed')]
      expect(transformed).to eq(expected_output)
    end

    it 'update reminder days - update reminder' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
      hypertrail_response = read_json_file(input_file_path)
      hypertrail_response[:data][:content][:changes] = {}
      hypertrail_response[:data][:content][:changes][:reminder_days] = [ [2, 3], [2, 4] ]
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = []
      expected_output << [I18n.t('audit_log.survey_trigger.update.trigger')]
      expected_output << [I18n.t('audit_log.survey_trigger.update.2_reminder',  old_val: 3, new_val: 4 )]
      expect(transformed).to eq(expected_output)
    end

    context 'custom schedule specs' do
      before do
        @agent = add_test_agent(@account)
        @agent.make_current
      end

      it 'create schedule with type as month with trigger off' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
        hypertrail_response = read_json_file(input_file_path)
        hypertrail_response[:data][:content][:changes] = {}
        hypertrail_response[:data][:content][:changes][:schedule] = [ nil, { start_date: '2024-11-28T17:22:35+05:30', interval: '12', frequency: 'months', schedule_time: '17:22', day_list: 'THURSDAY', week_occurrence: '4' } ]
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = []
        event_output = []
        expected_output << [I18n.t('audit_log.survey_trigger.update.trigger')]
        event_output << [I18n.t('audit_log.survey_trigger.event.update.event_title',  event_title: '' )]
        event_output << [I18n.t('audit_log.survey_trigger.create.without_week',  interval: '12', schedule_time: '05:22PM', frequency: 'months' )]
        event_output << [I18n.t('audit_log.survey_trigger.create.trigger_off',  week_occurrence: '4', day_list: 'THURSDAY' )]
        event_output << [I18n.t('audit_log.survey_trigger.create.end_never')]
        event_output << [I18n.t('audit_log.survey_trigger.create.start_date',  start_date: '28 Nov, 2024' )]
        expected_output << event_output
        expect(transformed).to eq(expected_output)
      end

      it 'create schedule with type as month with trigger off - time format is 24h' do
        allow(User.current).to receive(:time_format).and_return('24h')
        input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
        hypertrail_response = read_json_file(input_file_path)
        hypertrail_response[:data][:content][:changes] = {}
        hypertrail_response[:data][:content][:changes][:schedule] = [ nil, { start_date: '2024-11-28T17:22:35+05:30', interval: '12', frequency: 'months', schedule_time: '17:22', day_list: 'THURSDAY', week_occurrence: '4' } ]
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = []
        event_output = []
        expected_output << [I18n.t('audit_log.survey_trigger.update.trigger')]
        event_output << [I18n.t('audit_log.survey_trigger.event.update.event_title',  event_title: '' )]
        event_output << [I18n.t('audit_log.survey_trigger.create.without_week',  interval: '12', schedule_time: '17:22', frequency: 'months' )]
        event_output << [I18n.t('audit_log.survey_trigger.create.trigger_off',  week_occurrence: '4', day_list: 'THURSDAY' )]
        event_output << [I18n.t('audit_log.survey_trigger.create.end_never')]
        event_output << [I18n.t('audit_log.survey_trigger.create.start_date',  start_date: '28 Nov, 2024' )]
        expected_output << event_output
        expect(transformed).to eq(expected_output)
      end

      it 'create schedule with type as month with trigger on' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
        hypertrail_response = read_json_file(input_file_path)
        hypertrail_response[:data][:content][:changes] = {}
        hypertrail_response[:data][:content][:changes][:schedule] = [ nil, { start_date: '2024-11-28T17:22:35+05:30', interval: '12', frequency: 'months', schedule_time: '17:22', month_occurrence: '4' } ]
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = []
        event_output = []
        expected_output << [I18n.t('audit_log.survey_trigger.update.trigger')]
        event_output << [I18n.t('audit_log.survey_trigger.event.update.event_title',  event_title: '' )]
        event_output << [I18n.t('audit_log.survey_trigger.create.without_week',  interval: '12', schedule_time: '05:22PM', frequency: 'months' )]
        event_output << [I18n.t('audit_log.survey_trigger.create.trigger_on',  month_occurrence: '4' )]
        event_output << [I18n.t('audit_log.survey_trigger.create.end_never')]
        event_output << [I18n.t('audit_log.survey_trigger.create.start_date',  start_date: '28 Nov, 2024' )]
        expected_output << event_output
        expect(transformed).to eq(expected_output)
      end

      it 'create schedule with type as week' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
        hypertrail_response = read_json_file(input_file_path)
        hypertrail_response[:data][:content][:changes] = {}
        hypertrail_response[:data][:content][:changes][:schedule] = [ nil, { start_date: '2024-11-28T17:22:35+05:30', interval: '12', frequency: 'weeks', schedule_time: '17:22', day_list: %w[THURSDAY MONDAY], week_occurrence: '4' } ]
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = []
        event_output = []
        expected_output << [I18n.t('audit_log.survey_trigger.update.trigger')]
        event_output << [I18n.t('audit_log.survey_trigger.event.update.event_title',  event_title: '' )]
        event_output << [I18n.t('audit_log.survey_trigger.create.with_week',  interval: '12', schedule_time: '05:22PM', frequency: 'weeks', day_list: 'THURSDAY MONDAY' )]
        event_output << [I18n.t('audit_log.survey_trigger.create.end_never')]
        event_output << [I18n.t('audit_log.survey_trigger.create.start_date',  start_date: '28 Nov, 2024' )]
        expected_output << event_output
        expect(transformed).to eq(expected_output)
      end

      it 'create schedule with type as days' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
        hypertrail_response = read_json_file(input_file_path)
        hypertrail_response[:data][:content][:changes] = {}
        hypertrail_response[:data][:content][:changes][:schedule] = [ nil, { start_date: '2024-11-28T17:22:35+05:30', interval: '12', frequency: 'days', schedule_time: '17:22', end_date: '2024-11-28T17:22:35+05:30' } ]
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = []
        event_output = []
        expected_output << [I18n.t('audit_log.survey_trigger.update.trigger')]
        event_output << [I18n.t('audit_log.survey_trigger.event.update.event_title',  event_title: '' )]
        event_output << [I18n.t('audit_log.survey_trigger.create.without_week',  interval: '12', schedule_time: '05:22PM', frequency: 'days' )]
        event_output << [I18n.t('audit_log.survey_trigger.create.end_date',  end_date: '28 Nov, 2024' )]
        event_output << [I18n.t('audit_log.survey_trigger.create.start_date',  start_date: '28 Nov, 2024' )]
        expected_output << event_output
        expect(transformed).to eq(expected_output)
      end

      it 'create schedule with type as week with end_date and ends_after' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
        hypertrail_response = read_json_file(input_file_path)
        hypertrail_response[:data][:content][:changes] = {}
        hypertrail_response[:data][:content][:changes][:schedule] = [ nil, { start_date: '2024-11-28T17:22:35+05:30', interval: '12', frequency: 'weeks', schedule_time: '17:22', day_list: %w[THURSDAY MONDAY], week_occurrence: '4', end_data: '2024-11-28T17:22:35+05:30', ends_after: '2' } ]
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_size = 2
        expected_output = []
        expected_output << I18n.t('audit_log.survey_trigger.create.with_week',  interval: '12', schedule_time: '05:22PM', frequency: 'weeks', day_list: "THURSDAY MONDAY", end_date: '28 Nov, 2024', ends_after: '2' )
        expect(transformed[1][1]).to eq(expected_output)
        expect(transformed.size).to eq(expected_size)
      end

      it 'updates schedule from week to month' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
        hypertrail_response = read_json_file(input_file_path)
        hypertrail_response[:data][:content][:changes] = {}
        hypertrail_response[:data][:content][:changes][:schedule] = { interval: %w[15 10], frequency: %w[weeks months], day_list: [%w[THURSDAY TUESDAY WEDNESDAY], nil], schedule_time: %w[17:22 17:22], month_occurrence: [nil, '28'] }
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = []
        expected_output << I18n.t('audit_log.survey_trigger.update.week_to_day_event',  old_interval: '15', new_interval: '10', old_frequency: 'weeks', old_schedule_time: '05:22PM', new_schedule_time: '05:22PM', new_frequency: 'months', old_day_list: 'THURSDAY TUESDAY WEDNESDAY', new_month_occurrence: '28' )
        expect(transformed[1][1]).to eq(expected_output)
      end

      it 'updates schedule from week to week' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
        hypertrail_response = read_json_file(input_file_path)
        hypertrail_response[:data][:content][:changes] = {}
        hypertrail_response[:data][:content][:properties] = { schedule: { frequency: 'weeks' } }
        hypertrail_response[:data][:content][:changes][:schedule] = { interval: %w[15 10], day_list: [%w[THURSDAY TUESDAY WEDNESDAY], %w[THURSDAY TUESDAY]], schedule_time: %w[17:22 17:22] }
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = []
        event_output = []
        expected_output << [I18n.t('audit_log.survey_trigger.update.trigger')]
        event_output << [I18n.t('audit_log.survey_trigger.event.update.event_title',  event_title: '' )]
        event_output << [I18n.t('audit_log.survey_trigger.update.week_to_week_event',  old_interval: '15', new_interval: '10', old_frequency: 'weeks', old_schedule_time: '05:22PM', new_schedule_time: '05:22PM', new_frequency: 'weeks', old_day_list: 'THURSDAY TUESDAY WEDNESDAY', new_day_list: 'THURSDAY TUESDAY' )]
        expected_output << event_output
        expect(transformed).to eq(expected_output)
      end

      it 'updates schedule from day to week' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
        hypertrail_response = read_json_file(input_file_path)
        hypertrail_response[:data][:content][:changes] = {}
        hypertrail_response[:data][:content][:changes][:schedule] = { interval: %w[15 10], frequency: %w[days weeks], day_list: [nil, %w[THURSDAY TUESDAY]], schedule_time: %w[17:22 17:22] }
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = []
        event_output = []
        expected_output << [I18n.t('audit_log.survey_trigger.update.trigger')]
        event_output << [I18n.t('audit_log.survey_trigger.event.update.event_title',  event_title: '' )]
        event_output << [I18n.t('audit_log.survey_trigger.update.day_to_week_event',  old_interval: '15', new_interval: '10', old_frequency: 'days', old_schedule_time: '05:22PM', new_schedule_time: '05:22PM', new_frequency: 'weeks', new_day_list: 'THURSDAY TUESDAY' )]
        expected_output << event_output
        expect(transformed).to eq(expected_output)
      end

      it 'update schedule from day to month' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
        hypertrail_response = read_json_file(input_file_path)
        hypertrail_response[:data][:content][:changes] = {}
        hypertrail_response[:data][:content][:properties] = { schedule: { frequency: 'days' } }
        hypertrail_response[:data][:content][:changes][:schedule] = { interval: %w[15 10], schedule_time: %w[17:22 17:22] }
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = []
        event_output = []
        expected_output << [I18n.t('audit_log.survey_trigger.update.trigger')]
        event_output << [I18n.t('audit_log.survey_trigger.event.update.event_title',  event_title: '' )]
        event_output << [I18n.t('audit_log.survey_trigger.update.day_to_month_event',  old_interval: '15', new_interval: '10', old_frequency: 'days', old_schedule_time: '05:22PM', new_schedule_time: '05:22PM', new_frequency: 'days' )]
        expected_output << event_output
        expect(transformed).to eq(expected_output)
      end

      it 'update schedule from day to month with trigger or' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
        hypertrail_response = read_json_file(input_file_path)
        hypertrail_response[:data][:content][:changes] = {}
        hypertrail_response[:data][:content][:properties] = { schedule: { schedule_time: '17:22', interval: '10' } }
        hypertrail_response[:data][:content][:changes][:schedule] = { frequency: %w[days months], week_occurrence: [nil, 'last'], day_list: [nil, 'SATURDAY'] }
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = []
        expected_output << I18n.t('audit_log.survey_trigger.create.trigger_off',  week_occurrence: 'last', day_list: 'SATURDAY' )
        expect(transformed[1][2]).to eq(expected_output)
      end

      it 'update schedule from month to day' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
        hypertrail_response = read_json_file(input_file_path)
        hypertrail_response[:data][:content][:changes] = {}
        hypertrail_response[:data][:content][:properties] = { schedule: { schedule_time: '17:22', interval: '15' } }
        hypertrail_response[:data][:content][:changes][:schedule] = { frequency: %w[months days], day_list: ['SATURDAY', nil], week_occurrence: ['last', nil] }
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = []
        event_output = []
        expected_output << [I18n.t('audit_log.survey_trigger.update.trigger')]
        event_output << [I18n.t('audit_log.survey_trigger.event.update.event_title',  event_title: '' )]
        event_output << [I18n.t('audit_log.survey_trigger.update.day_to_month_event',  old_interval: '15', new_interval: '15', old_frequency: 'months', old_schedule_time: '05:22PM', new_schedule_time: '05:22PM', new_frequency: 'days' )]
        expected_output << event_output
        expect(transformed).to eq(expected_output)
      end

      it 'update end_date to end_after' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
        hypertrail_response = read_json_file(input_file_path)
        hypertrail_response[:data][:content][:changes] = {}
        hypertrail_response[:data][:content][:changes][:schedule] = { end_date: ['2024-11-28T18:30:00.000Z', nil], ends_after: [nil, '12'] }
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = []
        event_output = []
        expected_output << [I18n.t('audit_log.survey_trigger.update.trigger')]
        event_output << [I18n.t('audit_log.survey_trigger.event.update.event_title',  event_title: '' )]
        event_output << [I18n.t('audit_log.survey_trigger.update.end_to_ends_after',  end_date: '29 Nov, 2024', ends_after: '12' )]
        expected_output << event_output
        expect(transformed).to eq(expected_output)
      end

      it 'update ends_after to end_date' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
        hypertrail_response = read_json_file(input_file_path)
        hypertrail_response[:data][:content][:changes] = {}
        hypertrail_response[:data][:content][:changes][:schedule] = { end_date: [nil, '2024-11-28T18:30:00.000Z'], ends_after: ['12', nil] }
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = []
        event_output = []
        expected_output << [I18n.t('audit_log.survey_trigger.update.trigger')]
        event_output << [I18n.t('audit_log.survey_trigger.event.update.event_title',  event_title: '' )]
        event_output << [I18n.t('audit_log.survey_trigger.update.ends_after_to_end',  end_date: '29 Nov, 2024', ends_after: '12' )]
        expected_output << event_output
        expect(transformed).to eq(expected_output)
      end

      it 'update end_never to ends_after' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
        hypertrail_response = read_json_file(input_file_path)
        hypertrail_response[:data][:content][:changes] = {}
        hypertrail_response[:data][:content][:changes][:schedule] = { ends_after: [nil, '69'] }
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = []
        event_output = []
        expected_output << [I18n.t('audit_log.survey_trigger.update.trigger')]
        event_output << [I18n.t('audit_log.survey_trigger.event.update.event_title',  event_title: '' )]
        event_output << [I18n.t('audit_log.survey_trigger.update.end_never_to_ends_after',  ends_after: '69' )]
        expected_output << event_output
        expect(transformed).to eq(expected_output)
      end

      it 'update end_never to end_date' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
        hypertrail_response = read_json_file(input_file_path)
        hypertrail_response[:data][:content][:changes] = {}
        hypertrail_response[:data][:content][:changes][:schedule] = { end_date: [nil, '2024-11-28T18:30:00.000Z'] }
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = []
        event_output = []
        expected_output << [I18n.t('audit_log.survey_trigger.update.trigger')]
        event_output << [I18n.t('audit_log.survey_trigger.event.update.event_title',  event_title: '' )]
        event_output << [I18n.t('audit_log.survey_trigger.update.end_never_to_end_date',  end_date: '29 Nov, 2024' )]
        expected_output << event_output
        expect(transformed).to eq(expected_output)
      end

      it 'update ends_after_to_end_never' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
        hypertrail_response = read_json_file(input_file_path)
        hypertrail_response[:data][:content][:changes] = {}
        hypertrail_response[:data][:content][:changes][:schedule] = { ends_after: ['69', nil] }
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = []
        event_output = []
        expected_output << [I18n.t('audit_log.survey_trigger.update.trigger')]
        event_output << [I18n.t('audit_log.survey_trigger.event.update.event_title',  event_title: '' )]
        event_output << [I18n.t('audit_log.survey_trigger.update.ends_after_to_end_never',  ends_after: '69' )]
        expected_output << event_output
        expect(transformed).to eq(expected_output)
      end

      it 'update end_date_to_end_never' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
        hypertrail_response = read_json_file(input_file_path)
        hypertrail_response[:data][:content][:changes] = {}
        hypertrail_response[:data][:content][:changes][:schedule] = { end_date: ['2024-11-28T18:30:00.000Z', nil] }
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = []
        event_output = []
        expected_output << [I18n.t('audit_log.survey_trigger.update.trigger')]
        event_output << [I18n.t('audit_log.survey_trigger.event.update.event_title',  event_title: '' )]
        event_output << [I18n.t('audit_log.survey_trigger.update.end_date_to_end_never',  end_date: '29 Nov, 2024' )]
        expected_output << event_output
        expect(transformed).to eq(expected_output)
      end

      it 'update ends_after only' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
        hypertrail_response = read_json_file(input_file_path)
        hypertrail_response[:data][:content][:changes] = {}
        hypertrail_response[:data][:content][:changes][:schedule] = { ends_after: %w[12 14] }
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = []
        event_output = []
        expected_output << [I18n.t('audit_log.survey_trigger.update.trigger')]
        event_output << [I18n.t('audit_log.survey_trigger.event.update.event_title',  event_title: '' )]
        event_output << [I18n.t('audit_log.survey_trigger.update.ends_after',  old_ends_after: '12', new_ends_after: '14' )]
        expected_output << event_output
        expect(transformed).to eq(expected_output)
      end

      it 'update end_date only' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
        hypertrail_response = read_json_file(input_file_path)
        hypertrail_response[:data][:content][:changes] = {}
        hypertrail_response[:data][:content][:changes][:schedule] = { end_date: %w[2024-11-28T18:30:00.000Z 2024-12-28T18:30:00.000Z] }
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = []
        event_output = []
        expected_output << [I18n.t('audit_log.survey_trigger.update.trigger')]
        event_output << [I18n.t('audit_log.survey_trigger.event.update.event_title',  event_title: '' )]
        event_output << [I18n.t('audit_log.survey_trigger.update.end_date',  old_end_date: '29 Nov, 2024', new_end_date: '29 Dec, 2024' )]
        expected_output << event_output
        expect(transformed).to eq(expected_output)
      end

      it 'update trigger ON to OR' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
        hypertrail_response = read_json_file(input_file_path)
        hypertrail_response[:data][:content][:changes] = {}
        hypertrail_response[:data][:content][:changes][:schedule] = { month_occurrence: ['30', nil], day_list: [nil, 'SATURDAY'], week_occurrence: [nil, 'last'] }
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = []
        event_output = []
        expected_output << [I18n.t('audit_log.survey_trigger.update.trigger')]
        event_output << [I18n.t('audit_log.survey_trigger.event.update.event_title',  event_title: '' )]
        event_output << [I18n.t('audit_log.survey_trigger.update.trigger_on_to_off',  old_month_occurrence: '30', new_week_occurrence: 'last', new_day_list: 'SATURDAY' )]
        expected_output << event_output
        expect(transformed).to eq(expected_output)
      end

      it 'update trigger OR to ON' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
        hypertrail_response = read_json_file(input_file_path)
        hypertrail_response[:data][:content][:changes] = {}
        hypertrail_response[:data][:content][:changes][:schedule] = { month_occurrence: [nil, '30'], day_list: ['SATURDAY', nil], week_occurrence: ['last', nil] }
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = []
        event_output = []
        expected_output << [I18n.t('audit_log.survey_trigger.update.trigger')]
        event_output << [I18n.t('audit_log.survey_trigger.event.update.event_title',  event_title: '' )]
        event_output << [I18n.t('audit_log.survey_trigger.update.trigger_off_to_on',  old_week_occurrence: 'last', new_month_occurrence: '30', old_day_list: 'SATURDAY' )]
        expected_output << event_output
        expect(transformed).to eq(expected_output)
      end

      it 'update in trigger ON' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
        hypertrail_response = read_json_file(input_file_path)
        hypertrail_response[:data][:content][:changes] = {}
        hypertrail_response[:data][:content][:changes][:schedule] = { month_occurrence: %w[24 30] }
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = []
        event_output = []
        expected_output << [I18n.t('audit_log.survey_trigger.update.trigger')]
        event_output << [I18n.t('audit_log.survey_trigger.event.update.event_title',  event_title: '' )]
        event_output << [I18n.t('audit_log.survey_trigger.update.trigger_on',  old_month_occurrence: '24', new_month_occurrence: '30' )]
        expected_output << event_output
        expect(transformed).to eq(expected_output)
      end

      it 'update in trigger OFF' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
        hypertrail_response = read_json_file(input_file_path)
        hypertrail_response[:data][:content][:changes] = {}
        hypertrail_response[:data][:content][:changes][:schedule] = { week_occurrence: %w[last 1], day_list: %w[SATURDAY MONDAY] }
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = []
        event_output = []
        expected_output << [I18n.t('audit_log.survey_trigger.update.trigger')]
        event_output << [I18n.t('audit_log.survey_trigger.event.update.event_title',  event_title: '' )]
        event_output << [I18n.t('audit_log.survey_trigger.update.trigger_off',  old_week_occurrence: 'last', new_week_occurrence: '1', old_day_list: 'SATURDAY', new_day_list: 'MONDAY' )]
        expected_output << event_output
        expect(transformed).to eq(expected_output)
      end

      it 'update start date' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
        hypertrail_response = read_json_file(input_file_path)
        hypertrail_response[:data][:content][:changes] = {}
        hypertrail_response[:data][:content][:changes][:schedule] = { start_date: %w[2024-09-28T18:30:00.000Z 2024-10-28T18:30:00.000Z] }
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = []
        event_output = []
        expected_output << [I18n.t('audit_log.survey_trigger.update.trigger')]
        event_output << [I18n.t('audit_log.survey_trigger.event.update.event_title',  event_title: '' )]
        event_output << [I18n.t('audit_log.survey_trigger.update.start_date',  old_start_date: '29 Sep, 2024', new_start_date: '29 Oct, 2024' )]
        expected_output << event_output
        expect(transformed).to eq(expected_output)
      end

      it 'update start date with same date but output should not come' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey_trigger/input/update.json')
        hypertrail_response = read_json_file(input_file_path)
        hypertrail_response[:data][:content][:changes] = {}
        hypertrail_response[:data][:content][:changes][:schedule] = { start_date: %w[2024-09-28T18:30:00.000Z 2024-09-28T18:30:00.000Z] }
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = []
        event_output = []
        expected_output << [I18n.t('audit_log.survey_trigger.update.trigger')]
        event_output << [I18n.t('audit_log.survey_trigger.event.update.event_title',  event_title: '' )]
        expected_output << event_output
        expect(transformed).to eq(expected_output)
      end
    end
  end
end
