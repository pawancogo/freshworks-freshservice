export default [
  {
    id: 1,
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
  },
  {
    id: 2,
    article_id: 3,
    created_at: "2020-05-18T11:13:23+05:30",
    updated_at: "2020-05-18T11:13:23+05:30",
    member_id: 2,
    user_id: 2,
    approval_status: {
      id: 2,
      name: "rejected",
    },
    member_name: "Test",
    delegatee: null,
    latest_remark: "Rejected content",
  },
  {
    id: 3,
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
  },
  {
    id: 4,
    article_id: 4,
    created_at: "2020-05-18T11:13:23+05:30",
    updated_at: "2020-05-18T11:13:23+05:30",
    member_id: 2,
    user_id: 2,
    approval_status: {
      id: 1,
      name: "approved",
    },
    member_name: "Test",
    delegatee: null,
    latest_remark: null,
  },
  {
    id: 5,
    article_id: null,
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
    id: 6,
    article_id: null,
    created_at: "2020-05-18T11:13:23+05:30",
    updated_at: "2020-05-18T11:13:23+05:30",
    member_id: 2,
    user_id: 2,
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
    id: 7,
    article_id: null,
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
    id: 8,
    article_id: null,
    created_at: "2020-05-18T11:13:23+05:30",
    updated_at: "2020-05-18T11:13:23+05:30",
    member_id: 2,
    user_id: 2,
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
    id: 9,
    article_id: null,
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
      "id": 1,
      "name": "everyone"
    },
    status: {
      "id": 1,
      "name": "approved"
    },
    remark: [
      {
        "status": 1,
        "data": "Test remark 1",
        "updated_at": "2020-05-18T11:13:23+05:30",
        "delegate_id": null
      },
      {
        "status": 1,
        "data": "Test remark 2",
        "updated_at": "2020-05-18T11:13:23+05:30",
        "delegate_id": 2
      }
    ],
    level_id: 4,
    approval_level_status: null
  },
  {
    id: 10,
    article_id: null,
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
    approval_level_status: null
  },
  {
    id: 11,
    article_id: null,
    created_at: "2020-05-18T11:13:23+05:30",
    updated_at: "2020-05-18T11:13:23+05:30",
    member_id: 3,
    user_id: 1,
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
    approval_level_status: null
  },
  {
    id: 12,
    article_id: null,
    created_at: "2020-05-18T11:13:23+05:30",
    updated_at: "2020-05-18T11:13:23+05:30",
    member_id: 2,
    user_id: 2,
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
    id: 13,
    article_id: null,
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
      "id": 4,
      "name": "first_responder"
    },
    status: {
      "id": 3,
      "name": "requested"
    },
    remark: [],
    level_id: 2,
    approval_level_status: null
  },
  {
    id: 14,
    article_id: null,
    created_at: "2020-05-18T11:13:23+05:30",
    updated_at: "2020-05-18T11:13:23+05:30",
    member_id: 3,
    user_id: 1,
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
    approval_level_status: null
  },
  {
    id: 15,
    article_id: null,
    created_at: "2020-05-18T11:13:23+05:30",
    updated_at: "2020-05-18T11:13:23+05:30",
    member_id: 3,
    user_id: 1,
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
    approval_level_status: null
  },
  {
    id: 16,
    article_id: null,
    created_at: "2020-05-18T11:13:23+05:30",
    updated_at: "2020-05-18T11:13:23+05:30",
    member_id: 3,
    user_id: 1,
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
    approval_level_status: 1
  }
];