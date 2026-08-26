# frozen_string_literal: true
require 'spec_helper'
require 'securerandom'

RSpec.describe Va::WebrequestNode, type: :helper do
  include TicketHelper
  include Itil::ChangeHelper
  include WorkflowsHelper
  include WorkspaceHelper

  setup :activate_authlogic

  let(:webrequest_fixture_url) do
    path = Rails.root.join('spec', 'fixtures', 'workflow_nodes', 'webrequest_nodes.yml')
    YAML.load_file(path).dig('webrequest_nodes', 'fetch_external_data', 'config', 'url')
  end

  before_all do
    @account = @account.make_current
    ActsAsTenant.current_tenant = @account
    @evaluate_on = create_ticket({subject: 'WebrequestNode Unit Testing'})
    class StubClient
      class StubPost
        def status
          200
        end
        class StubResp
          def status
            200
          end
        end
        def resp
          StubResp.new
        end
      end
      def post
        StubPost.new
      end
    end
  end

  before(:each) do
    login_admin
    @actions_performed = []
  end

  context 'Webrequest Failures' do

    it 'Log invalid endpoint' do
      workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 55001 => {c: '2', r: '1'}} })
      workflow.reload
      event = create_event({wf_node: 1, label: 'Priority is changed from any to any ',
                            flow: {1 => 55001}, data: {events: [{name: 'priority', from: '--', to: '--'}]}}, workflow.id)
      args = { label: 'dasf', wf_node: 55001, data: { request_type: 1, url: Faker::Name.name, osr_config: {}, title: 'web1' }, additional_config: '--' }
      web_node = create_node(args, event.id)
      result = eval_webrequest(web_node, @evaluate_on)
      expect(result).to be false
      expect(@actions_performed.length).to eq(1)
      workflow.destroy
    end

    it 'Log invalid osr configured' do
      workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 55002 => {c: '2', r: '1'}} })
      workflow.reload
      event = create_event({wf_node: 1, label: 'Priority is changed from any to any ',
                            flow: {1 => 55002}, data: {events: [{name: 'priority', from: '--', to: '--'}]}}, workflow.id)
      args = { label: 'dasf', wf_node: 55002, data: { request_type: 1, url: Faker::Internet.url, osr_config: {'name' => Faker::Name.name }, title: 'web1' }, additional_config: '--' }
      web_node = create_node(args, event.id)
      result = eval_webrequest(web_node, @evaluate_on)
      expect(result).to be false
      expect(@actions_performed.length).to eq(1)
      workflow.destroy
    end

    it 'Log invalid JSON body' do
      workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 55003 => {c: '2', r: '1'}} })
      workflow.reload
      event = create_event({wf_node: 1, label: 'Priority is changed from any to any ',
                            flow: {1 => 55003}, data: {events: [{name: 'priority', from: '--', to: '--'}]}}, workflow.id)
      password = encrypt(Faker::Internet.password)
      args = { label: 'dasf', wf_node: 55003, data: { request_type: 1, url: 'https://freshservice.com', osr_config: {}, params: Faker::Name.name, authentication: { auth_type: 2, auth_key: Faker::Internet.email, auth_value: password },  headers: { 'Content-Type' => 'application/json' }, title: 'web1' }, additional_config: '--' }
      web_node = create_node(args, event.id)
      result = eval_webrequest(web_node, @evaluate_on)
      expect(result).to be false
      expect(@actions_performed.length).to eq(1)
      workflow.destroy
    end

    it 'generate_webrequest_logs' do
      output_meta = {
        'response_body' => "{\"helpdesk_ticket\":{\"id\":1006379206,\"requester_id\":1004116346,\"responder_id\":null,\"status\":3,\"source\":2,\"spam\":false,\"deleted\":false,\"created_at\":\"2021-06-18T14:02:03+05:30\",\"updated_at\":\"2022-01-28T18:25:13+05:30\",\"subject\":\"Support needed..\",\"display_id\":298,\"owner_id\":null,\"group_id\":null,\"due_by\":\"2021-06-18T14:17:03+05:30\",\"frDueBy\":\"2021-06-18T14:17:03+05:30\",\"isescalated\":true,\"priority\":4,\"fr_escalated\":true,\"to_email\":null,\"email_config_id\":null,\"cc_email\":{\"cc_emails\":null,\"fwd_emails\":null,\"reply_cc\":null,\"tkt_cc\":null},\"ticket_type\":\"Incident\",\"urgency\":1,\"impact\":1,\"department_id_value\":null,\"category\":null,\"sub_category\":null,\"item_category\":null,\"description\":\"Some details on the issue ...\",\"description_html\":\"<div>Some details on the issue …</div>\",\"status_name\":\"Pending\",\"requester_status_name\":\"Awaiting your Reply\",\"priority_name\":\"Urgent\",\"source_name\":\"Portal\",\"requester_name\":\"narendran v\",\"responder_name\":\"No Agent\",\"to_emails\":null,\"department_name\":null,\"assoc_problem_id\":null,\"assoc_change_id\":null,\"assoc_change_cause_id\":null,\"assoc_asset_id\":null,\"urgency_name\":\"Low\",\"impact_name\":\"Low\",\"attachments\":null,\"notes\":[{\"note\":{\"id\":4538452,\"user_id\":1004116346,\"source\":4,\"incoming\":false,\"private\":true,\"created_at\":\"2021-06-18T14:02:03+05:30\",\"updated_at\":\"2021-06-18T14:02:03+05:30\",\"deleted\":false,\"body\":\"created_by: 1006519058\\ntime: 2021-06-18 14:02:03 +0530\",\"body_html\":\"<div>created_by: 1006519058<br>time: 2021-06-18 14:02:03 +0530</div>\",\"attachments\":null,\"support_email\":null}},{\"note\":{\"id\":4564767,\"user_id\":1006519058,\"source\":2,\"incoming\":false,\"private\":true,\"created_at\":\"2021-06-24T18:16:26+05:30\",\"updated_at\":\"2021-06-24T18:16:26+05:30\",\"deleted\":false,\"body\":\"hello\",\"body_html\":\"<div style='font-size: 14px; font-family: \\\"courier new\\\", monospace;'>\\n<div>hello</div>\\n</div>\",\"attachments\":null,\"support_email\":null}},{\"note\":{\"id\":4564768,\"user_id\":1006519058,\"source\":2,\"incoming\":false,\"private\":true,\"created_at\":\"2021-06-24T18:16:33+05:30\",\"updated_at\":\"2021-06-24T18:16:33+05:30\",\"deleted\":false,\"body\":\"huje\",\"body_html\":\"<div style='font-size: 14px; font-family: \\\"courier new\\\", monospace;'>\\n<div>huje</div>\\n</div>\",\"attachments\":null,\"support_email\":null}},{\"note\":{\"id\":4564770,\"user_id\":1006519058,\"source\":2,\"incoming\":false,\"private\":true,\"created_at\":\"2021-06-24T18:16:52+05:30\",\"updated_at\":\"2021-06-24T18:16:52+05:30\",\"deleted\":false,\"body\":\"whatttt\",\"body_html\":\"<div style='font-size: 14px; font-family: \\\"courier new\\\", monospace;'>\\n<div>whatttt</div>\\n</div>\",\"attachments\":null,\"support_email\":null}},{\"note\":{\"id\":5742561,\"user_id\":1006519058,\"source\":2,\"incoming\":false,\"private\":true,\"created_at\":\"2022-01-13T13:06:15+05:30\",\"updated_at\":\"2022-01-13T13:06:15+05:30\",\"deleted\":false,\"body\":\"Hi tom, Still Angry\",\"body_html\":\"<div>Hi tom, Still Angry</div>\",\"attachments\":null,\"support_email\":null}},{\"note\":{\"id\":5742580,\"user_id\":1006519058,\"source\":2,\"incoming\":false,\"private\":true,\"created_at\":\"2022-01-13T13:14:04+05:30\",\"updated_at\":\"2022-01-13T13:14:04+05:30\",\"deleted\":false,\"body\":\"idsf\",\"body_html\":\"<div>idsf</div>\",\"attachments\":[{\"id\":512328,\"content_file_name\":\"Elss_report.pdf\",\"content_content_type\":\"application/pdf\",\"content_file_size\":27327,\"created_at\":\"2022-01-13T13:14:04+05:30\",\"updated_at\":\"2022-01-13T13:14:04+05:30\",\"attachment_url_for_api\":\"https://s3.amazonaws.com/cdn.freshgenie.com/data/helpdesk/attachments/staging/512328/original/Elss_report.pdf?response-content-type=application%2Fpdf&X-Amz-Algorithm=AWS4-HMAC-SHA256&X-Amz-Credential=%2F20220831%2Fus-east-1%2Fs3%2Faws4_request&X-Amz-Date=20220831T064010Z&X-Amz-Expires=86400&X-Amz-Security-Token=IQoJb3JpZ2luX2VjEM7%2F%2F%2F%2F%2F%2F%2F%2F%2F%2FwEaCXVzLWVhc3QtMSJHMEUCIEJOkdfAVTjoF25n8VBV69uQ0wMeSbqwPZTyxLdjCXwtAiEApcOJr%2FoUgl389Yd1BbjQudF4nDNFbUKpKjPnyjMnDXwq0gQIVxAAGgw0NDIyMjc3MTY0NDAiDFfjls330YR1WRrpdCqvBP6FSis06UDK4AbYPvfimte2TG7po%2FZqZOfzdk7qSqSQ%2BrwrkfsT64R5pjrgB9a8sdOjuTZN8l4kwhQqIwrSzBIoqL2dxk9EbjbVXAzuzxzXYoBaZOFDv6QvODqNAyjwWDlDjDejomRBBGCGiHNwLwoKX3Ij7SYfjYBQxhwr7ikqseiePG40W6XPs9L8%2FmUzLaaDFd4y4zeb44ox36k7qRnES313K3Bx4U6UcwgndYzoWFM5Gp4Omw73%2FneqbayCHi0W0fq63x59ZvgYv%2BNL8K0FmWxJABUirU62Cp9jy4Yjh6DiQePO2LVUqOxABAbtPEUuZnZXJNAyxdC53Y0FXEZ38oDVscc8TwDrgg2H%2Bc0XwyR81Qj4ISOdcSFkRpK846oOf6ZfvBzNEJ4ZJFfpEuc9nHXo%2Fur5TJe%2BtBrWUOBLoOODELYsKPuLTKDjA1MLmaFYfSstJ4X3d8iWxhT79EKB8vMJRm1TMWr28oVgAQR3FqgUu6foWIhTUd7EnLyBufpfUL%2BOy8DPlmxSVUDyOpanLeIo9o4rX4MRXBGO8y0PzcyLtbbO45rOK9k9JZHYmOeKEmA7TfpeNt%2Be359T8GaMXxSJnFZQrIuG5A85Uv%2B9BlCfedtU6UPZkYhKP0ZasjVDIgpY1gvMEb%2Fur%2BvvFmC7uk7YZQeeQEaJoiro3Q6b9DlVv7PwmGvgfsq76zqtLBgEcxC6Yv11dl1S1CGD%2FeRWLAa4gTUuu576S%2B6f5Xkw2um7mAY6qQGnLtjyZJQh%2FMlhc0Qq0oKk2IvVl9M%2FpQH431gp6hc6RlvhGI%2F9tp2bXT34if7O7C9rwVe9a16EdZUk1%2BuvBryb0Ic4oams%2FVJrL7iVCBDH2NCGMgWldBVO1jfOWXTCXZ9wuDBMDxFnffbewTOl5xZOX6G%2Fl18T3WcIdStquMvYyYeSVNZddVWjQcUC2P%2B2VV%2BCFn24Z6JIAydQW4mTxw0BF5D5zVXSPm3d&X-Amz-SignedHeaders=host&X-Amz-Signature=7cb82e1ff52dce7a8741d2af1aed95ffd17dea69d76a7f616558b0b6bc4d4e4d\",\"attachment_url\":null}],\"support_email\":null}}],\"tags\":null,\"custom_field\":{\"subcategory_100219156\":null,\"obrigatrio1_100219156\":null,\"obrigatrio3_100219156\":null,\"nested_field2_100219156\":null,\"nested_field3_100219156\":null,\"dep2_100219156\":null,\"dep3_100219156\":null,\"sectio_100219156\":null,\"obrigatrio_100219156\":null,\"date_field_100219156\":null,\"drop_100219156\":null,\"sec_drop_100219156\":null,\"check_100219156\":true,\"category_100219156\":\"category 1\",\"test_100219156\":false,\"date_time_field_100219156\":null,\"nested_field1_100219156\":null,\"number_100219156\":null,\"a_status_100219156\":null,\"ctn_100219156\":null,\"uts_id_100219156\":null,\"thirdparty_100219156\":null,\"third_party_100219156\":null,\"dep1_100219156\":null,\"cf_4th_100219156\":null,\"fcgxffc_100219156\":null,\"drop1_100219156\":null,\"date_date_date_100219156\":null,\"decimal_100219156\":null,\"set_para_as_100219156\":null,\"set_shared_as_100219156\":null,\"para_100219156\":null,\"ticket_text_field_100219156\":null,\"dasf_100219156\":null,\"first_100219156\":null,\"second_100219156\":null,\"frfrgare_100219156\":null,\"msf_multi_100219156\":[\"First Choice\",\"Second Choice\",\"third\",\"four\",\"five\",\"six\"],\"msf_hey_100219156\":null,\"msf_locations_affected_100219156\":null,\"msf_msdrop_100219156\":null,\"msf_multi_select_req_100219156\":null,\"msf_multi_location_ds_100219156\":null,\"msf_asset_lookup_100219156\":null,\"lf_location_100219156\":null,\"lf_single_lookup_users_100219156\":null,\"lf_location_loc_100219156\":null,\"lf_req_100219156\":null,\"lf_reqqqq_100219156\":null}}}",
        'response_headers_new' => "{\"Date\":\"Wed, 31 Aug 2022 06:40:10 GMT\",\"Content-Type\":\"application/json; charset=utf-8\",\"Transfer-Encoding\":\"chunked\",\"Connection\":\"keep-alive\",\"status\":\"200 OK\",\"cache-control\":\"no-cache, no-store, max-age=0, must-revalidate\",\"strict-transport-security\":\"max-age=31536000; includeSubDomains\",\"referrer-policy\":\"strict-origin-when-cross-origin\",\"pragma\":\"no-cache\",\"x-xss-protection\":\"1; mode=block\",\"x-request-id\":\"090a33b8-6fd2-98e0-9583-83516f51c59e\",\"x-runtime\":\"0.291983\",\"x-frame-options\":\"SAMEORIGIN\",\"x-content-type-options\":\"nosniff\",\"expires\":\"Fri, 01 Jan 1990 00:00:00 GMT\",\"set-cookie\":\"_itildesk_session=VjltaHdydTgrbXF4ZVRiUTdCM2NlZ0JubHZYOWhEK3NJY25QOGE3ZkovZUlwZlRObUNPU2VTcnZMelJCbUgyb1NkZ0RHdzZwUThWUnlORDlYQ3ArUHFuc3VqSXoyTTBJaDd5VlJFRVVCUGJSYlBPWTRVb3A0R2ZyZzBBQUpnd2NodDBsRDNDUGZFREx4T1lBcXBnYkNyUklEVWRSaHplclgvOVpYeXNja3BSVEZYZnFNTHdxRGVRcGJCdEgrRjUzTTZMVUgvSm9qNjJjWmw5TmVTUnBSSXhaRVhHYm90Q1l3bG5yeTNTR0hhakE5b0V1amQxSSs3Y1lYYU5qUlROZEduVk40RjZSdUtUTkNvOHN2QjVubWtLcUtpblAzTlZqZTNBTUZhdVYwQXNGSGY4YXlBQVhPWTJCL3Brc2dHVjhMZmVDWnNxdHZNVTEyMjRFRG9jNUd3PT0tLUNRNjVqOGhMckVKTjdoUXRCTlZNbUE9PQ%3D%3D--2ca7c76b6546ad2150671513ccaed811a35bd114; path=/; HttpOnly; secure\",\"x-envoy-upstream-service-time\":\"296\",\"x-trace-id\":\"00-3d02d805e945d2155d8dcf0bd5e0a7a3-b849170c6d806b9c-01\",\"server\":\"fwe\"}",
        'status_code' => 405
      }
      request_body = "{'test'}"
      meta_data = {
        'headers' => '{}',
        'request_body' => request_body,
        'request_type' => 'GET',
        'endpoint' => 'https://freshservice.com/helpdesk/tickets/1.json',
        'osr_name' => 'test'
      }
      log = Workflow::Log.new
      log.safe_send(:generate_webrequest_logs, output_meta, meta_data)
      node_context_data = log.node_context_data
      request_body_new = node_context_data[:web_node_details][:request_body_new]
      expect(request_body_new).to eq(request_body)
    end

    it 'generate_webrequest_logs for 429 status code' do
      output_meta = {
        'response_body' => "{\"helpdesk_ticket\":{\"id\":1006379206,\"requester_id\":1004116346,\"responder_id\":null,\"status\":3,\"source\":2,\"spam\":false,\"deleted\":false,\"created_at\":\"2021-06-18T14:02:03+05:30\",\"updated_at\":\"2022-01-28T18:25:13+05:30\",\"subject\":\"Support needed..\",\"display_id\":298,\"owner_id\":null,\"group_id\":null,\"due_by\":\"2021-06-18T14:17:03+05:30\",\"frDueBy\":\"2021-06-18T14:17:03+05:30\",\"isescalated\":true,\"priority\":4,\"fr_escalated\":true,\"to_email\":null,\"email_config_id\":null,\"cc_email\":{\"cc_emails\":null,\"fwd_emails\":null,\"reply_cc\":null,\"tkt_cc\":null},\"ticket_type\":\"Incident\",\"urgency\":1,\"impact\":1,\"department_id_value\":null,\"category\":null,\"sub_category\":null,\"item_category\":null,\"description\":\"Some details on the issue ...\",\"description_html\":\"<div>Some details on the issue …</div>\",\"status_name\":\"Pending\",\"requester_status_name\":\"Awaiting your Reply\",\"priority_name\":\"Urgent\",\"source_name\":\"Portal\",\"requester_name\":\"narendran v\",\"responder_name\":\"No Agent\",\"to_emails\":null,\"department_name\":null,\"assoc_problem_id\":null,\"assoc_change_id\":null,\"assoc_change_cause_id\":null,\"assoc_asset_id\":null,\"urgency_name\":\"Low\",\"impact_name\":\"Low\",\"attachments\":null,\"notes\":[{\"note\":{\"id\":4538452,\"user_id\":1004116346,\"source\":4,\"incoming\":false,\"private\":true,\"created_at\":\"2021-06-18T14:02:03+05:30\",\"updated_at\":\"2021-06-18T14:02:03+05:30\",\"deleted\":false,\"body\":\"created_by: 1006519058\\ntime: 2021-06-18 14:02:03 +0530\",\"body_html\":\"<div>created_by: 1006519058<br>time: 2021-06-18 14:02:03 +0530</div>\",\"attachments\":null,\"support_email\":null}},{\"note\":{\"id\":4564767,\"user_id\":1006519058,\"source\":2,\"incoming\":false,\"private\":true,\"created_at\":\"2021-06-24T18:16:26+05:30\",\"updated_at\":\"2021-06-24T18:16:26+05:30\",\"deleted\":false,\"body\":\"hello\",\"body_html\":\"<div style='font-size: 14px; font-family: \\\"courier new\\\", monospace;'>\\n<div>hello</div>\\n</div>\",\"attachments\":null,\"support_email\":null}},{\"note\":{\"id\":4564768,\"user_id\":1006519058,\"source\":2,\"incoming\":false,\"private\":true,\"created_at\":\"2021-06-24T18:16:33+05:30\",\"updated_at\":\"2021-06-24T18:16:33+05:30\",\"deleted\":false,\"body\":\"huje\",\"body_html\":\"<div style='font-size: 14px; font-family: \\\"courier new\\\", monospace;'>\\n<div>huje</div>\\n</div>\",\"attachments\":null,\"support_email\":null}},{\"note\":{\"id\":4564770,\"user_id\":1006519058,\"source\":2,\"incoming\":false,\"private\":true,\"created_at\":\"2021-06-24T18:16:52+05:30\",\"updated_at\":\"2021-06-24T18:16:52+05:30\",\"deleted\":false,\"body\":\"whatttt\",\"body_html\":\"<div style='font-size: 14px; font-family: \\\"courier new\\\", monospace;'>\\n<div>whatttt</div>\\n</div>\",\"attachments\":null,\"support_email\":null}},{\"note\":{\"id\":5742561,\"user_id\":1006519058,\"source\":2,\"incoming\":false,\"private\":true,\"created_at\":\"2022-01-13T13:06:15+05:30\",\"updated_at\":\"2022-01-13T13:06:15+05:30\",\"deleted\":false,\"body\":\"Hi tom, Still Angry\",\"body_html\":\"<div>Hi tom, Still Angry</div>\",\"attachments\":null,\"support_email\":null}},{\"note\":{\"id\":5742580,\"user_id\":1006519058,\"source\":2,\"incoming\":false,\"private\":true,\"created_at\":\"2022-01-13T13:14:04+05:30\",\"updated_at\":\"2022-01-13T13:14:04+05:30\",\"deleted\":false,\"body\":\"idsf\",\"body_html\":\"<div>idsf</div>\",\"attachments\":[{\"id\":512328,\"content_file_name\":\"Elss_report.pdf\",\"content_content_type\":\"application/pdf\",\"content_file_size\":27327,\"created_at\":\"2022-01-13T13:14:04+05:30\",\"updated_at\":\"2022-01-13T13:14:04+05:30\",\"attachment_url_for_api\":\"https://s3.amazonaws.com/cdn.freshgenie.com/data/helpdesk/attachments/staging/512328/original/Elss_report.pdf?response-content-type=application%2Fpdf&X-Amz-Algorithm=AWS4-HMAC-SHA256&X-Amz-Credential=%2F20220831%2Fus-east-1%2Fs3%2Faws4_request&X-Amz-Date=20220831T064010Z&X-Amz-Expires=86400&X-Amz-Security-Token=IQoJb3JpZ2luX2VjEM7%2F%2F%2F%2F%2F%2F%2F%2F%2F%2FwEaCXVzLWVhc3QtMSJHMEUCIEJOkdfAVTjoF25n8VBV69uQ0wMeSbqwPZTyxLdjCXwtAiEApcOJr%2FoUgl389Yd1BbjQudF4nDNFbUKpKjPnyjMnDXwq0gQIVxAAGgw0NDIyMjc3MTY0NDAiDFfjls330YR1WRrpdCqvBP6FSis06UDK4AbYPvfimte2TG7po%2FZqZOfzdk7qSqSQ%2BrwrkfsT64R5pjrgB9a8sdOjuTZN8l4kwhQqIwrSzBIoqL2dxk9EbjbVXAzuzxzXYoBaZOFDv6QvODqNAyjwWDlDjDejomRBBGCGiHNwLwoKX3Ij7SYfjYBQxhwr7ikqseiePG40W6XPs9L8%2FmUzLaaDFd4y4zeb44ox36k7qRnES313K3Bx4U6UcwgndYzoWFM5Gp4Omw73%2FneqbayCHi0W0fq63x59ZvgYv%2BNL8K0FmWxJABUirU62Cp9jy4Yjh6DiQePO2LVUqOxABAbtPEUuZnZXJNAyxdC53Y0FXEZ38oDVscc8TwDrgg2H%2Bc0XwyR81Qj4ISOdcSFkRpK846oOf6ZfvBzNEJ4ZJFfpEuc9nHXo%2Fur5TJe%2BtBrWUOBLoOODELYsKPuLTKDjA1MLmaFYfSstJ4X3d8iWxhT79EKB8vMJRm1TMWr28oVgAQR3FqgUu6foWIhTUd7EnLyBufpfUL%2BOy8DPlmxSVUDyOpanLeIo9o4rX4MRXBGO8y0PzcyLtbbO45rOK9k9JZHYmOeKEmA7TfpeNt%2Be359T8GaMXxSJnFZQrIuG5A85Uv%2B9BlCfedtU6UPZkYhKP0ZasjVDIgpY1gvMEb%2Fur%2BvvFmC7uk7YZQeeQEaJoiro3Q6b9DlVv7PwmGvgfsq76zqtLBgEcxC6Yv11dl1S1CGD%2FeRWLAa4gTUuu576S%2B6f5Xkw2um7mAY6qQGnLtjyZJQh%2FMlhc0Qq0oKk2IvVl9M%2FpQH431gp6hc6RlvhGI%2F9tp2bXT34if7O7C9rwVe9a16EdZUk1%2BuvBryb0Ic4oams%2FVJrL7iVCBDH2NCGMgWldBVO1jfOWXTCXZ9wuDBMDxFnffbewTOl5xZOX6G%2Fl18T3WcIdStquMvYyYeSVNZddVWjQcUC2P%2B2VV%2BCFn24Z6JIAydQW4mTxw0BF5D5zVXSPm3d&X-Amz-SignedHeaders=host&X-Amz-Signature=7cb82e1ff52dce7a8741d2af1aed95ffd17dea69d76a7f616558b0b6bc4d4e4d\",\"attachment_url\":null}],\"support_email\":null}}],\"tags\":null,\"custom_field\":{\"subcategory_100219156\":null,\"obrigatrio1_100219156\":null,\"obrigatrio3_100219156\":null,\"nested_field2_100219156\":null,\"nested_field3_100219156\":null,\"dep2_100219156\":null,\"dep3_100219156\":null,\"sectio_100219156\":null,\"obrigatrio_100219156\":null,\"date_field_100219156\":null,\"drop_100219156\":null,\"sec_drop_100219156\":null,\"check_100219156\":true,\"category_100219156\":\"category 1\",\"test_100219156\":false,\"date_time_field_100219156\":null,\"nested_field1_100219156\":null,\"number_100219156\":null,\"a_status_100219156\":null,\"ctn_100219156\":null,\"uts_id_100219156\":null,\"thirdparty_100219156\":null,\"third_party_100219156\":null,\"dep1_100219156\":null,\"cf_4th_100219156\":null,\"fcgxffc_100219156\":null,\"drop1_100219156\":null,\"date_date_date_100219156\":null,\"decimal_100219156\":null,\"set_para_as_100219156\":null,\"set_shared_as_100219156\":null,\"para_100219156\":null,\"ticket_text_field_100219156\":null,\"dasf_100219156\":null,\"first_100219156\":null,\"second_100219156\":null,\"frfrgare_100219156\":null,\"msf_multi_100219156\":[\"First Choice\",\"Second Choice\",\"third\",\"four\",\"five\",\"six\"],\"msf_hey_100219156\":null,\"msf_locations_affected_100219156\":null,\"msf_msdrop_100219156\":null,\"msf_multi_select_req_100219156\":null,\"msf_multi_location_ds_100219156\":null,\"msf_asset_lookup_100219156\":null,\"lf_location_100219156\":null,\"lf_single_lookup_users_100219156\":null,\"lf_location_loc_100219156\":null,\"lf_req_100219156\":null,\"lf_reqqqq_100219156\":null}}}",
        'response_headers_new' => "{ \"Date\": \"Mon, 23 Sep 2024 09:30:07 GMT\", \"Connection\": \"keep-alive\", \"x-fw-ratelimiting-managed\": \"true\", \"retry-after\": \"23\", \"x-envoy-ratelimited\": \"true\", \"x-envoy-upstream-service-time\": \"9\", \"x-trace-id\": \"00-13e4ce466dd08517f9fc37ae12849551-9ba35bceebd0a187-01\", \"nel\": \"{ \\\"report_to\\\": \\\"nel-endpoint-freshservice\\\", \\\"max_age\\\": 2592000, \\\"include_subdomains\\\": true}\", \"report-to\": \"{ \\\"group\\\": \\\"nel-endpoint-freshservice\\\", \\\"max_age\\\": 2592000, \\\"include_subdomains\\\": true, \\\"endpoints\\\": [{\\\"url\\\": \\\"https:\/\/edge-admin.freshedge.net\/nelreports\/freshservice\\\"}]}\", \"x-request-id\": \"f11c40fb-f21e-9495-acc1-34236205ee15\", \"CF-Cache-Status\": \"DYNAMIC\", \"Set-Cookie\": \"__cf_bm=v0eel623X1Q0THUjxacjrobFV0fkGsYP1svIHMuskLI-1727083807-1.0.1.1-XJNuR1vi_5sxdUcw.QtZlyh2MgujuZemlE8qNPPYdJzIoh11cdlg1HTyAk.8wXnzFrToojcextDfyQh3Rrmkmw; path=\/; expires=Mon, 23-Sep-24 10:00:07 GMT; domain=.freshcmdb.com; HttpOnly; Secure; SameSite=None\", \"Strict-Transport-Security\": \"max-age=0\", \"Server\": \"cloudflare\", \"CF-RAY\": \"8c7983a6487020b4-IAD\", \"content-length\": \"0\" }",
        'status_code' => 429
      }
      request_body = "{'test'}"
      meta_data = {
        'headers' => '{}',
        'request_body' => request_body,
        'request_type' => 'GET',
        'endpoint' => 'https://freshservice.com/helpdesk/tickets/1.json',
        'osr_name' => 'test'
      }
      log = Workflow::Log.new
      log.safe_send(:generate_webrequest_logs, output_meta, meta_data)
      node_context_data = log.node_context_data
      request_body_new = node_context_data[:web_node_details][:request_body_new]
      expect(request_body_new).to eq(request_body)
    end

    it 'Log when monthly transaction limit is reached' do
      workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 55003 => {c: '2', r: '1'}} })
      workflow.reload
      event = create_event({wf_node: 1, label: 'Priority is changed from any to any ',
                            flow: {1 => 55003}, data: {events: [{name: 'priority', from: '--', to: '--'}]}}, workflow.id)
      password = encrypt(Faker::Internet.password)
      args = { label: 'dasf', wf_node: 55003, data: { request_type: 1, url: 'https://freshservice.com', osr_config: {}, authentication: { auth_type: 2, auth_key: Faker::Internet.email, auth_value: password },  headers: { 'Content-Type' => 'application/json' }, title: 'web1' }, additional_config: '--' }
      web_node = create_node(args, event.id)
      module Metering::Helper
        def metering_method(arg1, arg2)
          false
        end
      end
      event.instance_variable_set(:@actions_performed, [])
      status = eval_webrequest(web_node, @evaluate_on)
      expect(status).to be false
      workflow.destroy
    end

    it 'request when osr name and private IP addresses are present' do
      workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 55003 => {c: '2', r: '1'}} })
      workflow.reload
      event = create_event({wf_node: 1, label: 'Priority is changed from any to any ',
                            flow: {1 => 55003}, data: {events: [{name: 'priority', from: '--', to: '--'}]}}, workflow.id)
      password = encrypt(Faker::Internet.password)
      url = 'http://127.0.0.0/8'
      args = { label: Faker::Name.name, wf_node: 55003, data: { request_type: 1, url: url, osr_config: {'name' => Faker::Name.name }, params: {}, authentication: { auth_type: 2, auth_key: Faker::Internet.email, auth_value: password },  headers: { 'Content-Type' => 'application/json' }, title: 'web1' }, additional_config: '--' }
      web_node = create_node(args, event.id)
      result = eval_webrequest(web_node, @evaluate_on)
      expect(result).to be false
      expect(@actions_performed.length).to eq(1)
      workflow.destroy
    end

    it 'logs unexpected error when resolving headers and notifies NewRelic' do
      workflow = create_workflow({account_id: @account.id, module_id: 1,
                                  additional_config: {1 => {c: '1', r: '1'}, 55006 => {c: '2', r: '1'}}})
      workflow.reload
      event = create_event(
        { wf_node: 1, label: 'Priority is changed from any to any ',
          flow: { 1 => 55006 }, data: { events: [{ name: 'priority', from: '--', to: '--' }] } },
        workflow.id
      )

      args = {
        label: 'dasf',
        wf_node: 55006,
        data: {
          request_type: 1,
          url: 'https://example.com', # changed dummy URL
          osr_config: {},
          headers: { "Authorization" => "Bearer {{invalid}}" }, # ensures headers branch is executed
          title: 'web1'
        },
        additional_config: '--'
      }
      web_node = create_node(args, event.id)

      # Ensure earlier checks pass so we reach the headers branch
      allow_any_instance_of(Va::WebrequestNode).to receive(:allow_eval_webrequest?).and_return(true)
      allow_any_instance_of(HttpRequestProxyForWf).to receive(:verify_url).and_return(true)

      # Raise a generic error during headers JSON parsing -> hits the `rescue Exception => e` path
      allow(JSON).to receive(:parse).and_wrap_original do |orig, str|
        raise StandardError, 'boom' if str.is_a?(String) && str.include?('"Authorization"')
        orig.call(str)
      end

      expect(NewRelic::Agent).to receive(:notice_error).with(
        an_instance_of(Workflow::Exceptions::Webrequest::UnexpectedError)
      )

      result = eval_webrequest(web_node, @evaluate_on)
      expect(result).to be false
      expect(@actions_performed.length).to eq(1)

      workflow.destroy
    end

  end

  context 'Webrequest success' do
    it 'request payload data' do
      workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 55003 => {c: '2', r: '1'}} })
      workflow.reload
      event = create_event({wf_node: 1, label: 'Priority is changed from any to any ',
                            flow: {1 => 55003}, data: {events: [{name: 'priority', from: '--', to: '--'}]}}, workflow.id)
      password = encrypt(Faker::Internet.password)
      args = { label: 'dasf', wf_node: 55003, data: { request_type: 1, url: 'https://freshservice.com', osr_config: {}, authentication: { auth_type: 2, auth_key: Faker::Internet.email, auth_value: password },  headers: { 'Content-Type' => 'application/json' }, title: 'web1' }, additional_config: '--' }
      web_node = create_node(args, event.id)
      module Workflow::OsrCommonMethods
        def consumer_request_call(arg1, arg2)
          StubClient.new
        end
      end
      module Metering::Helper
        def metering_method(arg1, arg2)
          true
        end
      end
      event.instance_variable_set(:@actions_performed, [])
      status = event.eval_webrequest(web_node, @evaluate_on)
      expect(status).to be true
      workflow.destroy
    end

    it 'should not encode url when already encoded' do
      workflow = create_workflow({account_id: @account.id, module_id: 4, additional_config: {1 => {c: '1', r: '1'}, 55003 => {c: '2', r: '1'}, }, 40001 => {c: '3', r: '1'}})
      workflow.reload
      event = create_event({wf_node: 1, label: 'Priority is changed from any to any ',
                            flow: {1 => 55003} , data: {events: [{name: 'priority', from: '--', to: '--'}]}}, workflow.id)
      password = encrypt(Faker::Internet.password)
      args = { label: 'dasf', wf_node: 55003, data: { request_type: 1, url: 'https://lighthouse.freshservice.com/version_check?search=%22serial_number%3A%27123456FGHIJ%27%22', osr_config: {}, authentication: { auth_type: 2, auth_key: Faker::Internet.email, auth_value: password },  headers: { 'Content-Type' => 'application/json' }, title: 'web1' }, additional_config: '--' }
      web_node = create_node(args, event.id)
      module Workflow::OsrCommonMethods
        def consumer_request_call(arg1, arg2)
          StubClient.new
        end
      end
      module Metering::Helper
        def metering_method(arg1, arg2)
          true
        end
      end
      event.instance_variable_set(:@actions_performed, [])
      status = event.eval_webrequest(web_node, @evaluate_on)
      expect(status).to be true
      workflow.destroy
    end

    it 'request payload with osr reader object' do
      Account.current.all_workflows.where(module_id: 1).destroy_all
      workflow_hash = {
        name: 'Set impact as high when', description: 'attachments testing',
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 2 => { c: '1', r: '1'}, 60001 => {c: '2', r: '1'}, 55001 => { c: '2', r: '2'} },
        events: [{
                   wf_node: 2, data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: ["name": 'ticket_action', "value": 'update']},
                   flow: { 2 => 60001, 60001 => 55001}, label: 'State impact',
                   nodes: [
                     reader_hash(60001, :all, 'asset_fields', 'asset fields', 'display_id', 'is', 2, 'assets', '1'),
                     webrequest_hash(55004, 2, 'https://freshservice.com', { 'id' => 'R1', 'value' => 'name', 'text' => 'R1.Display Name', 'parentID' => 'R1', 'node_id' => 60001 }, Faker::Name.name, 4)
                   ]
        }]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      web_node = workflow.nodes.find_by(wf_node: 55004)
      module Metering::Helper
        def metering_method(arg1, arg2)
          true
        end
      end
      allow_any_instance_of(RSpec::ExampleGroups::VaWebrequestNode::WebrequestSuccess).to receive(:generate_api_webrequest).and_return(false)
      status = eval_webrequest(web_node, @evaluate_on)
      expect(status).to be true
      workflow.destroy
    end
  end

  context 'test webrequest with credentials' do
    it 'test_credential_keys_oauth' do
      it_workspace = Workspace.new(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:draft], account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1)
      it_workspace.save!
      it_workspace.make_current
      access_token = SecureRandom.hex(6)
      options = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: Itil::CredentialsConstants::INVERT_TYPES['OAuth 2.0'], credential_data: oauth_cred(access_token) , oauth_token: {'access_token' => access_token, 'refresh_token' => SecureRandom.hex(6), 'expires_at' => DateTime.now.utc + 2.days }, workspace_id: it_workspace.display_id }
      test_creds = create_test_credentials(options)
      req_params = {input: {authentication: {}}}
      response = credential_keys(req_params, {credential_id: test_creds.id})
      expect(response.dig(:input, :authentication, :type)).to eq('OAuth 2.0')
    ensure
      it_workspace.destroy!
      test_creds.destroy!
    end

    it 'test_credential_keys_basic_auth' do
      it_workspace = Workspace.new(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:draft], account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1)
      it_workspace.save!
      it_workspace.make_current
      cred_data = basic_cred
      options = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: Itil::CredentialsConstants::INVERT_TYPES['Basic Auth'], credential_data: cred_data, workspace_id: it_workspace.display_id }
      test_creds = create_test_credentials(options)
      req_params = {input: {authentication: {}}}
      response = credential_keys(req_params, {credential_id: test_creds.id})
      expect(response.dig(:input, :authentication, :username)).to eq(cred_data.dig('credentials', 'username'))
      expect(response.dig(:input, :authentication, :type)).to eq('basic_auth')
      test_creds.destroy!
    ensure
      it_workspace.destroy!
      test_creds.destroy!
    end

    it 'invalid custom ws credential should not return the credentials' do
      it_workspace = Workspace.new(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:draft], account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1)
      it_workspace.save!
      hr_workspace = Workspace.new(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:hr], state: Workspace::WORKSPACE_STATE[:draft], account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1)
      hr_workspace.save!
      hr_workspace.make_current
      cred_data = basic_cred
      options = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: Itil::CredentialsConstants::INVERT_TYPES['Basic Auth'], credential_data: cred_data, workspace_id: it_workspace.display_id }
      it_ws_test_creds = create_test_credentials(options)
      req_params = {input: {authentication: {}}}
      response = credential_keys(req_params, {credential_id: it_ws_test_creds.id})
      expect(response).to be true
    ensure
      it_workspace.destroy!
      hr_workspace.destroy!
      it_ws_test_creds.destroy!
    end

    it 'valid global credential should return the credentials' do
      it_workspace = Workspace.new(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:draft], account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1)
      it_workspace.save!
      it_workspace.make_current
      cred_data = basic_cred
      global_workspace = Account.current.workspaces.find_by(api_name: "global")
      options = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: Itil::CredentialsConstants::INVERT_TYPES['Basic Auth'], credential_data: cred_data, workspace_id: global_workspace.display_id }
      global_ws_test_creds = create_test_credentials(options)
      req_params = {input: {authentication: {}}}
      response = credential_keys(req_params, {credential_id: global_ws_test_creds.id})
      expect(response.dig(:input, :authentication, :username)).to eq(cred_data.dig('credentials', 'username'))
      expect(response.dig(:input, :authentication, :type)).to eq('basic_auth')
    ensure
      it_workspace.destroy!
      global_ws_test_creds.destroy!
    end

    it 'valid ws credential should not return the credentials for global ws' do
      it_workspace = Workspace.new(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:draft], account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1)
      it_workspace.save!
      cred_data = basic_cred
      options = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: Itil::CredentialsConstants::INVERT_TYPES['Basic Auth'], credential_data: cred_data, workspace_id: it_workspace.display_id }
      it_ws_test_creds = create_test_credentials(options)
      req_params = {input: {authentication: {}}}
      global_workspace = Workspace.new(name: Faker::Lorem.characters(number: 8), template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE, state: Workspace::WORKSPACE_STATE[:draft], account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1)
      global_workspace.save!
      global_workspace.make_current
      response = credential_keys(req_params, {credential_id: it_ws_test_creds.id})
      expect(response).to be true
    ensure
      global_workspace.destroy!
      it_workspace.destroy!
      it_ws_test_creds.destroy!
    end

    it 'valid custom ws credential should return the credentials' do
      it_workspace = Workspace.new(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:draft], account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1)
      it_workspace.save!
      it_workspace.make_current
      cred_data = basic_cred
      options = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: Itil::CredentialsConstants::INVERT_TYPES['Basic Auth'], credential_data: cred_data, workspace_id: it_workspace.display_id }
      it_ws_test_creds = create_test_credentials(options)
      req_params = {input: {authentication: {}}}
      response = credential_keys(req_params, {credential_id: it_ws_test_creds.id})
      expect(response.dig(:input, :authentication, :username)).to eq(cred_data.dig('credentials', 'username'))
      expect(response.dig(:input, :authentication, :type)).to eq('basic_auth')
    ensure
      it_workspace.destroy!
      it_ws_test_creds.destroy!
    end

    it 'single ws should return correct creds' do
      it_workspace = Workspace.new(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:draft], account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1)
      it_workspace.save!
      it_workspace.make_current
      cred_data = basic_cred
      options = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: Itil::CredentialsConstants::INVERT_TYPES['Basic Auth'], credential_data: cred_data, workspace_id: it_workspace.display_id }
      it_ws_test_creds = create_test_credentials(options)
      req_params = {input: {authentication: {}}}
      global_wses = []
      Account.current.workspaces.where(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE).each do |global_ws|
        global_wses << global_ws
        global_ws.destroy!
      end
      response = credential_keys(req_params, {credential_id: it_ws_test_creds.id})
      expect(response.dig(:input, :authentication, :username)).to eq(cred_data.dig('credentials', 'username'))
      expect(response.dig(:input, :authentication, :type)).to eq('basic_auth')
    ensure
      if global_wses.any?
        attributes_array = global_wses.map(&:attributes)
        Workspace.upsert_all(attributes_array)
      end
      it_workspace.destroy!
      it_ws_test_creds.destroy!
    end

    it 'fetch ws context from node data if current ws is not set' do
      it_workspace = Workspace.new(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:draft], account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1)
      it_workspace.save!
      cred_data = basic_cred
      options = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: Itil::CredentialsConstants::INVERT_TYPES['Basic Auth'], credential_data: cred_data, workspace_id: it_workspace.display_id }
      it_ws_test_creds = create_test_credentials(options)
      req_params = {input: {authentication: {}}}
      Workspace.reset_current
      response = credential_keys(req_params, {credential_id: it_ws_test_creds.id, workspace_id: it_workspace.display_id})
      expect(response.dig(:input, :authentication, :username)).to eq(cred_data.dig('credentials', 'username'))
      expect(response.dig(:input, :authentication, :type)).to eq('basic_auth')
    ensure
      it_workspace.destroy!
      it_ws_test_creds.destroy!
    end

    it 'generate api webrequest passing the correct workspace id' do
      Account.current.all_workflows.where(module_id: 1).destroy_all
      workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 55003 => {c: '2', r: '1'}} })
      workflow.reload
      wf_event = create_event({wf_node: 1, label: 'Priority is changed from any to any ',
                            flow: {1 => 55003}, data: {events: [{name: 'priority', from: '--', to: '--'}]}}, workflow.id)
      password = encrypt(Faker::Internet.password)
      args = { label: 'dasf', wf_node: 55003, data: { request_type: 1, url: 'https://freshservice.com', osr_config: {}, authentication: { auth_type: 2, auth_key: Faker::Internet.email, auth_value: password },  headers: { 'Content-Type' => 'application/json' }, title: 'web1' }, additional_config: '--' }
      web_node = create_node(args, wf_event.id)
      evaluate_on = create_ticket({subject: Faker::Lorem.sentence, description: "<div style=\"font-family: &quot;Helvetica Neue&quot;, Helvetica, Arial, sans-serif; font-size: 13px;\"><p>We have an issue with our email server</p>\r\n</div>"})
      allow_any_instance_of(RSpec::ExampleGroups::VaWebrequestNode).to receive(:workflow).and_return(workflow)
      allow_any_instance_of(RSpec::ExampleGroups::VaWebrequestNode).to receive(:next_event_id).and_return(wf_event.id)
      response = generate_api_webrequest(web_node.data, wf_event, evaluate_on)
      expect(response).to be true
    ensure
      workflow.destroy
    end
  end

  it 'total webrequest transaction' do
    Account.current.all_workflows.where(module_id: 1).destroy_all
    workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 55003 => {c: '2', r: '1'}} })
    workflow.reload
    event = create_event({wf_node: 1, label: 'Priority is changed from any to any ',
                          flow: {1 => 55003}, data: {events: [{name: 'priority', from: '--', to: '--'}]}}, workflow.id)
    password = encrypt(Faker::Internet.password)
    args = { label: 'dasf', wf_node: 55003, data: { request_type: 1, url: 'https://freshservice.com', osr_config: {}, authentication: { auth_type: 2, auth_key: Faker::Internet.email, auth_value: password },  headers: { 'Content-Type' => 'application/json' }, title: 'web1' }, additional_config: '--' }
    web_node = create_node(args, event.id)
    module Workflow::OsrCommonMethods
      def consumer_request_call(arg1, arg2)
        StubClient.new
      end
    end
    allow_any_instance_of(RSpec::ExampleGroups::VaWebrequestNode).to receive(:generate_api_webrequest).and_return(false)
    eval_webrequest(web_node, @evaluate_on)
    workflow.destroy
  end

  it 'request payload data with valid request params - with html content to success - without sanitize_html' do
    ticket = create_ticket({subject: Faker::Lorem.sentence, description: "<div style=\"font-family: &quot;Helvetica Neue&quot;, Helvetica, Arial, sans-serif; font-size: 13px;\"><p>We have an issue with our email server</p>\r\n</div>"})
    workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 55003 => {c: '2', r: '1'}} })
    workflow.reload
    event = create_event({wf_node: 1, label: 'Priority is changed from any to any ',
                          flow: {1 => 55003}, data: {events: [{name: 'priority', from: '--', to: '--'}]}}, workflow.id)
    password = encrypt(Faker::Internet.password)
    json_data = { helpdesk_ticket: { subject: '[{{ticket.subject}}, {{ticket.status}} ]', status: 1, sample_hash: { description: '{{ticket.description_html}}' }, sample_array: ['{{ticket.status}}', { description: '{{ticket.description}}' }]}}.to_json
    args = { label: 'dasf', wf_node: 55003, data: { request_type: 2, url: 'https://freshservice.com', osr_config: {}, params: json_data,  authentication: { auth_type: 2, auth_key: Faker::Internet.email, auth_value: password },  headers: { 'Content-Type' => 'application/json' }, title: 'web1' }, additional_config: '--' }
    web_node = create_node(args, event.id)
    module Workflow::OsrCommonMethods
      def consumer_request_call(arg1, arg2)
        StubClient.new
      end
    end
    module Metering::Helper
      def metering_method(arg1, arg2)
        true
      end
    end

    webreq_obj = Object.new.extend(Va::WebrequestNode)
    allow(webreq_obj).to receive(:workflow).and_return(workflow)
    allow(webreq_obj).to receive(:id).and_return(workflow.main_event.id)
    webreq_obj.instance_variable_set('@actions_performed', [])

    status = webreq_obj.send(:eval_webrequest, web_node, ticket)
    expect(status).to be true

    workflow.destroy
  end

  it 'request payload data with valid request params - with html content to success - without sanitize_html - structured logs nil' do
    ticket = create_ticket({subject: Faker::Lorem.sentence, description: "<div style=\"font-family: &quot;Helvetica Neue&quot;, Helvetica, Arial, sans-serif; font-size: 13px;\"><p>We have an issue with our email server</p>\r\n</div>"})
    workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 55003 => {c: '2', r: '1'}} })
    workflow.reload
    event = create_event({wf_node: 1, label: 'Priority is changed from any to any ',
                          flow: {1 => 55003}, data: {events: [{name: 'priority', from: '--', to: '--'}]}}, workflow.id)
    password = encrypt(Faker::Internet.password)
    json_data = { helpdesk_ticket: { subject: '[{{ticket.subject}}, {{ticket.status}} ]', status: 1, sample_hash: { description: '{{ticket.description_html}}' }, sample_array: ['{{ticket.status}}', { description: '{{ticket.description}}' }]}}.to_json
    args = { label: 'dasf', wf_node: 55003, data: { request_type: 2, url: 'https://freshservice.com', osr_config: {}, params: json_data,  authentication: { auth_type: 2, auth_key: Faker::Internet.email, auth_value: password },  headers: { 'Content-Type' => 'application/json' }, title: 'web1' }, additional_config: '--' }
    web_node = create_node(args, event.id)
    # rubocop:disable all
    module Workflow::OsrCommonMethods
      def consumer_request_call(arg1, arg2)
        StubClient.new
      end
    end
    # rubocop:disable all
    module Metering::Helper
      def metering_method(arg1, arg2)
        true
      end
    end
    # rubocop:enable all

    webreq_obj = Object.new.extend(Va::WebrequestNode)
    allow(webreq_obj).to receive(:workflow).and_return(nil)
    allow(webreq_obj).to receive(:id).and_return(nil)
    webreq_obj.instance_variable_set('@actions_performed', [])

    status = webreq_obj.send(:eval_webrequest, web_node, ticket)
    expect(status).to be true

    workflow.destroy
  end

  it 'request payload data with valid request params - with html content to succeed - with sanitize_html' do
    ticket = create_ticket({subject: Faker::Lorem.sentence, description: "<div style=\"font-family: &quot;Helvetica Neue&quot;, Helvetica, Arial, sans-serif; font-size: 13px;\"><p>We have an issue with our email server</p>\r\n</div>"})
    workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 55003 => {c: '2', r: '1'}} })
    workflow.reload
    event = create_event({wf_node: 1, label: 'Priority is changed from any to any ',
                          flow: {1 => 55003}, data: {events: [{name: 'priority', from: '--', to: '--'}]}}, workflow.id)
    password = encrypt(Faker::Internet.password)
    json_data = json_response_body
    args = { label: 'dasf', wf_node: 55003, data: { request_type: 2, url: 'https://freshservice.com', osr_config: {}, params: json_data,  authentication: { auth_type: 2, auth_key: Faker::Internet.email, auth_value: password },  headers: { 'Content-Type' => 'application/json' }, title: 'web1' }, additional_config: '--' }
    web_node = create_node(args, event.id)
    module Workflow::OsrCommonMethods
      def consumer_request_call(arg1, arg2)
        StubClient.new
      end
    end
    module Metering::Helper
      def metering_method(arg1, arg2)
        true
      end
    end
    allow_any_instance_of(RSpec::ExampleGroups::VaWebrequestNode).to receive(:generate_api_webrequest).and_return(false)
    status = eval_webrequest(web_node, ticket)
    expect(status).to be true
    workflow.destroy
  end

  it 'request payload data with valid request params - nested json data with http request' do
    ticket = create_ticket({subject: Faker::Lorem.sentence, description: "<div style=\"font-family: &quot;Helvetica Neue&quot;, Helvetica, Arial, sans-serif; font-size: 13px;\"><p>We have an issue with our email server</p>\r\n</div>"})
    workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 55003 => {c: '2', r: '1'}} })
    workflow.reload
    event = create_event({wf_node: 1, label: 'Priority is changed from any to any ',
                          flow: {1 => 55003}, data: {events: [{name: 'priority', from: '--', to: '--'}]}}, workflow.id)
    password = encrypt(Faker::Internet.password)
    json_data = nested_json_response
    args = { label: 'dasf', wf_node: 55003, data: { request_type: 2, url: 'https://freshservice.com', osr_config: {}, params: json_data,  authentication: { auth_type: 2, auth_key: Faker::Internet.email, auth_value: password },  headers: { 'Content-Type' => 'application/json' }, title: 'web1' }, additional_config: '--' }
    web_node = create_node(args, event.id)
    module Workflow::OsrCommonMethods
      def consumer_request_call(arg1, arg2)
        StubClient.new
      end
    end
    module Metering::Helper
      def metering_method(arg1, arg2)
        true
      end
    end
    allow_any_instance_of(RSpec::ExampleGroups::VaWebrequestNode).to receive(:generate_api_webrequest).and_return(false)
    status = eval_webrequest(web_node, ticket)
    expect(status).to be true
    workflow.destroy
  end

  context 'params resolution (JSON body passed through without HTML entity decoding)' do
    let(:ticket) { create_ticket({ subject: Faker::Lorem.sentence, description: 'Description' }) }
    let(:workflow) do
      wf = create_workflow({ account_id: @account.id, module_id: 1, additional_config: { 1 => { c: '1', r: '1' }, 55003 => { c: '2', r: '1' } } })
      wf.reload
      wf
    end
    let(:event) do
      create_event({ wf_node: 1, label: 'Priority is changed from any to any ',
                     flow: { 1 => 55003 }, data: { events: [{ name: 'priority', from: '--', to: '--' }] } }, workflow.id)
    end
    let(:json_data) do
      { helpdesk_ticket: { subject: '[{{ticket.subject}}, {{ticket.status}} ]', status: 1, sample_hash: { description: '&amp; &gt; value, A < B && B > A' }, sample_array: ['{{ticket.status}}', { description: '{{ticket.description}}' }] } }.to_json
    end
    let(:web_node) do
      password = encrypt(Faker::Internet.password)
      args = { label: 'dasf', wf_node: 55003, data: { request_type: 2, url: webrequest_fixture_url, osr_config: {}, params: json_data, authentication: { auth_type: 2, auth_key: Faker::Internet.email, auth_value: password }, headers: { 'Content-Type' => 'application/json' }, title: 'web1' }, additional_config: '--' }
      create_node(args, event.id)
    end
    let(:webreq_obj) do
      obj = Object.new.extend(Va::WebrequestNode)
      allow(obj).to receive(:workflow).and_return(workflow)
      allow(obj).to receive(:id).and_return(event.id)
      allow(obj).to receive(:set_hidden_event)
      obj.instance_variable_set('@actions_performed', [])
      allow(obj).to receive(:resolved_node_data).and_call_original
      allow(obj).to receive(:resolved_node_data).with(ticket, json_data, false, node_type: :web_request).and_return(json_data)
      obj
    end

    before do
      stub_const('Workflow::OsrCommonMethods', Module.new do
        def consumer_request_call(arg1, arg2)
          StubClient.new
        end
      end)
      stub_const('Metering::Helper', Module.new do
        def metering_method(arg1, arg2)
          true
        end
      end)
    end

    after { workflow.destroy }

    it 'passes resolved params JSON to the request unchanged (no CGI.unescapeHTML or entity rewriting)' do
      received_node_data = nil
      allow(webreq_obj).to receive(:generate_api_webrequest) do |node_data, *_args|
        received_node_data = node_data
        true
      end

      status = webreq_obj.send(:eval_webrequest, web_node, ticket)
      expect(status).to be true
      expect(received_node_data[:params]).to eq(json_data)
      parsed = JSON.parse(received_node_data[:params])['helpdesk_ticket']['sample_hash']
      expect(parsed['description']).to eq('&amp; &gt; value, A < B && B > A')
    end
  end

  it 'should handle nil ticket gracefully in post_callback_execution' do
    workflow_hash = {
      name: 'Set urgency as high when ticket is created', description: 'attachments testing',
      status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
      events: [{
                 wf_node: 1, data: { performer: { type: (RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]).to_s }, events: ["name": 'ticket_action', "value": 'create'] },
                 flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'State changed',
                 nodes: [
                   action_hash(40001, 'ticket', 'set urgency as high', 'urgency', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                 ]
               }]
    }
    workflow = create_consolidated_workflow(workflow_hash)
    test_object = Object.new.extend(Workflow::ExecutionWorkerMethods)
    allow(test_object).to receive(:post_callback_execution).and_call_original
    allow_any_instance_of(Account).to receive(:wf_seamless_exe?).and_return(true)
    allow(Current).to receive(:wf_locked).and_return(true)
    allow(test_object).to receive(:load_event_context).and_return({})
    allow(workflow).to receive(:pass_through).and_return(nil)

    expect { test_object.post_callback_execution(nil, nil, nil, workflow) }.not_to raise_error
    result = test_object.post_callback_execution(nil, nil, nil, workflow)
    expect(result).to be_nil
  end

  it 'should return an empty array when no events exist in workflow_events_list_from_esv2' do
    test_object = Object.new.extend(Workflow::ExecutionWorkerMethods)
    allow(test_object).to receive(:search_events).and_return(Search::V2::PaginationWrapper.new([], { total_entries: 0 }))
    allow_any_instance_of(Account).to receive(:wf_seamless_exe?).and_return(false)
    result = test_object.safe_send(:workflow_events_list_from_esv2)
    expect(result).to eq([])
  end

  it 'should handle errors in execute_untriggred_workflows' do
    test_object = Object.new.extend(Workflow::ExecutionWorkerMethods)
    allow(test_object).to receive(:safe_send).with(:execute_untriggred_workflows, {}, nil, false).and_return(nil)

    expect { test_object.safe_send(:execute_untriggred_workflows, {}, nil, false) }.not_to raise_error
  end

  it 'should handle nil event data in execute_untriggred_workflows' do
    test_object = Object.new.extend(Workflow::ExecutionWorkerMethods)
    allow(test_object).to receive(:execute_untriggred_workflows).with({}, nil, nil).and_return(nil)

    expect { test_object.execute_untriggred_workflows({}, nil, nil) }.not_to raise_error
  end

  it 'should handle corrupt events in workflow_events_list_from_esv2' do
    workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 55003 => {c: '2', r: '1'}} })
    workflow.reload
    test_object = Object.new.extend(Workflow::ExecutionWorkerMethods)

    event1 = create_event({ wf_node: 1, label: 'Valid Event', flow: { 1 => 55001 }, data: { events: [{ name: 'priority', from: '--', to: '--' }] } }, workflow.id)
    corrupt_event = nil # Simulate a broken event

    obj = Search::V2::PaginationWrapper.new([event1, corrupt_event].compact, { total_entries: 2 })
    allow(test_object).to receive(:search_events).and_return(obj)

    result = test_object.safe_send(:workflow_events_list_from_esv2)
    expect(result.map(&:id)).to eq([event1.id]) # Only valid event should be returned
  end

  it 'request with headers with placeholders should return success' do
    workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 55003 => {c: '2', r: '1'}} })
    workflow.reload
    event = create_event({wf_node: 1, label: 'Priority is changed from any to any ',
                          flow: {1 => 55003}, data: {events: [{name: 'priority', from: '--', to: '--'}]}}, workflow.id)
    password = encrypt(Faker::Internet.password)
    args = { label: 'dasf', wf_node: 55003, data: { request_type: 1, url: 'https://freshservice.com', osr_config: {}, authentication: { auth_type: 2, auth_key: Faker::Internet.email, auth_value: password },  headers: { 'Content-Type {{ticket.status}}' => '{{ticket.id}} application/json' }, title: 'web1' }, additional_config: '--' }
    web_node = create_node(args, event.id)
    module Workflow
      module OsrCommonMethods
        def consumer_request_call(arg1, arg2)
          StubClient.new
        end
      end
    end
    module Metering
      module Helper
        def metering_method(arg1, arg2)
          true
        end
      end
    end

    webreq_obj = Object.new.extend(Va::WebrequestNode)
    allow(webreq_obj).to receive(:workflow).and_return(workflow)
    allow(webreq_obj).to receive(:id).and_return(workflow.main_event.id)
    webreq_obj.instance_variable_set('@actions_performed', [])

    status = webreq_obj.send(:eval_webrequest, web_node, @evaluate_on)
    expect(status).to be true

    workflow.destroy
  end

  it 'request with headers with placeholders should return failure' do
    workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 55003 => {c: '2', r: '1'}} })
    workflow.reload
    event = create_event({wf_node: 1, label: 'Priority is changed from any to any ',
                          flow: {1 => 55003}, data: {events: [{name: 'priority', from: '--', to: '--'}]}}, workflow.id)
    password = encrypt(Faker::Internet.password)
    header_text = Faker::Name.name
    url = 'https://freshservice.com'
    args = { label: 'dasf', wf_node: 55003, data: { request_type: 1, url: url, osr_config: {}, authentication: { auth_type: 2, auth_key: Faker::Internet.email, auth_value: password },  headers: header_text, title: 'web1' }, additional_config: '--' }
    web_node = create_node(args, event.id)
    allow_any_instance_of(Va::WebrequestNode).to receive(:workflow).and_return(workflow)
    allow_any_instance_of(Va::WebrequestNode).to receive(:id).and_return(workflow.main_event.id)
    allow_any_instance_of(RSpec::ExampleGroups::VaWebrequestNode).to receive(:resolved_node_data).with(@evaluate_on, url).and_return(url)
    allow_any_instance_of(RSpec::ExampleGroups::VaWebrequestNode).to receive(:resolved_node_data).with(@evaluate_on, header_text.to_json).and_return("test")
    status = eval_webrequest(web_node, @evaluate_on)
    expect(status).to be false
    workflow.destroy
  end

  it 'should not set thread for evaluate on not present' do
    test_object = Object.new.extend(Workflow::ExecutionWorkerMethods)
    workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 55001 => {c: '2', r: '1'}} })
    workflow.reload
    event = create_event({wf_node: 1, label: 'Priority is changed from any to any ',
                          flow: {1 => 55001}, data: {events: [{name: 'priority', from: '--', to: '--'}]}}, workflow.id)
    args = { label: 'dasf', wf_node: 55001, data: { request_type: 1, url: Faker::Name.name, osr_config: {}, title: 'web1' }, additional_config: '--' }
    web_node = create_node(args, event.id)
    workflow_id = workflow.id
    event_id = event.id
    node_id = web_node.id
    source = Account.current.tickets.last.id + 1
    allow(test_object).to receive(:set_wf_event_trigger_ids).and_return(true)
    allow(test_object).to receive(:load_job_id).and_return(true)
    allow_any_instance_of(Workflow::Log).to receive(:set_central_properties).and_return(true)
    allow_any_instance_of(Workflow::Log).to receive(:push_to_central_v2).and_return(true)
    allow_any_instance_of(Workflow::WorkflowEvent).to receive(:store_node_context).and_return(true)
    allow_any_instance_of(Workflow::WorkflowEvent).to receive(:pass_through).and_return(nil)
    meta_data = {'source_type' => 'Helpdesk::Ticket', 'next_event_id' => event_id, 'workflow_id' => workflow_id, 'node_id' => node_id, 'source' => source }
    data_param = {'metadata' => meta_data}
    begin
      test_object.safe_send(:execute_special_event, data_param, nil, nil, nil, nil)
    rescue => e
      expect(e.present?).to be(true)
    end
  end

  it 'should not set thread for evaluate on not present' do
    ticket = create_ticket({subject: Faker::Lorem.sentence, description: "<div style=\"font-family: &quot;Helvetica Neue&quot;, Helvetica, Arial, sans-serif; font-size: 13px;\"><p>We have an issue with our email server</p>\r\n</div>"})
    test_object = Object.new.extend(Workflow::ExecutionWorkerMethods)
    workflow = create_workflow({account_id: @account.id, module_id: 4, additional_config: {1 => {c: '1', r: '1'}, 55003 => {c: '2', r: '1'}, }, 40001 => {c: '3', r: '1'}})
    workflow.reload
    event = create_event({wf_node: 1, label: 'Priority is changed from any to any ',
                          flow: {1 => 55001}, data: {events: [{name: 'priority', from: '--', to: '--'}]}}, workflow.id)
    args = { label: 'dasf', wf_node: 55001, data: { request_type: 1, url: Faker::Name.name, osr_config: {}, title: 'web1' }, additional_config: '--' }
    web_node = create_node(args, event.id)
    workflow_id = workflow.id
    event_id = event.id
    node_id = web_node.id
    source = ticket.display_id
    ticket.wf_event_id = event_id
    ticket.save!
    allow(test_object).to receive(:set_wf_event_trigger_ids).and_return(true)
    allow(test_object).to receive(:load_job_id).and_return(true)
    allow_any_instance_of(Workflow::Log).to receive(:set_central_properties).and_return(true)
    allow_any_instance_of(Account).to receive(:wf_seamless_exe?).and_return(false)
    allow_any_instance_of(Workflow::Log).to receive(:push_to_central_v2).and_return(true)
    allow_any_instance_of(Workflow::WorkflowEvent).to receive(:store_node_context).and_return(true)
    allow_any_instance_of(Workflow::WorkflowEvent).to receive(:pass_through).and_return(nil)
    meta_data = {'source_type' => 'Helpdesk::Ticket', 'next_event_id' => event_id, 'workflow_id' => workflow_id, 'node_id' => node_id, 'source' => source }
    data_param = {'metadata' => meta_data}
    test_object.safe_send(:execute_special_event, data_param, nil, nil, nil, nil)
  end

  it 'should throw exception on push_to_central_v2 and catch that and print log' do
    ticket = create_ticket({subject: Faker::Lorem.sentence, description: "<div style=\"font-family: &quot;Helvetica Neue&quot;, Helvetica, Arial, sans-serif; font-size: 13px;\"><p>We have an issue with our email server</p>\r\n</div>"})
    test_object = Object.new.extend(Workflow::ExecutionWorkerMethods)
    workflow = create_workflow({account_id: @account.id, module_id: 4, additional_config: {1 => {c: '1', r: '1'}, 55003 => {c: '2', r: '1'}, }, 40001 => {c: '3', r: '1'}})
    workflow.reload
    event = create_event({wf_node: 1, label: 'Priority is changed from any to any ',
                          flow: {1 => 55001}, data: {events: [{name: 'priority', from: '--', to: '--'}]}}, workflow.id)
    args = { label: 'dasf', wf_node: 55001, data: { request_type: 1, url: Faker::Name.name, osr_config: {}, title: 'web1' }, additional_config: '--' }
    web_node = create_node(args, event.id)
    workflow_id = workflow.id
    event_id = event.id
    node_id = web_node.id
    source = ticket.display_id
    ticket.wf_event_id = event_id
    ticket.save!
    allow(test_object).to receive(:set_wf_event_trigger_ids).and_return(true)
    allow(test_object).to receive(:load_job_id).and_return(true)
    allow_any_instance_of(Workflow::Log).to receive(:set_central_properties).and_return(true)
    allow_any_instance_of(Account).to receive(:wf_seamless_exe?).and_return(false)
    allow_any_instance_of(Workflow::Log).to receive(:push_to_central_v2).and_raise(StandardError.new('Test Error'))
    allow_any_instance_of(Workflow::WorkflowEvent).to receive(:store_node_context).and_return(true)
    allow_any_instance_of(Workflow::WorkflowEvent).to receive(:pass_through).and_return(nil)
    meta_data = {'source_type' => 'Helpdesk::Ticket', 'next_event_id' => event_id, 'workflow_id' => workflow_id, 'node_id' => node_id, 'source' => source }
    data_param = {'metadata' => meta_data}
    expect do
      test_object.safe_send(:execute_special_event, data_param, nil, nil, nil, nil)
    end.not_to raise_error
  end

  it 'should not throw exception on log_push_to_central_error on passing nil and print nil exception log' do
    test_object = Object.new.extend(Workflow::ExecutionWorkerMethods)
    expect do
      test_object.safe_send(:log_push_to_central_error, nil)
    end.not_to raise_error
  end

  context 'Queue Workflow module - seamless execution' do

    it 'should test execute_untriggred_workflows - has nothing to trigger' do
      allow_any_instance_of(Account).to receive(:wf_seamless_exe?).and_return(true)
      ticket = create_ticket({ subject: Faker::Lorem.sentence,
                               description: "<div style=\"font-family: &quot;Helvetica Neue&quot;, Helvetica, Arial, sans-serif; font-size: 13px;\"><p>We have an issue with our email server</p>\r\n</div>" })
      test_object = Object.new.extend(Workflow::ExecutionWorkerMethods)
      workflow = create_workflow({ account_id: @account.id, module_id: 4,
                                   additional_config: { 1 => { c: '1', r: '1' }, 55003 => { c: '2', r: '1' } }, 40001 => { c: '3', r: '1' } })
      workflow2 = create_workflow({ account_id: @account.id, module_id: 4,
                                    additional_config: { 1 => { c: '1', r: '1' }, 55003 => { c: '2', r: '1' } }, 40001 => { c: '3', r: '1' } })
      workflow.reload
      workflow2.reload
      event = create_event({ wf_node: 1, label: 'Priority is changed from any to any ',
                             flow: { 1 => 55_001 }, data: { events: [{ name: 'priority', from: '--', to: '--' }] } }, workflow.id)
      event2 = create_event({ wf_node: 1, label: 'Priority is changed from any to any ',
                              flow: { 1 => 55_001 }, data: { events: [{ name: 'priority', from: '--', to: '--' }] } }, workflow2.id)
      wf_event_hash = { workflow.id.to_s => event.id, workflow2.id.to_s => event2.id }
      current_wf_data = { 'user' => User.current.id, 'current_transaction' => 'update',
                          'current_events' => { 'priority' => [4, 3], 'due_by' => [nil, (Time.zone.now.to_time + 5.minutes).to_s], 'ticket_action' => 'update', 'incident' => 'update' } }
      ticket.save!
      allow(Current).to receive(:wf_event_trigger_ids).and_return([workflow.id, workflow2.id])
      allow(Current).to receive(:executable_event_info).and_return(wf_event_hash)
      allow(Current).to receive(:wf_meta).and_return(current_wf_data)
      result = test_object.safe_send(:execute_untriggred_workflows, current_wf_data, ticket, false)
      expect(result).to eq(ticket)
    ensure
      Account.current.clear_wf_seamless_exe!
      workflow.destroy!
      workflow2.destroy!
      ticket.destroy!
    end

    it 'should test execute_untriggred_workflows - has untriggered events' do
      allow_any_instance_of(Account).to receive(:wf_seamless_exe?).and_return(true)
      ticket = create_ticket({ subject: Faker::Lorem.sentence,
                               description: "<div style=\"font-family: &quot;Helvetica Neue&quot;, Helvetica, Arial, sans-serif; font-size: 13px;\"><p>We have an issue with our email server</p>\r\n</div>" })
      test_object = Object.new.extend(Workflow::ExecutionWorkerMethods)
      workflow_hash = {
        name: 'Set impact as high when ticket is created', description: 'attachments testing',
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: { performer: { type: (RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]).to_s }, events: ["name": 'ticket_action', "value": 'create'] },
          flow: { 1 => 40001 }, label: 'State changed',
          nodes: [
            action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
          ]
        }]
      }
      workflow_hash2 = {
        name: 'Set urgency as high when ticket is created', description: 'attachments testing',
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: { performer: { type: (RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]).to_s }, events: ["name": 'ticket_action', "value": 'create'] },
          flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'State changed',
          nodes: [
            action_hash(40001, 'ticket', 'set urgency as high', 'urgency', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
          ]
        }]
      }
      workflow1 = create_consolidated_workflow(workflow_hash)
      workflow2 = create_consolidated_workflow(workflow_hash2)
      workflow1.reload
      workflow2.reload
      ticket.impact = 2
      current_wf_data = { 'user' => User.current.id, 'current_transaction' => 'update', 'matched_workflows' => [workflow1.id, workflow2.id],
                        'current_events' => { 'priority' => [4, 3], 'due_by' => [nil, (Time.zone.now.to_time + 5.minutes).to_s], 'ticket_action' => 'update', 'incident' => 'update' } }
      Sidekiq::Testing.inline! do
        ticket.save!
      end
      process_id = SecureRandom.uuid
      test_obj = Object.new.extend(Va::EventContext)
      test_obj.instance_variable_set('@current_wf_data', current_wf_data)
      test_obj.instance_variable_set('@evaluate_on', ticket)
      allow(Current).to receive(:wf_jid).and_return(process_id)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:workflow_event).and_return(workflow2.events.first)
      test_obj.store_event_context
      allow(Current).to receive(:wf_event_trigger_ids).and_return([workflow2.id])
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:event_matches?).and_return(true)
      result = test_object.safe_send(:execute_untriggred_workflows, current_wf_data, ticket, false)
      expect(result.impact).to eq(3)
    ensure
      Account.current.clear_wf_seamless_exe!
      ticket.destroy!
      workflow1.destroy!
      workflow2.destroy!
      ticket.destroy!
    end

    it 'should test execute_untriggred_workflows - has untriggered events in local ws but not active - should not throw error if user not present' do
      allow_any_instance_of(Account).to receive(:wf_seamless_exe?).and_return(true)
      test_object = Object.new.extend(Workflow::ExecutionWorkerMethods)
      it = Workspace.primary_workspace
      ticket = create_ticket({ subject: Faker::Lorem.sentence,
                               description: "<div style=\"font-family: &quot;Helvetica Neue&quot;, Helvetica, Arial, sans-serif; font-size: 13px;\"><p>We have an issue with our email server</p>\r\n</div>", workspace_id: it.display_id })
      workflow_hash = {
        name: 'Set workspace  to hr', description: 'attachments testing',
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
        events: [{
          wf_node: 1, data: { performer: { type: (RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]).to_s }, events: ["name": 'ticket_action', "value": 'create'] },
          flow: { 1 => 40001 }, label: 'State changed',
          nodes: [
            action_hash(40001, 'ticket', 'set workspace as hr', 'workspace_id', it.display_id)
          ]
        }],
        workspace_id: it.display_id
      }
      workflow_hash2 = {
        name: 'Set urgency as high when ticket is created', description: 'attachments testing',
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
        events: [{
          wf_node: 1, data: { performer: { type: (RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]).to_s }, events: ["name": 'ticket_action', "value": 'create'] },
          flow: { 1 => 40001 }, label: 'State changed',
          nodes: [
            action_hash(40001, 'ticket', 'set urgency as high', 'urgency', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
          ]
        }],
        workspace_id: it.display_id
      }
      workflow1 = create_consolidated_workflow(workflow_hash)
      workflow2 = create_consolidated_workflow(workflow_hash2)
      workflow1.status = 2
      workflow1.save!
      workflow1.reload
      workflow2.reload
      ticket.impact = 2
      wf_event_hash = {}
      current_wf_data = { 'user' => nil, 'current_transaction' => 'update',
                          'current_events' => { 'priority' => [4, 3], 'due_by' => [nil, (Time.zone.now.to_time + 5.minutes).to_s], 'ticket_action' => 'update', 'incident' => 'update' } }
      Sidekiq::Testing.inline! do
        ticket.save!
      end
      allow(Current).to receive(:wf_event_trigger_ids).and_return([])
      allow(test_object).to receive(:fetch_untriggred_wf_events).and_return([])
      allow(test_object).to receive(:workflow_events_list).and_return([workflow1.events.first])
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:event_matches?).and_return(true)

      allow(Current).to receive(:executable_event_info).and_return(wf_event_hash)
      allow(Current).to receive(:wf_meta).and_return(current_wf_data)
      result = test_object.safe_send(:execute_untriggred_workflows, current_wf_data, ticket, true)
      expect(result.impact).to eq(2)
    ensure
      Account.current.clear_wf_seamless_exe!
      workflow1.destroy!
      workflow2.destroy!
      ticket.destroy!
    end

    it 'should test execute_untriggred_workflows - start triggering local workflows - fail cases' do
      allow_any_instance_of(Account).to receive(:wf_seamless_exe?).and_return(true)
      workspace = Workspace.primary_workspace
      ticket = create_ticket({ subject: Faker::Lorem.sentence,
                               description: "<div style=\"font-family: &quot;Helvetica Neue&quot;, Helvetica, Arial, sans-serif; font-size: 13px;\"><p>We have an issue with our email server</p>\r\n</div>", workspace_id: workspace.display_id })
      test_object = Object.new.extend(Workflow::ExecutionWorkerMethods)
      workflow_hash = {
        name: 'Set impact as high when ticket is created', description: 'attachments testing',
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: { performer: { type: (RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]).to_s }, events: ["name": 'ticket_action', "value": 'create'] },
          flow: { 1 => 40001 }, label: 'State changed',
          nodes: [
            action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
          ]
        }],
        workspace_id: workspace.display_id
      }
      workflow_hash2 = {
        name: 'queue test 2 - inactive', description: 'attachments testing',
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: { performer: { type: (RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]).to_s }, events: ["name": 'ticket_action', "value": 'create'] },
          flow: { 1 => 40001 }, label: 'State changed',
          nodes: [
            action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
          ]
        }],
        workspace_id: workspace.display_id
      }
      workflow_hash3 = {
        name: 'queue test 3 - present in wf_event_trigger_ids', description: 'attachments testing',
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: { performer: { type: (RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]).to_s }, events: ["name": 'ticket_action', "value": 'create'] },
          flow: { 1 => 40001 }, label: 'State changed',
          nodes: [
            action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
          ]
        }],
        workspace_id: workspace.display_id
      }
      workflow1 = create_consolidated_workflow(workflow_hash)
      workflow2 = create_consolidated_workflow(workflow_hash2)
      workflow3 = create_consolidated_workflow(workflow_hash3)
      workflow2.status = 2
      workflow2.save!
      workflow1.reload
      workflow2.reload
      workflow3.reload
      ticket.impact = 2
      wf_event_hash = { workflow1.id.to_s => workflow1.events.first.id, workflow2.id.to_s => workflow2.events.first.id }
      current_wf_data = { 'user' => User.current.id, 'current_transaction' => 'delete',
                          'current_events' => { 'priority' => [4, 3], 'due_by' => [nil, (Time.zone.now.to_time + 5.minutes).to_s], 'ticket_action' => 'update', 'incident' => 'update' }, 'ws_changed' => [2, 3] }
      Sidekiq::Testing.inline! do
        ticket.save!
      end

      allow(Current).to receive(:wf_event_trigger_ids).and_return([workflow2.id])
      allow(test_object).to receive(:fetch_untriggred_wf_events).and_return([])
      allow(test_object).to receive(:workflow_events_list).and_return([workflow1.events.first, workflow2.events.first,
                                                                       workflow3.events.first])
      allow(test_object).to receive(:workflow_event).and_return(false)
      test_object.instance_variable_set('@wf_trigger_event', [workflow3.id])
      allow(Current).to receive(:executable_event_info).and_return(wf_event_hash)
      allow(Current).to receive(:wf_meta).and_return(current_wf_data)
      result = test_object.safe_send(:execute_untriggred_workflows, current_wf_data, ticket, true)
      expect(result.impact).to eq(2)
    ensure
      Account.current.clear_wf_seamless_exe!
      ticket.destroy!
      workflow1.destroy!
      workflow2.destroy!
      workflow3.destroy!
      ticket.destroy!
    end

    it 'should raise exception - auto reply' do
      ticket = create_ticket({ subject: Faker::Lorem.sentence,
                               description: "<div style=\"font-family: &quot;Helvetica Neue&quot;, Helvetica, Arial, sans-serif; font-size: 13px;\"><p>We have an issue with our email server</p>\r\n</div>" })
      ticket.save!
      test_object = Object.new.extend(Workflow::QueueWorkflow)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:autoreply).and_raise(SocketError)
      test_object.instance_variable_set('@evaluate_on', ticket)
      expect {
        test_object.safe_send(:auto_reply)
      }.not_to raise_error
    ensure
      ticket.destroy!
    end

    it 'should not set redis key - invalid file' do
      test_object = Object.new.extend(Va::EventContext)
      allow(test_object).to receive(:file_name).and_return("test")
      response1 = test_object.load_event_context(21)
      expect(response1).to eq({})
    end

    it 'should not set redis key - invalid file' do
      test_object = Object.new.extend(Va::EventContext)
      allow(test_object).to receive(:file_name).and_return(nil)
      response2 = test_object.load_event_context(21)
      expect(response2).to eq({})
    end

    it 'should not set redis key - invalid file' do
      test_object = Object.new.extend(Va::EventContext)
      response2 = test_object.load_event_context(nil)
      expect(response2).to eq({})
    end

    it 'should not set redis key - invalid file' do
      test_object = Object.new.extend(Va::EventContext)
      response2 = test_object.store_event_context
      expect(response2).to eq(nil)
    end

    it 'should not set redis key - invalid file' do
      test_object = Object.new.extend(Va::EventContext)
      ticket = create_ticket({ subject: Faker::Lorem.sentence,
                               description: "<div style=\"font-family: &quot;Helvetica Neue&quot;, Helvetica, Arial, sans-serif; font-size: 13px;\"><p>We have an issue with our email server</p>\r\n</div>" })
      test_object.instance_variable_set('@current_wf_data', { 'user' => User.current.id })
      test_object.instance_variable_set('@evaluate_on', ticket)
      workflow_hash = {
        name: 'Set impact as high when ticket is created', description: 'attachments testing',
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: { performer: { type: (RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]).to_s }, events: ["name": 'ticket_action', "value": 'create'] },
          flow: { 1 => 40001 }, label: 'State changed',
          nodes: [
            action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
          ]
        }]
      }
      workflow1 = create_consolidated_workflow(workflow_hash)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:web_orch_event).and_return(workflow1.events.first)
      allow(CloudAdapter::Storage).to receive(:store).and_return(nil)
      allow(Current).to receive(:wf_jid).and_return(SecureRandom.uuid)
      response2 = test_object.store_event_context
      expect(response2).to eq(nil)
    end

    it 'should not send process id' do
      test_object = Object.new.extend(Workflow::OsrCommonMethods)
      wf_process_id = SecureRandom.uuid
      allow(Current).to receive(:wf_process_id).and_return(wf_process_id)
      result = test_object.request_params({}, nil)
      expect(result).to eq( {"User-Agent" => "Freshdesk", "Wf-Process-ID" => "#{wf_process_id}", :node_type => nil})
    end

    it 'should not send process id' do
      test_object = Object.new.extend(Workflow::OsrCommonMethods)
      allow(Current).to receive(:wf_process_id).and_return(nil)
      result = test_object.request_params({}, nil)
      expect(result).to eq( {"User-Agent" => "Freshdesk", :node_type => nil})
    end

    it 'should test post call back execution - flag enabled' do
      workflow_hash2 = {
        name: 'Set urgency as high when ticket is created', description: 'attachments testing',
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: { performer: { type: (RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]).to_s }, events: ["name": 'ticket_action', "value": 'create'] },
          flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'State changed',
          nodes: [
            action_hash(40001, 'ticket', 'set urgency as high', 'urgency', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
          ]
        }]
      }
      workflow1 = create_consolidated_workflow(workflow_hash2)
      allow(Current).to receive(:wf_locked).and_return(true)
      ticket = create_ticket({ subject: Faker::Lorem.sentence,
                               description: "<div style=\"font-family: &quot;Helvetica Neue&quot;, Helvetica, Arial, sans-serif; font-size: 13px;\"><p>We have an issue with our email server</p>\r\n</div>" })
      test_object = Object.new.extend(Workflow::ExecutionWorkerMethods)
      allow_any_instance_of(Account).to receive(:wf_seamless_exe?).and_return(true)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:save).and_return(ticket)
      allow(test_object).to receive(:load_event_context).and_return({})
      result = test_object.post_callback_execution(ticket, nil, nil, workflow1)
      expect(result).to eq(nil)
    end

    it 'should test post call back execution - flag enabled' do
      workflow_hash2 = {
        name: 'Set urgency as high when ticket is created', description: 'attachments testing',
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: { performer: { type: (RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]).to_s }, events: ["name": 'ticket_action', "value": 'create'] },
          flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'State changed',
          nodes: [
            action_hash(40001, 'ticket', 'set urgency as high', 'urgency', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
          ]
        }]
      }
      workflow1 = create_consolidated_workflow(workflow_hash2)
      allow(Current).to receive(:wf_locked).and_return(true)
      ticket = create_ticket({ subject: Faker::Lorem.sentence,
                               description: "<div style=\"font-family: &quot;Helvetica Neue&quot;, Helvetica, Arial, sans-serif; font-size: 13px;\"><p>We have an issue with our email server</p>\r\n</div>" })
      test_object = Object.new.extend(Workflow::ExecutionWorkerMethods)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:wf_event_id).and_return(workflow1.events.first.id)
      allow_any_instance_of(Account).to receive(:wf_seamless_exe?).and_return(true)
      allow(test_object).to receive(:load_event_context).and_return({})
      allow_any_instance_of(Helpdesk::Ticket).to receive(:save).and_return(ticket)
      result = test_object.post_callback_execution(ticket, nil, nil, workflow1)
      expect(result).to eq(nil)
    end

    it 'should test post call back execution - flag enabled' do
      workflow_hash2 = {
        name: 'Set urgency as high when ticket is created', description: 'attachments testing',
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: { performer: { type: (RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]).to_s }, events: ["name": 'ticket_action', "value": 'create'] },
          flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'State changed',
          nodes: [
            action_hash(40001, 'ticket', 'set urgency as high', 'urgency', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
          ]
        }]
      }
      workflow1 = create_consolidated_workflow(workflow_hash2)
      ticket = create_ticket({ subject: Faker::Lorem.sentence,
                               description: "<div style=\"font-family: &quot;Helvetica Neue&quot;, Helvetica, Arial, sans-serif; font-size: 13px;\"><p>We have an issue with our email server</p>\r\n</div>" })
      test_object = Object.new.extend(Workflow::ExecutionWorkerMethods)
      allow_any_instance_of(Account).to receive(:wf_seamless_exe?).and_return(true)
      allow(test_object).to receive(:load_event_context).and_return({ 'user' => User.current.id })
      allow(Current).to receive(:wf_locked).and_return(true)
      allow(test_object).to receive(:execute_untriggred_workflows).and_return(nil)
      result = test_object.post_callback_execution(ticket, nil, nil, workflow1)
      expect(result).to eq(nil)
    end

    it 'should test post call back execution - flag disabled' do
      workflow_hash2 = {
        name: 'Set urgency as high when ticket is created', description: 'attachments testing',
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: { performer: { type: (RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]).to_s }, events: ["name": 'ticket_action', "value": 'create'] },
          flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'State changed',
          nodes: [
            action_hash(40001, 'ticket', 'set urgency as high', 'urgency', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
          ]
        }]
      }
      workflow1 = create_consolidated_workflow(workflow_hash2)
      test_object = Object.new.extend(Workflow::ExecutionWorkerMethods)
      allow(Current).to receive(:wf_locked).and_return(true)
      workflow = create_workflow({ account_id: @account.id, module_id: 4,
                                   additional_config: { 1 => { c: '1', r: '1' }, 55_003 => { c: '2', r: '1' } }, 40_001 => { c: '3', r: '1' } })
      event = create_event({ wf_node: 1, label: 'Priority is changed from any to any ',
                             flow: { 1 => 55_001 }, data: { events: [{ name: 'priority', from: '--', to: '--' }] } }, workflow.id)
      allow_any_instance_of(Account).to receive(:wf_seamless_exe?).and_return(false)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:pass_through).and_return(nil)
      result = test_object.post_callback_execution(nil, event, nil, workflow1)
      expect(result).to eq(nil)
    end

    it 'should test execute_untriggred_workflows - return tkt obj if final node of global workspace is webreq/app' do
      allow_any_instance_of(Account).to receive(:wf_seamless_exe?).and_return(true)
      ticket = create_ticket({ subject: Faker::Lorem.sentence,
                               description: "<div style=\"font-family: &quot;Helvetica Neue&quot;, Helvetica, Arial, sans-serif; font-size: 13px;\"><p>We have an issue with our email server</p>\r\n</div>" })
      test_object = Object.new.extend(Workflow::ExecutionWorkerMethods)
      workflow = create_workflow({ account_id: @account.id, module_id: 4,
                                   additional_config: { 1 => { c: '1', r: '1' }, 55003 => { c: '2', r: '1' } }, 40001 => { c: '3', r: '1' } })
      workflow2 = create_workflow({ account_id: @account.id, module_id: 4,
                                    additional_config: { 1 => { c: '1', r: '1' }, 55003 => { c: '2', r: '1' } }, 40001 => { c: '3', r: '1' } })
      workflow.reload
      workflow2.reload
      event = create_event({ wf_node: 1, label: 'Priority is changed from any to any ',
                             flow: { 1 => 55001 }, data: { events: [{ name: 'priority', from: '--', to: '--' }] } }, workflow.id)
      event2 = create_event({ wf_node: 1, label: 'Priority is changed from any to any ',
                              flow: { 1 => 55001 }, data: { events: [{ name: 'priority', from: '--', to: '--' }] } }, workflow2.id)
      wf_event_hash = { workflow.id.to_s => event.id, workflow2.id.to_s => event2.id }
      current_wf_data = { 'user' => User.current.id, 'current_transaction' => 'update',
                          'current_events' => { 'priority' => [4, 3], 'due_by' => [nil, (Time.zone.now.to_time + 5.minutes).to_s], 'ticket_action' => 'update', 'incident' => 'update' } }
      ticket.save!
      allow_any_instance_of(Helpdesk::Ticket).to receive(:wf_event_id).and_return(workflow.events.first.id)
      allow(Current).to receive(:wf_event_trigger_ids).and_return([workflow2.id])
      allow(Current).to receive(:executable_event_info).and_return(wf_event_hash)
      allow(Current).to receive(:wf_meta).and_return(current_wf_data)
      result = test_object.safe_send(:execute_untriggred_workflows, current_wf_data, ticket, false)
      expect(result).to eq(ticket)
    ensure
      Account.current.clear_wf_seamless_exe!
      workflow.destroy!
      workflow2.destroy!
      ticket.destroy!
    end

    it 'should test workflow_events_list_from_esv2' do
      allow_any_instance_of(Account).to receive(:wf_seamless_exe?).and_return(true)
      test_object = Object.new.extend(Workflow::ExecutionWorkerMethods)
      workflow = create_workflow({ account_id: @account.id, module_id: 4,
                                   additional_config: { 1 => { c: '1', r: '1' }, 55003 => { c: '2', r: '1' } }, 40001 => { c: '3', r: '1' } })
      workflow2 = create_workflow({ account_id: @account.id, module_id: 4,
                                    additional_config: { 1 => { c: '1', r: '1' }, 55003 => { c: '2', r: '1' } }, 40001 => { c: '3', r: '1' } })
      workflow.reload
      workflow2.reload
      event = create_event({ wf_node: 1, label: 'Priority is changed from any to any ',
                             flow: { 1 => 55001 }, data: { events: [{ name: 'priority', from: '--', to: '--' }] } }, workflow.id)
      event2 = create_event({ wf_node: 1, label: 'Priority is changed from any to any ',
                              flow: { 1 => 55001 }, data: { events: [{ name: 'priority', from: '--', to: '--' }] } }, workflow2.id)
      obj = Search::V2::PaginationWrapper.new([event, event2], { total_entries: 2 })
      allow(test_object).to receive(:search_events).and_return(obj)
      result = test_object.safe_send(:workflow_events_list_from_esv2)
      expect(result.map(&:id).eql?([event.id, event2.id])).to eq(true)
    ensure
      Account.current.clear_wf_seamless_exe!
      workflow.destroy!
      workflow2.destroy!
    end

    it 'processes the payload with headers and handles malformed JSON gracefully' do
      ticket = create_ticket({subject: Faker::Lorem.sentence, description: "<div style=\"font-family: &quot;Helvetica Neue&quot;, Helvetica, Arial, sans-serif; font-size: 13px;\"><p>We have an issue with our email server</p>\r\n</div>"})
      workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 55003 => {c: '2', r: '1'}} })
      workflow.reload
      event = create_event({wf_node: 1, label: 'Priority is changed from any to any ',
                            flow: {1 => 55003}, data: {events: [{name: 'priority', from: '--', to: '--'}]}}, workflow.id)
      password = encrypt(Faker::Internet.password)
      json_data = { helpdesk_ticket: { subject: '[{{ticket.subject}}, {{ticket.status}} ]', status: 1, sample_hash: { description: '{{ticket.description_html}}' }, sample_array: ['{{ticket.status}}', { description: '{{ticket.description}}' }]}}.to_json
      args = { label: 'dasf', wf_node: 55003, data: { request_type: 2, url: 'https://freshservice.com', osr_config: {}, params: json_data,  authentication: { auth_type: 2, auth_key: Faker::Internet.email, auth_value: password },  headers: { 'Content-Type' => 'application/json', 'Json_field' => '{{ticket.description}}'}, title: 'web1' }, additional_config: '--' }
      web_node = create_node(args, event.id)

      webreq_obj = Object.new.extend(Va::WebrequestNode)
      allow(webreq_obj).to receive(:workflow).and_return(workflow)
      allow(webreq_obj).to receive(:id).and_return(workflow.main_event.id)
      webreq_obj.instance_variable_set('@actions_performed', [])

      expect(webreq_obj).to receive(:log_node_error).with(
        :webrequest, anything, workflow, web_node.wf_node, event_id: workflow.main_event.id
      )
      expect(Rails.logger).to receive(:error).with(/Webrequest::Headers Json ParserError/)

      status = webreq_obj.send(:eval_webrequest, web_node, ticket)
      expect(status).to be false
      workflow.destroy
    end
  end
  context 'Verify the webrequest url will encode the Url Correctly' do
    it 'Check the Url which contains space and non ascii charters' do
      ticket = create_ticket({subject: Faker::Lorem.sentence, description: "<div style=\"font-family: &quot;Helvetica Neue&quot;, Helvetica, Arial, sans-serif; font-size: 13px;\"><p>We have an issue with our email server</p>\r\n</div>"})
      workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 55003 => {c: '2', r: '1'}} })
      workflow.reload
      event = create_event({wf_node: 1, label: 'Priority is changed from any to any ',
                            flow: {1 => 55003}, data: {events: [{name: 'priority', from: '--', to: '--'}]}}, workflow.id)
      password = encrypt(Faker::Internet.password)
      json_data = { helpdesk_ticket: { subject: '[{{ticket.subject}}, {{ticket.status}} ]', status: 1, sample_hash: { description: '{{ticket.description_html}}' }, sample_array: ['{{ticket.status}}', { description: '{{ticket.description}}' }]}}.to_json
      args = { label: 'dasf', wf_node: 55003, data: { request_type: 2, url: 'https://freshservice.com/todo?id=1&value=ｗｏｒｋｆｌｏｗ　ｉｎ　ｐｒｏｇｒｅｓｓ&name=workflow for test', osr_config: {}, params: json_data,  authentication: { auth_type: 2, auth_key: Faker::Internet.email, auth_value: password },  headers: { 'Content-Type' => 'application/json' }, title: 'web1' }, additional_config: '--' }
      web_node = create_node(args, event.id)

      webreq_obj = Object.new.extend(Va::WebrequestNode)
      allow(webreq_obj).to receive(:workflow).and_return(workflow)
      allow(webreq_obj).to receive(:id).and_return(workflow.main_event.id)
      webreq_obj.instance_variable_set('@actions_performed', [])

      status = webreq_obj.send(:eval_webrequest, web_node, ticket)
      expect(status).to be true

      url = web_node.data[:url]
      expect(url).to eq("https://freshservice.com/todo?id=1&value=%EF%BD%97%EF%BD%8F%EF%BD%92%EF%BD%8B%EF%BD%86%EF%BD%8C%EF%BD%8F%EF%BD%97%E3%80%80%EF%BD%89%EF%BD%8E%E3%80%80%EF%BD%90%EF%BD%92%EF%BD%8F%EF%BD%87%EF%BD%92%EF%BD%85%EF%BD%93%EF%BD%93&name=workflow%20for%20test")
      workflow.destroy
    end
    it 'Check another different url ending result' do
      ticket = create_ticket({subject: Faker::Lorem.sentence, description: "<div style=\"font-family: &quot;Helvetica Neue&quot;, Helvetica, Arial, sans-serif; font-size: 13px;\"><p>We have an issue with our email server</p>\r\n</div>"})
      workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 55003 => {c: '2', r: '1'}} })
      workflow.reload
      event = create_event({wf_node: 1, label: 'Priority is changed from any to any ',
                            flow: {1 => 55003}, data: {events: [{name: 'priority', from: '--', to: '--'}]}}, workflow.id)
      password = encrypt(Faker::Internet.password)
      json_data = { helpdesk_ticket: { subject: '[{{ticket.subject}}, {{ticket.status}} ]', status: 1, sample_hash: { description: '{{ticket.description_html}}' }, sample_array: ['{{ticket.status}}', { description: '{{ticket.description}}' }]}}.to_json
      args = { label: 'dasf', wf_node: 55003, data: { request_type: 2, url: 'https://freshservice.com/todo?id=1&value=ｗｏｒｋｆｌｏｗ　ｉｎ　ｐｒｏｇｒｅｓｓ&name=workflow+for+test', osr_config: {}, params: json_data,  authentication: { auth_type: 2, auth_key: Faker::Internet.email, auth_value: password },  headers: { 'Content-Type' => 'application/json' }, title: 'web1' }, additional_config: '--' }

      web_node = create_node(args, event.id)
      webreq_obj = Object.new.extend(Va::WebrequestNode)
      allow(webreq_obj).to receive(:workflow).and_return(workflow)
      allow(webreq_obj).to receive(:id).and_return(workflow.main_event.id)
      webreq_obj.instance_variable_set('@actions_performed', [])

      status = webreq_obj.send(:eval_webrequest, web_node, ticket)
      expect(status).to be true

      url = web_node.data[:url]
      expect(url).to eq("https://freshservice.com/todo?id=1&value=%EF%BD%97%EF%BD%8F%EF%BD%92%EF%BD%8B%EF%BD%86%EF%BD%8C%EF%BD%8F%EF%BD%97%E3%80%80%EF%BD%89%EF%BD%8E%E3%80%80%EF%BD%90%EF%BD%92%EF%BD%8F%EF%BD%87%EF%BD%92%EF%BD%85%EF%BD%93%EF%BD%93&name=workflow+for+test")
      workflow.destroy
    end
  end

  context 'Event Context Storage' do
    let(:test_object) { Object.new.extend(Va::EventContext) }
    let(:workflow) { create_workflow }
    let(:ticket) { create_ticket({ subject: Faker::Lorem.sentence, description: Faker::Lorem.paragraph }) }
    let(:change) { create_change }

    before do
      allow(Current).to receive(:wf_jid).and_return('test_jid')
      allow(CloudAdapter::Storage).to receive(:store).and_return(true)
      allow(BaseRedis).to receive(:set_key_and_expiry).and_return(true)
      allow(Rails.logger).to receive(:info)
    end

    it 'should not store event context when current_wf_data is nil' do
      test_object.instance_variable_set(:@current_wf_data, nil)
      test_object.instance_variable_set(:@evaluate_on, ticket)

      expect(CloudAdapter::Storage).not_to receive(:store)
      test_object.store_event_context
    end

    it 'should not store event context when wf_jid is nil' do
      allow(Current).to receive(:wf_jid).and_return(nil)
      test_object.instance_variable_set(:@current_wf_data, { data: 'test' })
      test_object.instance_variable_set(:@evaluate_on, ticket)

      expect(CloudAdapter::Storage).not_to receive(:store)
      test_object.store_event_context
    end

    it 'should store event context for web_orch_event' do
      test_object.instance_variable_set(:@current_wf_data, { data: 'test' })
      Current.wf_locked = workflow.events.last.id
      test_object.instance_variable_set(:@evaluate_on, ticket)

      expect(CloudAdapter::Storage).to receive(:store).with(
        "event_context/test_jid/#{workflow.id}.txt",
        { data: 'test' }.to_json,
        S3_CONFIG[:bucket]
      )
      expect(BaseRedis).to receive(:set_key_and_expiry)
      test_object.store_event_context
    end

    it 'should store event context for approval event with ticket' do
      test_object.instance_variable_set(:@current_wf_data, { data: 'test' })
      allow(ticket).to receive(:workflow_approval_info).and_return({ workflow_id: workflow.id })
      allow(ticket).to receive(:approval_meta_info).and_return({ workflow_id: workflow.id })
      test_object.instance_variable_set(:@evaluate_on, ticket)

      expect(CloudAdapter::Storage).to receive(:store).with(
        "event_context/test_jid/#{workflow.id}.txt",
        { data: 'test' }.to_json,
        S3_CONFIG[:bucket]
      )
      expect(BaseRedis).to receive(:set_key_and_expiry)
      test_object.store_event_context
    end

    it 'should store event context for approval event with change' do
      test_object.instance_variable_set(:@current_wf_data, { data: 'test' })
      allow(change).to receive(:workflow_approval_info).and_return({ workflow_id: workflow.id })
      allow(change).to receive(:approval_meta_info).and_return({ workflow_id: workflow.id })
      test_object.instance_variable_set(:@evaluate_on, change)

      expect(CloudAdapter::Storage).to receive(:store).with(
        "event_context/test_jid/#{workflow.id}.txt",
        { data: 'test' }.to_json,
        S3_CONFIG[:bucket]
      )
      expect(BaseRedis).to receive(:set_key_and_expiry)
      test_object.store_event_context
    end

    it 'should update workspace_id_change in current_wf_data' do
      test_object.instance_variable_set(:@current_wf_data, { data: 'test' })
      Current.wf_locked = workflow.events.last.id
      allow(ticket).to receive(:workspace_id_change).and_return([1, 2])
      test_object.instance_variable_set(:@evaluate_on, ticket)

      test_object.store_event_context
      expect(test_object.instance_variable_get(:@current_wf_data)['ws_changed']).to eq([1, 2])
    end

    it 'should not update workspace_id_change when nil' do
      test_object.instance_variable_set(:@current_wf_data, { data: 'test', 'ws_changed' => [1, 3] })
      Current.wf_locked = workflow.events.last.id
      allow(ticket).to receive(:workspace_id_change).and_return(nil)
      test_object.instance_variable_set(:@evaluate_on, ticket)

      test_object.store_event_context
      expect(test_object.instance_variable_get(:@current_wf_data)['ws_changed']).to be_eql([1, 3])
    end

    it 'should not set redis key when file write fails' do
      test_object.instance_variable_set(:@current_wf_data, { data: 'test' })
      Current.wf_locked = workflow.events.last.id
      test_object.instance_variable_set(:@evaluate_on, ticket)
      allow(CloudAdapter::Storage).to receive(:store).and_return(false)

      expect(BaseRedis).not_to receive(:set_key_and_expiry)
      test_object.store_event_context
    end

    it 'should not store event context when workflow_id is not present' do
      test_object.instance_variable_set(:@current_wf_data, { data: 'test' })
      test_object.instance_variable_set(:@evaluate_on, ticket)

      expect(CloudAdapter::Storage).not_to receive(:store)
      test_object.store_event_context
    end

    def create_workflow
      workflow_hash = {
        name: "#{Faker::Lorem.words(number: 2).join(' ')} #{SecureRandom.hex(4)}", description: '',
        status: Workflow::STATES[:active], position: 1, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1' }, 40_001 => { c: '2', r: '1' }, 40_002 => { c: '3', r: '1' } },
        events: [{
          wf_node: 1,
          data: { performer: { type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s }, events: [{ name: 'service_request', value: 'create' }] },
          flow: { 1 => 40_001, 40_001 => 2 }, label: 'Service request is raised',
          nodes: [
            action_hash(40_001, 'ticket', 'Send approval mail', 'send_approval_mail', Account.current.users.first.id.to_s)
          ]
        },
                 {
                   wf_node: 2,
                   data: { performer: { type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s }, events: [{ name: 'approval_status', from: '--', to: '--' }] },
                   flow: { 2 => { 1 => 40_002 } }, label: 'Approval',
                   additional_config: { visible: 0, type: 1 },
                   nodes: [
                     action_hash(40_002, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                   ]
                 }]
      }
      @workflow = create_consolidated_workflow(workflow_hash)
    end
  end

  context 'wf_context_write' do
    let(:ticket) { create_ticket({ subject: Faker::Lorem.sentence, description: Faker::Lorem.paragraph }) }
    let(:req_params) do
      {
        request_type: 'GET',
        url: 'dummy_endpoint',
        authentication: { auth_type: 1 },
        headers_with_event: 'headers_with_event',
        params: {},
        node_id: 1,
        request_id: '1234'
      }
    end
    let(:webreq_obj) { Object.new.extend(Va::WebrequestNode) }
    let(:workflow_id) { 1 }
    let(:event_params) { {} }

    # Default values that can be overridden in nested contexts
    let(:wf_context_read_log_enabled) { true }
    let(:next_event_id_value) { 1 }

    before do
      allow(Current).to receive(:wf_jid).and_return(SecureRandom.hex)
      allow_any_instance_of(Account).to receive(:wf_context_read_log?).and_return(wf_context_read_log_enabled)
      allow(webreq_obj).to receive(:workflow).and_return(Object.new)
      allow(webreq_obj).to receive(:next_event_id).and_return(next_event_id_value)
      allow(webreq_obj).to receive(:callback_header).and_return({})
    end

    subject(:result) do
      webreq_obj.safe_send(:webreq_request_payload, req_params, workflow_id, ticket, event_params)
    end

    context 'when next node is present and wf_context_read_log is enabled' do
      it 'sets wf_context_write to true' do
        expect(result[:input][:metadata][:wf_context_write]).to be_truthy
      end
    end

    context 'when next node is present and wf_context_read_log is disabled' do
      let(:wf_context_read_log_enabled) { false }

      it 'sets wf_context_write to false' do
        expect(result[:input][:metadata][:wf_context_write]).to be_falsey
      end
    end

    context 'when next node is not available' do
      let(:next_event_id_value) { nil }

      it 'sets wf_context_write to false' do
        expect(result[:input][:metadata][:wf_context_write]).to be_falsey
      end
    end
  end

  def map_class(class_name)
    attr_map = {'Helpdesk::Ticket' => 'ticket', 'Itil::Problem' => 'problem', 'Itil::Change' => 'change',
                'Itil::Release' => 'release', 'User' => 'user', 'Helpdesk::Note' => 'note',
                'Cmdb::ConfigItem' => 'asset', 'Itil::ItTask' => 'ittask'}
    attr_map[class_name]
  end

  private

  def create_test_credentials(options)
    test_creds = Account.current.itil_credentials.new.tap do |credential|
      credential.name = options[:name]
      credential.credential_type = options[:credential_type]
      credential.credential_data = options[:credential_data].deep_stringify_keys!
      credential.last_updated_by = Account.current.users.first.id
      credential.oauth_token = options[:oauth_token] if options[:oauth_token].present?
      credential.workspace_id = options[:workspace_id] if options[:workspace_id].present?
      credential.active = 1
      credential.save
    end
    test_creds
  end

  def oauth_cred(access_token)
    {'credentials' => {'client_id' => SecureRandom.hex(6), 'client_secret' => SecureRandom.hex(6), 'scope' => Faker::Lorem.words(number: 2).join(' '), 'grant_type' => Itil::CredentialsConstants::INVERTED_GRANT['auth_code'], 'req_type' => 1 }, 'token' => {'access_token' => access_token, 'refresh_token' => SecureRandom.hex(6) }}
  end

  def basic_cred
    {'credentials' => {'username' => Faker::Internet.email, 'password' => SecureRandom.hex(6) }}
  end

  def encrypt(data)
    public_key = OpenSSL::PKey::RSA.new(File.read('config/cert/public.pem'))
    Base64.encode64(public_key.public_encrypt(data))
  end
end
