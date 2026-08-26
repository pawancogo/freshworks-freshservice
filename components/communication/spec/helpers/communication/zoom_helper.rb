# frozen_string_literal: true

module Communication
  module ZoomHelper
    def installed_application(channel_id: 'test_channel_id_123')
      @zoom_installed_app ||= begin
        return zoom_installed_app if zoom_installed_app
        Account.current.installed_applications.create(application: application,
          configs: {
            inputs: { channel_id: channel_id, tenant_id: 'test_tenant_id' },
            install_status: :completed
          }
        )
      end
    end

    def application
      @_application ||= begin
        return zoom_application if zoom_application
        Integrations::Application.create(
          name: 'zoom',
          display_name: 'integrations.servicebot.zoom.label',
          description: 'integrations.servicebot.zoom.description',
          options: { direct_install: true,
                   auth_url: '/integrations/zoom/oauth',
                   edit_url: '/integrations/zoom/edit' },
          application_type: 'hidden'
        )
      end
    end

    def zoom_installed_app
      Integrations::InstalledApplication.find_by(application_id: application.id)
    end

    def zoom_application
      Integrations::Application.find_by(name: 'zoom')
    end

    def workspace_app_connected_event_params(channel_id: 'test_channel_id_123')
      {
        event: 'WORKSPACE_APP_CONNECTED',
        region: 'US',
        request_id: '966cec82-72b4-41db-8aa8-36b05f215036',
        received_at: '1670236929104',
        channel_type: 'ZOOM',
        client:
        {
          application_id: '15',
          account_id: '1',
          channel_id: 'test_channel_id_123',
          owner_application_id: '3',
          organisation_id: '505927615078371523',
          channel_unique_id: 'T022H1EJ9DM',
          app_version: '2',
          account_domain: @account.full_domain
        },
        app_users: [{
          role: 1,
          user_id: 74180896,
          profile: { is_oauth_done: 1, timezone: 'Asia/Kolkata', bot: false, profile_id: 74176196, name: 'Gary', product_apikey: 'null', is_bot: false, profile_unique_id: 'sample@freshservice.com', external_user_id: 'U0233UX2X8U' },
          external_user_id: '74180896'
        }],
       version: 'channel',
       id: 'zoom'
      }
    end

    def workspace_app_disconnected_event_params(channel_id: 'test_channel_id_123')
      {
        event: 'WORKSPACE_APP_DISCONNECTED',
        channel_type: 'ZOOM',
        client: {
          application_id: 15,
          account_id: 1,
          channel_id: channel_id,
          owner_application_id: 12,
          org_id: 12,
          name: 'localhost',
          channel_unique_id: 'something',
          account_domain: 'localhost'
        },
        request_id: '8d1229d5-c49d-4789-87a3-4f567270d4b3',
        app_user_ids: [74180896, 74180899],
        received_at: '1670236929104'
      }
    end

    def workspace_app_upgraded_event_params(channel_id: 'test_channel_id_123')
      {
        event: 'WORKSPACE_APP_UPGRADED',
        region: 'US',
        request_id: '02259f2e-dba9-4f08-a88c-1edb48484be5',
        received_at: 1747380734270,
        channel_type: 'ZOOM',
        version: '2.0.0',
        client: workspace_app_upgraded_client_params(channel_id),
        app_users: [workspace_app_upgraded_user_profile],
        group_whitelist_state: 0
      }
    end

    def workspace_app_upgraded_client_params(channel_id)
      {
        application_id: 3,
        account_id: 102922745,
        channel_id: channel_id,
        org_id: 835111190343491713,
        name: '5000650945',
        channel_unique_id: 'X9EwHLvpQSOEv5Z7fMlRgQ',
        app_version: '2',
        account_domain: 'zoomstagtest001.freshcmdb.com',
        account_cname: ''
      }
    end

    def workspace_app_upgraded_user_profile
      {
        role: 2,
        user_id: 7839866231327458971,
        profile: {
          timezone: 'Asia/Calcutta',
          profile_id: 7839866231327458613,
          last_name: 'Platforms',
          real_name: 'Channels Platforms',
          title: 'Channels Platforms',
          display_name: 'Channels Platforms',
          first_name: 'Channels',
          profile_unique_id: 'platforms.channels@gmail.com',
          external_user_id: 'WHUXgYEYSD6sCrUV5tdysA'
        },
        external_user_id: '7839866231327458971'
      }
    end

    def meeting_event_params(meeting_id:, event_type: 'MEETING_STARTED', channel_id: 'test_channel_id_123', email: 'sample@freshservice.com', additional_params: {})
      base_params = {
        event:  event_type,
        region: 'US',
        request_id: '966cec82-72b4-41db-8aa8-36b05f215036',
        received_at: '1670236929104',
        channel_type: 'ZOOM',
        client: { application_id: '15', account_id: '1', channel_id: channel_id, owner_application_id: '3', organisation_id: '505927615078371523', channel_unique_id: 'T022H1EJ9DM', account_domain: 'poc-connectria.freshservice.com' },
        app_users: [{
          role: 1,
          user_id: 74180896,
          profile: { is_oauth_done: 1, timezone: 'Asia/Kolkata', bot: false, profile_id: 74176196, name: 'Gary', product_apikey: 'null', is_bot: false, profile_unique_id: email, external_user_id: 'U0233UX2X8U' },
          external_user_id: '74180896'
        }],
        meeting: {
          content: {
            type: 'INSTANT',
            meeting_id:  meeting_id,
            meeting_password: 123123,
            change_type: 'SINGLE',
            host: 'ramya.vardhan@freshworks.com',
            start_time: '2022-03-30T07:29:29Z',
            text: 'test me',
            description: 'To discuss the strategy',
            join_url: 'https://freshworks.zoom.us/j/92483735456?pwd=bnlUYnBNWE1GeVZmN3EzZFlqTHlnQT09'
          }
        },
       version: 'channel',
       id: 'zoom'
      }

      # Deep merge additional parameters
      base_params.deep_merge(additional_params)
    end
  end
end
