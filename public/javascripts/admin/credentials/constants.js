var CREDENTIALS_CONSTANTS = {
    API_URL_LIST: {
        INDEX: "/credentials",
        CREATE: "/credentials",
        SHOW: "/credentials/{id}",
        UPDATE: "/credentials/{id}",
        DELETE: "/credentials/{id}",
        AUTHENTICATE: "/credentials/authenticate_token",
        POLLER: "/credentials/check_oauth_response"
    },

    CREDENTIAL_TYPES: {
        1: "API Key",
        2: "Basic Auth",
        3: "No Auth",
        4: "OAuth 2.0"
    },
    CREDENTIAL_TYPES_FOR_OAUTH_AND_INLINE: {
        1: "API Key",
        4: "OAuth 2.0"
    },
    CREDENTIAL_TYPES_FOR_DEVOPS: {
        5: "Personal Access Token"
    },
    GRANT_TYPES: {
        1: "Authorization Code",
        2: "Client Credentials"
    },
    REQUEST_TYPES: {
        1: "request_header",
        2: "request_body"
    },
    APP_MAPPING: {
        "...": { "token_url": "", "auth_url": "", "scope": "", "document": "#" },
        "dropbox_-_saas_management": {
            "token_url": "https://www.dropbox.com/oauth2/token",
            "auth_url": "https://www.dropbox.com/oauth2/authorize?token_access_type=offline",
            "scope": "team_data.member,files.metadata.read,files.content.read,files.content.write,groups.read,groups.write,members.read,members.write,members.delete,account_info.read,team_info.read,sessions.list,events.read",
            "document": "https://support.freshservice.com/en/support/solutions/articles/50000004103"
        },
        "pagerduty_-_orch": {
            "token_url": "https://app.pagerduty.com/oauth/token",
            "auth_url": "https://app.pagerduty.com/oauth/authorize",
            "scope": "Read/Write",
            "document": "https://support.freshservice.com/en/support/solutions/articles/50000004274-installation-guide-for-pagerduty-orchestration-app-using-credentials-store-oauth-2-0-"
        },
        "zoom_-_orch": {
            "token_url": "https://zoom.us/oauth/token",
            "auth_url": "https://zoom.us/oauth/authorize",
            "scope": "",
            "document": "https://support.freshservice.com/en/support/solutions/articles/50000006143-installation-guide-for-zoom-orch-app-using-oauth-authentication"
        },
        "jira_-_orch": {
            "token_url": "https://auth.atlassian.com/oauth/token",
            "auth_url": "https://auth.atlassian.com/authorize?audience=api.atlassian.com&state=${YOUR_USER_BOUND_VALUE}&response_type=code&prompt=consent",
            "scope": "read:jira-work,read:user:jira,read:audit-log:jira,read:jira-user,read:license:jira,offline_access,write:jira-work,manage:jira-configuration,read:group:jira,read:issue:jira",
            "document": "https://support.freshservice.com/support/solutions/articles/50000003500"
        },
        "adobe_sign_-_orch": {
            "token_url": "https://api.na4.adobesign.com/oauth/v2/token",
            "auth_url": "https://secure.na4.adobesign.com/public/oauth/v2",
            "scope": "agreement_read,user_read,agreement_write,agreement_send,user_write",
            "document": "https://support.freshservice.com/support/solutions/articles/50000011172-installation-guide-for-adobe-orch-app-using-oauth-authentication"
        }
    },
    APP_MAPPING_DEVOPS: {
        "github_devops": { "token_url": "", "auth_url": "", "scope": "", "document": "https://support.freshservice.com/en/support/solutions/articles/50000009963-integrate-freshservice-with-github-devops-tools" },
        "azure_devops": { "token_url": "", "auth_url": "", "scope": "", "document": "https://support.freshservice.com/en/support/solutions/articles/50000009755-integrate-freshservice-with-azure-devops" },
        "jira_devops": { "token_url": "", "auth_url": "", "scope": "", "document": "https://support.freshservice.com/en/support/solutions/articles/50000009962-integrate-freshservice-with-jira-devops-tools" },
    },
    ORCH_OAUTH_ONLY_APPS_LIST: ["dropbox_-_saas_management","zoom_-_orch", "jira_-_orch", "adobe_sign_-_orch"],
    ORCH_API_KEY_AND_OAUTH_APPS_LIST: ["pagerduty_-_orch"],
    CREDENTIALS_TYPE_APP_MAP : {
        "pagerduty_-_orch": [1, 4],
        "adobe_sign_-_orch": [4],
        "...": [1,2,3,4]
    },
    OAUTH_CRED_TYPE_ID: 4
}
