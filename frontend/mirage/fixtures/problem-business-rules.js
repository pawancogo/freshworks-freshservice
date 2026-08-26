export default [
  {
    "id": 1,
    "name": "Problem Status Change Rule",
    "module_type": "problem",
    "item_id": null,
    "user_type": "both",
    "form_type": "both",
    "state": "active",
    "rule_type": "client_side",
    "condition_data": {
      "any": [
        {
          "name": "status",
          "value": "2",
          "operator": "is",
          "evaluate_on": "problem"
        }
      ]
    },
    "action_data": {
      "action": [
        {
          "name": ["priority"],
          "property": "mandate"
        },
        {
          "name": ["impact"],
          "property": "disable"
        }
      ]
    },
    "is_reversible": true,
    "is_validation": false
  }
]
