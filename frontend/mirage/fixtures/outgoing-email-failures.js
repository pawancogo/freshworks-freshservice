let list = [
	{
		'id': 1,
		'email': 'arihantkumar.jain@freshworks.com'
	},
	{
		'id': 5,
		'email': 'blesson2598@gmail.com'
	},
	{
		'id': 6,
		'email': 'chrisblesson2598@gmail.com'
	}
]

export default [
	{
			'invalid_email_dropped': {
			'to_list': list,
			'cc_list': list,
			'bcc_list': list
		}
	},
	{
			'policy_violation': {
			'to_list': list,
			'cc_list': list,
			'bcc_list': list
		}
	},
	{
		'recipient_limit_exceeded': {
			'to_list': list,
			'cc_list': list,
			'bcc_list': list
		}
	}
]