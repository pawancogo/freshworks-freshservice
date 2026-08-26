export default [
	{
		"id": 1,
		"approval_type": 1,
		"approval_note": "itil.ticket.approvals.has_to_approve_note",
		"approval_type_note": "everyone",
		"non_cancelled": 2,
		"level": 1,
		"approval_status": 2,
		"approvals": [
			{
				"id": 1000301251,
				"user_id": 1001109911,
				"approval_type": 1,
				"level_id": 1,
				"updated_at": "2023-02-28T19:05:39+11:00",
				"approval_status": {
					"id": 2,
					"name": "rejected"
				},
				"delegatee_token": "eyJ0eXAiOiJKV1QiLCJhbGciOiJIUzI1NiJ9.WzEwMDAzMDEyNTEsdHJ1ZSwxNjc3NTcxNTM5XQ.W_cGgdVHQrBeBUz5F5EhKsX6fu439jUIWvfeBPwQ7xs",
				"member": {
					"member_name": "FD agent",
					"member_token": "eyJ0eXAiOiJKV1QiLCJhbGciOiJIUzI1NiJ9.WzEwMDAzMDEyNTEsZmFsc2UsMTY3NzU3MTUzOV0.8-Tq0fBkDuUngwpEp-cuY_6xzUjJBTQ6oshE7Qq6Wh8",
					"member_id": 1001109911
				},
				"response_details": {
					"first_response": null,
					"last_response": {
						"id": 1000301251,
						"created_at": "2023-02-28T19:04:16+11:00",
						"updated_at": "2023-02-28T19:05:39+11:00",
						"approval_type": 1,
						"member_id": 1001109911,
						"approval_status": {
							"id": 2,
							"name": "rejected"
						},
						"member_name": "FD agent"
					},
					"response_time": null,
					"first_responder": null
				},
				"latest_remark": "Rejected reason..."
			},
			{
				"id": 1000301252,
				"user_id": 1001109911,
				"approval_type": 1,
				"level_id": 1,
				"updated_at": "2023-02-28T19:05:39+11:00",
				"approval_status": {
					"id": 5,
					"name": "peer_responded"
				},
				"delegatee_token": "eyJ0eXAiOiJKV1QiLCJhbGciOiJIUzI1NiJ9.WzEwMDAzMDEyNTIsdHJ1ZSwxNjc3NTcxNTM5XQ.yfYnriFjXr0ttHUZiVoFzUqBhL8iiydGtxuNX_YWCAg",
				"member": {
					"member_name": "Test",
					"member_token": "eyJ0eXAiOiJKV1QiLCJhbGciOiJIUzI1NiJ9.WzEwMDAzMDEyNTIsZmFsc2UsMTY3NzU3MTUzOV0.7x9APUc8qQR6tWRli-qiW220NpUtPi-CxUE42e0pPi0",
					"member_id": 1001377542
				},
				"response_details": {
					"first_response": {
						"id": 1000301251,
						"created_at": "2023-02-28T19:04:16+11:00",
						"updated_at": "2023-02-28T19:05:39+11:00",
						"approval_type": 1,
						"member_id": 1001109911,
						"approval_status": {
							"id": 2,
							"name": "rejected"
						},
						"member_name": "FD agent"
					},
					"last_response": {
						"id": 1000301251,
						"created_at": "2023-02-28T19:04:16+11:00",
						"updated_at": "2023-02-28T19:05:39+11:00",
						"approval_type": 1,
						"member_id": 1001109911,
						"approval_status": {
							"id": 2,
							"name": "rejected"
						},
						"member_name": "FD agent"
					},
					"response_time": "Tue, Feb 28  7:05 PM",
					"first_responder": "FD agent"
				},
				"latest_remark": ""
			}
		]
	},
	{
		"approval_type": 2,
		"approval_note": "itil.ticket.approvals.has_to_approve_note",
		"approval_type_note": "altest_one",
		"non_cancelled": 2,
		"level": 3,
		"approval_status": 1,
		"approvals": [
			{
				"id": 1000301257,
				"user_id": 1001109911,
				"approval_type": 2,
				"level_id": 3,
				"updated_at": "2023-03-02T03:33:35+11:00",
				"approval_status": {
					"id": 1,
					"name": "approved"
				},
				"delegatee_token": "eyJ0eXAiOiJKV1QiLCJhbGciOiJIUzI1NiJ9.WzEwMDAzMDEyNTcsdHJ1ZSwxNjc3Njg4NDE1XQ.L-ObbbpRRbjKrbeu_i14Wrpw_ecx4bKhl6oqQCnUICI",
				"member": {
					"member_name": "FD agent",
					"member_token": "eyJ0eXAiOiJKV1QiLCJhbGciOiJIUzI1NiJ9.WzEwMDAzMDEyNTcsZmFsc2UsMTY3NzY4ODQxNV0.jsXcWaTM3Ehlyi4STt9QF0gn4DSO-3SKHEizOUgyBI0",
					"member_id": 1001109911
				},
				"response_details": {
					"first_response": {
						"id": 1000301253,
						"created_at": "2023-02-28T19:06:41+11:00",
						"updated_at": "2023-02-28T19:07:08+11:00",
						"approval_type": 2,
						"member_id": 1001109911,
						"approval_status": {
							"id": 1,
							"name": "approved"
						},
						"member_name": "FD agent"
					},
					"last_response": {
						"id": 1000301257,
						"created_at": "2023-02-28T19:08:53+11:00",
						"updated_at": "2023-03-02T03:33:35+11:00",
						"approval_type": 2,
						"member_id": 1001109911,
						"approval_status": {
							"id": 1,
							"name": "approved"
						},
						"member_name": "FD agent"
					},
					"response_time": "Tue, Feb 28  7:07 PM",
					"first_responder": "FD agent"
				},
				"latest_remark": "Approval notes texts!"
			},
			{
				"id": 1000301791,
				"user_id": 1001109911,
				"approval_type": 2,
				"level_id": 3,
				"updated_at": "2023-03-02T03:33:35+11:00",
				"approval_status": {
					"id": 5,
					"name": "peer_responded"
				},
				"delegatee_token": "eyJ0eXAiOiJKV1QiLCJhbGciOiJIUzI1NiJ9.WzEwMDAzMDE3OTEsdHJ1ZSwxNjc3Njg4NDE1XQ.L7_LaMtn33dZUqiIeLraKpilkrrRuon5w0hzwSRdqhY",
				"member": {
					"member_name": "Test",
					"member_token": "eyJ0eXAiOiJKV1QiLCJhbGciOiJIUzI1NiJ9.WzEwMDAzMDE3OTEsZmFsc2UsMTY3NzY4ODQxNV0.VBApI8Fh84VJhqXZWnqYxjPmVc8bWWWxvGCNluuuqO8",
					"member_id": 1001376563
				},
				"response_details": {
					"first_response": {
						"id": 1000301257,
						"created_at": "2023-02-28T19:08:53+11:00",
						"updated_at": "2023-03-02T03:33:35+11:00",
						"approval_type": 2,
						"member_id": 1001109911,
						"approval_status": {
							"id": 1,
							"name": "approved"
						},
						"member_name": "FD agent"
					},
					"last_response": {
						"id": 1000301257,
						"created_at": "2023-02-28T19:08:53+11:00",
						"updated_at": "2023-03-02T03:33:35+11:00",
						"approval_type": 2,
						"member_id": 1001109911,
						"approval_status": {
							"id": 1,
							"name": "approved"
						},
						"member_name": "FD agent"
					},
					"response_time": "Thu, Mar 2  3:33 AM",
					"first_responder": "FD agent"
				},
				"latest_remark": ""
			}
		]
	},
	{
		"approval_type": 2,
		"approval_note": "itil.ticket.approvals.has_to_approve_note",
		"approval_type_note": "following",
		"non_cancelled": 1,
		"level": 3,
		"approval_status": 0,
		"approvals": [
			{
				"id": 1000301258,
				"user_id": 1,
				"approval_type": 2,
				"level_id": 3,
				"updated_at": "2023-02-28T19:08:53+11:00",
				"approval_status": {
					"id": 0,
					"name": "requested"
				},
				"delegatee_token": "eyJ0eXAiOiJKV1QiLCJhbGciOiJIUzI1NiJ9.WzEwMDAzMDEyNTcsdHJ1ZSwxNjc3NTcxNzMzXQ.b6_U1byzT3BkXzv6AZLbup2A3ykt2HetZ-NsyFU-ppk",
				"member": {
					"member_name": "FD agent",
					"member_token": "eyJ0eXAiOiJKV1QiLCJhbGciOiJIUzI1NiJ9.WzEwMDAzMDEyNTcsZmFsc2UsMTY3NzU3MTczM10.iTr0VspaVHBDijuxqTJIsgk1X8KfX_musP0SRT9gFug",
					"member_id": 1
				},
				"response_details": {
					"first_response": null,
					"last_response": {
						"id": 1000301253,
						"created_at": "2023-02-28T19:06:41+11:00",
						"updated_at": "2023-02-28T19:07:08+11:00",
						"approval_type": 2,
						"member_id": 1,
						"approval_status": {
							"id": 1,
							"name": "approved"
						},
						"member_name": "FD agent"
					},
					"response_time": "Tue, Feb 28  7:07 PM",
					"first_responder": "FD agent"
				},
				"latest_remark": ""
			},
			{
				"id": 1000301259,
				"user_id": 1001109911,
				"approval_type": 2,
				"level_id": 3,
				"updated_at": "2023-02-28T19:08:53+11:00",
				"approval_status": {
					"id": 0,
					"name": "requested"
				},
				"delegatee_token": "eyJ0eXAiOiJKV1QiLCJhbGciOiJIUzI1NiJ9.WzEwMDAzMDEyNTcsdHJ1ZSwxNjc3NTcxNzMzXQ.b6_U1byzT3BkXzv6AZLbup2A3ykt2HetZ-NsyFU-ppk",
				"member": {
					"member_name": "FD agent",
					"member_token": "eyJ0eXAiOiJKV1QiLCJhbGciOiJIUzI1NiJ9.WzEwMDAzMDEyNTcsZmFsc2UsMTY3NzU3MTczM10.iTr0VspaVHBDijuxqTJIsgk1X8KfX_musP0SRT9gFug",
					"member_id": 1001109911
				},
				"response_details": {
					"first_response": null,
					"last_response": {
						"id": 1000301253,
						"created_at": "2023-02-28T19:06:41+11:00",
						"updated_at": "2023-02-28T19:07:08+11:00",
						"approval_type": 2,
						"member_id": 1001109911,
						"approval_status": {
							"id": 1,
							"name": "approved"
						},
						"member_name": "FD agent"
					},
					"response_time": "Tue, Feb 28  7:07 PM",
					"first_responder": "FD agent"
				},
				"latest_remark": ""
			}
		]
	}
]
