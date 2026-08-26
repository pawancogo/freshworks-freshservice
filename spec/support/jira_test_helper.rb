# frozen_string_literal: true
module JiraTestHelper
  # rubocop:disable Cop/CopDisableFinder, PerceivedComplexity, CyclomaticComplexity
  def jira_app_configs(params = {})
    {
      title: 'Atlassian Jira',
      domain: 'https://freshbugs.atlassian.net',
      jira_note: 'Freshservice {{item.claz_name}} # {{item.id}} - {{item.description_text}}',
      auth_key: 'abcd',
      customFieldId: 'customfield_10052',
      customFieldName: 'Freshservice Tickets',
      password: '1234',
      itil_problem_status_sync: params[:itil_problem_status_sync] || '',
      itil_change_status_sync: params[:itil_change_status_sync] || 'none',
      itil_release_status_sync: params[:itll_release_status_sync] || 'none',
      itil_comment_sync: params[:itil_comment_sync] || 'none',
      jira_itil_problem_status_sync: params[:jira_itil_problem_status_sync] || 'none',
      jira_itil_change_status_sync: params[:jira_itil_change_status_sync] || 'none',
      jira_itil_release_status_sync: params[:jira_itil_release_status_sync] || 'none',
      jira_comment_sync_in_problem: params[:jira_comment_sync_in_problem] || 'none',
      jira_comment_sync_in_change: params[:jira_comment_sync_in_change] || 'none',
      jira_comment_sync_in_release: params[:jira_comment_sync_in_release] || 'none',
      fd_status_sync: params[:fd_status_sync] || 'none',
      fd_comment_sync: params[:fd_comment_sync] || 'none',
      jira_status_sync: params[:jira_status_sync] || 'none',
      jira_comment_sync: params[:jira_comment_sync] || 'none',
      exclude_attachment_sync: params[:exclude_attachment_sync] || 0,
      status: {}
    }.stringify_keys
  end
  # rubocop:enable Cop/CopDisableFinder, PerceivedComplexity, CyclomaticComplexity

  def project_issues_resp
    {
      'res_projects': [
        {
          'expand': 'description,lead,issueTypes,url,projectKeys,permissions,insight',
          'self': 'https://freshbugs.atlassian.net/rest/api/2/project/10003',
          'id': '10003',
          'key': 'AIS',
          'name': 'Acme IT support',
          'avatarUrls': {
            '48x48': 'https://freshbugs.atlassian.net/rest/api/2/universal_avatar/view/type/project/avatar/10324',
            '24x24': 'https://freshbugs.atlassian.net/rest/api/2/universal_avatar/view/type/project/avatar/10324?size=small',
            '16x16': 'https://freshbugs.atlassian.net/rest/api/2/universal_avatar/view/type/project/avatar/10324?size=xsmall',
            '32x32': 'https://freshbugs.atlassian.net/rest/api/2/universal_avatar/view/type/project/avatar/10324?size=medium'
          },
          'projectTypeKey': 'software',
          'simplified': false,
          'style': 'classic',
          'isPrivate': false,
          'properties': {}
        },
        {
          'expand': 'description,lead,issueTypes,url,projectKeys,permissions,insight',
          'self': 'https://freshbugs.atlassian.net/rest/api/2/project/10011',
          'id': '10011',
          'key': 'DF',
          'name': 'Default fields',
          'avatarUrls': {
            '48x48': 'https://freshbugs.atlassian.net/rest/api/2/universal_avatar/view/type/project/avatar/10407',
            '24x24': 'https://freshbugs.atlassian.net/rest/api/2/universal_avatar/view/type/project/avatar/10407?size=small',
            '16x16': 'https://freshbugs.atlassian.net/rest/api/2/universal_avatar/view/type/project/avatar/10407?size=xsmall',
            '32x32': 'https://freshbugs.atlassian.net/rest/api/2/universal_avatar/view/type/project/avatar/10407?size=medium'
          },
          'projectTypeKey': 'software',
          'simplified': false,
          'style': 'classic',
          'isPrivate': false,
          'properties': {}
        }
      ],
      'res_issues': []
    }

  end

  def jira_fetch_project_issues_resp
    { 'exception': false, 'error': '', 'json_data': [
      {'expand': 'description,lead,issueTypes,url,projectKeys,permissions,insight', 'self': 'https://freshbugs.atlassian.net/rest/api/2/project/10003', 'id': '10003', 'key': 'AIS', 'name': 'Acme IT support', 'avatarUrls': {'48x48': 'https://freshbugs.atlassian.net/rest/api/2/universal_avatar/view/type/project/avatar/10324', '24x24': 'https://freshbugs.atlassian.net/rest/api/2/universal_avatar/view/type/project/avatar/10324?size=small', '16x16': 'https://freshbugs.atlassian.net/rest/api/2/universal_avatar/view/type/project/avatar/10324?size=xsmall', '32x32': 'https://freshbugs.atlassian.net/rest/api/2/universal_avatar/view/type/project/avatar/10324?size=medium'}, 'projectTypeKey': 'software', 'simplified': false, 'style': 'classic', 'isPrivate': false, 'properties': {}},
      {'expand': 'description,lead,issueTypes,url,projectKeys,permissions,insight', 'self': 'https://freshbugs.atlassian.net/rest/api/2/project/10011', 'id': '10011', 'key': 'DF', 'name': 'Default fields', 'avatarUrls': {'48x48': 'https://freshbugs.atlassian.net/rest/api/2/universal_avatar/view/type/project/avatar/10407', '24x24': 'https://freshbugs.atlassian.net/rest/api/2/universal_avatar/view/type/project/avatar/10407?size=small', '16x16': 'https://freshbugs.atlassian.net/rest/api/2/universal_avatar/view/type/project/avatar/10407?size=xsmall', '32x32': 'https://freshbugs.atlassian.net/rest/api/2/universal_avatar/view/type/project/avatar/10407?size=medium'}, 'projectTypeKey': 'software', 'simplified': false, 'style': 'classic', 'isPrivate': false, 'properties': {}}
    ]}
  end

  def jira_create_payload(ticket_id)
    {
      'fields': {
        'project': {
          'id': '10003'
        },
        'issuetype': {
          'id': '10002'
        },
        'timetracking': {
          'originalEstimate': '1d',
          'remainingEstimate': '1d'
        },
        'summary': 'Request for Mino Req : Adobe Illustrator CC',
        'customfield_10084': '2022-02-07',
        'customfield_10085': '2022-02-16T18:30:00.000Z',
        'reporter': {
          'id': '5a61c9fb06ee1074f518f6c8'
        },
        'labels': [
          'l1'
        ],
        'description': ''
      },
      'local_integratable_id': ticket_id,
      'local_integratable_type': 'Helpdesk::Ticket'
    }
  end

  def create_jira_resp
    {'exception': false, 'error': '', 'json_data': {'id': '74115', 'key': 'MINO-1', 'self': 'https://freshbugs.atlassian.net/rest/api/latest/issue/74115'}}
  end

  def create_jira_with_key_resp
    {'exception': false, 'error': '', 'json_data': {'id' => '74115', 'key' => 'MINO-1', 'self' => 'https://freshbugs.atlassian.net/rest/api/latest/issue/74115'}}
  end
end
