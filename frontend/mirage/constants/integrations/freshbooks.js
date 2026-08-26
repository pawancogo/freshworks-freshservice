const staff = {
    "res_code": 200,
    "exception": false,
    "json_data": {
        "response": {
            "id": 12952677,
            "business_uuid": "61a5be17-115b-476d-af21-2cb3aa51686e",
            "name": "abcd",
            "account_id": "vpvwYV",
            "business_group": {
                "id": 25247109,
                "category": "business",
                "members": [
                    {
                        "id": 34851513,
                        "group_id": 25247109,
                        "role": "owner",
                        "identity_id": 12558911,
                        "identity_uuid": "699dc3ae-6d3f-45cf-9c08-f9fcd541046e",
                        "first_name": "Sweta",
                        "last_name": "Swarnakar",
                        "language": "en",
                        "email": "sweta.swarnakar@freshworks.com",
                        "company": "abcd",
                        "business_id": 12952677,
                        "unacknowledged_change": false,
                        "active": true
                    }
                ]
            },
            "number_format": null,
            "date_format": "yyyy-mm-dd",
            "first_day_of_week": 0,
            "active": true,
            "timezone": "Asia/Kolkata",
            "status": "active_trial",
            "advanced_accounting_enabled": false,
            "industry": "Development & Programming",
            "address": {
                "id": 14995953,
                "street": "",
                "street2": "",
                "city": "",
                "province": "",
                "country": "India",
                "postal_code": ""
            },
            "phone_number": {
                "id": 4949725,
                "phone_number": "8373043127"
            },
            "business_clients": []
        }
    }
}

const client = {
    "res_code": 200,
    "exception": false,
    "json_data": {
        "response": {
            "result": {
                "clients": [
                    {
                        "accounting_systemid": "vpvwYV",
                        "allow_email_include_pdf": false,
                        "allow_late_fees": true,
                        "allow_late_notifications": true,
                        "bus_phone": "",
                        "company_industry": null,
                        "company_size": null,
                        "currency_code": "INR",
                        "direct_link_token": null,
                        "email": "abcd@gmail.com",
                        "exceeds_client_limit": 0,
                        "fax": "",
                        "fname": "client",
                        "has_retainer": null,
                        "home_phone": null,
                        "id": 614291,
                        "language": "en",
                        "last_activity": null,
                        "last_login": null,
                        "level": 0,
                        "lname": "client 1",
                        "mob_phone": "",
                        "note": null,
                        "notified": false,
                        "num_logins": 0,
                        "number_format": null,
                        "organization": "abcd",
                        "p_city": "",
                        "p_code": "",
                        "p_country": "India",
                        "p_province": "",
                        "p_street": "",
                        "p_street2": "",
                        "pref_email": true,
                        "pref_gmail": false,
                        "retainer_id": null,
                        "role": "client",
                        "s_city": "",
                        "s_code": "",
                        "s_country": "",
                        "s_province": "",
                        "s_street": "",
                        "s_street2": "",
                        "signup_date": "2024-07-09 13:45:25",
                        "statement_token": null,
                        "subdomain": null,
                        "updated": "2024-07-09 09:45:25",
                        "userid": 614291,
                        "username": "clientclient1",
                        "uuid": "50916338-33c1-459a-968c-4d37efe8e04f",
                        "vat_name": null,
                        "vat_number": null,
                        "vis_state": 0
                    },
                    {
                        "accounting_systemid": "vpvwYV",
                        "allow_email_include_pdf": false,
                        "allow_late_fees": true,
                        "allow_late_notifications": true,
                        "bus_phone": "",
                        "company_industry": null,
                        "company_size": null,
                        "currency_code": "INR",
                        "direct_link_token": null,
                        "email": "abc@gmail.com",
                        "exceeds_client_limit": 0,
                        "fax": "",
                        "fname": "client 1",
                        "has_retainer": null,
                        "home_phone": null,
                        "id": 614021,
                        "language": "en",
                        "last_activity": null,
                        "last_login": null,
                        "level": 0,
                        "lname": "client 1",
                        "mob_phone": "",
                        "note": null,
                        "notified": false,
                        "num_logins": 0,
                        "number_format": null,
                        "organization": "abcd",
                        "p_city": "",
                        "p_code": "",
                        "p_country": "India",
                        "p_province": "",
                        "p_street": "",
                        "p_street2": "",
                        "pref_email": true,
                        "pref_gmail": false,
                        "retainer_id": null,
                        "role": "client",
                        "s_city": "",
                        "s_code": "",
                        "s_country": "",
                        "s_province": "",
                        "s_street": "",
                        "s_street2": "",
                        "signup_date": "2024-07-09 09:18:26",
                        "statement_token": null,
                        "subdomain": null,
                        "updated": "2024-07-09 05:18:27",
                        "userid": 614021,
                        "username": "client1client1",
                        "uuid": "8a921b3e-aeae-471e-9664-33df34fb30e3",
                        "vat_name": null,
                        "vat_number": null,
                        "vis_state": 0
                    }
                ],
                "page": 1,
                "pages": 1,
                "per_page": 100,
                "total": 2
            }
        }
    }
}

const project = {
    "res_code": 200,
    "exception": false,
    "json_data": {
        "meta": {
            "sort": [],
            "total": 2,
            "per_page": 100,
            "page": 1,
            "pages": 1
        },
        "projects": [
            {
                "id": 12330093,
                "title": "project 2",
                "description": null,
                "due_date": null,
                "client_id": 614291,
                "internal": false,
                "budget": null,
                "fixed_price": null,
                "rate": "0.00",
                "billing_method": "project_rate",
                "project_type": "fixed_price",
                "project_manager_id": null,
                "active": true,
                "complete": false,
                "sample": false,
                "created_at": "2024-07-09T13:55:56",
                "updated_at": "2024-07-09T13:55:56",
                "logged_duration": null,
                "services": [],
                "billed_amount": "0.00",
                "billed_status": "unbilled",
                "retainer_id": null,
                "expense_markup": "0",
                "service_estimate_type": "total_hours",
                "group_id": 25258353
            },
            {
                "id": 12329691,
                "title": "project 1",
                "description": null,
                "due_date": "2024-07-31",
                "client_id": null,
                "internal": true,
                "budget": null,
                "fixed_price": null,
                "rate": "500.00",
                "billing_method": "project_rate",
                "project_type": "hourly_rate",
                "project_manager_id": null,
                "active": true,
                "complete": false,
                "sample": false,
                "created_at": "2024-07-09T09:17:46",
                "updated_at": "2024-07-09T09:17:46",
                "logged_duration": null,
                "services": [],
                "billed_amount": "0.00",
                "billed_status": "unbilled",
                "retainer_id": null,
                "expense_markup": "0",
                "service_estimate_type": "total_hours",
                "group_id": 25257393
            }
        ]
    }
}

const task = {
    "res_code": 200,
    "exception": false,
    "json_data": {
        "services": [
            {
                "business_id": 12952677,
                "id": 25010965,
                "name": "service 1",
                "billable": true,
                "project_default": false,
                "vis_state": 0
            }
        ],
        "meta": {
            "total": 1,
            "per_page": 100,
            "page": 1,
            "pages": 1
        }
    }
}

export {staff, client, project, task}