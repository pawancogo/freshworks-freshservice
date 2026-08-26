export default {
    GetAllProjects: [
        {
            "id": 2091855,
            "kind": "project",
            "name": "freshworks",
            "version": 385,
            "iteration_length": 1,
            "week_start_day": "Monday",
            "point_scale": "0,1,2,3",
            "point_scale_is_custom": false,
            "bugs_and_chores_are_estimatable": false,
            "automatic_planning": true,
            "enable_tasks": true,
            "time_zone": {
                "kind": "time_zone",
                "olson_name": "America/Los_Angeles",
                "offset": "-08:00"
            },
            "velocity_averaged_over": 3,
            "number_of_done_iterations_to_show": 4,
            "has_google_domain": false,
            "enable_incoming_emails": true,
            "initial_velocity": 10,
            "public": false,
            "atom_enabled": false,
            "project_type": "private",
            "start_time": "2021-12-13T08:00:00Z",
            "created_at": "2017-08-11T07:19:49Z",
            "updated_at": "2017-08-11T08:01:26Z",
            "show_story_priority": true,
            "account_id": 1016557,
            "current_iteration_number": 12,
            "enable_following": true
        }
    ],
    GetStory: {
        "kind": "story",
        "id": 181369174,
        "created_at": "2022-02-24T12:32:03Z",
        "updated_at": "2022-02-24T12:32:03Z",
        "story_type": "feature",
        "story_priority": "p3",
        "name": "Jira Description with Attachments",
        "description": "Ticket ID - 56\n\nRequester Email - mino@yopmail.com\n\nDescription - \nThis is a description with inline image\n\n\n\n\nThis also has attachments.\nNow let's end the description part. \n",
        "current_state": "unscheduled",
        "requested_by_id": 2962685,
        "url": "https://www.pivotaltracker.com/story/show/181369174",
        "project_id": 2091855,
        "owner_ids": [],
        "labels": []
    },
    CreateStoryResponse:
    {
        "kind": "story",
        "id": 181478720,
        "project_id": 2556859,
        "name": "test_subject 123",
        "description": "Ticket ID - 69\n\nRequester Email - admin@freshbugs.com\n\nDescription - <div>{\"a\"=&gt;1, \"b\"=&gt;2}</div>",
        "story_type": "feature",
        "current_state": "unscheduled",
        "requested_by_id": 2962685,
        "owner_ids": [],
        "labels": [],
        "created_at": "2022-03-07T10:21:06Z",
        "updated_at": "2022-03-07T10:21:06Z",
        "url": "https://www.pivotaltracker.com/story/show/181478720",
        "story_priority": "p3"
    },

    webhooks: [
        {
            "kind": "webhook",
            "id": 280158,
            "project_id": 2091855,
            "webhook_url": "https://freshworld-ashdata.freshgenie.com/integrations/pivotal_tracker/pivotal_updates",
            "created_at": "2024-04-29T11:38:26Z",
            "updated_at": "2024-04-29T11:38:26Z",
            "enabled": true
        },
        {
            "kind": "webhook",
            "id": 280622,
            "project_id": 2091855,
            "webhook_url": "localhost.freshservice-dev.com/pivotal_tracker/pivotal_updates",
            "created_at": "2024-05-10T12:50:03Z",
            "updated_at": "2024-05-10T12:50:03Z",
            "enabled": true,
            "last_error_code": 404,
            "last_response_body": "<!DOCTYPE html PUBLIC \"-//W3C//DTD XHTML 1.0 Transitional//EN\" \"http://www.w3.org/TR/xhtml1/DTD/xhtml1-transitional.dtd\">\n<html xmlns=\"http://www.w3.org/1999/xhtml\">\n\n<head>\n    <meta http-equiv=\"content-type\" content=\"text/html; charset=utf-8\" />\n    <title>The page you were looking for doesn't exist (404)</title>\n    <style type=\"text/css\">\n    body {\n        color: #333;\n        font-size: 12px;\n        font-family: -apple-system, BlinkMacSystemFont, \"Segoe UI\", \"Roboto\", \"Helvetica Neue\", Arial, sans-serif;\n        background: #fafafa;\n        min-width: 90%;\n        -webkit-font-smoothing: antialiased;\n    }\n\n    h2 {\n        font-size: 24px;\n        font-weight: 600;\n        letter-spacing: 0.51px;\n        line-height: 35px;\n        text-align: center;\n        margin: 25px 0 0 0;\n    }\n\n    a#domainname {\n        font-size: 14px;\n        letter-spacing: 0.3px;\n        background-color: #24364A;\n        border-radius: 57px;\n        color: #fff;\n        text-decoration: none;\n        padding: 9px 21px;\n        display: inline-block;\n        margin-top: 10px;\n    }\n\n    a#domainname:hover {\n        background-color: #141c30;\n    }\n\n    .wrapper {\n        *zoom: 1;\n        width: 90%;\n        padding-left: 10px;\n        padding-right: 10px;\n        margin-left: auto;\n        margin-right: auto;\n        *zoom: 1;\n        overflow: visible;\n        position: relative;\n        text-align: left;\n    }\n\n    .wrapper:after {\n        content: \"\";\n        display: table;\n        clear: both;\n    }\n\n    .wrapper:after {\n        content: \"\";\n        display: table;\n        clear: both;\n    }\n\n    #wrap {\n        margin-bottom: 0px;\n        text-align: center;\n    }\n\n    .no-helpdesk {\n        margin: 50px auto;\n        padding: 8px 20px 30px 20px;\n        text-align: center;\n        max-width: 700px;\n        border-radius: 10px;\n    }\n\n    .no-helpdesk p {\n        font-size: 14px;\n        line-height: 19px;\n        text-align: center;\n        margin: 10px 0 0 0;\n    }\n\n    .bg {\n        height: 350px;\n        background-position: center;\n        background-repeat: no-repeat;\n        background-image: url('data:image/svg+xml;base64,PD94bWwgdmVyc2lvbj0iMS4wIiBlbmNvZGluZz0idXRmLTgiPz4KPCEtLSBHZW5lcmF0b3I6IEFkb2JlIElsbHVzdHJhdG9yIDIyLjEuMCwgU1ZHIEV4cG9ydCBQbHVnLUluIC4gU1ZHIFZlcnNpb246IDYuMDAgQnVpbGQgMCkgIC0tPgo8c3ZnIHZlcnNpb249IjEuMSIgaWQ9IkxheWVyXzEiIHhtbG5zPSJodHRwOi8vd3d3LnczLm9yZy8yMDAwL3N2ZyIgeG1sbnM6eGxpbms9Imh0dHA6Ly93d3cudzMub3JnLzE5OTkveGxpbmsiIHg9IjBweCIgeT0iMHB4IgoJIHZpZXdCb3g9IjAgMCA1NTcgNDIxIiBzdHlsZT0iZW5hYmxlLWJhY2tncm91bmQ6bmV3IDAgMCA1NTcgNDIxOyIgeG1sOnNwYWNlPSJwcmVzZXJ2ZSI+CjxzdHlsZSB0eXBlPSJ0ZXh0L2NzcyI+Cgkuc3Qwe2ZpbGw6I0ZGRkZGRjt9Cgkuc3Qxe2ZpbGw6I0VGRTNDRTt9Cgkuc3Qye2ZpbGw6I0VGRUZFRjt9Cgkuc3Qze2ZpbGw6I0NDQ0NDQzt9Cgkuc3Q0e2ZpbGw6I0U4RThFODt9Cgkuc3Q1e2ZpbGw6I0JGQkZCRjt9Cgkuc3Q2e2ZpbGw6I0M0QzRDNDt9Cgkuc3Q3e2ZpbGw6I0YyQTI4RDt9Cgkuc3Q4e2ZpbGw6I0E4QThBODt9Cgkuc3Q5e2ZpbGw6IzUwNTg3OTt9Cgkuc3QxMHtmaWxsOiNDRUNFQ0U7fQoJLnN0MTF7ZmlsbDojREJEMUI4O30KPC9zdHlsZT4KPHBhdGggY2xhc3M9InN0MCIgZD0iTTI3NS4yLDAuNWMxMjEuNiwxMy40LDM4Ni41LDMxNiwyMzcuNSwzOTUuM2MtNjguOCwzNi42LTQ0Mi44LDQ0LjYtNDk5LjktNTVDLTUzLjYsMjI1LDE1My42LTEyLjgsMjc1LjIsMC41eiIKCS8+CjxwYXRoIGNsYXNzPSJzdDEiIGQ9Ik0xMTUuNSwyNTguMWMzNC4xLTAuOCw4NC4zLDAuOSwxMjcsMS44YzE2LjQsMC40LDMyLjgsMC4xLDQ5LjItMC4zYzI2LTAuNiw1MS42LTAuMSw3Ny42LDEuMgoJYzI4LjQsMS40LDU3LTEuMSw4NS41LDAuMmM0LjMsMC4yLDkuNSwxLDEwLjksNC40YzEuNiwzLjgtMi45LDcuNC03LDkuNWMtOS41LDUtMTkuOCw4LjgtMzAuMiwxMi4yYy0zLjYsMS4yLTcuNCwyLjMtOS45LDQuOAoJYy0yLjUsMi40LTMuMSw2LjYtMC4yLDguN2MzLjEsMi4yLDkuNSwyLjYsOC44LDUuOWMtMC40LDEuNy0yLjcsMi41LTQuOCwzbC00MC45LDkuOWMzLDMuMyw4LjMsNC40LDEyLjksNmM0LjYsMS42LDkuNSw0LjUsOS42LDguNwoJYzAuMSw1LjEtNi42LDgtMTIuMyw5LjdjLTIzLjUsNi45LTQ3LjUsMTEuOC03MS44LDE0LjhjMS4yLDEuNiwzLjgsMS43LDYsMi4yYzIuMiwwLjUsNC42LDIuMiwzLjYsMy45Yy0wLjYsMC45LTEuOSwxLjMtMy4xLDEuNQoJYy00My4yLDkuMy04Ny43LDEwLjYtMTMxLjMsMy44Yy00LjQtMC43LTkuMy0xLjgtMTEuMy01LjJjLTAuNi0wLjktMC44LTEuOS0wLjYtMi45YzAuMy0xLjIsMS40LTIuMiwyLjYtMy4xCgljNS43LTQuMSwxNC41LTYuNiwxNS41LTEyLjhjMC43LTQuMi0zLTguMy03LjYtMTAuMnMtOS45LTItMTUtMi4yYy0xNC42LTAuNC0yOS42LTAuOS00My4zLTUuMmMtMi4yLTAuNy00LjQtMS41LTYtMi45CgljLTMuNy0zLjMtMi45LTguOCwwLjMtMTIuNGwwLjEtMC4xYzQuNy01LjIsMy4zLTEyLjktMy4xLTE2LjRjLTMuNS0xLjktNy0zLjgtMTAuNS01LjhjLTUuMi0yLjgtMTAuNy02LjItMTIuMy0xMS4yCgljLTEuNi01LDMuOC0xMS40LDkuNy05LjdjLTIuNi0yLjItNS41LTQuOC01LjQtNy45YzAtMy4xLDUuMi01LjgsNy42LTMuNSIvPgo8cGF0aCBjbGFzcz0ic3QyIiBkPSJNMjMxLjMsMjk2LjFsLTMuNC0wLjRjMC42LTUsMy05LjcsNi43LTEzLjJjMy45LTMuNywxMS4xLTUuOSwxNS44LTYuMmwwLjIsMy40Yy00LjEsMC4yLTEwLjUsMi4zLTEzLjcsNS4zCglDMjMzLjksMjg3LjgsMjMxLjksMjkxLjgsMjMxLjMsMjk2LjF6Ii8+CjxwYXRoIGNsYXNzPSJzdDMiIGQ9Ik0xMDAuMiwyMzMuMWMxMC4zLDAuNywyMS42LDEuOSwyOC43LDkuM2MzLjgsMy45LDYsOS4zLDEwLjUsMTIuNWM1LjMsMy44LDEyLjYsMy42LDE4LjcsNi4xCgljNS41LDIuMiw5LjksNi4zLDEzLjMsMTFjMS42LDIuMSwzLjEsNC40LDUuMiw2YzQuNywzLjYsMTEuNCwzLDE2LjksNS4zYzYsMi41LDEwLjEsOC4xLDEzLjEsMTMuOGMwLjQsMC44LDAuOCwxLjcsMC43LDIuNgoJYy0wLjMsMi4xLTMuMywyLjYtNS40LDIuMXMtNC41LTEuMy02LjMtMC4xYzEsMS42LTAuNiwzLjgtMi41LDQuMmMtMS45LDAuNC0zLjgtMC40LTUuNy0xYy0xLjgtMC42LTQtMS4xLTUuNy0wLjIKCWMtMC4zLDIuMy0yLjksMy43LTUuMywzLjdjLTIuNC0wLjEtNC42LTEuMS02LjgtMS45Yy0yLjMtMC43LTQuOS0xLjEtNi45LDAuMmwxLjEsMy4xYy04LjgsMS44LTE4LjEtMC4xLTI1LjQtNS4zCgljLTAuNS0wLjMtMC45LTAuNy0xLjItMS4yYy0wLjMtMC43LTAuMi0xLjQtMC4zLTIuMmMtMC4yLTEuMy0xLjItMi4zLTIuMi0zLjFjLTMuNy0zLTguNi00LjItMTMuNC01LjFjLTQuNy0wLjktOS43LTEuNi0xMy45LTQKCWMtNC4yLTIuNC03LjYtNi44LTctMTEuNWMwLjQtMi45LDIuMi01LjcsMS43LTguNmMtMC43LTMuNS00LjQtNS40LTcuNS03LjJjLTMuMS0xLjgtNi40LTQuOS01LjUtOC4zYzEuMS00LjEsNy43LTUuOSw3LjItMTAuMQoJYy0wLjItMS4zLTEuMS0yLjQtMS40LTMuN2MtMC45LTMsMS43LTYuNSw0LjktNi41IE00NjAuNywyNDIuOWMtMTAuNi0wLjMtMjIuMi0wLjMtMzAuMiw2LjJjLTQuMywzLjUtNy4xLDcuNS0xMiwxMC4zCgljLTUuOCwzLjItMTEuNSwwLjgtMTgsMi42Yy01LjgsMS42LTEyLjIsNy44LTE2LjMsMTIuMWMtMS44LDEuOS0zLjYsNC4xLTUuOSw1LjVjLTUuMiwzLjEtMTEuOSwxLjgtMTcuNywzLjUKCWMtNi40LDEuOC0xMS4yLDE0LjItMTQuNywxMi40Yy0wLjgtMC40LTEsMS42LTAuOSwyLjVjMC4xLDIuMSwzLjEsMi45LDUuMywyLjZjMi4yLTAuMyw0LjgtMC44LDYuNCwwLjZjLTEuMiwxLjUsMC4yLDMuOSwyLjIsNC41CgljMS45LDAuNiwzLjksMCw1LjktMC41YzEuOS0wLjUsNC4yLTAuNyw1LjgsMC40YzAsMi4zLDIuNiw0LDUsNC4yYzIuNCwwLjIsNC44LTAuNiw3LjEtMS4xczUuMS0wLjUsNywwLjlsLTEuNSwzCgljOC44LDIuOCwxOC4zLDEuOCwyNi40LTIuN2MwLjUtMC4zLDEtMC42LDEuNC0xLjFjMC40LTAuNiwwLjQtMS40LDAuNi0yLjFjMC40LTEuMiwxLjQtMi4xLDIuNS0yLjhjNC4xLTIuNiw5LjItMy4zLDE0LjEtMy42CgljNC45LTAuNCwxMC0wLjYsMTQuNS0yLjVzOC40LTYsOC4zLTEwLjdjLTAuMS0yLjktMS43LTUuOS0wLjgtOC43YzEtMy40LDUtNC45LDguNC02LjRjMy40LTEuNSw3LTQuMiw2LjUtNy43CgljLTAuNy00LjItNy4yLTYuNy02LjMtMTAuOGMwLjMtMS4zLDEuMy0yLjMsMS44LTMuNWMxLjItMi45LTEuMS02LjctNC4zLTciLz4KPHBhdGggY2xhc3M9InN0NCIgZD0iTTQyMi4yLDI1OC40Yy0wLjIsMC42LTEuMSwxLTIsMWMtNDUuNSwwLjQtNzUuNCwwLjgtMTE3LjksMS4yYzAuOCwwLjEsMS42LDAuMywyLjMsMC41CgljLTQzLjYtMC43LTg3LjItMS4zLTEzMC43LTAuMWMtOS45LDAuMy0xOS43LTAuNi0yOS42LTEuNGwtMC4yLDAuMmMtMC4yLTMuNiw0LjgtNywxMS4zLTcuN2MyLjUtMC4zLDUuMy0wLjIsNy42LTAuOAoJYzMuOC0xLDUuMy0zLjYsOC44LTVjNS4yLTIsMTMuNi0wLjcsMTguMS0zLjJjMi4yLTEuMiwzLjgtMy4zLDYuOS0zLjFjMywwLjIsMy42LDIuNSw2LDMuNWMyLjMsMSw1LjYsMC41LDguNSwwLjcKCWM1LjIsMC4zLDkuMywyLjcsMTQuNCwzLjRjNC45LDAuNiwxMC4zLTAuMywxNC44LDAuOWMxLjksMC41LDMuNSwxLjMsNS40LDEuN2MzLjMsMC42LDctMC4zLDEwLjQsMC4xYzUuMywwLjYsOC4zLDQsMTMuNiw0LjYKCWMyLjgsMC4zLDUuOS0wLjIsOC42LDAuNGMyLjYsMC42LDMuOSwyLjEsNi4xLDMuMWMwLjksMC40LDEuOSwwLjcsMi45LDFjMi41LTMsNy41LTUuMiwxMi44LTUuNGMzLjYtMC4yLDcuMywwLjQsMTAuNi0wLjMKCWM0LjMtMSw2LjgtMy44LDExLTVjNS0xLjQsMTEuNCwwLDE1LjktMS45YzEuOC0wLjgsMy4xLTIsNC43LTNjNC44LTMsMTItMy41LDE4LjctMy44YzIuNi0wLjEsNS4zLTAuMiw3LjgsMC4yCgljMy41LDAuNyw2LjMsMi41LDkuOCwzLjNjMi4xLDAuNCw0LjQsMC41LDYuNiwwLjhjNy45LDEuMiwxMy41LDYuMSwyMS41LDdjMy44LDAuNCw3LjgtMC4yLDExLjYsMC4zYzMuNCwwLjUsNy43LDEuMSw5LjMsMy4xCglDNDI5LjIsMjU2LjEsNDIyLjYsMjU3LjMsNDIyLjIsMjU4LjR6Ii8+CjxwYXRoIGNsYXNzPSJzdDUiIGQ9Ik0zNjguNCwyNDIuMWMwLjQsNi4xLDAuOCwxMi4yLDEuNCwxOC4zaC03LjVjMC42LTYuMSwxLjEtMTIuMiwxLjQtMTguM2MwLjEtMS43LDAuMi0zLjQsMC4zLTUuMWwtOC4xLTcuMQoJbDAuNi0wLjdsNy42LDUuNWMwLjItMy42LDAuMy03LjIsMC40LTEwLjhjMC4xLTMsMC4yLTYuMSwwLjItOS4xbDAuMS00LjZsMC0xLjRsLTEyLTEwLjNsMC40LTAuNWwxMS42LDguNWwwLTAuOQoJYzAuMS02LjEsMC4xLTEyLjItMC4xLTE4LjNoMi4zYy0wLjIsNi4xLTAuMSwxMi4yLTAuMSwxOC4zbDAuMSw0LjZsMC4xLDQuNmMwLDIuMywwLjEsNC41LDAuMiw2LjhsMTAuMS0zLjFsMC40LDEuMWwtMTAuNCw0LjMKCWMwLDAsMCwwLDAsMEMzNjcuOCwyMzAsMzY4LDIzNiwzNjguNCwyNDIuMXogTTIwMy45LDIyNy4zbC00LjcsMi45bDAuOS00LjhsLTAuNi0wLjFsLTEuOCw1LjhsLTQuNiwyLjljMC0xLjQtMC4xLTIuOC0wLjEtNC4yCgljLTAuMS0yLTAuMS00LjEtMC4xLTYuMWMwLTQuMS0wLjEtOC4yLDAtMTIuMmgtMS42YzAuMSw0LjEsMC4xLDguMiwwLjEsMTIuMmMwLDAuMiwwLDAuNCwwLDAuNmwtNy44LTUuN2wtMC4zLDAuM2w4LDYuOQoJYzAsMS4zLDAsMi43LTAuMSw0YzAsMi0wLjEsNC4xLTAuMiw2LjFjLTAuMSwyLjQtMC4yLDQuNy0wLjMsNy4xbC02LjEtNS4zbC0wLjQsMC41bDYuNCw2LjZjLTAuMSwxLjItMC4xLDIuMy0wLjIsMy41CgljLTAuMiw0LjEtMC41LDguMi0xLDEyLjJoNWMtMC40LTQuMS0wLjctOC4yLTEtMTIuMmMtMC4yLTQuMS0wLjQtOC4yLTAuNS0xMi4yYzAsMCwwLTAuMSwwLTAuMWwxMS4xLTcuOEwyMDMuOSwyMjcuM3oiLz4KPHBhdGggY2xhc3M9InN0NiIgZD0iTTQ2Ny41LDI0OC40Yy0xMC4zLTMuNC0yMS41LTEuOS0zMC40LDQuM2MtOCw1LjYtMTQsMTUtMjMuNiwxN2MtNC41LDEtOS4zLDAuMi0xMy43LDEuMwoJYy0zLjMsMC45LTYuMSwyLjctOC4zLDUuM2MtMiwyLjUtMy4zLDUuNi01LjcsNy44Yy01LjksNS4zLTE2LjMsMy4zLTIxLjUsOS4yYy0xLjYsMS44LTIuNSw0LjItNC4xLDUuOWMtMi42LDIuNy02LjYsMy40LTEwLjQsMy41CgljLTEuMSwwLTIuMywwLTMuMS0wLjhjLTEuMy0xLjMsMS42LTMuMiwyLjgtNC43YzUuOS03LjQsMy43LTExLjIsMTIuNy0xNC4zYzUuOS0yLjEsMTkuMi01LjksMjMuOS0xMC4xYzEuOS0xLjcsNS00LjUsNy02LjIKCWM4LjQtNy4zLDIyLjYtMy41LDMwLjUtMTEuMmMxLjYtMS41LDIuOC0zLjQsNC40LTQuOWMyLjktMi44LDYuMS01LjQsOS45LTYuN2M0LjUtMS41LDkuNi0xLjgsMTQuMi0yLjdjNC4xLTAuOCw4LjctMS4yLDEyLjEsMS4xCgljMS4xLDAuNywyLDEuOCwyLjIsMy4xcy0wLjgsMi43LTIuMSwyLjcgTTk1LjUsMjQwLjdjMTAuNi0yLjQsMjEuNiwwLjQsMjkuOCw3LjRjNy40LDYuNCwxMi40LDE2LjMsMjEuNywxOS4zCgljNC40LDEuNCw5LjIsMS4xLDEzLjUsMi43YzMuMSwxLjIsNS44LDMuMyw3LjcsNi4xYzEuOCwyLjcsMi43LDUuOSw0LjksOC4zYzUuMyw1LjksMTUuOSw0LjksMjAuNSwxMS40YzEuNCwxLjksMiw0LjQsMy41LDYuMwoJYzIuMywyLjksNi4yLDQsOS45LDQuNmMxLjEsMC4yLDIuMywwLjIsMy4yLTAuNWMxLjQtMS4yLTEuMy0zLjQtMi4zLTQuOWMtNS4xLTgtMi41LTExLjYtMTEuMS0xNS42Yy01LjctMi43LTE4LjUtNy45LTIyLjgtMTIuNQoJYy0xLjgtMS45LTQuNS00LjktNi4zLTYuOGMtNy42LTgu..."
        },
        {
            "kind": "webhook",
            "id": 280623,
            "project_id": 2091855,
            "webhook_url": "localhost.freshservice-dev.com/integrations/pivotal_tracker/pivotal_updates",
            "created_at": "2024-05-10T12:55:33Z",
            "updated_at": "2024-05-10T12:55:33Z",
            "enabled": true
        },
        {
            "kind": "webhook",
            "id": 282285,
            "project_id": 2091855,
            "webhook_url": "https://fs-1.freshservice.com/integrations/pivotal_tracker/pivotal_updates",
            "created_at": "2024-07-29T10:55:48Z",
            "updated_at": "2024-07-29T10:55:48Z",
            "enabled": true
        },
        {
            "kind": "webhook",
            "id": 282945,
            "project_id": 2091855,
            "webhook_url": "https://ashdatafreshbase.freshbase.co/integrations/pivotal_tracker/pivotal_updates",
            "created_at": "2024-08-20T09:50:24Z",
            "updated_at": "2024-08-20T09:50:24Z",
            "enabled": true
        },
        {
            "kind": "webhook",
            "id": 283423,
            "project_id": 2091855,
            "webhook_url": "https://test-rails-set2-stgacc7.freshcmdb.com/integrations/pivotal_tracker/pivotal_updates",
            "created_at": "2024-09-03T05:11:38Z",
            "updated_at": "2024-09-03T05:11:38Z",
            "enabled": true
        },
        {
            "kind": "webhook",
            "id": 285259,
            "project_id": 2091855,
            "webhook_url": "https://freshworld-sparam-ember.freshgenie.com/integrations/pivotal_tracker/pivotal_updates",
            "created_at": "2024-10-28T06:38:55Z",
            "updated_at": "2024-10-28T06:38:55Z",
            "enabled": true
        }
    ],
    PtWidgetData:
    {
        "widget_data": {
            "account_id": 9,
            "user_id": 80,
            "user_email": "admin@freshbugs.com",
            "item_info": {
                "id": 139,
                "display_id": 375,
                "subject": "Jira Description with Attachments",
                "requester": {
                    "id": 115,
                    "name": "Mino Req",
                    "email": "mino@yopmail.com"
                },
                "responder": null
            },
            "app_info": {
                "installed_application_id": 104,
                "application": {
                    "id": 15,
                    "name": "pivotal_tracker"
                },
                "integrated_resources": [{
                    "id": 397,
                    "remote_integratable_id": "2091855/stories/181369174",
                    "local_integratable_id": 375,
                    "local_integratable_type": "issue-tracking",
                    "installed_application_id": 104
                }],
                "configs": {
                    "pivotal_update": "1",
                    "webhooks_applicationid": ["2091855"]
                }
            }
        }
    },
    PtWidgetDataNoIntegration: {
        "widget_data": {
            "account_id": 9,
            "user_id": 80,
            "user_email": "admin@freshbugs.com",
            "item_info": {
                "id": 139,
                "display_id": 375,
                "subject": "Jira Description with Attachments",
                "requester": {
                    "id": 115,
                    "name": "Mino Req",
                    "email": "mino@yopmail.com"
                },
                "responder": null
            },
            "app_info": {
                "installed_application_id": 104,
                "application": {
                    "id": 15,
                    "name": "pivotal_tracker"
                },
                "integrated_resources": null,
                "configs": {
                    "pivotal_update": "1",
                    "webhooks_applicationid": ["2091855"]
                }
            }
        }
    },
    webhooksWithoutRequiredUrl: [
        {
            "kind": "webhook",
            "id": 280158,
            "project_id": 2091855,
            "webhook_url": "https://freshworld-ashdata.freshgenie.com/integrations/pivotal_tracker/pivotal_updates",
            "created_at": "2024-04-29T11:38:26Z",
            "updated_at": "2024-04-29T11:38:26Z",
            "enabled": true
        }
    ]

}