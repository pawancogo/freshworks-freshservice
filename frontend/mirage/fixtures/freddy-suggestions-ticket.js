

export default 
    {
        "solution_article_suggestion": [ {
            description: "<p>Test Article</p>",
            id: 1,
            created_at: "2020-06-02T12:18:41+05:30",
            updated_at: "2020-06-02T12:18:46+05:30",
            title: "Test Article",
            status: 2,
            category_id: 2,
            is_external: false,
            url: null,
            article_type: 1,
            description_text: " Test Article ",
            folder_name: "Test Folder",
            category_name: "Test Category",
          },
         {
            description: "<p>Sunt ducimus aut animi est natus incidunt. - 4</p>",
            id: 2,
            created_at: "19-10-11T11:54:38+05:30",
            updated_at: "20-08-26T16:17:41+05:30",
            title: "Maxime eos harum est. - 4",
            url: null,
            is_folder_visible: true,
            is_published: true,
            is_external: true,
            category: "External",
            description_text: "Sunt ducimus aut animi est natus incidunt. - 4",
            folder_name: "Test Folder",
            category_name: "Test Category"
          },
          {
            description: "<p>Another Article</p>",
            id: 3,
            created_at: "2020-06-02T12:18:41+05:30",
            updated_at: "2020-06-02T12:18:46+05:30",
            title: "Another Article",
            is_folder_visible: true,
            is_published: true,
            category: "General",
            is_external: false,
            url: null,
            description_text: "Another Article",
            folder_name: "Test Folder",
            category_name: "Test Category"
          }],
        "canned_response_suggestion": [
          {
            id: 1,
            folder_id: 1,
            title: 'sample',
            attachments: [],
            content: 'sample content from canned response side modal',
            content_html: '<div>sample content from canned response side modal</div>',
            created_at: '2021-09-13T13:24:14+05:30',
            updated_at: '2021-09-13T13:24:14+05:30'
          },
          {
            id: 2,
            folder_id: 1,
            title: 'sample',
            attachments: [{
              attachment_url: 'attachment_url',
              content_type: 'application/octet-stream',
              created_at: '2021-09-13T13:24:14+05:30',
              id: 1,
              name: 'attachment_name.png',
              size: 123,
              updated_at: '2021-09-13T13:24:14+05:30'
        
            }],
            content: 'sample content with attachemnts from canned response side modal',
            content_html: '<div>sample content with attachemnts from canned response side modal</div>',
            created_at: '2021-09-13T13:24:14+05:30',
            updated_at: '2021-09-13T13:24:14+05:30'
          }
        ],
        "similar_incidents": [
          {
          id: 15,
          human_display_id: "SR-15",
          status: 2,
          display_id: 15,
          responder_id: null,
          subject: "Request for Andrea : Adobe indesign",
          group_id: null,
          description: '',
          description_text: '',
          is_editable: true,
          stats: {
            closed_at: null,
            resolved_at: null,
            status_updated_at: "2021-11-25T21:41:17+05:30",
            updated_at: "2021-11-25T21:41:17+05:30",
          }
        }, 
        {
          id: 12,
          responder_id: null,
          status: 3,
          subject: 'Request for Support : Zoom Pro',
          display_id: 12,
          group_id: null,
          is_editable: true,
          description: "<div style='font-size: 14px; font-family: -apple-system, BlinkMacSystemFont, \"Segoe UI\", Roboto, \"Helvetica Neue\", Arial, sans-serif;'><div style='font-size: 14px; font-family: -apple-system, BlinkMacSystemFont, \"Segoe UI\", Roboto, \"Helvetica Neue\", Arial, sans-serif;'><div style='font-size: 14px; font-family: -apple-system, BlinkMacSystemFont, \"Segoe UI\", Roboto, \"Helvetica Neue\", Arial, sans-serif;'><p>I need zoom pro access?</span></p>\n</div>\n</div>\n</div>",
          description_text: "I need zoom pro access?",
          human_display_id: "SR-9",
          stats: {
            closed_at: null,
            resolved_at: null,
            status_updated_at: "2021-11-25T21:41:17+05:30",
            updated_at: "2021-11-25T21:41:17+05:30"
          }
        },
        {
          id: 17,
          responder_id: null,
          display_id: 17,
          subject: "Trackpad not working",
          group_id: null,
          human_display_id: "INC-17",
          status: 4,
          description: "<div style='font-size: 14px; font-family: -apple-system, BlinkMacSystemFont, \"Segoe UI\", Roboto, \"Helvetica Neue\", Arial, sans-serif;'><div style='font-size: 14px; font-family: -apple-system, BlinkMacSystemFont, \"Segoe UI\", Roboto, \"Helvetica Neue\", Arial, sans-serif;'><div style='font-size: 14px; font-family: -apple-system, BlinkMacSystemFont, \"Segoe UI\", Roboto, \"Helvetica Neue\", Arial, sans-serif;'><p>Trackpad not working</span></p>\n</div>\n</div>\n</div>",
          description_text: "Trackpad not working",
          is_editable: true,
          stats: {
            closed_at: null,
            resolved_at: null,
            status_updated_at: "2021-11-25T21:41:17+05:30",
            updated_at: "2021-11-25T21:41:17+05:30",
          }
        },
        {
          id: 16,
          display_id: 16,
          subject: "Request for Andrea : Adobe indesign",
          group_id: null,
          human_display_id: "SR-16",
          status: 5,
          description: "",
          description_text: "",
          is_editable: true,
          stats: {
            closed_at: null,
            resolved_at: null,
            status_updated_at: "2021-11-25T21:41:17+05:30",
            updated_at: "2021-11-25T21:41:17+05:30",
          }
        }],
        "similar_incident_trace_id": null
    };
