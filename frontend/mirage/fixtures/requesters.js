export default [
  {
    id: 1,
    name: "Support",
    deleted: false,
    email: "Support@yopmail.com",
    mobile: "10234567889",
		phone: "44345677889",
		value: "Support",
		details: "Support <Support@yopmail.com>",
    department_ids: [1],
    department_names: ['Operations'],
    reporting_manager: {
      user: { name: 'Support', email: 'Support@yopmail.com' }
    },
    custom_fields: {
      e_dd: 'opt 1 new'
    }
  },

  {
    id: 2,
    name: "Test",
    deleted: false,
    email: "Test@yopmail.com",
    mobile: "6378777381",
		phone: "1023456432",
		value: "Test",
		details: "Test <Test@yopmail.com>",
    location_id: 11,
    location_name: "India"
  },

  {
    id: 3,
    name: "Jerry",
    deleted: false,
    email: "Jerry@yopmail.com",
    mobile: "3333773321",
		phone: "4423112454",
		value: "Jerry",
		details: "Jerry <Jerry@yopmail.com>",
		isUserExistInOrg: true,
  },

  {
    id: 4,
    name: "Andrea",
    deleted: false,
    email: "andrea@yopmail.com",
    mobile: "3333773326",
    phone: "4423112443",
    value: "Andrea",
    details: "Andrea <andrea@yopmail.com>"
  },
	{
		id: 5,
		name: "Alias Test",
		deleted: false,
		email: "AliasTest@yopmail.com",
		mobile: "3333773322221",
		phone: "44231124542",
		value: "Alias",
		details: "Alias <AliasTest@yopmail.com>",
		userAliasTaken: true,
	},
	{
		id: 6,
		name: "jack sparrow",
		deleted: false,
    active: true,
    hasLoggedIn: false,
		email: "AliasTest@yopmail.com",
		primary_email: "AliasTest@yopmail.com",
		mobile: "3333773322221",
		phone: "44231124542",
		value: "Alias",
		details: "Alias <AliasTest@yopmail.com>",
		userAliasTaken: true,
    customFields: {
      e_dd: 'opt 1 new'
    }
	}
];
