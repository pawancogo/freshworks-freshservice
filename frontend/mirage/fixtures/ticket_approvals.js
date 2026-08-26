export default [
  {
    id: 1,
    article_id: 1,
    created_at: "2020-05-18T11:13:23+05:30",
    updated_at: "2020-05-18T11:13:23+05:30",
    member_id: 2,
    user_id: 1,
    user: {
      id: 1,
      name: 'Aaron',
      avatar_url: null
    },
    member: {
      id: 2,
      name: 'Aaron',
      avatar_url: null
    },
    approval_status: {
      id: 1,
      name: "approved",
    },
    member_name: "Support",
    delegatee: null,
    latest_remark: "",
    type: {
      "id": 4,
      "name": "first_responder"
    },
    status: {
      "id": 5,
      "name": "peer_responded"
    },
    remark: [
      {
        "status": 2,
        "data": "Test remark",
        "updated_at": "2020-05-18T11:13:23+05:30",
        "delegate_id": null
      },
      {
        "status": 1,
        "data": "Test remark",
        "updated_at": "2020-05-18T11:13:23+05:30",
        "delegate_id": null
      }
    ],
    level_id: 1,
    approval_level_status: 1
  },
  {
    id: 2,
    article_id: 2,
    created_at: "2020-05-18T11:13:23+05:30",
    updated_at: "2020-05-18T11:13:23+05:30",
    member_id: 2,
    user_id: 2,
    user: {
      id: 2,
      name: 'Test',
      avatar_url: null
    },
    member: {
      id: 2,
      name: 'Test',
      avatar_url: null
    },
    approval_status: {
      id: 2,
      name: "rejected",
    },
    member_name: "Test",
    delegatee: null,
    latest_remark: "Rejected content",
    type: {
      "id": 3,
      "name": "majority"
    },
    status: {
      "id": 2,
      "name": "rejected"
    },
    remark: [],
    level_id: 2,
    approval_level_status: null
  },
  {
    id: 3,
    article_id: 1,
    created_at: "2020-05-18T11:13:23+05:30",
    updated_at: "2020-05-18T11:13:23+05:30",
    member_id: 2,
    user_id: 2,
    user: {
      id: 2,
      name: 'Aaron',
      avatar_url: null
    },
    member: {
      id: 2,
      name: 'Aaron',
      avatar_url: null
    },
    approval_status: {
      id: 0,
      name: "requested",
    },
    member_name: "Support",
    delegatee: null,
    latest_remark: null,
    type: {
      "id": 4,
      "name": "first_responder"
    },
    status: {
      "id": 3,
      "name": "cancelled"
    },
    remark: [],
    level_id: 2,
    approval_level_status: null
  },
  {
    id: 4,
    article_id: 2,
    created_at: "2020-05-18T11:13:23+05:30",
    updated_at: "2020-05-18T11:13:23+05:30",
    member_id: 2,
    user_id: 2,
    user: {
      id: 2,
      name: 'Test',
      avatar_url: null
    },
    member: {
      id: 2,
      name: 'Test',
      avatar_url: null
    },
    approval_status: {
      id: 1,
      name: "approved",
    },
    member_name: "Test",
    delegatee: null,
    latest_remark: null,
    type: {
      "id": 2,
      "name": "anyone"
    },
    status: {
      "id": 1,
      "name": "approved"
    },
    remark: [],
    level_id: 3,
    approval_level_status: null
  },
  {
    id: 5,
    article_id: null,
    created_at: "2020-05-18T11:13:23+05:30",
    updated_at: "2020-05-18T11:13:23+05:30",
    member_id: 2,
    user_id: 2,
    user: {
      id: 2,
      name: 'Aaron',
      avatar_url: null
    },
    member: {
      id: 2,
      name: 'Aaron',
      avatar_url: null
    },
    approval_status: {
      id: 1,
      name: "approved",
    },
    member_name: "Support",
    delegatee: null,
    latest_remark: "",
    type: {
      "id": 4,
      "name": "first_responder"
    },
    status: {
      "id": 5,
      "name": "peer_responded"
    },
    remark: [
      {
        "status": 2,
        "data": "Test remark",
        "updated_at": "2020-05-18T11:13:23+05:30",
        "delegate_id": null
      },
      {
        "status": 1,
        "data": "Test remark",
        "updated_at": "2020-05-18T11:13:23+05:30",
        "delegate_id": null
      }
    ],
    level_id: 1,
    approval_level_status: 1,
    ticket_id: 368
  },
  {
    id: 6,
    article_id: 1,
    created_at: "2020-05-18T11:13:23+05:30",
    updated_at: "2020-05-18T11:13:23+05:30",
    member_id: 2,
    user_id: 2,
    user: {
      id: 2,
      name: 'Aaron',
      avatar_url: null
    },
    member: {
      id: 2,
      name: 'Aaron',
      avatar_url: null
    },
    approval_status: {
      id: 2,
      name: "approved",
    },
    member_name: "Support",
    delegatee: null,
    latest_remark: "",
    type: {
      "id": 1,
      "name": "everyone"
    },
    status: {
      "id": 0,
      "name": "requested"
    },
    remark: [
      {
        "status": 1,
        "data": "Test remark",
        "updated_at": "2020-05-18T11:13:23+05:30",
        "delegate_id": null
      }
    ],
    level_id: 3,
    approval_level_status: null,
    ticket_id: 368
  },
  {
    id: 7,
    article_id: 2,
    created_at: "2020-05-18T11:13:23+05:30",
    updated_at: "2020-05-18T11:13:23+05:30",
    member_id: 3,
    user_id: 1,
    user: {
      id: 1,
      name: 'Aaron',
      avatar_url: null
    },
    member: {
      id: 3,
      name: 'Sample',
      avatar_url: null
    },
    approval_status: {
      id: 1,
      name: "approved",
    },
    member_name: "Support",
    delegatee: null,
    latest_remark: "",
    type: null,
    status: {
      "id": 5,
      "name": "peer_responded"
    },
    remark: [],
    level_id: 1,
    approval_level_status: null,
    ticket_id: 368
  },
  {
    id: 8,
    article_id: 1,
    created_at: "2020-05-18T11:13:23+05:30",
    updated_at: "2020-05-18T11:13:23+05:30",
    member_id: 2,
    user_id: 2,
    user: {
      id: 2,
      name: 'Test',
      avatar_url: null
    },
    member: {
      id: 2,
      name: 'Test',
      avatar_url: null
    },
    approval_status: {
      id: 2,
      name: "rejected",
    },
    member_name: "Test",
    delegatee: null,
    latest_remark: "Rejected content",
    type: {
      "id": 3,
      "name": "majority"
    },
    status: {
      "id": 2,
      "name": "rejected"
    },
    remark: [],
    level_id: 2,
    approval_level_status: null,
    ticket_id: 368
  },
  {
    id: 9,
    article_id: 1,
    created_at: "2020-05-18T11:13:23+05:30",
    updated_at: "2020-05-18T11:13:23+05:30",
    member_id: 2,
    user_id: 2,
    user: {
      id: 2,
      name: 'Aaron',
      avatar_url: null
    },
    member: {
      id: 2,
      name: 'Aaron',
      avatar_url: null
    },
    approval_status: {
      id: 0,
      name: "requested",
    },
    member_name: "Support",
    delegatee: null,
    latest_remark: null,
    type: {
      "id": 4,
      "name": "first_responder"
    },
    status: {
      "id": 3,
      "name": "requested"
    },
    remark: [],
    level_id: 2,
    approval_level_status: null,
    ticket_id: 368
  },
  {
    id: 10,
    article_id: 2,
    created_at: "2020-05-18T11:13:23+05:30",
    updated_at: "2020-05-18T11:13:23+05:30",
    member_id: 3,
    user_id: 1,
    user: {
      id: 1,
      name: 'Aaron',
      avatar_url: null
    },
    member: {
      id: 3,
      name: 'Sample',
      avatar_url: null
    },
    approval_status: {
      id: 1,
      name: "approved",
    },
    member_name: "Support",
    delegatee: null,
    latest_remark: "",
    type: {
      id: 1,
      name: 'everyone'
    },
    status: {
      "id": 5,
      "name": "peer_responded"
    },
    remark: [],
    level_id: 5,
    approval_level_status: null,
    ticket_id: 368
  },
  {
    id: 11,
    article_id: 1,
    created_at: "2020-05-18T11:13:23+05:30",
    updated_at: "2020-05-18T11:13:23+05:30",
    member_id: 3,
    user_id: 1,
    user: {
      id: 1,
      name: 'Aaron',
      avatar_url: null
    },
    member: {
      id: 3,
      name: 'Sample',
      avatar_url: null
    },
    approval_status: {
      id: 1,
      name: "approved",
    },
    member_name: "Support",
    delegatee: null,
    latest_remark: "",
    type: {
      id: 1,
      name: 'majority'
    },
    status: {
      "id": 5,
      "name": "peer_responded"
    },
    remark: [],
    level_id: 6,
    approval_level_status: null,
    ticket_id: 368
  },
  {
    id: 12,
    article_id: 2,
    created_at: "2020-05-18T11:13:23+05:30",
    updated_at: "2020-05-18T11:13:23+05:30",
    member_id: 3,
    user_id: 1,
    user: {
      id: 1,
      name: 'Aaron',
      avatar_url: null
    },
    member: {
      id: 3,
      name: 'Sample',
      avatar_url: null
    },
    approval_status: {
      id: 1,
      name: "approved",
    },
    member_name: "Support",
    delegatee: null,
    latest_remark: "",
    type: {
      id: 1,
      name: 'majority'
    },
    status: {
      "id": 5,
      "name": "peer_responded"
    },
    remark: [],
    level_id: 6,
    approval_level_status: 1,
    ticket_id: 368
  },
  {
    id: 13,
    article_id: 3,
    created_at: "2020-05-18T11:13:23+05:30",
    updated_at: "2020-05-18T11:13:23+05:30",
    member_id: 1,
    user_id: 1,
    approval_status: {
      id: 1,
      name: "approved",
    },
    member_name: "Support",
    delegatee: null,
    latest_remark: "",
    type: {
      "id": 4,
      "name": "first_responder"
    },
    status: {
      "id": 3,
      "name": "requested"
    },
    remark: [],
    level_id: 4,
    approval_level_status: null,
    ticket_id: 368
  },
  {
    id: 14,
    article_id: 3,
    created_at: "2020-05-18T11:13:23+05:30",
    updated_at: "2020-05-18T11:13:23+05:30",
    member_id: 2,
    user_id: 2,
    approval_status: {
      id: 2,
      name: "rejected",
    },
    member_name: "Support",
    delegatee: null,
    latest_remark: "Rejected content",
    type: {
      id: 1,
      name: 'everyone'
    },
    status: {
      "id": 5,
      "name": "peer_responded"
    },
    remark: [],
    level_id: 5,
    approval_level_status: null,
    ticket_id: 368
  },
  {
    id: 15,
    article_id: 4,
    created_at: "2020-05-18T11:13:23+05:30",
    updated_at: "2020-05-18T11:13:23+05:30",
    member_id: 1,
    user_id: 1,
    approval_status: {
      id: 0,
      name: "requested",
    },
    member_name: "Support",
    delegatee: null,
    latest_remark: null,
    type: {
      id: 1,
      name: 'majority'
    },
    status: {
      "id": 5,
      "name": "peer_responded"
    },
    remark: [],
    level_id: 6,
    approval_level_status: null,
    ticket_id: 368
  },
  {
    id: 16,
    article_id: 4,
    created_at: "2020-05-18T11:13:23+05:30",
    updated_at: "2020-05-18T11:13:23+05:30",
    member_id: 2,
    user_id: 2,
    approval_status: {
      id: 1,
      name: "approved",
    },
    member_name: "Support",
    delegatee: null,
    latest_remark: null,
    type: {
      id: 1,
      name: 'majority'
    },
    status: {
      "id": 5,
      "name": "peer_responded"
    },
    remark: [],
    level_id: 6,
    approval_level_status: 1,
    ticket_id: 368
  },
  {
    id: 17,
    article_id: null,
    created_at: "2020-05-18T11:13:23+05:30",
    updated_at: "2020-05-18T11:13:23+05:30",
    member_id: 1,
    user_id: 2,
    user: {
      id: 2,
      name: 'Aaron',
      avatar_url: null
    },
    member: {
      id: 1,
      name: 'System',
      avatar_url: null
    },
    approval_status: {
      id: 1,
      name: "approved",
    },
    member_name: "Support",
    delegatee: null,
    latest_remark: "",
    type: {
      "id": 4,
      "name": "first_responder"
    },
    status: {
      "id": 0,
      "name": "requested"
    },
    remark: [],
    level_id: 7,
    approval_level_status: 1,
    ticket_id: 369
  },
  {
    id: 18,
    member_id: 3,
    status: {
      id: 5,
      name: "peer_responded"
    },
    ticket_id: 368,
    user_id: 2,
    level_id: 2,
    updated_at: "2023-11-30T13:19:02+05:30",
    last_reminded_at: null,
    delegatee: null,
    type: {
        id: 4,
        name: "first_responder"
    },
    user: {
        id: 2,
        name: "Aron",
        avatar_url: null
    },
    member: {
        id: 3,
        name: "Frank",
        avatar_url: null
    },
    remark: [],
    approval_level_status: 1,
    response_details: {
        response_time: "2023-11-30T13:19:01+05:30",
        first_responder: "Frank"
    }
  },
  {
    id: 19,
    member_id: 4,
    status: {
        "id": 1,
        "name": "approved"
    },
    ticket_id: 368,
    user_id: 2,
    level_id: 2,
    updated_at: "2023-11-30T15:20:35+05:30",
    last_reminded_at: null,
    delegatee: {
        id: 3,
        name: "Frank",
        email: "frank@gmailcom"
    },
    type: {
        id: 1,
        name: "everyone"
    },
    user: {
      id: 2,
      name: 'Aaron',
      avatar_url: null
    },
    member: {
      id: 4,
      name: 'Jane',
      avatar_url: null
    },
    remark: [
        {
          status: 1,
          data: "Test remark",
          updated_at: "2023-11-30T15:20:35+05:30",
          delegate_id: null
        }
    ],
    approval_level_status: null,
    response_details: {
        response_time: null,
        first_responder: null
    }
  },
  {
    id: 20,
    member_id: 3,
    status: {
        id: 0,
        name: "requested"
    },
    user_id: 2,
    level_id: 1,
    updated_at: "2024-05-07T12:27:44+05:30",
    last_reminded_at: null,
    delegatee: null,
    user: {
      id: 2,
      name: "Aron",
      avatar_url: null
    },
    member: {
        id: 3,
        name: "Frank",
        avatar_url: null
    },
    remark: [],
    approval_level_status: null,
    response_details: {
      response_time: null,
      first_responder: null
    },
    ticket_id: 343
},
{
    id: 21,
    member_id: 4,
    status: {
      id: 0,
      name: "requested"
    },
    user_id: 2,
    level_id: 1,
    updated_at: "2024-05-07T12:27:44+05:30",
    last_reminded_at: null,
    delegatee: null,
    user: {
      id: 2,
      name: 'Aaron',
      avatar_url: null
    },
    member: {
      id: 4,
      name: 'Jane',
      avatar_url: null
    },
    remark: [],
    approval_level_status: null,
    response_details: {
      response_time: null,
      first_responder: null
    },
    ticket_id: 343
  },
  {
    id: 22,
    member_id: 4,
    type: {
      id: 2,
      name: "anyone"
    },
    status: {
      id: 0,
      name: "requested"
    },
    user_id: 2,
    level_id: 1,
    updated_at: "2024-05-07T12:27:44+05:30",
    last_reminded_at: null,
    delegatee: null,
    user: {
      id: 2,
      name: 'Aaron',
      avatar_url: null
    },
    member: {
      id: 4,
      name: 'Jane',
      avatar_url: null
    },
    remark: [],
    approval_level_status: null,
    response_details: {
      response_time: null,
      first_responder: null
    },
    ticket_id: 181
  },
  {
    id: 23,
    member_id: 3,
    type: {
      id: 2,
      name: "anyone"
    },
    status: {
        id: 0,
        name: "requested"
    },
    user_id: 2,
    level_id: 1,
    updated_at: "2024-05-07T12:27:44+05:30",
    last_reminded_at: null,
    delegatee: null,
    user: {
      id: 2,
      name: "Aron",
      avatar_url: null
    },
    member: {
        id: 3,
        name: "Frank",
        avatar_url: null
    },
    remark: [],
    approval_level_status: null,
    response_details: {
      response_time: null,
      first_responder: null
    },
    ticket_id: 181
  },
  {
    id: 24,
    member_id: 4,
    status: {
      id: 5,
      name: "peer_responded"
    },
    user_id: 2,
    level_id: 1,
    updated_at: "2024-05-07T19:45:46+05:30",
    last_reminded_at: null,
    delegatee: null,
    type: {
      id: 4,
      name: "first_responder"
    },
    user: {
      id: 2,
      name: 'Aaron',
      avatar_url: null
    },
    member: {
      id: 4,
      name: 'Jane',
      avatar_url: null
    },
    remark: [],
    approval_level_status: 2,
    response_details: {
      response_time: "2024-05-07T19:45:46+05:30",
      first_responder: "Aaron"
    },
    ticket_id: 46
  },
  {
    id: 25,
    member_id: 3,
    status: {
      id: 2,
      name: "rejected"
    },
    user_id: 2,
    level_id: 1,
    updated_at: "2024-05-07T19:45:46+05:30",
    last_reminded_at: null,
    delegatee: null,
    type: {
      id: 4,
      name: "first_responder"
    },
    user: {
      id: 2,
      name: "Aron",
      avatar_url: null
    },
    member: {
        id: 3,
        name: "Frank",
        avatar_url: null
    },
    remark: [
        {
          status: 2,
          data: "test",
          updated_at: "2024-05-07T19:45:46+05:30",
          delegate_id: null
        }
    ],
    approval_level_status: null,
    response_details: {
      response_time: "2024-05-07T19:45:46+05:30",
      first_responder: "Aron"
    },
    ticket_id: 46
  }
];
