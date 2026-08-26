const aggregatedList = {
	data: {
		items: [
			{
				id: '4000135245',
				conversation: {
					id: '26726538',
					group_id: 'C05751V7WHJ',
					realm_channel_name: 'general'
				}
			},
			{
				id: '4000135246',
				members: {
					count: '20',
					items: [
						{
							user_realm_id: '2b8bbe61-1fa4-4b78-86fb-fd2b790a8e7f',
							member_user_realm_name: 'Abhinav setty'
						},
						{
							user_realm_id: 'f7508159-61d2-4fce-b3fa-41ca96dd53cd',
							member_user_realm_name: 'Alex Wilber Wilber'
						}
					]
				},
				conversation: {
					id: '26726501',
					group_id: '7839866231326690983',
					realm_channel_name: 'test-channel'
				},
				realm_thread_url:
					'https://slack.com/archives/1234'
			},
			{
				id: '4000135248',
				members: {
					count: '20',
					items: [
						{
							user_realm_id: '2b8bbe61-1fa4-4b78-86fb-fd2b790a8e7f',
							member_user_realm_name: 'Abhinav setty'
						},
						{
							user_realm_id: 'f7508159-61d2-4fce-b3fa-41ca96dd53cd',
							member_user_realm_name: 'Alex Wilber Wilber'
						}
					]
				},
				conversation: {
					id: '26726503',
					group_id: '7839866231326690300',
					realm_channel_name: 'test-channel'
				},
				realm_thread_url:
					'https://slack.com/archives/1234'
			},
			{
				id: '4000135256',
				members: {
					count: '2',
					items: [
						{
							user_realm_id: '2b8bbe61-1fa4-4b78-86fb-fd2b790a8e7f',
							member_user_realm_name: 'Abhinav setty'
						},
						{
							user_realm_id: 'f7508159-61d2-4fce-b3fa-41ca96dd53cd',
							member_user_realm_name: 'Alex Wilber Wilber'
						}
					]
				},
				conversation: {
					id: '26726517',
					group_id: '7839866231326690984',
					realm_channel_name: 'adapt-it-channel1'
				},
				realm_thread_url:
					'https://slack.com/archives/1234'
			},
			{
				id: '4000135257',
				members: {
					count: '1',
					items: [
						{
							user_realm_id: 'f7508159-61d2-4fce-b3fa-41ca96dd53cd',
							member_user_realm_name: 'Alex Wilber Wilber',
						}
					]
				},
				conversation: {
					id: '26726517',
					group_id: '7839866231326690985',
					realm_channel_name: 'adapt-it-channel2'
				},
				realm_thread_url:
				'https://slack.com/archives/1234'
			},
			{
				id: '4000135258',
				conversation: {
					id: '26726537',
					group_id: '7839866231326691269',
					realm_channel_name: 'slack-integration'
				},
				realm_thread_url:
					'https://slack.com/archives/1234'
			}
		]
	}
};

const channels = {
	"data": {
			"items": [
					{
							"realm_channel_id": "C056N0Z0KST",
							"realm_channel_name": "random",
							"type": "PUBLIC",
							"is_archived": false,
							"is_bot_present": false
					},
					{
							"id": "7839866231326691269",
							"realm_channel_id": "C0572H6J3AN",
							"realm_channel_name": "slack-integration",
							"type": "PUBLIC",
							"is_archived": false,
							"is_bot_present": true
					},
					{
						"id": "7839866231326690300",
						"realm_channel_id": "C0579L6UG67",
						"realm_channel_name": "share-channel",
						"type": "PUBLIC",
						"is_archived": false,
						"is_bot_present": true
					},
					{
							"realm_channel_id": "C05751V7WHJ",
							"realm_channel_name": "general",
							"type": "PUBLIC",
							"is_archived": false,
							"is_bot_present": false
					}
			]
	}
}

export { aggregatedList, channels }
