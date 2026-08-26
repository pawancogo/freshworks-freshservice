export default {
    Employees: {
        "QueryResponse": {
            "Employee": [
                {
                    "sparse": true,
                    "Id": "55",
                    "DisplayName": "Emily Platt"
                },
                {
                    "sparse": true,
                    "Id": "54",
                    "DisplayName": "John Johnson"
                }
            ],
            "startPosition": 1,
            "maxResults": 2
        },
        "time": "2024-12-12T02:43:41.945-08:00"
    },
    empCount: {
        "QueryResponse": {
            "totalCount": 2
        },
        "time": "2024-07-09T20:37:31.027-07:00"
    },
    Customer: {
        "QueryResponse": {
          "Customer": [
            {
              "Taxable": true,
              "BillAddr": {
                "Id": "2",
                "Line1": "4581 Finch St.",
                "City": "Bayshore",
                "CountrySubDivisionCode": "CA",
                "PostalCode": "94326",
                "Lat": "INVALID",
                "Long": "INVALID"
              },
              "ShipAddr": {
                "Id": "2",
                "Line1": "4581 Finch St.",
                "City": "Bayshore",
                "CountrySubDivisionCode": "CA",
                "PostalCode": "94326",
                "Lat": "INVALID",
                "Long": "INVALID"
              },
              "Job": false,
              "BillWithParent": false,
              "Balance": 239.00,
              "BalanceWithJobs": 239.00,
              "CurrencyRef": {
                "value": "USD",
                "name": "United States Dollar"
              },
              "PreferredDeliveryMethod": "Print",
              "domain": "QBO",
              "sparse": false,
              "Id": "1",
              "SyncToken": "0",
              "MetaData": {
                "CreateTime": "2024-04-15T16:48:43-07:00",
                "LastUpdatedTime": "2024-04-22T13:39:32-07:00"
              },
              "GivenName": "Amy",
              "FamilyName": "Lauterbach",
              "FullyQualifiedName": "Amy's Bird Sanctuary",
              "CompanyName": "Amy's Bird Sanctuary",
              "DisplayName": "Amy's Bird Sanctuary",
              "PrintOnCheckName": "Amy's Bird Sanctuary",
              "Active": true,
              "PrimaryPhone": {
                "FreeFormNumber": "(650) 555-3311"
              },
              "PrimaryEmailAddr": {
                "Address": "Birds@Intuit.com"
              }
            },
            {
              "Taxable": false,
              "BillAddr": {
                "Id": "3",
                "Line1": "12 Ocean Dr.",
                "City": "Half Moon Bay",
                "CountrySubDivisionCode": "CA",
                "PostalCode": "94213",
                "Lat": "37.4307072",
                "Long": "-122.4295234"
              },
              "Job": false,
              "BillWithParent": false,
              "Balance": 85.00,
              "BalanceWithJobs": 85.00,
              "CurrencyRef": {
                "value": "USD",
                "name": "United States Dollar"
              },
              "PreferredDeliveryMethod": "Print",
              "domain": "QBO",
              "sparse": false,
              "Id": "2",
              "SyncToken": "0",
              "MetaData": {
                "CreateTime": "2024-04-15T16:49:28-07:00",
                "LastUpdatedTime": "2024-04-22T12:56:01-07:00"
              },
              "GivenName": "Bill",
              "FamilyName": "Lucchini",
              "FullyQualifiedName": "Bill's Windsurf Shop",
              "CompanyName": "Bill's Windsurf Shop",
              "DisplayName": "Bill's Windsurf Shop",
              "PrintOnCheckName": "Bill's Windsurf Shop",
              "Active": true,
              "PrimaryPhone": {
                "FreeFormNumber": "(415) 444-6538"
              },
              "PrimaryEmailAddr": {
                "Address": "Surf@Intuit.com"
              }
            },
            {
              "Taxable": false,
              "BillAddr": {
                "Id": "4",
                "Line1": "65 Ocean Dr.",
                "City": "Half Moon Bay",
                "CountrySubDivisionCode": "CA",
                "PostalCode": "94213",
                "Lat": "37.4300318",
                "Long": "-122.4336537"
              },
              "Job": false,
              "BillWithParent": false,
              "Balance": 0,
              "BalanceWithJobs": 0,
              "CurrencyRef": {
                "value": "USD",
                "name": "United States Dollar"
              },
              "PreferredDeliveryMethod": "Print",
              "domain": "QBO",
              "sparse": false,
              "Id": "3",
              "SyncToken": "0",
              "MetaData": {
                "CreateTime": "2024-04-15T16:51:22-07:00",
                "LastUpdatedTime": "2024-04-23T12:59:21-07:00"
              },
              "GivenName": "Grace",
              "FamilyName": "Pariente",
              "FullyQualifiedName": "Cool Cars",
              "CompanyName": "Cool Cars",
              "DisplayName": "Cool Cars",
              "PrintOnCheckName": "Cool Cars",
              "Active": true,
              "PrimaryPhone": {
                "FreeFormNumber": "(415) 555-9933"
              },
              "PrimaryEmailAddr": {
                "Address": "Cool_Cars@intuit.com"
              }
            }
          ]
        }
      },
    customerCount: {
        "QueryResponse": {
            "totalCount": 3
        },
        "time": "2024-07-09T20:37:42.878-07:00"
    },
    Services: {
        "QueryResponse": {
            "Item": [
                {
                    "Name": "Concrete",
                    "Description": "Concrete for fountain installation",
                    "Active": true,
                    "FullyQualifiedName": "Concrete",
                    "Taxable": true,
                    "UnitPrice": 0,
                    "Type": "Service",
                    "IncomeAccountRef": {
                        "value": "48",
                        "name": "Fountains and Garden Lighting"
                    },
                    "PurchaseCost": 0,
                    "TrackQtyOnHand": false,
                    "domain": "QBO",
                    "sparse": false,
                    "Id": "3",
                    "SyncToken": "1",
                    "MetaData": {
                        "CreateTime": "2024-04-20T10:36:03-07:00",
                        "LastUpdatedTime": "2024-04-23T12:47:47-07:00"
                    }
                },
                {
                    "Name": "Design",
                    "Description": "Custom Design",
                    "Active": true,
                    "FullyQualifiedName": "Design",
                    "Taxable": false,
                    "UnitPrice": 75,
                    "Type": "Service",
                    "IncomeAccountRef": {
                        "value": "82",
                        "name": "Design income"
                    },
                    "PurchaseCost": 0,
                    "TrackQtyOnHand": false,
                    "domain": "QBO",
                    "sparse": false,
                    "Id": "4",
                    "SyncToken": "0",
                    "MetaData": {
                        "CreateTime": "2024-04-20T10:41:38-07:00",
                        "LastUpdatedTime": "2024-04-20T10:41:38-07:00"
                    }
                },
                {
                    "Name": "Gardening",
                    "Description": "Weekly Gardening Service",
                    "Active": true,
                    "FullyQualifiedName": "Gardening",
                    "Taxable": false,
                    "UnitPrice": 0,
                    "Type": "Service",
                    "IncomeAccountRef": {
                        "value": "45",
                        "name": "Landscaping Services"
                    },
                    "PurchaseCost": 0,
                    "TrackQtyOnHand": false,
                    "domain": "QBO",
                    "sparse": false,
                    "Id": "6",
                    "SyncToken": "0",
                    "MetaData": {
                        "CreateTime": "2024-04-20T10:43:14-07:00",
                        "LastUpdatedTime": "2024-04-20T10:43:14-07:00"
                    }
                },
                {
                    "Name": "Hours",
                    "Active": true,
                    "FullyQualifiedName": "Hours",
                    "Taxable": false,
                    "UnitPrice": 0,
                    "Type": "Service",
                    "IncomeAccountRef": {
                        "value": "1",
                        "name": "Services"
                    },
                    "PurchaseCost": 0,
                    "TrackQtyOnHand": false,
                    "domain": "QBO",
                    "sparse": false,
                    "Id": "2",
                    "SyncToken": "0",
                    "MetaData": {
                        "CreateTime": "2024-04-15T14:42:05-07:00",
                        "LastUpdatedTime": "2024-04-15T14:42:05-07:00"
                    }
                }
            ],
            "startPosition": 1,
            "maxResults": 4
        },
        "time": "2024-12-12T02:43:33.973-08:00"
    },
    serviceCount: {
        "QueryResponse": {
            "totalCount": 4
        },
        "time": "2024-07-10T00:16:53.537-07:00"
    },
    timeActivity: {
        "TimeActivity": {
            "TxnDate": "2024-12-12",
            "NameOf": "Employee",
            "EmployeeRef": {
                "value": "55",
                "name": "Emily Platt"
            },
            "CustomerRef": {
                "value": "3",
                "name": "Cool Cars"
            },
            "ItemRef": {
                "value": "3",
                "name": "Concrete"
            },
            "BillableStatus": "Billable",
            "Taxable": true,
            "HourlyRate": 0,
            "Hours": 0,
            "Minutes": 0,
            "Description": "Request for Andrea : Dell Monitor",
            "domain": "QBO",
            "sparse": false,
            "Id": "18",
            "SyncToken": "0",
            "MetaData": {
                "CreateTime": "2024-12-12T03:26:39-08:00",
                "LastUpdatedTime": "2024-12-12T03:26:39-08:00"
            }
        },
        "time": "2024-12-12T03:26:39.278-08:00"
    },
    quickbooksIntegratedResources: {
        "integrated_resource": {
            "id": 13,
            "installed_application_id": 2,
            "remote_integratable_id": "18",
            "local_integratable_id": 14,
            "local_integratable_type": "Helpdesk::TimeSheet",
            "account_id": 1000000770,
            "created_at": "2024-12-12T06:26:39-05:00",
            "updated_at": "2024-12-12T06:26:39-05:00",
            "config_data": {}
        }
    },
    quickbooksWidgetData: {
        "widget_data": {
            "account_id": 1000000770,
            "user_id": 37570,
            "user_email": "sweta.swarnakar@freshworks.com",
            "item_info": {
                "id": 6,
                "display_id": 3,
                "subject": "Request for Andrea : Dell Monitor",
                "requester": {
                    "id": 37574,
                    "name": "Andrea",
                    "email": "andrea@freshservice.com"
                },
                "responder": null
            },
            "app_info": {
                "installed_application_id": 2,
                "application": {
                    "id": 22,
                    "name": "quickbooks"
                },
                "integrated_resources": [
                    {
                        "id": 11,
                        "remote_integratable_id": "13",
                        "local_integratable_id": 8,
                        "local_integratable_type": "Helpdesk::TimeSheet",
                        "installed_application_id": 2
                    },
                    {
                        "id": 12,
                        "remote_integratable_id": "17",
                        "local_integratable_id": 13,
                        "local_integratable_type": "Helpdesk::TimeSheet",
                        "installed_application_id": 2
                    },
                    {
                        "id": 13,
                        "remote_integratable_id": "18",
                        "local_integratable_id": 14,
                        "local_integratable_type": "Helpdesk::TimeSheet",
                        "installed_application_id": 2
                    }
                ],
                "configs": {
                    "oauth_token": "eyJlbmMiOiJBMTI4Q0JDLUhTMjU2IiwiYWxnIjoiZGlyIn0..ohXFOUhrWqdGyWEXIVxy1A",
                    "company_id": "9341452339760682",
                    "token_renewal_date": 1734006390,
                    "quickbooks_note": " Request for Andrea : Dell Monitor",
                    "domain": "https://sandbox-quickbooks.api.intuit.com"
                }
            }
        }
    },
    deletedData1: {
        "TimeActivity": {
            "TxnDate": "2024-12-12",
            "NameOf": "Employee",
            "EmployeeRef": {
                "value": "55",
                "name": "Emily Platt"
            },
            "CustomerRef": {
                "value": "3",
                "name": "Cool Cars"
            },
            "ItemRef": {
                "value": "3",
                "name": "Concrete"
            },
            "BillableStatus": "Billable",
            "Taxable": true,
            "HourlyRate": 0,
            "Hours": 0,
            "Minutes": 16,
            "Description": "Request for Andrea : Dell Monitor",
            "domain": "QBO",
            "sparse": false,
            "Id": "15",
            "SyncToken": "2",
            "MetaData": {
                "CreateTime": "2024-12-11T23:43:25-08:00",
                "LastUpdatedTime": "2024-12-12T03:25:56-08:00"
            }
        },
        "time": "2024-12-12T13:10:08.667-08:00"
    },
    deletedData2: {
        "TimeActivity": {
            "domain": "QBO",
            "status": "Deleted",
            "Id": "15"
        },
        "time": "2024-12-12T13:10:12.486-08:00"
    },
    quickbookTimeEntry: {
        "time_entry": {
            "id": 14,
            "created_at": "2024-12-12T06:26:27-05:00",
            "updated_at": "2024-12-12T06:26:27-05:00",
            "start_time": "2024-12-12T06:26:27-05:00",
            "timer_running": true,
            "billable": true,
            "time_spent": "00:00:00",
            "executed_at": "2024-12-12T06:25:42-05:00",
            "task_id": null,
            "workspace_id": 2,
            "note": null,
            "agent_id": 37570,
            "custom_fields": {},
            "agent": {
                "avatar_url": "https://esm-workspace-781026454284689170.myfreshworks.dev/api/v2/users/781026455583781374/image?variant=SMALL",
                "id": 37570,
                "name": "Sweta"
            },
            "it_task_id": null
        }
    }
}