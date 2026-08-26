export default [
  {
    "requester": [
      {
        "name": "requester_vip",
        "field_type": "default_requester_vip",
        "label": "VIP",
        "default_field": true,
        "choices": []
      },
      {
        "name": "requester_location_id",
        "field_type": "default_requester_location_id",
        "label": "Location",
        "default_field": true,
        "choices": []
      },
      {
        "name": "requester_dept_ids",
        "field_type": "default_requester_department_ids",
        "label": "Department",
        "default_field": true,
        "choices": []
      },
      {
        "name": "requester_requester_group_ids",
        "field_type": "default_requester_requester_group_ids",
        "label": "Requester group",
        "default_field": true,
        "choices": []
      }
    ],
    "associated_assets": [
      {
        "name": "associated_assets",
        "field_type": "default_associated_assets",
        "label": "Name",
        "default_field": true,
        "choices": []
      },
      {
        "name": "associated_assets_types",
        "field_type": "default_associated_asset_types",
        "label": "Type",
        "default_field": true,
        "choices": [
          {
              "id": 50060,
              "value": "Services"
          },
          {
              "id": 50086,
              "value": "Business Service"
          },
          {
              "id": 50139,
              "value": "Sales Service"
          },
          {
              "id": 50141,
              "value": "Support Service"
          },
          {
              "id": 50088,
              "value": "IT Service"
          },
          {
              "id": 50143,
              "value": "Email Service"
          },
          {
              "id": 50144,
              "value": "Backup Service"
          },
          {
              "id": 50146,
              "value": "Hosting Service"
          },
          {
              "id": 50061,
              "value": "Cloud"
          },
          {
              "id": 50089,
              "value": "Virtual Machine"
          },
          {
              "id": 50148,
              "value": "AWS VM"
          },
          {
              "id": 50150,
              "value": "Azure VM"
          },
          {
              "id": 50194,
              "value": "GCP VM"
          },
          {
              "id": 50157,
              "value": "VMware VCenter VM"
          },
          {
              "id": 50091,
              "value": "Volume"
          },
          {
              "id": 50152,
              "value": "AWS Disk"
          },
          {
              "id": 50153,
              "value": "Azure Disk"
          },
          {
              "id": 50195,
              "value": "GCP Disk"
          },
          {
              "id": 50158,
              "value": "VMware VCenter Disk"
          },
          {
              "id": 50092,
              "value": "Host"
          },
          {
              "id": 50155,
              "value": "VMware VCenter Host"
          },
          {
              "id": 50110,
              "value": "Datacenter"
          },
          {
              "id": 50182,
              "value": "VMware VCenter Datacenter"
          },
          {
              "id": 50112,
              "value": "Datastore"
          },
          {
              "id": 50183,
              "value": "VMware VCenter Datastore"
          },
          {
              "id": 50094,
              "value": "Image"
          },
          {
              "id": 50159,
              "value": "AWS Image"
          },
          {
              "id": 50161,
              "value": "Azure Image"
          },
          {
              "id": 50187,
              "value": "VMware VCenter Image"
          },
          {
              "id": 50196,
              "value": "GCP Image"
          },
          {
              "id": 50097,
              "value": "Load Balancer"
          },
          {
              "id": 50162,
              "value": "AWS LB"
          },
          {
              "id": 50164,
              "value": "Azure LB"
          },
          {
              "id": 50202,
              "value": "GCP LB"
          },
          {
              "id": 50099,
              "value": "Security Group"
          },
          {
              "id": 50165,
              "value": "AWS Security Group"
          },
          {
              "id": 50167,
              "value": "Azure Security Group"
          },
          {
              "id": 50197,
              "value": "GCP Security Group"
          },
          {
              "id": 50113,
              "value": "Network"
          },
          {
              "id": 50184,
              "value": "VMware VCenter Network"
          },
          {
              "id": 50115,
              "value": "Resource Pool"
          },
          {
              "id": 50186,
              "value": "VMware VCenter Resource Pool"
          },
          {
              "id": 50101,
              "value": "Network Interface"
          },
          {
              "id": 50169,
              "value": "AWS Network Interface"
          },
          {
              "id": 50170,
              "value": "Azure Network Interface"
          },
          {
              "id": 50201,
              "value": "GCP Network Interface"
          },
          {
              "id": 50102,
              "value": "Public IP Address"
          },
          {
              "id": 50171,
              "value": "AWS Public IP Address"
          },
          {
              "id": 50173,
              "value": "Azure Public IP Address"
          },
          {
              "id": 50200,
              "value": "GCP Public IP Address"
          },
          {
              "id": 50106,
              "value": "VPC"
          },
          {
              "id": 50175,
              "value": "AWS VPC"
          },
          {
              "id": 50177,
              "value": "Azure VPC"
          },
          {
              "id": 50198,
              "value": "GCP VPC"
          },
          {
              "id": 50108,
              "value": "Subnet"
          },
          {
              "id": 50179,
              "value": "AWS Subnet"
          },
          {
              "id": 50180,
              "value": "Azure Subnet"
          },
          {
              "id": 50199,
              "value": "GCP Subnet"
          },
          {
              "id": 50104,
              "value": "Database"
          },
          {
              "id": 50174,
              "value": "AWS RDS"
          },
          {
              "id": 50203,
              "value": "GCP BigQuery Table"
          },
          {
              "id": 50116,
              "value": "Key Pair"
          },
          {
              "id": 50188,
              "value": "AWS Key Pair"
          },
          {
              "id": 50118,
              "value": "Object Storage"
          },
          {
              "id": 50189,
              "value": "AWS S3 Bucket"
          },
          {
              "id": 50119,
              "value": "Key Vault"
          },
          {
              "id": 50190,
              "value": "Azure Key Vault"
          },
          {
              "id": 50121,
              "value": "Subscription"
          },
          {
              "id": 50191,
              "value": "Azure Subscription"
          },
          {
              "id": 50123,
              "value": "Resource Group"
          },
          {
              "id": 50192,
              "value": "Azure Resource Group"
          },
          {
              "id": 50125,
              "value": "Application Gateway"
          },
          {
              "id": 50193,
              "value": "Azure Application Gateway"
          },
          {
              "id": 50062,
              "value": "Hardware"
          },
          {
              "id": 50068,
              "value": "Computer"
          },
          {
              "id": 50128,
              "value": "Desktop"
          },
          {
              "id": 50129,
              "value": "Laptop"
          },
          {
              "id": 50131,
              "value": "Server"
          },
          {
              "id": 50204,
              "value": "Unix Server"
          },
          {
              "id": 50205,
              "value": "Aix Server"
          },
          {
              "id": 50206,
              "value": "Solaris Server"
          },
          {
              "id": 50207,
              "value": "VMware Server"
          },
          {
              "id": 50208,
              "value": "Windows Server"
          },
          {
              "id": 50069,
              "value": "Storage"
          },
          {
              "id": 50132,
              "value": "Disk"
          },
          {
              "id": 50070,
              "value": "DataCenter"
          },
          {
              "id": 50133,
              "value": "Rack"
          },
          {
              "id": 50134,
              "value": "UPS"
          },
          {
              "id": 50071,
              "value": "Mobile Devices"
          },
          {
              "id": 50136,
              "value": "Mobile"
          },
          {
              "id": 50137,
              "value": "Tablet"
          },
          {
              "id": 50072,
              "value": "Monitor"
          },
          {
              "id": 50073,
              "value": "Printer"
          },
          {
              "id": 50074,
              "value": "Projector"
          },
          {
              "id": 50076,
              "value": "Scanner"
          },
          {
              "id": 50077,
              "value": "Router"
          },
          {
              "id": 50079,
              "value": "Switch"
          },
          {
              "id": 50080,
              "value": "Access Point"
          },
          {
              "id": 50082,
              "value": "Firewall"
          },
          {
              "id": 50083,
              "value": "Other Devices"
          },
          {
              "id": 50147,
              "value": "SNMP"
          },
          {
              "id": 50064,
              "value": "Consumable"
          },
          {
              "id": 50065,
              "value": "Network"
          },
          {
              "id": 50066,
              "value": "Document"
          },
          {
              "id": 50067,
              "value": "Others"
          }
        ]
      },
      {
        "name": "associated_asset_managed_bys",
        "field_type": "default_associated_asset_managed_bys",
        "label": "Managed by",
        "default_field": true,
        "choices": []
      },
      {
        "name": "associated_asset_managed_by_groups",
        "field_type": "default_associated_asset_managed_by_groups",
        "label": "Managed by group",
        "default_field": true,
        "choices": []
      }
    ],
    "services": [
			{
				"name": "services",
				"field_type": "default_impacted_services",
				"label": "Name",
				"default_field": true,
				"choices": []
			},
			{
				"name": "services_types",
				"field_type": "default_impacted_services_types",
				"label": "Type",
				"default_field": true,
				"choices": [
					{
							"id": 50060,
							"value": "Services"
					},
					{
							"id": 50086,
							"value": "Business Service"
					},
					{
							"id": 50139,
							"value": "Sales Service"
					},
					{
							"id": 50141,
							"value": "Support Service"
					},
					{
							"id": 50088,
							"value": "IT Service"
					},
					{
							"id": 50143,
							"value": "Email Service"
					},
					{
							"id": 50144,
							"value": "Backup Service"
					},
					{
							"id": 50146,
							"value": "Hosting Service"
					}
				]
			},
			{
				"name": "services_managed_bys",
				"field_type": "default_impacted_services_managed_bys",
				"label": "Managed by",
				"default_field": true,
				"choices": []
			},
			{
				"name": "services_managed_by_groups",
				"field_type": "default_impacted_services_managed_by_groups",
				"label": "Managed by group",
				"default_field": true,
				"choices": []
			}
    ]
  }
]