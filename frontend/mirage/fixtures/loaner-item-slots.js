import moment from 'moment';

moment.locale("en");
const nextDay = moment(new Date()).add(1, "days");
const formattedDate1 = nextDay.format('ddd, DD MMM');
const formattedDate2 = nextDay.format('YYYY-MM-DD');

export default [{
  "availability": true,
  "slots": [
    {
      "from_date": [
        formattedDate1+"  1:30 AM",
        formattedDate2+"T01:30:00+05:30"
      ],
        "to_date": [
        formattedDate1+"  2:00 AM",
        formattedDate2+"T02:00:00+05:30"
      ],
      "temp_asset_id": 7
    },
    {
      "from_date": [
        formattedDate1+"  2:00 AM",
        formattedDate2+"T02:00:00+05:30"
      ],
        "to_date": [
        formattedDate1+"  2:30 AM",
        formattedDate2+"T02:30:00+05:30"
      ],
      "temp_asset_id": 7
    },
    {
      "from_date": [
        formattedDate1+"  2:30 AM",
        formattedDate2+"T02:30:00+05:30"
      ],
        "to_date": [
        formattedDate1+"  3:00 AM",
        formattedDate2+"T03:00:00+05:30"
      ],
      "temp_asset_id": 7
    },
    {
      "from_date": [
        formattedDate1+"  3:00 AM",
        formattedDate2+"T03:00:00+05:30"
      ],
        "to_date": [
        formattedDate1+"  3:30 AM",
        formattedDate2+"T03:30:00+05:30"
      ],
      "temp_asset_id": 7
    },
    {
      "from_date": [
        formattedDate1+"  3:30 AM",
        formattedDate2+"T03:30:00+05:30"
      ],
        "to_date": [
        formattedDate1+"  4:00 AM",
        formattedDate2+"T04:00:00+05:30"
      ],
      "temp_asset_id": 7
    },
    {
      "from_date": [
        formattedDate1+"  4:00 AM",
        formattedDate2+"T04:00:00+05:30"
      ],
        "to_date": [
        formattedDate1+"  4:30 AM",
        formattedDate2+"T04:30:00+05:30"
      ],
      "temp_asset_id": 7
    },
    {
      "from_date": [
        formattedDate1+"  4:30 AM",
        formattedDate2+"T04:30:00+05:30"
      ],
        "to_date": [
        formattedDate1+"  5:00 AM",
        formattedDate2+"T05:00:00+05:30"
      ],
      "temp_asset_id": 7
    },
    {
      "from_date": [
        formattedDate1+"  5:00 AM",
        formattedDate2+"T05:00:00+05:30"
      ],
        "to_date": [
        formattedDate1+"  5:30 AM",
        formattedDate2+"T05:30:00+05:30"
      ],
      "temp_asset_id": 7
    },
    {
      "from_date": [
        formattedDate1+"  5:30 AM",
        formattedDate2+"T05:30:00+05:30"
      ],
        "to_date": [
        formattedDate1+"  6:00 AM",
        formattedDate2+"T06:00:00+05:30"
      ],
      "temp_asset_id": 7
    },
    {
      "from_date": [
        formattedDate1+"  6:00 AM",
        formattedDate2+"T06:00:00+05:30"
      ],
        "to_date": [
        formattedDate1+"  6:30 AM",
        formattedDate2+"T06:30:00+05:30"
      ],
      "temp_asset_id": 7
    },
    {
      "from_date": [
        formattedDate1+"  6:30 AM",
        formattedDate2+"T06:30:00+05:30"
      ],
        "to_date": [
        formattedDate1+"  7:00 AM",
        formattedDate2+"T07:00:00+05:30"
      ],
      "temp_asset_id": 7
    },
    {
      "from_date": [
        formattedDate1+"  7:00 AM",
        formattedDate2+"T07:00:00+05:30"
      ],
        "to_date": [
        formattedDate1+"  7:30 AM",
        formattedDate2+"T07:30:00+05:30"
      ],
      "temp_asset_id": 7
    },
    {
      "from_date": [
        formattedDate1+"  7:30 AM",
        formattedDate2+"T07:30:00+05:30"
      ],
        "to_date": [
        formattedDate1+"  8:00 AM",
        formattedDate2+"T08:00:00+05:30"
      ],
      "temp_asset_id": 7
    },
    {
      "from_date": [
        formattedDate1+"  8:00 AM",
        formattedDate2+"T08:00:00+05:30"
      ],
        "to_date": [
        formattedDate1+"  8:30 AM",
        formattedDate2+"T08:30:00+05:30"
      ],
      "temp_asset_id": 7
    },
    {
      "from_date": [
        formattedDate1+"  8:30 AM",
        formattedDate2+"T08:30:00+05:30"
      ],
        "to_date": [
        formattedDate1+"  9:00 AM",
        formattedDate2+"T09:00:00+05:30"
      ],
      "temp_asset_id": 7
    },
    {
      "from_date": [
        formattedDate1+"  9:00 AM",
        formattedDate2+"T09:00:00+05:30"
      ],
        "to_date": [
        formattedDate1+"  9:30 AM",
        formattedDate2+"T09:30:00+05:30"
      ],
      "temp_asset_id": 7
    },
    {
      "from_date": [
        formattedDate1+"  9:30 AM",
        formattedDate2+"T09:30:00+05:30"
      ],
        "to_date": [
        formattedDate1+" 10:00 AM",
        formattedDate2+"T10:00:00+05:30"
      ],
      "temp_asset_id": 7
    },
    {
      "from_date": [
        formattedDate1+" 10:00 AM",
        formattedDate2+"T10:00:00+05:30"
      ],
        "to_date": [
        formattedDate1+" 10:30 AM",
        formattedDate2+"T10:30:00+05:30"
      ],
      "temp_asset_id": 7
    },
    {
      "from_date": [
        formattedDate1+" 10:30 AM",
        formattedDate2+"T10:30:00+05:30"
      ],
        "to_date": [
        formattedDate1+" 11:00 AM",
        formattedDate2+"T11:00:00+05:30"
      ],
      "temp_asset_id": 7
    },
    {
      "from_date": [
        formattedDate1+" 11:00 AM",
        formattedDate2+"T11:00:00+05:30"
      ],
        "to_date": [
        formattedDate1+" 11:30 AM",
        formattedDate2+"T11:30:00+05:30"
      ],
      "temp_asset_id": 7
    },
    {
      "from_date": [
        formattedDate1+" 11:30 AM",
        formattedDate2+"T11:30:00+05:30"
      ],
        "to_date": [
        formattedDate1+" 12:00 PM",
        formattedDate2+"T12:00:00+05:30"
      ],
      "temp_asset_id": 7
    },
    {
      "from_date": [
        formattedDate1+" 12:00 PM",
        formattedDate2+"T12:00:00+05:30"
      ],
        "to_date": [
        formattedDate1+" 12:30 PM",
        formattedDate2+"T12:30:00+05:30"
      ],
      "temp_asset_id": 7
    },
    {
      "from_date": [
        formattedDate1+" 12:30 PM",
        formattedDate2+"T12:30:00+05:30"
      ],
        "to_date": [
        formattedDate1+"  1:00 PM",
        formattedDate2+"T13:00:00+05:30"
      ],
      "temp_asset_id": 7
    },
    {
			"from_date": [
				formattedDate1+"  1:00 PM",
				formattedDate2+"T13:00:00+05:30"
			],
			"to_date": [
				formattedDate1+"  1:30 PM",
				formattedDate2+"T13:30:00+05:30"
			],
			"temp_asset_id": 7
    },
    {
			"from_date": [
				formattedDate1+"  1:30 PM",
				formattedDate2+"T13:30:00+05:30"
			],
			"to_date": [
				formattedDate1+"  2:00 PM",
				formattedDate2+"T14:00:00+05:30"
			],
			"temp_asset_id": 7
    },
    {
			"from_date": [
				formattedDate1+"  2:00 PM",
				formattedDate2+"T14:00:00+05:30"
			],
			"to_date": [
				formattedDate1+"  2:30 PM",
				formattedDate2+"T14:30:00+05:30"
			],
			"temp_asset_id": 7
    },
    {
			"from_date": [
				formattedDate1+"  2:30 PM",
				formattedDate2+"T14:30:00+05:30"
			],
			"to_date": [
				formattedDate1+"  3:00 PM",
				formattedDate2+"T15:00:00+05:30"
			],
			"temp_asset_id": 7
    },
    {
			"from_date": [
				formattedDate1+"  3:00 PM",
				formattedDate2+"T15:00:00+05:30"
			],
			"to_date": [
				formattedDate1+"  3:30 PM",
				formattedDate2+"T15:30:00+05:30"
			],
			"temp_asset_id": 7
    },
    {
			"from_date": [
				formattedDate1+"  3:30 PM",
				formattedDate2+"T15:30:00+05:30"
			],
			"to_date": [
				formattedDate1+"  4:00 PM",
				formattedDate2+"T16:00:00+05:30"
			],
			"temp_asset_id": 7
    },
    {
			"from_date": [
				formattedDate1+"  4:00 PM",
				formattedDate2+"T16:00:00+05:30"
			],
			"to_date": [
				formattedDate1+"  4:30 PM",
				formattedDate2+"T16:30:00+05:30"
			],
			"temp_asset_id": 7
    },
    {
			"from_date": [
				formattedDate1+"  4:30 PM",
				formattedDate2+"T16:30:00+05:30"
			],
			"to_date": [
				formattedDate1+"  5:00 PM",
				formattedDate2+"T17:00:00+05:30"
			],
			"temp_asset_id": 7
    },
    {
			"from_date": [
				formattedDate1+"  5:00 PM",
				formattedDate2+"T17:00:00+05:30"
			],
			"to_date": [
				formattedDate1+"  5:30 PM",
				formattedDate2+"T17:30:00+05:30"
			],
			"temp_asset_id": 7
    },
    {
    "from_date": [
    formattedDate1+"  5:30 PM",
    formattedDate2+"T17:30:00+05:30"
    ],
      "to_date": [
    formattedDate1+"  6:00 PM",
    formattedDate2+"T18:00:00+05:30"
    ],
    "temp_asset_id": 7
    },
    {
    "from_date": [
    formattedDate1+"  6:00 PM",
    formattedDate2+"T18:00:00+05:30"
    ],
      "to_date": [
    formattedDate1+"  6:30 PM",
    formattedDate2+"T18:30:00+05:30"
    ],
    "temp_asset_id": 7
    },
    {
    "from_date": [
    formattedDate1+"  6:30 PM",
    formattedDate2+"T18:30:00+05:30"
    ],
      "to_date": [
    formattedDate1+"  7:00 PM",
    formattedDate2+"T19:00:00+05:30"
    ],
    "temp_asset_id": 7
    },
    {
    "from_date": [
    formattedDate1+"  7:00 PM",
    formattedDate2+"T19:00:00+05:30"
    ],
      "to_date": [
    formattedDate1+"  7:30 PM",
    formattedDate2+"T19:30:00+05:30"
    ],
    "temp_asset_id": 7
    },
    {
    "from_date": [
    formattedDate1+"  7:30 PM",
    formattedDate2+"T19:30:00+05:30"
    ],
      "to_date": [
    formattedDate1+"  8:00 PM",
    formattedDate2+"T20:00:00+05:30"
    ],
    "temp_asset_id": 7
    },
    {
    "from_date": [
    formattedDate1+"  8:00 PM",
    formattedDate2+"T20:00:00+05:30"
    ],
      "to_date": [
    formattedDate1+"  8:30 PM",
    formattedDate2+"T20:30:00+05:30"
    ],
    "temp_asset_id": 7
    },
    {
    "from_date": [
    formattedDate1+"  8:30 PM",
    formattedDate2+"T20:30:00+05:30"
    ],
      "to_date": [
    formattedDate1+"  9:00 PM",
    formattedDate2+"T21:00:00+05:30"
    ],
    "temp_asset_id": 7
    },
    {
    "from_date": [
    formattedDate1+"  9:00 PM",
    formattedDate2+"T21:00:00+05:30"
    ],
      "to_date": [
    formattedDate1+"  9:30 PM",
    formattedDate2+"T21:30:00+05:30"
    ],
    "temp_asset_id": 7
    },
    {
    "from_date": [
    formattedDate1+"  9:30 PM",
    formattedDate2+"T21:30:00+05:30"
    ],
      "to_date": [
    formattedDate1+" 10:00 PM",
    formattedDate2+"T22:00:00+05:30"
    ],
    "temp_asset_id": 7
    },
    {
    "from_date": [
    formattedDate1+" 10:00 PM",
    formattedDate2+"T22:00:00+05:30"
    ],
      "to_date": [
    formattedDate1+" 10:30 PM",
    formattedDate2+"T22:30:00+05:30"
    ],
    "temp_asset_id": 7
    }
  ]
},
{
  "availability": false
},
{
  "availability": true,
  "temp_asset_id": 7
}]