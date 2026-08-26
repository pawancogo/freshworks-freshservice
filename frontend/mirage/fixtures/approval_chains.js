export default [
    {
        "id": 73,
        "created_at": "2025-01-28T10:38:47Z",
        "updated_at": "2025-01-28T10:38:47Z",
        "approval_status": 0,
        "approval_type": 1,
        "approval_groups": [
            {
                "id": 181,
                "name": "Eighth group",
                "approval_status": 0,
                "approval_type": 1,
                "approvals": [
                    {
                        "id": 361,
                        "created_at": "2025-01-28T10:38:47Z",
                        "updated_at": "2025-01-28T10:38:47Z",
                        "member_id": 22,
                        "user_id": 1,
                        "remark": [],
                        "status": {
                            "id": 0,
                            "name": "requested"
                        },
                        "type": {
                            "id": 1,
                            "name": "everyone"
                        },
                        "last_reminded_at": null,
                        "ticket_id": 32,
                        "member": {
                            "id": 22,
                            "name": "Jane Smith",
                            "email": "jane.smith@test.com",
                            "avatar_url": null
                        },
                        "user": {
                            "id": 1,
                            "name": "John Doe",
                            "avatar_url": null
                        },
                        "delegatee": null
                    },
                    {
                        "id": 362,
                        "created_at": "2025-01-28T10:38:47Z",
                        "updated_at": "2025-01-28T10:38:47Z",
                        "member_id": 1,
                        "user_id": 1,
                        "remark": [],
                        "status": {
                            "id": 0,
                            "name": "requested"
                        },
                        "type": {
                            "id": 1,
                            "name": "everyone"
                        },
                        "last_reminded_at": null,
                        "ticket_id": 32,
                        "member": {
                            "id": 1,
                            "name": "John Doe",
                            "email": "john.doe@example.com",
                            "avatar_url": null
                        },
                        "user": {
                            "id": 1,
                            "name": "John Doe",
                            "avatar_url": null
                        },
                        "delegatee": null
                    }
                ],
                "created_at": "2025-01-28T10:38:47Z",
                "updated_at": "2025-01-28T10:38:47Z",
                "approval_group_meta": {
                    "response_details": {
                        "first_responder_id": null,
                        "response_time": null
                    }
                },
                "created_by": {
                    "id": 1,
                    "name": "John Doe"
                }
            }
        ],
        "approval_chain_meta": {
            "response_details": {
                "first_responder_id": null,
                "response_time": null
            }
        }
    },
    {
        "id": 72,
        "created_at": "2025-01-28T10:37:32Z",
        "updated_at": "2025-01-28T10:38:18Z",
        "approval_status": 2,
        "approval_type": 1,
        "approval_groups": [
            {
                "id": 179,
                "name": "Sixth group",
                "approval_status": 2,
                "approval_type": 3,
                "approvals": [
                    {
                        "id": 357,
                        "created_at": "2025-01-28T10:37:32Z",
                        "updated_at": "2025-01-28T10:38:18Z",
                        "member_id": 45,
                        "user_id": 1,
                        "remark": [],
                        "status": {
                            "id": 5,
                            "name": "peer_responded"
                        },
                        "type": {
                            "id": 1,
                            "name": "everyone"
                        },
                        "last_reminded_at": null,
                        "ticket_id": 32,
                        "member": {
                            "id": 45,
                            "name": "Emma Davis",
                            "email": "emma.davis@demo.com",
                            "avatar_url": null
                        },
                        "user": {
                            "id": 1,
                            "name": "John Doe",
                            "avatar_url": null
                        },
                        "delegatee": null
                    },
                    {
                        "id": 358,
                        "created_at": "2025-01-28T10:37:32Z",
                        "updated_at": "2025-01-28T10:38:18Z",
                        "member_id": 22,
                        "user_id": 1,
                        "remark": [
                            {
                                "delegate_id": null,
                                "status": 2,
                                "updated_at": "2025-01-28T10:38:18Z",
                                "data": "Rejected"
                            }
                        ],
                        "status": {
                            "id": 2,
                            "name": "rejected"
                        },
                        "type": {
                            "id": 1,
                            "name": "everyone"
                        },
                        "last_reminded_at": null,
                        "ticket_id": 32,
                        "member": {
                            "id": 22,
                            "name": "Jane Smith",
                            "email": "jane.smith@test.com",
                            "avatar_url": null
                        },
                        "user": {
                            "id": 1,
                            "name": "John Doe",
                            "avatar_url": null
                        },
                        "delegatee": null
                    },
                    {
                        "id": 359,
                        "created_at": "2025-01-28T10:37:32Z",
                        "updated_at": "2025-01-28T10:38:18Z",
                        "member_id": 1,
                        "user_id": 1,
                        "remark": [
                            {
                                "delegate_id": null,
                                "status": 2,
                                "updated_at": "2025-01-28T10:38:18Z",
                                "data": "Rejected"
                            }
                        ],
                        "status": {
                            "id": 2,
                            "name": "rejected"
                        },
                        "type": {
                            "id": 1,
                            "name": "everyone"
                        },
                        "last_reminded_at": null,
                        "ticket_id": 32,
                        "member": {
                            "id": 1,
                            "name": "John Doe",
                            "email": "john.doe@example.com",
                            "avatar_url": null
                        },
                        "user": {
                            "id": 1,
                            "name": "John Doe",
                            "avatar_url": null
                        },
                        "delegatee": null
                    }
                ],
                "created_at": "2025-01-28T10:37:32Z",
                "updated_at": "2025-01-28T10:38:18Z",
                "approval_group_meta": {
                    "response_details": {
                        "first_responder_id": 1,
                        "response_time": "2025-01-28T10:38:18Z"
                    }
                },
                "created_by": {
                    "id": 1,
                    "name": "John Doe"
                }
            },
            {
                "id": 180,
                "name": "Seventh group",
                "approval_status": 5,
                "approval_type": 2,
                "approvals": [
                    {
                        "id": 360,
                        "created_at": "2025-01-28T10:37:56Z",
                        "updated_at": "2025-01-28T10:38:18Z",
                        "member_id": 22,
                        "user_id": 1,
                        "remark": [],
                        "status": {
                            "id": 5,
                            "name": "peer_responded"
                        },
                        "type": {
                            "id": 2,
                            "name": "anyone"
                        },
                        "last_reminded_at": null,
                        "ticket_id": 32,
                        "member": {
                            "id": 22,
                            "name": "Jane Smith",
                            "email": "jane.smith@test.com",
                            "avatar_url": null
                        },
                        "user": {
                            "id": 1,
                            "name": "John Doe",
                            "avatar_url": null
                        },
                        "delegatee": null
                    }
                ],
                "created_at": "2025-01-28T10:37:56Z",
                "updated_at": "2025-01-28T10:38:18Z",
                "approval_group_meta": {
                    "response_details": {
                        "first_responder_id": null,
                        "response_time": null
                    }
                },
                "created_by": {
                    "id": 1,
                    "name": "John Doe"
                }
            }
        ],
        "approval_chain_meta": {
            "response_details": {
                "first_responder_id": 179,
                "response_time": "2025-01-28T10:38:18Z"
            }
        }
    },
    {
        "id": 71,
        "created_at": "2025-01-28T10:35:20Z",
        "updated_at": "2025-01-28T10:36:55Z",
        "approval_status": 1,
        "approval_type": 2,
        "approval_groups": [
            {
                "id": 177,
                "name": "Fourth group",
                "approval_status": 1,
                "approval_type": 4,
                "approvals": [
                    {
                        "id": 353,
                        "created_at": "2025-01-28T10:35:20Z",
                        "updated_at": "2025-01-28T10:36:55Z",
                        "member_id": 22,
                        "user_id": 1,
                        "remark": [],
                        "status": {
                            "id": 5,
                            "name": "peer_responded"
                        },
                        "type": {
                            "id": 4,
                            "name": "first_responder"
                        },
                        "last_reminded_at": null,
                        "ticket_id": 32,
                        "member": {
                            "id": 22,
                            "name": "Jane Smith",
                            "email": "jane.smith@test.com",
                            "avatar_url": null
                        },
                        "user": {
                            "id": 1,
                            "name": "John Doe",
                            "avatar_url": null
                        },
                        "delegatee": null
                    },
                    {
                        "id": 354,
                        "created_at": "2025-01-28T10:35:20Z",
                        "updated_at": "2025-01-28T10:36:55Z",
                        "member_id": 1,
                        "user_id": 1,
                        "remark": [
                            {
                                "delegate_id": null,
                                "status": 1,
                                "updated_at": "2025-01-28T10:36:55Z",
                                "data": "Approved"
                            }
                        ],
                        "status": {
                            "id": 1,
                            "name": "approved"
                        },
                        "type": {
                            "id": 4,
                            "name": "first_responder"
                        },
                        "last_reminded_at": null,
                        "ticket_id": 32,
                        "member": {
                            "id": 1,
                            "name": "John Doe",
                            "email": "john.doe@example.com",
                            "avatar_url": null
                        },
                        "user": {
                            "id": 1,
                            "name": "John Doe",
                            "avatar_url": null
                        },
                        "delegatee": null
                    }
                ],
                "created_at": "2025-01-28T10:35:20Z",
                "updated_at": "2025-01-28T10:36:55Z",
                "approval_group_meta": {
                    "response_details": {
                        "first_responder_id": 1,
                        "response_time": "2025-01-28T10:36:55Z"
                    }
                },
                "created_by": {
                    "id": 1,
                    "name": "John Doe"
                }
            },
            {
                "id": 178,
                "name": "Fifth group",
                "approval_status": 5,
                "approval_type": 1,
                "approvals": [
                    {
                        "id": 355,
                        "created_at": "2025-01-28T10:36:12Z",
                        "updated_at": "2025-01-28T10:36:55Z",
                        "member_id": 48,
                        "user_id": 1,
                        "remark": [],
                        "status": {
                            "id": 5,
                            "name": "peer_responded"
                        },
                        "type": {
                            "id": 1,
                            "name": "everyone"
                        },
                        "last_reminded_at": null,
                        "ticket_id": 32,
                        "member": {
                            "id": 48,
                            "name": "Bob Williams",
                            "email": "bob.williams@sample.com",
                            "avatar_url": null
                        },
                        "user": {
                            "id": 1,
                            "name": "John Doe",
                            "avatar_url": null
                        },
                        "delegatee": null
                    },
                    {
                        "id": 356,
                        "created_at": "2025-01-28T10:36:12Z",
                        "updated_at": "2025-01-28T10:36:55Z",
                        "member_id": 1,
                        "user_id": 1,
                        "remark": [],
                        "status": {
                            "id": 5,
                            "name": "peer_responded"
                        },
                        "type": {
                            "id": 1,
                            "name": "everyone"
                        },
                        "last_reminded_at": null,
                        "ticket_id": 32,
                        "member": {
                            "id": 1,
                            "name": "John Doe",
                            "email": "john.doe@example.com",
                            "avatar_url": null
                        },
                        "user": {
                            "id": 1,
                            "name": "John Doe",
                            "avatar_url": null
                        },
                        "delegatee": null
                    }
                ],
                "created_at": "2025-01-28T10:36:12Z",
                "updated_at": "2025-01-28T10:36:55Z",
                "approval_group_meta": {
                    "response_details": {
                        "first_responder_id": null,
                        "response_time": null
                    }
                },
                "created_by": {
                    "id": 1,
                    "name": "John Doe"
                }
            }
        ],
        "approval_chain_meta": {
            "response_details": {
                "first_responder_id": 177,
                "response_time": "2025-01-28T10:36:55Z"
            }
        }
    },
    {
        "id": 70,
        "created_at": "2025-01-28T10:32:56Z",
        "updated_at": "2025-01-28T10:34:05Z",
        "approval_status": 1,
        "approval_type": 2,
        "approval_groups": [
            {
                "id": 175,
                "name": "Second group",
                "approval_status": 1,
                "approval_type": 1,
                "approvals": [
                    {
                        "id": 351,
                        "created_at": "2025-01-28T10:32:56Z",
                        "updated_at": "2025-01-28T10:34:05Z",
                        "member_id": 1,
                        "user_id": 1,
                        "remark": [
                            {
                                "delegate_id": null,
                                "status": 1,
                                "updated_at": "2025-01-28T10:34:05Z",
                                "data": "Approved"
                            }
                        ],
                        "status": {
                            "id": 1,
                            "name": "approved"
                        },
                        "type": {
                            "id": 1,
                            "name": "everyone"
                        },
                        "last_reminded_at": null,
                        "ticket_id": 32,
                        "member": {
                            "id": 1,
                            "name": "John Doe",
                            "email": "john.doe@example.com",
                            "avatar_url": null
                        },
                        "user": {
                            "id": 1,
                            "name": "John Doe",
                            "avatar_url": null
                        },
                        "delegatee": null
                    }
                ],
                "created_at": "2025-01-28T10:32:56Z",
                "updated_at": "2025-01-28T10:34:05Z",
                "approval_group_meta": {
                    "response_details": {
                        "first_responder_id": 1,
                        "response_time": "2025-01-28T10:34:05Z"
                    }
                },
                "created_by": {
                    "id": 1,
                    "name": "John Doe"
                }
            },
            {
                "id": 176,
                "name": "Third group",
                "approval_status": 5,
                "approval_type": 3,
                "approvals": [
                    {
                        "id": 352,
                        "created_at": "2025-01-28T10:33:47Z",
                        "updated_at": "2025-01-28T10:34:05Z",
                        "member_id": 22,
                        "user_id": 1,
                        "remark": [],
                        "status": {
                            "id": 5,
                            "name": "peer_responded"
                        },
                        "type": {
                            "id": 3,
                            "name": "majority"
                        },
                        "last_reminded_at": null,
                        "ticket_id": 32,
                        "member": {
                            "id": 22,
                            "name": "Jane Smith",
                            "email": "jane.smith@test.com",
                            "avatar_url": null
                        },
                        "user": {
                            "id": 1,
                            "name": "John Doe",
                            "avatar_url": null
                        },
                        "delegatee": null
                    }
                ],
                "created_at": "2025-01-28T10:33:47Z",
                "updated_at": "2025-01-28T10:34:05Z",
                "approval_group_meta": {
                    "response_details": {
                        "first_responder_id": null,
                        "response_time": null
                    }
                },
                "created_by": {
                    "id": 1,
                    "name": "John Doe"
                }
            }
        ],
        "approval_chain_meta": {
            "response_details": {
                "first_responder_id": 175,
                "response_time": "2025-01-28T10:34:05Z"
            }
        }
    },
    {
        "id": 69,
        "created_at": "2025-01-28T10:28:57Z",
        "updated_at": "2025-01-28T10:31:45Z",
        "approval_status": 1,
        "approval_type": 1,
        "approval_groups": [
            {
                "id": 174,
                "name": "First group",
                "approval_status": 1,
                "approval_type": 2,
                "approvals": [
                    {
                        "id": 349,
                        "created_at": "2025-01-28T10:28:57Z",
                        "updated_at": "2025-01-28T10:31:36Z",
                        "member_id": 22,
                        "user_id": 1,
                        "remark": [],
                        "status": {
                            "id": 3,
                            "name": "cancelled"
                        },
                        "type": {
                            "id": 2,
                            "name": "anyone"
                        },
                        "last_reminded_at": null,
                        "ticket_id": 32,
                        "member": {
                            "id": 22,
                            "name": "Jane Smith",
                            "email": "jane.smith@test.com",
                            "avatar_url": null
                        },
                        "user": {
                            "id": 1,
                            "name": "John Doe",
                            "avatar_url": null
                        },
                        "delegatee": null
                    },
                    {
                        "id": 350,
                        "created_at": "2025-01-28T10:28:57Z",
                        "updated_at": "2025-01-28T10:31:45Z",
                        "member_id": 1,
                        "user_id": 1,
                        "remark": [
                            {
                                "delegate_id": null,
                                "status": 1,
                                "updated_at": "2025-01-28T10:31:45Z",
                                "data": "Approved."
                            }
                        ],
                        "status": {
                            "id": 1,
                            "name": "approved"
                        },
                        "type": {
                            "id": 2,
                            "name": "anyone"
                        },
                        "last_reminded_at": null,
                        "ticket_id": 32,
                        "member": {
                            "id": 1,
                            "name": "John Doe",
                            "email": "john.doe@example.com",
                            "avatar_url": null
                        },
                        "user": {
                            "id": 1,
                            "name": "John Doe",
                            "avatar_url": null
                        },
                        "delegatee": null
                    }
                ],
                "created_at": "2025-01-28T10:28:57Z",
                "updated_at": "2025-01-28T10:31:45Z",
                "approval_group_meta": {
                    "response_details": {
                        "first_responder_id": 1,
                        "response_time": "2025-01-28T10:31:45Z"
                    }
                },
                "created_by": {
                    "id": 1,
                    "name": "John Doe"
                }
            }
        ],
        "approval_chain_meta": {
            "response_details": {
                "first_responder_id": 174,
                "response_time": "2025-01-28T10:31:45Z"
            }
        }
    }
];