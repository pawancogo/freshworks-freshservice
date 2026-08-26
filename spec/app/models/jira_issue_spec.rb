# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Integrations::JiraIssue do
  include TicketHelper
  include GroupHelper
  include JiraHelper
  include AttachmentHelper

  setup :activate_authlogic

  let(:mock_attachment_instance) { Object.new.extend(Integrations::AttachmentsHelper) }
  let(:installed_app) { create_installed_application(@account) }
  let(:jira_issue) { Integrations::JiraIssue.new(installed_app) }
  let(:issue_id) { 'JIRA-1' }

  before do
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
    allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
    allow(HttpRequestProxy).to receive(:new).and_return(double)
    allow(jira_issue).to receive(:make_rest_call).and_return({})
    allow(jira_issue).to receive(:construct_params_for_http).and_return({})
    allow(jira_issue).to receive(:accessible_params).and_return([:remote_integratable_id, :local_integratable_id, :local_integratable_type])
    allow(Integrations::IntegratedResource).to receive(:createResource).and_return(double(as_json: { 'integrated_resource' => {} }))
    allow(Integrations::IntegratedResource).to receive(:deleteResource)
    allow(Integrations::IntegratedResource).to receive(:delete_resource_by_remote_integratable_id).and_return(:deleted)
  end

  describe '#construct_attachment_params' do
    it 'returns nil if no attachments' do
      note = double('Note', attachments: [])
      expect(jira_issue.construct_attachment_params(issue_id, note)).to be_nil
    end

    it 'calls add_attachment if attachments present' do
      note = double('Note', attachments: [double])
      allow(jira_issue).to receive(:construct_params_for_http).and_return({domain: 'https://test-domain.atlassian.net', rest_url: "rest/api/2/issue/#{issue_id}/attachments"})
      expect(jira_issue).to receive(:add_attachment)
      jira_issue.construct_attachment_params(issue_id, note)
    end
  end

  describe '#get_issue_attachments' do
    let(:file_names) { ['file1.txt', 'file2.png'] }
    let(:http_parameter) { { domain: 'https://test-domain.atlassian.net', rest_url: "rest/api/2/issue/#{issue_id}/attachments" } }

    before do
      allow(jira_issue).to receive(:construct_params_for_http).with(:get_issue_attachments, issue_id).and_return(http_parameter)
    end

    it 'returns empty array if make_rest_call returns exception' do
      allow(jira_issue).to receive(:make_rest_call).with(http_parameter).and_return({ exception: true })
      expect(jira_issue.get_issue_attachments(issue_id, file_names)).to be_empty
    end

    it 'returns empty array if no attachments present' do
      res_data = { exception: false, json_data: { 'fields' => { 'attachment' => nil } } }
      allow(jira_issue).to receive(:make_rest_call).with(http_parameter).and_return(res_data)
      expect(jira_issue.get_issue_attachments(issue_id, file_names)).to be_empty
    end

    it 'returns empty array if attachments key missing' do
      res_data = { exception: false, json_data: { 'fields' => {} } }
      allow(jira_issue).to receive(:make_rest_call).with(http_parameter).and_return(res_data)
      expect(jira_issue.get_issue_attachments(issue_id, file_names)).to be_empty
    end

    it 'calls filter_attachments with all_attachments and file_names' do
      attachments = [
        { 'filename' => 'file1.txt', 'content' => 'url1', 'size' => 123, 'mimeType' => 'text/plain' },
        { 'filename' => 'file2.png', 'content' => 'url2', 'size' => 456, 'mimeType' => 'image/png' }
      ]
      res_data = { exception: false, json_data: { 'fields' => { 'attachment' => attachments } } }
      allow(jira_issue).to receive(:make_rest_call).with(http_parameter).and_return(res_data)
      expect(jira_issue).to receive(:filter_attachments).with(attachments, file_names).and_return([:filtered])
      expect(jira_issue.get_issue_attachments(issue_id, file_names)).to eq([:filtered])
    end
  end

  describe '#filter_attachments' do
    let(:file_names) { ['file1.txt', 'file2.png'] }
    let(:attachment1) { { 'filename' => 'file1.txt', 'content' => 'url1', 'size' => 123, 'mimeType' => 'text/plain' } }
    let(:attachment2) { { 'filename' => 'file2.png', 'content' => 'url2', 'size' => 456, 'mimeType' => 'image/png' } }
    let(:all_attachments) { [attachment1, attachment2] }

    before do
      allow(installed_app).to receive(:configs_username).and_return('user')
      allow(installed_app).to receive(:configsdecrypt_password).and_return('pass')
    end

    it 'returns filtered attachments with correct attributes' do
      file_obj1 = double('RemoteFile1')
      file_obj2 = double('RemoteFile2')
      expect(RemoteFile).to receive(:new).with('url1', 'user', 'pass', 'file1.txt').and_return(file_obj1)
      expect(RemoteFile).to receive(:new).with('url2', 'user', 'pass', 'file2.png').and_return(file_obj2)
      result = jira_issue.filter_attachments(all_attachments, file_names)
      expect(result).to eq([
        {
          content: file_obj1,
          content_file_name: 'file1.txt',
          content_file_size: 123,
          content_content_type: 'text/plain'
        },
        {
          content: file_obj2,
          content_file_name: 'file2.png',
          content_file_size: 456,
          content_content_type: 'image/png'
        }
      ])
    end

    it 'skips attachments not in file_names' do
      file_obj = double('RemoteFile')
      expect(RemoteFile).to receive(:new).once.and_return(file_obj)
      result = jira_issue.filter_attachments([attachment1], ['file1.txt'])
      expect(result.size).to eq(1)
      expect(result.first[:content_file_name]).to eq('file1.txt')
      expect(result.first[:content]).to eq(file_obj)
    end

    it 'skips and logs if RemoteFile raises error' do
      expect(RemoteFile).to receive(:new).with('url1', 'user', 'pass', 'file1.txt').and_raise(StandardError)
      expect(Rails.logger).to receive(:debug).with(/Error:: file1.txt/)
      result = jira_issue.filter_attachments([attachment1], ['file1.txt'])
      expect(result).to be_empty
    end

    it 'skips and logs if Timeout::Error is raised' do
      expect(RemoteFile).to receive(:new).and_raise(Timeout::Error)
      expect(Rails.logger).to receive(:debug).with(/Timeout::Error:: file1.txt/)
      result = jira_issue.filter_attachments([attachment1], ['file1.txt'])
      expect(result).to be_empty
    end

    it 'returns empty array if no matching filenames' do
      expect(RemoteFile).not_to receive(:new)
      result = jira_issue.filter_attachments([attachment1], ['notfound.txt'])
      expect(result).to be_empty
    end
  end

  describe '#add_attachment' do
    it 'handles attachments' do
      attachment = create_sample_attachment
      url = URI.parse("https://test-domain.atlassian.net/rest/api/2/issue/#{issue_id}/attachments")
      allow(CloudAdapter::Storage).to receive(:url_for).and_return('http://file')
      allow(URI).to receive(:open).and_return(StringIO.new('data'))
      req_double = double('req', basic_auth: nil)
      allow(req_double).to receive(:[]).and_return(nil)
      allow(req_double).to receive(:[]=) # Allow header assignment
      allow(Net::HTTP::Post::Multipart).to receive(:new).and_return(req_double)
      allow(Net::HTTP).to receive(:new).and_return(double('http', request: double))
      allow(Net::HTTP).to receive(:start).and_return(double('res', body: 'body'))
      expect { jira_issue.add_attachment({username: 'Test User', password: 'password'}, url, [attachment]) }.not_to raise_error
    end
  end

  describe '#push_existing_notes_to_jira' do
    let(:note1) { double('Note', attachments: [double], visible?: true) }
    let(:note2) { double('Note', attachments: [], visible?: true) }
    let(:notes_collection) { [note1, note2] }
    let(:notes_relation) { double('NotesRelation', exclude_source: notes_collection) }
    let(:local_issue_obj) { double('Ticket', id: 123, notes: double('Notes', visible: notes_relation), class: double(name: 'Helpdesk::Ticket')) }
    let(:obj_mapper) { double('Integrations::ObjectMapper') }
    let(:mapped_data) { 'mapped comment' }
    let(:inline_attachment_ids) { [1, 2] }
    let(:jira_key) { "INTEGRATIONS_JIRA_NOTIFY:#{@account.id}:#{local_issue_obj.id}:#{issue_id}" }

    before do
      allow(Integrations::ObjectMapper).to receive(:new).and_return(obj_mapper)
      allow(obj_mapper).to receive(:map_it).and_return(mapped_data)
      allow(obj_mapper).to receive(:instance_variable_get).with(:@inline_attachment_ids).and_return(inline_attachment_ids)
      allow(jira_issue).to receive(:get_attachments_string).and_return('attachments string')
      allow(jira_issue).to receive(:exclude_attachment?).and_return(false)
      allow(jira_issue).to receive(:construct_attachment_params)
      allow(jira_issue).to receive(:add_comment).and_return({})
      allow(Redis::RedisKeys).to receive(:INTEGRATIONS_JIRA_NOTIFICATION).and_return(jira_key)
      allow(jira_issue).to receive(:set_integ_redis_key)
    end

    it 'maps notes, adds attachments, comments, and sets redis key for each note' do
      expect(Integrations::ObjectMapper).to receive(:new).with(installed_app).and_return(obj_mapper)
      expect(obj_mapper).to receive(:map_it).twice.and_return(mapped_data)
      expect(jira_issue).to receive(:get_attachments_string).twice
      expect(jira_issue).to receive(:construct_attachment_params).twice
      expect(jira_issue).to receive(:add_comment).twice.with(issue_id, anything)
      expect(jira_issue).to receive(:set_integ_redis_key).twice.with(jira_key, 'true', 240)
      jira_issue.push_existing_notes_to_jira(issue_id, local_issue_obj)
    end

    it 'skips attachments and attachment string if exclude_attachment? returns true' do
      allow(jira_issue).to receive(:exclude_attachment?).and_return(true)
      expect(jira_issue).not_to receive(:get_attachments_string)
      expect(jira_issue).not_to receive(:construct_attachment_params)
      expect(jira_issue).to receive(:add_comment).twice
      jira_issue.push_existing_notes_to_jira(issue_id, local_issue_obj)
    end

    it 'handles non-Helpdesk::Ticket objects' do
      local_issue_obj = double('OtherObj', id: 456, notes: double('Notes', visible: notes_collection), class: double(name: 'OtherClass'))
      expect(obj_mapper).to receive(:map_it).twice
      expect(jira_issue).to receive(:add_comment).twice
      jira_issue.push_existing_notes_to_jira(issue_id, local_issue_obj)
    end

    it 'sets inline_attachment_ids from object mapper' do
      expect(obj_mapper).to receive(:instance_variable_get).with(:@inline_attachment_ids).and_return([99])
      expect(jira_issue).to receive(:construct_attachment_params).twice
      jira_issue.push_existing_notes_to_jira(issue_id, local_issue_obj)
    end
  end

  describe '#add_comment' do
    let(:local_issue_text) { 'A comment for Jira' }
    let(:req_data) { { body: local_issue_text } }
    let(:comment_data) { { rest_url: "rest/api/2/issue/#{issue_id}/comment", domain: 'https://test-domain.atlassian.net', method: 'post' } }
    let(:final_comment_data) { comment_data.merge(body: req_data.to_json) }
    let(:make_rest_call_result) { { json_data: { id: 123 } } }

    before do
      allow(jira_issue).to receive(:construct_params_for_http).with(:comment, issue_id).and_return(comment_data)
      allow(jira_issue).to receive(:make_rest_call).with(final_comment_data, nil).and_return(make_rest_call_result)
    end

    it 'constructs comment params and calls make_rest_call' do
      expect(jira_issue).to receive(:construct_params_for_http).with(:comment, issue_id).and_return(comment_data)
      expect(jira_issue).to receive(:make_rest_call).with(final_comment_data, nil).and_return(make_rest_call_result)
      expect(jira_issue.add_comment(issue_id, local_issue_text)).to eq(make_rest_call_result)
    end

    it 'returns the result from make_rest_call' do
      result = jira_issue.add_comment(issue_id, local_issue_text)
      expect(result).to eq(make_rest_call_result)
    end

    it 'handles nil local_issue_text' do
      expect(jira_issue).to receive(:make_rest_call).with(comment_data.merge(body: { body: nil }.to_json), nil)
      jira_issue.add_comment(issue_id, nil)
    end

    it 'handles empty string local_issue_text' do
      expect(jira_issue).to receive(:make_rest_call).with(comment_data.merge(body: { body: '' }.to_json), nil)
      jira_issue.add_comment(issue_id, '')
    end
  end

  describe '#delete' do
    it 'deletes and returns status' do
      params = {remote_integratable_id: issue_id}
      allow(jira_issue).to receive(:make_rest_call).and_return({})
      expect(jira_issue.delete(params)).to eq({status: :deleted})
    end

    it 'returns res_data if exception' do
      params = {remote_integratable_id: issue_id}
      allow(jira_issue).to receive(:make_rest_call).and_return({exception: true})
      expect(jira_issue.delete(params)).to eq({exception: true})
    end
  end

  describe '#delete_custom_field' do
    it 'sets customFieldId to nil and saves' do
      expect(installed_app).to receive(:save!)
      jira_issue.delete_custom_field
    end
  end

  describe '#authenticate' do
    let(:username) { 'jira_user' }
    let(:password) { 'jira_pass' }
    let(:domain) { 'https://test-domain.atlassian.net' }
    let(:expected_body) { { username: username, password: password }.to_json }
    let(:expected_params) do
      {
        rest_url: 'rest/auth/1/session',
        domain: domain,
        method: 'post',
        body: expected_body
      }
    end
    let(:rest_call_result) { { json_data: { 'session' => { 'name' => 'JSESSIONID', 'value' => 'abc123' } } } }

    before do
      allow(jira_issue).to receive(:make_rest_call).and_return(rest_call_result)
      allow(installed_app).to receive(:configs_username).and_return(username)
      allow(installed_app).to receive(:configsdecrypt_password).and_return(password)
      allow(installed_app).to receive(:configs_domain).and_return(domain)
    end

    it 'constructs the correct params and calls make_rest_call' do
      expect(jira_issue).to receive(:make_rest_call).with(expected_params)
      jira_issue.authenticate
    end

    it 'returns the result from make_rest_call' do
      allow(jira_issue).to receive(:make_rest_call).with(expected_params).and_return(rest_call_result)
      expect(jira_issue.authenticate).to eq(rest_call_result)
    end
  end

  describe '#get_jira_status' do
    it 'returns empty array if exception' do
      allow(jira_issue).to receive(:make_rest_call).and_return({exception: true})
      expect(jira_issue.get_jira_status({})).to be_empty
    end

    it 'returns json_data if no exception' do
      allow(jira_issue).to receive(:make_rest_call).and_return({json_data: [{id: 1}]})
      expect(jira_issue.get_jira_status({})).to eq([{id: 1}])
    end
  end

  describe '#create_description' do
    let(:base_desc) { 'Freshservice Ticket 123' }

    before do
      allow(jira_issue).to receive(:resolve_inline_attachments).and_return('inline text')
    end

    it 'returns description with inline text if present' do
      local_issue_obj = double('LocalIssue', description_html: '<p>desc</p>')
      allow(jira_issue).to receive(:resolve_inline_attachments).with('<p>desc</p>').and_return('inline text')
      result = jira_issue.send(:create_description, local_issue_obj, base_desc)
      expect(result).to eq({
        fields: {
          description: "#{base_desc}. inline text"
        }
      })
    end

    it 'returns description with only base_desc if inline text is blank' do
      local_issue_obj = double('LocalIssue', description_html: '<p>desc</p>')
      allow(jira_issue).to receive(:resolve_inline_attachments).with('<p>desc</p>').and_return(nil)
      result = jira_issue.send(:create_description, local_issue_obj, base_desc)
      expect(result).to eq({
        fields: {
          description: base_desc
        }
      })
    end

    it 'returns description with only base_desc if inline text is empty string' do
      local_issue_obj = double('LocalIssue', description_html: '<p>desc</p>')
      allow(jira_issue).to receive(:resolve_inline_attachments).with('<p>desc</p>').and_return('')
      result = jira_issue.send(:create_description, local_issue_obj, base_desc)
      expect(result).to eq({
        fields: {
          description: base_desc
        }
      })
    end
  end

  describe '#modify_inline_text' do
    it 'replaces the image string with the formatted attachment name' do
      text = 'Here is an image: <img src="cid:image001.png@01D3C8A0.1A2B3C40">'
      image = '<img src="cid:image001.png@01D3C8A0.1A2B3C40">'
      attachment_name = 'screenshot.png'
      result = jira_issue.send(:modify_inline_text, text, image, attachment_name)
      expect(result).to eq('Here is an image:  !screenshot.png! ')
    end
  end

  describe '#getCustomFieldDetails' do
    it 'returns custom field details if found' do
      allow(jira_issue).to receive(:make_rest_call).and_return({json_data: [{'name' => 'Freshservice Tickets', 'id' => 'cfid'}]})
      expect(jira_issue.send(:getCustomFieldDetails)).to eq({customFieldId: 'cfid', customFieldName: 'Freshservice Tickets'})
    end

    it 'returns empty hash if not found' do
      allow(jira_issue).to receive(:make_rest_call).and_return({json_data: [{'name' => 'Other', 'id' => 'cfid'}]})
      expect(jira_issue.send(:getCustomFieldDetails)).to be_empty
    end

    it 'returns empty hash if exception' do
      allow(jira_issue).to receive(:make_rest_call).and_return({exception: true})
      expect(jira_issue.send(:getCustomFieldDetails)).to be_empty
    end
  end

  describe '#customFieldChecker' do
    it 'returns custom field args if present' do
      allow(installed_app).to receive(:configs_customFieldId).and_return('cfid')
      allow(installed_app).to receive(:configs_customFieldName).and_return('cfname')
      expect(jira_issue.send(:customFieldChecker)).to eq({customFieldId: 'cfid', customFieldName: 'cfname'})
    end

    it 'calls populate_custom_field if not present' do
      allow(installed_app).to receive(:configs_customFieldId).and_return(nil)
      expect(jira_issue).to receive(:populate_custom_field)
      jira_issue.send(:customFieldChecker)
    end
  end

  describe '#populate_custom_field' do
    it 'sets and returns custom field args if found' do
      allow(jira_issue).to receive(:getCustomFieldDetails).and_return({customFieldId: 'cfid', customFieldName: 'cfname'})
      allow(installed_app).to receive(:save!)
      expect(jira_issue.send(:populate_custom_field)).to eq({customFieldId: 'cfid', customFieldName: 'cfname'})
    end

    it 'returns empty hash if not found' do
      allow(jira_issue).to receive(:getCustomFieldDetails).and_return({})
      expect(jira_issue.send(:populate_custom_field)).to eq({})
    end
  end

  describe '#customField_update_as_comment' do
    let(:local_integratable_id) { 123 }
    let(:remote_integratable_id) { issue_id }
    let(:localIssue_data) { 'Some local issue data' }
    let(:jira_key) { "INTEGRATIONS_JIRA_NOTIFY:#{@account.id}:#{local_integratable_id}:#{remote_integratable_id}" }
    let(:comment_data) { "Freshservice issue linked to Jira:\n #{localIssue_data}\n" }
    let(:add_comment_result) { { success: true } }

    before do
      allow(Redis::RedisKeys).to receive(:INTEGRATIONS_JIRA_NOTIFICATION).and_return(jira_key)
      allow(jira_issue).to receive(:set_integ_redis_key)
      allow(jira_issue).to receive(:remove_integ_redis_key)
    end

    it 'sets redis key, adds comment, and returns result when no exception' do
      expect(jira_issue).to receive(:set_integ_redis_key).with(jira_key, 'true', 240)
      expect(jira_issue).to receive(:add_comment).with(remote_integratable_id, comment_data).and_return(add_comment_result)
      expect(jira_issue).not_to receive(:remove_integ_redis_key)
      result = jira_issue.send(:customField_update_as_comment, @account.id, local_integratable_id, remote_integratable_id, localIssue_data)
      expect(result).to eq(add_comment_result)
    end

    it 'removes redis key if add_comment returns exception' do
      exception_result = { exception: true }
      expect(jira_issue).to receive(:set_integ_redis_key).with(jira_key, 'true', 240)
      expect(jira_issue).to receive(:add_comment).with(remote_integratable_id, comment_data).and_return(exception_result)
      expect(jira_issue).to receive(:remove_integ_redis_key).with(jira_key)
      result = jira_issue.send(:customField_update_as_comment, @account.id, local_integratable_id, remote_integratable_id, localIssue_data)
      expect(result).to eq(exception_result)
    end

    it 'uses correct comment format with app_name from AppConfig' do
      expect(jira_issue).to receive(:add_comment) do |_, comment|
        expect(comment).to include('Freshservice issue linked to Jira')
        expect(comment).to include(localIssue_data)
        { success: true }
      end
      jira_issue.send(:customField_update_as_comment, @account.id, local_integratable_id, remote_integratable_id, localIssue_data)
    end
  end

  describe '#update_status' do
    let(:new_status) { 'Done' }

    before do
      allow(jira_issue).to receive(:jira_current_status).with(issue_id).and_return(current_status)
      allow(jira_issue).to receive(:get_available_status).with(issue_id).and_return(ava_actions)
      allow(jira_issue).to receive(:progress_work_flow_action).and_return(:progressed)
      allow(Rails.logger).to receive(:error)
    end

    context 'when current status matches new_status' do
      let(:current_status) { 'Done' }
      let(:ava_actions) { { 'transitions' => [] } }

      it 'returns exception: true' do
        expect(jira_issue.update_status(issue_id, new_status)).to eq({ exception: true })
      end
    end

    context 'when available actions include the new status' do
      let(:current_status) { 'To Do' }
      let(:ava_actions) do
        {
          'transitions' => [
            { 'id' => '1', 'to' => { 'name' => 'In Progress' } },
            { 'id' => '1', 'to' => { 'name' => 'Done' } }
          ]
        }
      end

      it 'calls progress_work_flow_action and returns its result' do
        expect(jira_issue).to receive(:progress_work_flow_action).with(issue_id, '1').and_return(:progressed)
        expect(jira_issue.update_status(issue_id, new_status)).to eq(:progressed)
      end
    end

    context 'when available actions does not include the new status' do
      let(:current_status) { 'To Do' }
      let(:ava_actions) do
        {
          'transitions' => [
            { 'id' => '1', 'to' => { 'name' => 'In Progress' } }
          ]
        }
      end

      it 'logs an error and returns exception: true' do
        expect(Rails.logger).to receive(:error).with(/JIRA Issue not updated/)
        expect(jira_issue.update_status(issue_id, new_status)).to eq({ exception: true })
      end
    end

    context 'when get_available_status returns nil' do
      let(:current_status) { 'To Do' }
      let(:ava_actions) { nil }

      it 'logs an error and returns exception: true' do
        expect(Rails.logger).to receive(:error).with(/JIRA Issue not updated/)
        expect(jira_issue.update_status(issue_id, new_status)).to eq({ exception: true })
      end
    end
  end

  describe '#jira_current_status' do
    it 'returns the status name if no exception' do
      res_data = { exception: false, json_data: { 'fields' => { 'status' => { 'name' => 'In Progress' } } } }
      expect(jira_issue).to receive(:construct_params_for_http).with(:current_status, issue_id).and_return(:params)
      expect(jira_issue).to receive(:make_rest_call).with(:params, nil).and_return(res_data)
      expect(jira_issue.send(:jira_current_status, issue_id)).to eq('In Progress')
    end

    it 'returns false if exception is true' do
      res_data = { exception: true }
      expect(jira_issue).to receive(:construct_params_for_http).with(:current_status, issue_id).and_return(:params)
      expect(jira_issue).to receive(:make_rest_call).with(:params, nil).and_return(res_data)
      expect(jira_issue.send(:jira_current_status, issue_id)).to eq(false)
    end
  end

  describe '#get_available_status' do
    it 'returns json_data if no exception' do
      res_data = { exception: false, json_data: { 'transitions' => [{ 'id' => '1', 'to' => { 'name' => 'Done' } }] } }
      expect(jira_issue).to receive(:construct_params_for_http).with(:get_transitions, issue_id).and_return(:params)
      expect(jira_issue).to receive(:make_rest_call).with(:params, nil).and_return(res_data)
      expect(jira_issue.send(:get_available_status, issue_id)).to eq(res_data[:json_data])
    end

    it 'returns false if exception is true' do
      res_data = { exception: true }
      expect(jira_issue).to receive(:construct_params_for_http).with(:get_transitions, issue_id).and_return(:params)
      expect(jira_issue).to receive(:make_rest_call).with(:params, nil).and_return(res_data)
      expect(jira_issue.send(:get_available_status, issue_id)).to eq(false)
    end
  end

  describe '#progress_work_flow_action' do
    let(:action_id) { '21' }
    let(:progress_work_flow_data) do
      {
        rest_url: "rest/api/2/issue/#{issue_id}/transitions",
        domain: 'https://test-domain.atlassian.net',
        method: 'post'
      }
    end
    let(:req_data) { { 'transition' => { 'id' => action_id } } }
    let(:final_data) { progress_work_flow_data.merge(body: req_data.to_json) }
    let(:make_rest_call_result) { { json_data: { success: true } } }

    before do
      allow(jira_issue).to receive(:construct_params_for_http).with(:put_transitions, issue_id).and_return(progress_work_flow_data)
      allow(jira_issue).to receive(:make_rest_call).with(final_data, nil).and_return(make_rest_call_result)
    end

    it 'constructs params and calls make_rest_call with correct data' do
      expect(jira_issue).to receive(:construct_params_for_http).with(:put_transitions, issue_id).and_return(progress_work_flow_data)
      expect(jira_issue).to receive(:make_rest_call).with(final_data, nil).and_return(make_rest_call_result)
      expect(jira_issue.send(:progress_work_flow_action, issue_id, action_id)).to eq(make_rest_call_result)
    end
  end
end
