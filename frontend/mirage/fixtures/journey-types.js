export const JOURNEY_TYPES = [
    {
        "category": "HR",
        "category_name": "HR",
        "journey_types": [
            {
                "id": 1,
                "journey_type_id": 1,
                "journey_type_name": "Onboarding"
            },
            {
                "id": 2,
                "journey_type_id": 2,
                "journey_type_name": "Offboarding"
            },
            {
                "id": 3,
                "journey_type_id": 3,
                "journey_type_name": "Cross Boarding"
            },
            {
                "id": 4,
                "journey_type_id": 4,
                "journey_type_name": "Leaves"
            }
        ]
    },
    {
        "category": "FINANCE",
        "category_name": "Finance",
        "journey_types": [
            {
                "id": 5,
                "journey_type_id": 5,
                "journey_type_name": "Purchase Order"
            },
            {
                "id": 6,
                "journey_type_id": 6,
                "journey_type_name": "Accounts Payable"
            },
            {
                "id": 7,
                "journey_type_id": 7,
                "journey_type_name": "Accounts Receivable"
            }
        ]
    },
    {
        "category": "FACILITIES",
        "category_name": "Facilities",
        "journey_types": [
            {
                "id": 8,
                "journey_type_id": 8,
                "journey_type_name": "Maintenance Requests"
            },
            {
                "id": 9,
                "journey_type_id": 9,
                "journey_type_name": "Space Planning"
            },
            {
                "id": 10,
                "journey_type_id": 10,
                "journey_type_name": "Asset Tracking"
            }
        ]
    },
    {
        "category": "LEGAL",
        "category_name": "Legal",
        "journey_types": [
            {
                "id": 11,
                "journey_type_id": 11,
                "journey_type_name": "Contract Approvals"
            },
            {
                "id": 12,
                "journey_type_id": 12,
                "journey_type_name": "Policy Updates"
            },
            {
                "id": 13,
                "journey_type_id": 13,
                "journey_type_name": "Compliance Checks"
            }
        ]
    },
    {
        "category": "MISCELLANEOUS",
        "category_name": "Miscellaneous",
        "journey_types": [
            {
                "id": 14,
                "journey_type_id": 14,
                "journey_type_name": "Others"
            }
        ]
    }
];

export const JOURNEY_TYPES_FLAT = JOURNEY_TYPES.reduce((types_flat, typeObj) => {
    types_flat.push(...typeObj.journey_types);
    return types_flat;
}, []);

export const JOURNEY_TYPES_FOR_FILTERS = JOURNEY_TYPES.map(typeObj => {
    return {
        ...typeObj,
        journey_types: typeObj.journey_types.map(journeyType => {
            return {
                id: journeyType.journey_type_id,
                value: journeyType.journey_type_name
            };
        })
    };
});